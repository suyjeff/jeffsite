import Foundation
import UserNotifications

/// "Notify when done": one local notification per running fast, at the moment
/// its timer runs out. Rescheduled when the timer is reset, removed when it ends.
@MainActor
enum FastNotifier {
    static func schedule(_ fast: FastEntry) {
        cancel(fast)
        guard fast.notifies, fast.end == nil, fast.plannedEnd > .now else { return }
        let id = fast.id.uuidString
        let fireDate = fast.plannedEnd
        let hours = DurationFormat.clock(fast.goal)
        Task {
            // Asked the first time it's needed: when a fast starts with the key latched.
            let granted = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
            guard granted == true else { return }
            let content = UNMutableNotificationContent()
            content.title = "Fast complete"
            content.body = "Your \(hours) fast is done."
            content.sound = .default
            let interval = max(fireDate.timeIntervalSinceNow, 1)
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
            let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
            try? await UNUserNotificationCenter.current().add(request)
        }
    }

    static func cancel(_ fast: FastEntry) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [fast.id.uuidString])
    }
}
