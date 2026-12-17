import ActivityKit
import Foundation

enum LiveBoard {
    static func sync(_ payload: LivePayload?) {
        guard let payload else {
            for activity in Activity<DispatchAttributes>.activities {
                Task { await activity.end(nil, dismissalPolicy: .immediate) }
            }
            return
        }
        var state = payload.state
        if let activity = Activity<DispatchAttributes>.activities.first,
           activity.content.state.incidentId == payload.incidentId {
            state.startedAt = activity.content.state.startedAt
            let content = ActivityContent(state: state, staleDate: Date().addingTimeInterval(3600))
            Task { await activity.update(content) }
            return
        }
        for activity in Activity<DispatchAttributes>.activities {
            Task { await activity.end(nil, dismissalPolicy: .immediate) }
        }
        let attributes = DispatchAttributes(serviceName: "PSCore EMS")
        let content = ActivityContent(state: state, staleDate: Date().addingTimeInterval(3600))
        _ = try? Activity.request(attributes: attributes, content: content, pushType: nil)
    }
}
