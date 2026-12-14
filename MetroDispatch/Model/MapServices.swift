import CoreLocation
import Foundation
import MapKit

actor MapServices {
    private var cache: [String: RoutePath] = [:]
    private var reservedUntil = Date.distantPast

    init() {
        let url = Self.cacheURL()
        if let data = try? Data(contentsOf: url),
           let stored = try? JSONDecoder().decode([String: RoutePath].self, from: data) {
            cache = stored
        }
    }

    func cities(matching query: String) async -> [PlaceHit] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else { return [] }
        await reserve()
        let geocoded = await Self.geocode(trimmed)
        if !geocoded.isEmpty { return Array(geocoded.prefix(6)) }
        await reserve()
        return await Self.search(query: trimmed, near: nil, kind: "place").map {
            PlaceHit(id: $0.id, name: $0.name, label: $0.address, coordinate: $0.coordinate)
        }
    }

    func hospitals(near coordinate: Coordinate) async -> [Hospital] {
        await reserve()
        let places = await Self.search(query: "hospital", near: coordinate, kind: "hospital")
        var seen = Set<String>()
        var hospitals: [Hospital] = []
        for place in places {
            guard Geo.meters(from: coordinate, to: place.coordinate) < 25_000 else { continue }
            let key = "\(place.name.lowercased())|\(String(format: "%.3f", place.coordinate.latitude))"
            guard seen.insert(key).inserted else { continue }
            hospitals.append(Hospital(id: place.id, name: place.name, coordinate: place.coordinate))
            if hospitals.count == 12 { break }
        }
        return hospitals
    }

    func places(near coordinate: Coordinate, query: String, kind: String) async -> [POI] {
        await reserve()
        let found = await Self.search(query: query, near: coordinate, kind: kind)
        return found.filter { Geo.meters(from: coordinate, to: $0.coordinate) < 12_000 }
    }

    func route(from: Coordinate, to: Coordinate) async -> RoutePath {
        if Geo.meters(from: from, to: to) < 25 {
            return Geo.fallback(from: from, to: to)
        }
        let key = Self.key(from, to)
        if let hit = cache[key] { return hit }
        await reserve()
        let path = await Self.fetchRoute(from: from, to: to)
        if !path.fallback { cache[key] = path }
        if cache.count > 80 {
            let drop = Array(cache.keys.prefix(cache.count - 60))
            for key in drop { cache.removeValue(forKey: key) }
        }
        if let data = try? JSONEncoder().encode(cache) {
            try? data.write(to: Self.cacheURL(), options: .atomic)
        }
        return path
    }

    private func reserve() async {
        let now = Date()
        let start = max(now, reservedUntil)
        reservedUntil = start.addingTimeInterval(1.3)
        let wait = start.timeIntervalSince(now)
        if wait > 0 {
            try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000))
        }
    }

    private static func key(_ from: Coordinate, _ to: Coordinate) -> String {
        String(format: "%.4f,%.4f|%.4f,%.4f", from.longitude, from.latitude, to.longitude, to.latitude)
    }

    private static func cacheURL() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base.appendingPathComponent("metro-route-cache.json")
    }

    private static func geocode(_ query: String) async -> [PlaceHit] {
        await withCheckedContinuation { continuation in
            let holder = RequestHolder()
            DispatchQueue.main.async {
                let geocoder = CLGeocoder()
                holder.geocoder = geocoder
                geocoder.geocodeAddressString(query) { marks, _ in
                    holder.geocoder = nil
                    let hits = (marks ?? []).prefix(6).map { mark -> PlaceHit in
                        let coordinate = Coordinate(
                            latitude: mark.location?.coordinate.latitude ?? 0,
                            longitude: mark.location?.coordinate.longitude ?? 0
                        )
                        let name = mark.locality ?? mark.name ?? query
                        let label = [mark.name, mark.locality, mark.administrativeArea, mark.country]
                            .compactMap { $0 }
                            .joined(separator: ", ")
                        return PlaceHit(id: "g-\(name)-\(coordinate.latitude)-\(coordinate.longitude)", name: name, label: label, coordinate: coordinate)
                    }
                    continuation.resume(returning: Array(hits))
                }
            }
        }
    }

    private static func search(query: String, near: Coordinate?, kind: String) async -> [POI] {
        await withCheckedContinuation { continuation in
            let request = MKLocalSearch.Request()
            request.naturalLanguageQuery = query
            request.resultTypes = [.pointOfInterest, .address]
            if let near {
                request.region = MKCoordinateRegion(
                    center: CLLocationCoordinate2D(latitude: near.latitude, longitude: near.longitude),
                    latitudinalMeters: 16_000,
                    longitudinalMeters: 16_000
                )
            }
            let holder = RequestHolder()
            let search = MKLocalSearch(request: request)
            holder.search = search
            search.start { response, _ in
                holder.search = nil
                let items = response?.mapItems ?? []
                let places = items.prefix(8).map { item -> POI in
                    let coord = item.placemark.coordinate
                    let coordinate = Coordinate(latitude: coord.latitude, longitude: coord.longitude)
                    let street = [item.placemark.subThoroughfare, item.placemark.thoroughfare, item.placemark.locality]
                        .compactMap { $0 }
                        .joined(separator: " ")
                    let name = item.name ?? kind
                    let address = street.isEmpty ? (item.placemark.title ?? name) : street
                    return POI(
                        id: "p-\(name)-\(String(format: "%.5f", coordinate.latitude))-\(String(format: "%.5f", coordinate.longitude))",
                        name: name,
                        address: address,
                        coordinate: coordinate,
                        kind: kind
                    )
                }
                continuation.resume(returning: Array(places))
            }
        }
    }

    private static func fetchRoute(from: Coordinate, to: Coordinate) async -> RoutePath {
        await withCheckedContinuation { continuation in
            let request = MKDirections.Request()
            let source = MKPlacemark(coordinate: CLLocationCoordinate2D(latitude: from.latitude, longitude: from.longitude))
            let destination = MKPlacemark(coordinate: CLLocationCoordinate2D(latitude: to.latitude, longitude: to.longitude))
            request.source = MKMapItem(placemark: source)
            request.destination = MKMapItem(placemark: destination)
            request.transportType = .automobile
            request.requestsAlternateRoutes = false
            let holder = RequestHolder()
            let directions = MKDirections(request: request)
            holder.directions = directions
            directions.calculate { response, _ in
                holder.directions = nil
                guard let route = response?.routes.first else {
                    continuation.resume(returning: Geo.fallback(from: from, to: to))
                    return
                }
                var coords = [CLLocationCoordinate2D](repeating: CLLocationCoordinate2D(), count: route.polyline.pointCount)
                route.polyline.getCoordinates(&coords, range: NSRange(location: 0, length: route.polyline.pointCount))
                let coordinates = coords.map { Coordinate(latitude: $0.latitude, longitude: $0.longitude) }
                guard coordinates.count >= 2 else {
                    continuation.resume(returning: Geo.fallback(from: from, to: to))
                    return
                }
                let cumulative = Geo.cumulative(coordinates)
                let distance = route.distance > 1 ? route.distance : (cumulative.last ?? 0)
                let time = route.expectedTravelTime > 1 ? route.expectedTravelTime : max(1, distance / 11)
                continuation.resume(returning: RoutePath(
                    coordinates: coordinates,
                    cumulative: cumulative,
                    distance: distance,
                    expectedTravelTime: time,
                    fallback: false
                ))
            }
        }
    }
}

private final class RequestHolder: @unchecked Sendable {
    var geocoder: CLGeocoder?
    var search: MKLocalSearch?
    var directions: MKDirections?
}
