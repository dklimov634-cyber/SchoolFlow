import Foundation

struct Lesson: Identifiable, Codable, Equatable {
    var id = UUID()
    var weekday = 2
    var title = ""
    var room = ""
    var start = 8 * 60 + 30
    var end = 9 * 60 + 15
}

enum Schedule {
    static let weekdays = [2, 3, 4, 5, 6, 7, 1]
    static let names = [1: "Воскресенье", 2: "Понедельник", 3: "Вторник",
                        4: "Среда", 5: "Четверг", 6: "Пятница", 7: "Суббота"]
    static let key = "SchoolFlow.week.v1"

    struct Slot {
        let lesson: Lesson
        let start: Date
        let end: Date
    }

    static func slots(_ lessons: [Lesson], on date: Date, calendar: Calendar = .current) -> [Slot] {
        let weekday = calendar.component(.weekday, from: date)
        return lessons.filter { $0.weekday == weekday && $0.start < $0.end }
            .sorted { $0.start < $1.start }
            .compactMap { lesson in
                guard let start = calendar.date(bySettingHour: lesson.start / 60,
                                                minute: lesson.start % 60, second: 0, of: date),
                      let end = calendar.date(bySettingHour: lesson.end / 60,
                                              minute: lesson.end % 60, second: 0, of: date),
                      calendar.isDate(start, inSameDayAs: date),
                      calendar.isDate(end, inSameDayAs: date), start < end else { return nil }
                return Slot(lesson: lesson, start: start, end: end)
            }
    }

    static func status(_ slots: [Slot], at now: Date) -> (slot: Slot, phase: String, deadline: Date)? {
        if let current = slots.first(where: { $0.start <= now && now < $0.end }) {
            return (current, "До конца урока", current.end)
        }
        guard let index = slots.firstIndex(where: { now < $0.start }) else { return nil }
        let next = slots[index]
        return (next, index == 0 ? "До первого урока" : "Перемена · до урока", next.start)
    }

    static func time(_ minute: Int) -> String {
        String(format: "%02d:%02d", minute / 60, minute % 60)
    }

    static func load() -> [Lesson] {
        guard let data = UserDefaults.standard.data(forKey: key) else { return [] }
        return (try? JSONDecoder().decode([Lesson].self, from: data)) ?? []
    }

    static func save(_ lessons: [Lesson]) throws {
        UserDefaults.standard.set(try JSONEncoder().encode(lessons), forKey: key)
    }
}
