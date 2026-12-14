import ActivityKit
import Foundation

enum LiveBoard {
    static func update(title: String, detail: String, priority: String, eta: Int) {
        let state = DispatchAttributes.ContentState(title: title, detail: detail, priority: priority, etaSeconds: eta)
        let content = ActivityContent(state: state, staleDate: Date().addingTimeInterval(1800))
        if let activity = Activity<DispatchAttributes>.activities.first {
            Task { await activity.update(content) }
            return
        }
        let attributes = DispatchAttributes(serviceName: "Metro Ambulance Dispatch")
        _ = try? Activity.request(attributes: attributes, content: content, pushType: nil)
    }
}
