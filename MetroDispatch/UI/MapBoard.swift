import MapKit
import SwiftUI
import UIKit

struct MapBoard: UIViewRepresentable {
    @EnvironmentObject private var game: GameStore

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> MKMapView {
        let map = BoardMapView(frame: .zero)
        map.delegate = context.coordinator
        map.mapType = .mutedStandard
        map.showsUserLocation = false
        map.showsCompass = false
        map.showsScale = true
        map.isRotateEnabled = false
        map.isPitchEnabled = false
        map.pointOfInterestFilter = .includingAll
        map.layoutMargins = UIEdgeInsets(top: 72, left: 12, bottom: 200, right: 12)
        map.onLayout = { [weak coordinator = context.coordinator] in
            coordinator?.applyCameraIfNeeded()
        }
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap(_:)))
        tap.cancelsTouchesInView = false
        tap.delegate = context.coordinator
        map.addGestureRecognizer(tap)
        context.coordinator.map = map
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        context.coordinator.sync(game: game, map: map)
    }
}

final class RouteOverlay: NSObject, MKOverlay {
    let polyline: MKPolyline
    let traveled: Bool
    var coordinate: CLLocationCoordinate2D { polyline.coordinate }
    var boundingMapRect: MKMapRect { polyline.boundingMapRect }

    init?(coordinates: [CLLocationCoordinate2D], traveled: Bool) {
        guard coordinates.count >= 2 else { return nil }
        var copy = coordinates
        polyline = MKPolyline(coordinates: &copy, count: copy.count)
        self.traveled = traveled
        super.init()
    }
}

final class BoardPin: NSObject, MKAnnotation {
    let pinId: String
    let kind: String
    @objc dynamic var coordinate: CLLocationCoordinate2D
    var heading: CLLocationDirection = 0
    var lights = false
    var critical = false
    var status: UnitStatus = .available
    var glyph = ""
    var plate = ""
    var tint = UIColor.white

    init(pinId: String, kind: String, coordinate: CLLocationCoordinate2D) {
        self.pinId = pinId
        self.kind = kind
        self.coordinate = coordinate
        super.init()
    }
}

final class Coordinator: NSObject, MKMapViewDelegate, UIGestureRecognizerDelegate {
    weak var map: MKMapView?
    private var pins: [String: BoardPin] = [:]
    private var cameraToken = -1
    private var applyingCamera = false
    private var lastRouteDraw = Date.distantPast

    override init() {
        super.init()
        NotificationCenter.default.addObserver(self, selector: #selector(onMotion), name: .metroMotion, object: nil)
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    func sync(game: GameStore, map: MKMapView) {
        self.map = map
        let desired = mapType(game.mapStyle)
        if map.mapType != desired { map.mapType = desired }
        map.showsUserLocation = game.showUserLocation
        let focus = game.mapFocus
        var wanted = Set<String>()
        if focus == .all || focus == .stations {
        for station in game.state.stations {
            let key = "st-\(station.id)"
            upsert(key: key, modelId: station.id, kind: "station", coordinate: cl(station.coordinate), glyph: "building.2.fill", tint: UIColor(ThemeStore.palette.accent), map: map)
            wanted.insert(key)
        }
        if let draft = game.draftStation {
            upsert(key: "draft", modelId: "draft", kind: "draft", coordinate: cl(draft), glyph: "+", tint: .white, map: map)
            wanted.insert("draft")
        }
        for hospital in game.state.hospitals {
            let key = "h-\(hospital.id)"
            upsert(key: key, modelId: hospital.id, kind: "hospital", coordinate: cl(hospital.coordinate), glyph: "cross.fill", tint: UIColor(ThemeStore.palette.accent), map: map)
            wanted.insert(key)
        }
        }
        if focus == .all || focus == .incidents {
        for call in game.state.incidents where call.status.isOpen {
            let key = "c-\(call.id)"
            upsert(
                key: key,
                modelId: call.id,
                kind: "call",
                coordinate: cl(call.coordinate),
                glyph: pinSymbol(call),
                tint: call.fatal ? UIColor.systemRed : priorityColor(call.priority),
                plate: call.fatal ? "FATAL · \(call.type)" : "\(call.status.label) · \(call.type)",
                critical: call.fatal || call.priority == .p1,
                map: map
            )
            wanted.insert(key)
        }
        }
        if focus == .all || focus == .units {
        for unit in game.state.vehicles {
            let key = "u-\(unit.id)"
            let pin = upsert(key: key, modelId: unit.id, kind: "unit", coordinate: cl(unit.coordinate), glyph: "cross.case.fill", tint: UIColor(ThemeStore.palette.accent), map: map)
            pin.heading = unit.heading
            pin.lights = unit.code == 1 && (unit.status == .enroute || unit.status == .transporting)
            pin.status = unit.status
            if let view = map.view(for: pin) as? CirclePinView {
                view.configure(pin: pin)
            }
            wanted.insert(key)
        }
        }
        for key in pins.keys.filter({ !wanted.contains($0) }) {
            if let pin = pins[key] { map.removeAnnotation(pin) }
            pins.removeValue(forKey: key)
        }
        drawRoutes(game: game, map: map)
        applyCameraIfNeeded()
    }

    /// `setRegion` before the map has a real size sticks on the default world view.
    /// The token is recorded only after a successful fit, and layout retries until then.
    func applyCameraIfNeeded() {
        guard !applyingCamera, let map else { return }
        let game = GameStore.shared
        guard map.bounds.width > 40, map.bounds.height > 40 else { return }
        let world = map.region.span.latitudeDelta > 20 || map.region.span.longitudeDelta > 20
        guard game.cameraToken != cameraToken || world else { return }
        let first = cameraToken < 0 || world
        cameraToken = game.cameraToken
        applyingCamera = true
        show(game: game, map: map, animated: !first)
        applyingCamera = false
    }

    @objc private func onMotion() {
        guard let map else { return }
        let game = GameStore.shared
        for unit in game.state.vehicles {
            guard let pin = pins["u-\(unit.id)"] else { continue }
            pin.coordinate = cl(unit.coordinate)
            pin.heading = unit.heading
            pin.lights = unit.code == 1 && (unit.status == .enroute || unit.status == .transporting)
            pin.status = unit.status
            if let view = map.view(for: pin) as? CirclePinView {
                view.configure(pin: pin)
            }
        }
        if Date().timeIntervalSince(lastRouteDraw) > 0.45 {
            lastRouteDraw = Date()
            drawRoutes(game: game, map: map)
        }
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        true
    }

    @objc func handleTap(_ gesture: UITapGestureRecognizer) {
        guard let map else { return }
        let game = GameStore.shared
        guard game.placingStation || game.movingStationId != nil else { return }
        let point = gesture.location(in: map)
        let coordinate = map.convert(point, toCoordinateFrom: map)
        game.mapTapped(Coordinate(latitude: coordinate.latitude, longitude: coordinate.longitude))
    }

    func mapView(_ mapView: MKMapView, didSelect view: MKAnnotationView) {
        guard let pin = view.annotation as? BoardPin else { return }
        mapView.deselectAnnotation(pin, animated: false)
        let game = GameStore.shared
        guard !game.placingStation, game.movingStationId == nil else { return }
        if pin.kind == "call" {
            game.selectCall(pin.pinId)
            game.detailOpen = true
        }
        if pin.kind == "unit" { game.selectUnit(pin.pinId) }
    }

    func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
        guard let pin = annotation as? BoardPin else { return nil }
        if pin.kind == "unit" || pin.kind == "call" || pin.kind == "station" || pin.kind == "hospital" {
            let view = mapView.dequeueReusableAnnotationView(withIdentifier: "circle") as? CirclePinView
                ?? CirclePinView(annotation: pin, reuseIdentifier: "circle")
            view.annotation = pin
            view.configure(pin: pin)
            return view
        }
        let view = mapView.dequeueReusableAnnotationView(withIdentifier: "dot") as? DotMarkerView
            ?? DotMarkerView(annotation: pin, reuseIdentifier: "dot")
        view.annotation = pin
        view.configure(pin: pin)
        return view
    }

    func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
        guard let route = overlay as? RouteOverlay else { return MKOverlayRenderer(overlay: overlay) }
        let renderer = MKPolylineRenderer(polyline: route.polyline)
        let accent = UIColor(ThemeStore.palette.accent)
        renderer.strokeColor = route.traveled ? accent.withAlphaComponent(0.35) : accent.withAlphaComponent(0.95)
        renderer.lineWidth = 5
        renderer.lineCap = .round
        renderer.lineJoin = .round
        return renderer
    }

    @discardableResult
    private func upsert(key: String, modelId: String, kind: String, coordinate: CLLocationCoordinate2D, glyph: String, tint: UIColor, plate: String = "", critical: Bool = false, map: MKMapView) -> BoardPin {
        if let existing = pins[key] {
            existing.coordinate = coordinate
            existing.glyph = glyph
            existing.tint = tint
            existing.plate = plate
            existing.critical = critical
            if let view = map.view(for: existing) as? DotMarkerView { view.configure(pin: existing) }
            if let view = map.view(for: existing) as? CADMarkerView { view.configure(pin: existing) }
            return existing
        }
        let pin = BoardPin(pinId: modelId, kind: kind, coordinate: coordinate)
        pin.glyph = glyph
        pin.tint = tint
        pin.plate = plate
        pin.critical = critical
        pins[key] = pin
        map.addAnnotation(pin)
        return pin
    }

    private func mapType(_ style: BoardMapStyle) -> MKMapType {
        switch style {
        case .muted: return .mutedStandard
        case .standard: return .standard
        case .satellite: return .satellite
        case .hybrid: return .hybrid
        }
    }

    private func drawRoutes(game: GameStore, map: MKMapView) {
        let old = map.overlays.filter { $0 is RouteOverlay }
        map.removeOverlays(old)
        for unit in game.state.vehicles {
            guard let route = unit.route else { continue }
            let parts = Geo.split(route: route, distance: unit.progress)
            if let done = RouteOverlay(coordinates: parts.done.map(cl), traveled: true) { map.addOverlay(done) }
            if let rest = RouteOverlay(coordinates: parts.rest.map(cl), traveled: false) { map.addOverlay(rest) }
        }
    }

    private func show(game: GameStore, map: MKMapView, animated: Bool) {
        if game.cameraFit.count >= 2 {
            map.setVisibleMapRect(rect(for: game.cameraFit), edgePadding: UIEdgeInsets(top: 36, left: 16, bottom: 36, right: 16), animated: animated)
        } else if let center = game.cameraCenter {
            let region = MKCoordinateRegion(center: cl(center), latitudinalMeters: game.cameraMeters, longitudinalMeters: game.cameraMeters)
            map.setRegion(region, animated: animated)
        } else {
            let region = MKCoordinateRegion(center: cl(Geraldton.coordinate), latitudinalMeters: 9000, longitudinalMeters: 9000)
            map.setRegion(region, animated: false)
        }
    }

    private func rect(for coordinates: [Coordinate]) -> MKMapRect {
        var result = MKMapRect.null
        for coordinate in coordinates {
            let point = MKMapPoint(cl(coordinate))
            let piece = MKMapRect(x: point.x, y: point.y, width: 1, height: 1)
            result = result.isNull ? piece : result.union(piece)
        }
        return result
    }

    private func cl(_ coordinate: Coordinate) -> CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: coordinate.latitude, longitude: coordinate.longitude)
    }
}

final class BoardMapView: MKMapView {
    var onLayout: (() -> Void)?

    override func layoutSubviews() {
        super.layoutSubviews()
        onLayout?()
    }
}

final class UnitMarkerView: MKAnnotationView {
    private let body = UIView()
    private let left = UIView()
    private let right = UIView()
    private let label = UILabel()
    private var lightsOn = false

    override init(annotation: MKAnnotation?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        frame = CGRect(x: 0, y: 0, width: 72, height: 46)
        centerOffset = CGPoint(x: 0, y: -8)
        body.frame = CGRect(x: 25, y: 2, width: 22, height: 30)
        body.layer.cornerRadius = 7
        left.frame = CGRect(x: 3, y: 3, width: 6, height: 6)
        right.frame = CGRect(x: 13, y: 3, width: 6, height: 6)
        left.layer.cornerRadius = 3
        right.layer.cornerRadius = 3
        left.backgroundColor = UIColor(white: 0.75, alpha: 1)
        right.backgroundColor = UIColor(white: 0.75, alpha: 1)
        body.addSubview(left)
        body.addSubview(right)
        label.frame = CGRect(x: 0, y: 32, width: 72, height: 14)
        label.font = .systemFont(ofSize: 10, weight: .bold)
        label.textAlignment = .center
        label.textColor = .white
        addSubview(body)
        addSubview(label)
        canShowCallout = false
        clusteringIdentifier = nil
    }

    required init?(coder: NSCoder) { return nil }

    func configure(pin: BoardPin) {
        label.text = pin.glyph
        body.backgroundColor = pin.tint
        body.transform = CGAffineTransform(rotationAngle: pin.heading * .pi / 180)
        guard pin.lights != lightsOn else { return }
        lightsOn = pin.lights
        left.layer.removeAllAnimations()
        right.layer.removeAllAnimations()
        if pin.lights && !UIAccessibility.isReduceMotionEnabled {
            blink(left, color: .systemRed, delay: 0)
            blink(right, color: .systemBlue, delay: 0.21)
        } else {
            left.backgroundColor = pin.lights ? .systemRed : UIColor(white: 0.75, alpha: 1)
            right.backgroundColor = pin.lights ? .systemBlue : UIColor(white: 0.75, alpha: 1)
            left.alpha = 1
            right.alpha = 1
        }
    }

    private func blink(_ view: UIView, color: UIColor, delay: CFTimeInterval) {
        view.backgroundColor = color
        let animation = CABasicAnimation(keyPath: "opacity")
        animation.fromValue = 1
        animation.toValue = 0.15
        animation.duration = 0.21
        animation.autoreverses = true
        animation.repeatCount = .infinity
        animation.beginTime = CACurrentMediaTime() + delay
        view.layer.add(animation, forKey: "blink")
    }
}

final class DotMarkerView: MKAnnotationView {
    private let label = UILabel()

    override init(annotation: MKAnnotation?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        frame = CGRect(x: 0, y: 0, width: 28, height: 28)
        layer.cornerRadius = 8
        label.frame = bounds
        label.font = .systemFont(ofSize: 11, weight: .heavy)
        label.textAlignment = .center
        label.textColor = UIColor(red: 0.03, green: 0.05, blue: 0.08, alpha: 1)
        addSubview(label)
        canShowCallout = false
    }

    required init?(coder: NSCoder) { return nil }

    func configure(pin: BoardPin) {
        backgroundColor = UIColor(red: 0.05, green: 0.02, blue: 0.04, alpha: 0.94)
        label.text = pin.glyph
        label.textColor = pin.tint
        layer.borderWidth = 1.5
        layer.borderColor = pin.tint.cgColor
    }
}

final class CADMarkerView: MKAnnotationView {
    private let bar = UIView()
    private let titleLabel = UILabel()
    private let detailLabel = UILabel()

    override init(annotation: MKAnnotation?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        frame = CGRect(x: 0, y: 0, width: 148, height: 42)
        centerOffset = CGPoint(x: 0, y: -18)
        backgroundColor = UIColor(red: 0.05, green: 0.02, blue: 0.04, alpha: 0.94)
        layer.cornerRadius = 8
        layer.borderWidth = 1
        bar.frame = CGRect(x: 0, y: 0, width: 5, height: 42)
        titleLabel.frame = CGRect(x: 12, y: 3, width: 130, height: 16)
        titleLabel.font = .systemFont(ofSize: 12, weight: .heavy)
        titleLabel.textColor = .white
        detailLabel.frame = CGRect(x: 12, y: 20, width: 130, height: 16)
        detailLabel.font = .systemFont(ofSize: 10, weight: .medium)
        detailLabel.textColor = UIColor(white: 0.78, alpha: 1)
        addSubview(bar)
        addSubview(titleLabel)
        addSubview(detailLabel)
        canShowCallout = false
        clipsToBounds = true
    }

    required init?(coder: NSCoder) { return nil }

    func configure(pin: BoardPin) {
        titleLabel.text = pin.glyph
        detailLabel.text = pin.plate
        bar.backgroundColor = pin.tint
        layer.borderColor = pin.tint.cgColor
        layer.borderWidth = pin.critical ? 2 : 1
        if pin.critical && !UIAccessibility.isReduceMotionEnabled {
            if layer.animation(forKey: "pulse") == nil {
                let pulse = CABasicAnimation(keyPath: "opacity")
                pulse.fromValue = 1
                pulse.toValue = 0.55
                pulse.duration = 0.7
                pulse.autoreverses = true
                pulse.repeatCount = .infinity
                layer.add(pulse, forKey: "pulse")
            }
        } else if !pin.critical {
            layer.removeAnimation(forKey: "pulse")
        }
    }
}

private func pinSymbol(_ call: Incident) -> String {
    if call.fatal { return "cross.circle.fill" }
    if call.emergency == true || call.priority == .p1 { return "exclamationmark.triangle.fill" }
    if call.priority == .p4 { return "checkmark.circle.fill" }
    return "exclamationmark.circle.fill"
}

final class CirclePinView: MKAnnotationView {
    private let icon = UIImageView()

    override init(annotation: MKAnnotation?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        frame = CGRect(x: 0, y: 0, width: 34, height: 34)
        layer.cornerRadius = 17
        backgroundColor = UIColor(white: 0.05, alpha: 0.92)
        icon.frame = CGRect(x: 7, y: 7, width: 20, height: 20)
        icon.contentMode = .scaleAspectFit
        addSubview(icon)
        canShowCallout = false
    }

    required init?(coder: NSCoder) { return nil }

    private var stamp = ""

    func configure(pin: BoardPin) {
        let next = "\(pin.glyph)-\(pin.tint.hash)"
        guard next != stamp else { return }
        stamp = next
        let image = UIImage(systemName: pin.glyph) ?? UIImage(systemName: "mappin")
        icon.image = image?.withTintColor(pin.tint, renderingMode: .alwaysOriginal)
        layer.borderWidth = 2
        layer.borderColor = pin.tint.cgColor
    }
}

private func priorityColor(_ priority: Priority) -> UIColor {
    switch priority {
    case .p1: return UIColor(red: 0.96, green: 0.27, blue: 0.30, alpha: 1)
    case .p2, .p3: return UIColor(ThemeStore.palette.accent)
    case .p4: return UIColor(red: 0.18, green: 0.78, blue: 0.44, alpha: 1)
    }
}

private func statusColor(_ status: UnitStatus) -> UIColor {
    switch status {
    case .available: return UIColor(red: 0.24, green: 0.84, blue: 0.55, alpha: 1)
    case .enroute: return UIColor(red: 0.3, green: 0.64, blue: 1, alpha: 1)
    case .onscene: return UIColor(red: 1, green: 0.69, blue: 0.13, alpha: 1)
    case .transporting: return UIColor(red: 0.75, green: 0.52, blue: 0.99, alpha: 1)
    case .athospital: return UIColor(red: 0.4, green: 0.91, blue: 0.98, alpha: 1)
    case .returning: return UIColor(red: 0.58, green: 0.64, blue: 0.72, alpha: 1)
    case .meal: return UIColor(red: 0.96, green: 0.73, blue: 0.26, alpha: 1)
    case .maintenance, .outfuel: return UIColor(red: 0.98, green: 0.44, blue: 0.52, alpha: 1)
    case .offduty: return UIColor(red: 0.39, green: 0.45, blue: 0.55, alpha: 1)
    }
}
