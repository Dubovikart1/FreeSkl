import SwiftUI
import FreeSklCore

enum ScreenDate {
    static func parse(_ raw: String?) -> Date? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = iso.date(from: trimmed) { return date }
        iso.formatOptions = [.withInternetDateTime]
        if let date = iso.date(from: trimmed) { return date }

        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSS"
        if let date = formatter.date(from: trimmed) { return date }
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        if let date = formatter.date(from: trimmed) { return date }
        formatter.dateFormat = "yyyy-MM-dd"
        if let date = formatter.date(from: trimmed) { return date }
        formatter.dateFormat = "dd.MM.yyyy"
        if let date = formatter.date(from: trimmed) { return date }
        if let seconds = Double(trimmed), seconds > 1_000_000_000 {
            return Date(timeIntervalSince1970: seconds > 10_000_000_000 ? seconds / 1000 : seconds)
        }
        return nil
    }
}

struct DiaryView: View {
    let model: AppModel

    private var sortedWeeks: [WeekActivityDTO] {
        model.weeks.sorted { lhs, rhs in
            let left = ScreenDate.parse(lhs.startTs) ?? .distantFuture
            let right = ScreenDate.parse(rhs.startTs) ?? .distantFuture
            if left == right { return lhs.uuid < rhs.uuid }
            return left < right
        }
    }

    private var currentIndex: Int? {
        guard let uuid = model.currentWeekUUID else { return nil }
        return sortedWeeks.firstIndex { $0.uuid == uuid }
    }

    private var currentWeek: WeekActivityDTO? {
        if let index = currentIndex, sortedWeeks.indices.contains(index) {
            return sortedWeeks[index]
        }
        return sortedWeeks.first
    }

    private var visibleDays: [DiaryDayDTO] {
        model.weekDays.filter { !$0.slots.isEmpty }
    }

    private var weekContainsToday: Bool {
        guard let week = currentWeek,
              let start = ScreenDate.parse(week.startTs),
              let end = ScreenDate.parse(week.endTs) else { return false }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        return today >= calendar.startOfDay(for: start)
            && today <= calendar.startOfDay(for: end)
    }

    private var todayDay: DiaryDayDTO? {
        guard weekContainsToday else { return nil }
        return model.weekDays.first { day in
            guard let date = ScreenDate.parse(day.date) else { return false }
            return Calendar.current.isDateInToday(date)
        }
    }

    var body: some View {
        Group {
            if sortedWeeks.isEmpty && visibleDays.isEmpty {
                ContentUnavailableView(
                    "Нет дневника",
                    systemImage: "book",
                    description: Text("Данные появятся после загрузки недели.")
                )
            } else {
                List {
                    Section {
                        weekSwitcher
                    }

                    if weekContainsToday {
                        Section("Сегодня") {
                            if let todayDay, !todayDay.slots.isEmpty {
                                ForEach(Array(todayDay.slots.enumerated()), id: \.offset) { _, slot in
                                    LessonRow(slot: slot)
                                }
                            } else {
                                Text("Сегодня уроков нет")
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    ForEach(Array(visibleDays.enumerated()), id: \.offset) { _, day in
                        Section {
                            ForEach(Array(day.slots.enumerated()), id: \.offset) { _, slot in
                                LessonRow(slot: slot)
                            }
                        } header: {
                            dayHeader(day)
                        }
                    }
                }
                .refreshable { await model.refresh() }
            }
        }
        .navigationTitle("Дневник")
    }

    private var weekSwitcher: some View {
        HStack {
            Button {
                move(by: -1)
            } label: {
                Image(systemName: "chevron.left")
                    .frame(width: 32, height: 32)
            }
            .buttonStyle(.borderless)
            .disabled(!canMove(by: -1))

            Spacer()

            VStack(spacing: 2) {
                Text(weekTitle)
                    .font(.headline)
                if let range = weekRange {
                    Text(range)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            Button {
                move(by: 1)
            } label: {
                Image(systemName: "chevron.right")
                    .frame(width: 32, height: 32)
            }
            .buttonStyle(.borderless)
            .disabled(!canMove(by: 1))
        }
        .padding(.vertical, 4)
    }

    private var weekTitle: String {
        if let summary = currentWeek?.summary, !summary.isEmpty {
            return summary
        }
        return "Неделя"
    }

    private var weekRange: String? {
        guard let week = currentWeek,
              let start = ScreenDate.parse(week.startTs),
              let end = ScreenDate.parse(week.endTs) else { return nil }
        let style = Date.FormatStyle()
            .day()
            .month(.abbreviated)
            .locale(Locale(identifier: "ru_RU"))
        return "\(start.formatted(style)) — \(end.formatted(style))"
    }

    private func canMove(by delta: Int) -> Bool {
        let base = currentIndex ?? 0
        return sortedWeeks.indices.contains(base + delta)
    }

    private func move(by delta: Int) {
        let base = currentIndex ?? 0
        let target = base + delta
        guard sortedWeeks.indices.contains(target) else { return }
        let week = sortedWeeks[target]
        guard !week.uuid.isEmpty else { return }
        Task { await model.loadWeek(weekUUID: week.uuid) }
    }

    private func dayHeader(_ day: DiaryDayDTO) -> some View {
        HStack {
            Text(dayTitle(day))
            Spacer()
            if let date = ScreenDate.parse(day.date) {
                Text(date, format: .dateTime.day().month(.abbreviated).locale(Locale(identifier: "ru_RU")))
                    .foregroundStyle(.secondary)
            }
        }
        .font(.subheadline.weight(.semibold))
    }

    private func dayTitle(_ day: DiaryDayDTO) -> String {
        if let date = ScreenDate.parse(day.date) {
            return date
                .formatted(.dateTime.weekday(.wide).locale(Locale(identifier: "ru_RU")))
                .capitalized
        }
        if let number = day.dayOfWeek {
            return "День \(number)"
        }
        return "День"
    }
}

private struct LessonRow: View {
    let slot: LessonSlotDTO

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(numberText)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 20, alignment: .leading)

                Text(slot.subjectTitle ?? "—")
                    .font(.body.weight(.medium))

                Spacer(minLength: 0)

                if let lessonMark = slot.lessonMark, hasMark(lessonMark) {
                    MarkBadge(
                        mark: MarkValue(
                            raw: lessonMark.mark ?? "",
                            kind: lessonMark.kind ?? .single
                        )
                    )
                }
            }

            if let homework = slot.homework, !homework.isEmpty {
                Text("ДЗ: \(homework)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.leading, 28)
            }
        }
        .padding(.vertical, 2)
    }

    private var numberText: String {
        if let number = slot.number { return "\(number)." }
        return "•"
    }

    private func hasMark(_ lessonMark: LessonMarkDTO) -> Bool {
        if lessonMark.kind != nil { return true }
        return !(lessonMark.mark ?? "").isEmpty
    }
}

#Preview("Дневник — тёмная") {
    NavigationStack {
        DiaryView(model: AppModel())
    }
    .preferredColorScheme(.dark)
}

#Preview("Дневник — светлая") {
    NavigationStack {
        DiaryView(model: AppModel())
    }
    .preferredColorScheme(.light)
}
