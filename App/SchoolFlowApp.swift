import SwiftUI

@main
struct SchoolFlowApp: App {
    var body: some Scene {
        WindowGroup {
            SchoolHome()
        }
    }
}

struct SchoolHome: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var lessons = Schedule.load()
    @State private var draft: Lesson?
    @State private var message: String?
    @State private var starting = false

    var body: some View {
        NavigationStack {
            List {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let now = context.date
                    let today = Schedule.slots(lessons, on: now)
                    VStack(alignment: .leading, spacing: 10) {
                        Text(now, format: .dateTime.weekday(.wide).day().month().locale(Locale(identifier: "ru_RU")))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        if let status = Schedule.status(today, at: now) {
                            Text(status.slot.lesson.title).font(.largeTitle.bold())
                            if !status.slot.lesson.room.isEmpty {
                                Text("Кабинет \(status.slot.lesson.room)")
                            }
                            Text(status.phase).font(.subheadline)
                            Text(timerInterval: now...status.deadline, countsDown: true)
                                .font(.title2.monospacedDigit().bold())
                                .foregroundStyle(.indigo)
                        } else {
                            Text(today.isEmpty ? "Сегодня уроков нет" : "Уроки закончились")
                                .font(.title2.bold())
                        }
                    }
                    .padding(.vertical, 12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                Button("Показать в Dynamic Island", systemImage: "timer") {
                    starting = true
                    Task {
                        message = await SchoolLive.shared.refresh(start: true)
                        starting = false
                    }
                }
                .disabled(starting)

                ForEach(Schedule.weekdays, id: \.self) { day in
                    Section(Schedule.names[day] ?? "") {
                        let entries = lessons.filter { $0.weekday == day }.sorted { $0.start < $1.start }
                        ForEach(entries) { lesson in
                            Button {
                                draft = lesson
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(lesson.title).foregroundStyle(.primary)
                                    Text("\(Schedule.time(lesson.start))–\(Schedule.time(lesson.end))\(lesson.room.isEmpty ? "" : " · Каб. \(lesson.room)")")
                                        .font(.footnote)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        .onDelete { offsets in
                            let ids = Set(offsets.map { entries[$0].id })
                            commit(lessons.filter { !ids.contains($0.id) })
                        }
                        Button("Добавить урок", systemImage: "plus") {
                            draft = Lesson(weekday: day)
                        }
                    }
                }
            }
            .navigationTitle("SchoolFlow")
            .toolbar { EditButton() }
            .sheet(item: $draft) { selected in
                LessonEditor(lesson: selected, lessons: lessons) { revised in
                    var updated = lessons
                    if let index = updated.firstIndex(where: { $0.id == revised.id }) {
                        updated[index] = revised
                    } else {
                        updated.append(revised)
                    }
                    return commit(updated)
                }
            }
            .alert("SchoolFlow", isPresented: Binding(
                get: { message != nil }, set: { if !$0 { message = nil } }
            )) {
                Button("OK") { message = nil }
            } message: {
                Text(message ?? "")
            }
            .task(id: scenePhase) {
                guard scenePhase == .active else { return }
                while !Task.isCancelled {
                    _ = await SchoolLive.shared.refresh(start: false)
                    do { try await Task.sleep(for: .seconds(1)) }
                    catch { return }
                }
            }
        }
    }

    @discardableResult
    private func commit(_ updated: [Lesson]) -> Bool {
        do {
            try Schedule.save(updated)
            lessons = updated
            Task { _ = await SchoolLive.shared.refresh(start: false) }
            return true
        } catch {
            message = "Не удалось сохранить расписание."
            return false
        }
    }
}

private struct LessonEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State var lesson: Lesson
    let lessons: [Lesson]
    let save: (Lesson) -> Bool

    private var title: String { lesson.title.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var conflict: Bool {
        lessons.contains {
            $0.id != lesson.id && $0.weekday == lesson.weekday &&
            lesson.start < $0.end && $0.start < lesson.end
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Предмет", text: $lesson.title)
                TextField("Кабинет", text: $lesson.room)
                Picker("День", selection: $lesson.weekday) {
                    ForEach(Schedule.weekdays, id: \.self) { day in
                        Text(Schedule.names[day] ?? "").tag(day)
                    }
                }
                DatePicker("Начало", selection: timeBinding($lesson.start), displayedComponents: .hourAndMinute)
                DatePicker("Конец", selection: timeBinding($lesson.end), displayedComponents: .hourAndMinute)
                if lesson.start >= lesson.end {
                    Text("Конец урока должен быть позже начала.").foregroundStyle(.red)
                } else if conflict {
                    Text("В это время уже есть урок.").foregroundStyle(.red)
                }
            }
            .navigationTitle("Урок")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") {
                        lesson.title = String(title.prefix(80))
                        lesson.room = String(lesson.room.trimmingCharacters(in: .whitespacesAndNewlines).prefix(40))
                        if save(lesson) { dismiss() }
                    }
                    .disabled(title.isEmpty || lesson.start >= lesson.end || conflict)
                }
            }
        }
    }

    private func timeBinding(_ minute: Binding<Int>) -> Binding<Date> {
        let calendar = Calendar(identifier: .gregorian)
        let reference = Date(timeIntervalSinceReferenceDate: 86_400)
        return Binding {
            calendar.date(bySettingHour: minute.wrappedValue / 60,
                          minute: minute.wrappedValue % 60, second: 0, of: reference) ?? reference
        } set: { date in
            let parts = calendar.dateComponents([.hour, .minute], from: date)
            minute.wrappedValue = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        }
    }
}
