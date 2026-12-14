import CoreLocation
import Foundation

enum Geo {
    static func meters(from: Coordinate, to: Coordinate) -> Double {
        let earth = 6_371_000.0
        let lat1 = from.latitude * .pi / 180
        let lat2 = to.latitude * .pi / 180
        let dLat = (to.latitude - from.latitude) * .pi / 180
        let dLon = (to.longitude - from.longitude) * .pi / 180
        let a = sin(dLat / 2) * sin(dLat / 2) + cos(lat1) * cos(lat2) * sin(dLon / 2) * sin(dLon / 2)
        return 2 * earth * asin(min(1, sqrt(a)))
    }

    static func bearing(from: Coordinate, to: Coordinate) -> Double {
        let lat1 = from.latitude * .pi / 180
        let lat2 = to.latitude * .pi / 180
        let dLon = (to.longitude - from.longitude) * .pi / 180
        let y = sin(dLon) * cos(lat2)
        let x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(dLon)
        let degrees = atan2(y, x) * 180 / .pi
        return degrees < 0 ? degrees + 360 : degrees
    }

    static func fallback(from: Coordinate, to: Coordinate) -> RoutePath {
        let distance = max(30, meters(from: from, to: to))
        let speed = 11.0
        return RoutePath(
            coordinates: [from, to],
            cumulative: [0, distance],
            distance: distance,
            expectedTravelTime: distance / speed,
            fallback: true
        )
    }

    static func cumulative(_ coordinates: [Coordinate]) -> [Double] {
        var values = [0.0]
        guard coordinates.count > 1 else { return values }
        for index in 1..<coordinates.count {
            values.append(values[index - 1] + meters(from: coordinates[index - 1], to: coordinates[index]))
        }
        return values
    }

    static func sample(route: RoutePath, distance: Double) -> (coordinate: Coordinate, heading: Double) {
        let total = route.total
        let clamped = min(max(0, distance), total)
        guard route.coordinates.count >= 2, route.cumulative.count == route.coordinates.count else {
            return (route.coordinates.first ?? Coordinate(latitude: 0, longitude: 0), 0)
        }
        var segment = 0
        while segment < route.cumulative.count - 2 && route.cumulative[segment + 1] < clamped {
            segment += 1
        }
        let start = route.coordinates[segment]
        let end = route.coordinates[min(segment + 1, route.coordinates.count - 1)]
        let span = max(0.001, route.cumulative[min(segment + 1, route.cumulative.count - 1)] - route.cumulative[segment])
        let t = min(1, max(0, (clamped - route.cumulative[segment]) / span))
        let coordinate = Coordinate(
            latitude: start.latitude + (end.latitude - start.latitude) * t,
            longitude: start.longitude + (end.longitude - start.longitude) * t
        )
        return (coordinate, bearing(from: start, to: end))
    }

    static func split(route: RoutePath, distance: Double) -> (done: [Coordinate], rest: [Coordinate]) {
        let sample = sample(route: route, distance: distance)
        guard route.coordinates.count >= 2 else {
            return ([sample.coordinate], [sample.coordinate])
        }
        var segment = 0
        let clamped = min(max(0, distance), route.total)
        while segment < route.cumulative.count - 2 && route.cumulative[segment + 1] < clamped {
            segment += 1
        }
        var done = Array(route.coordinates.prefix(segment + 1))
        done.append(sample.coordinate)
        var rest = [sample.coordinate]
        if segment + 1 < route.coordinates.count {
            rest.append(contentsOf: route.coordinates.suffix(from: segment + 1))
        }
        return (done, rest)
    }
}
