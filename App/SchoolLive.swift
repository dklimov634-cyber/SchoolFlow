import ActivityKit
import AppIntents
import Foundation

@MainActor
final class SchoolLive {
    static let shared = SchoolLive()
    private var queue: Task<String, Never>?

    func refresh(start: Bool) async -> String {
        let previous = queue
        let operation = Task {
            _ = await previous?.value
            return await apply(start: start)
        }
        queue = operation
        return await operation.value
    }

    private func apply(start: Bool) async -> String {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            return "Включи «Активности в реальном времени» для SchoolFlow в настройках iPhone."
        }
        let now = Date()
        let slots = Schedule.slots(Schedule.load(), on: now)
        let activities = Activity<SchoolActivity>.activities.filter {
            $0.activityState == .active || $0.activityState == .stale
        }
        guard let status = Schedule.status(slots, at: now) else {
            for activity in activities {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
            return slots.isEmpty ? "Сегодня уроков нет." : "Уроки на сегодня закончились."
        }

        let state = SchoolActivity.ContentState(
            title: status.slot.lesson.title, room: status.slot.lesson.room,
            phase: status.phase, deadline: status.deadline
        )
        let content = ActivityContent(state: state, staleDate: status.deadline)
        if let activity = activities.first {
            if activity.content.state != state { await activity.update(content) }
            for duplicate in activities.dropFirst() {
                await duplicate.end(nil, dismissalPolicy: .immediate)
            }
        } else {
            guard start else { return "" }
            do {
                _ = try Activity.request(attributes: SchoolActivity(), content: content, pushType: nil)
            } catch {
                return "Не удалось запустить активность. Попробуй открыть SchoolFlow и запустить её вручную."
            }
        }
        return "Активность SchoolFlow обновлена."
    }
}

struct StartSchoolDay: LiveActivityIntent {
    static let title: LocalizedStringResource = "Обновить активность SchoolFlow"
    static let description = IntentDescription("Показывает ближайший или текущий урок и обратный отсчёт.")
    static let openAppWhenRun = false

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let message = await SchoolLive.shared.refresh(start: true)
        return .result(dialog: IntentDialog(stringLiteral: message))
    }
}

struct SchoolShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: StartSchoolDay(),
            phrases: ["Обнови расписание в \(.applicationName)"],
            shortTitle: "Обновить активность",
            systemImageName: "timer"
        )
    }
}
