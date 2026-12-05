import SwiftUI
import FreeSklCore

struct ScheduleView: View {
    let model: AppModel

    private var days: [DiaryDayDTO] { model.weekDays }

    private var hasLessons: Bool {
        days.contains { !$0.slots.isEmpty }
    }

    private var maxLessonNumber: Int {
        let numbers = days.flatMap { day in
            day.slots.enumerated().map { index, slot in slot.number ?? (index + 1) }
        }
        return max(1, numbers.max() ?? 1)
    }

    private var highlighted: (date: String?, number: Int)? {
        guard let today = days.first(where: { day in
            guard let date = ScreenDate.parse(day.date) else { return false }
            return Calendar.current.isDateInToday(date)
        }) else { return nil }

        let timed = today.slots.enumerated().compactMap { index, slot -> (index: Int, minutes: Int)? in
            guard let minutes = parseMinutes(slot.startTime) else { return nil }
            return (index, minutes)
        }
        .sorted { $0.minutes < $1.minutes }
        guard !timed.isEmpty else { return nil }

        let now = currentMinutes()
        guard let chosen = timed.last(where: { $0.minutes <= now }) ?? timed.first else {
            return nil
        }
        let slot = today.slots[chosen.index]
        return (date: today.date, number: slot.number ?? (chosen.index + 1))
    }

    var body: some View {
        Group {
            if !hasLessons {
                ContentUnavailableView(
                    "Нет расписания",
                    systemImage: "calendar",
                    description: Text("Расписание появится после загрузки недели.")
                )
            } else {
                ScrollView([.horizontal, .vertical]) {
                    Grid(alignment: .topLeading, horizontalSpacing: 8, verticalSpacing: 8) {
                        GridRow {
                            Text("№")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .frame(width: 24, alignment: .center)

                            ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                                dayHeader(day)
                                    .frame(width: 132, alignment: .leading)
                            }
                        }

                        ForEach(1...maxLessonNumber, id: \.self) { number in
                            GridRow {
                                Text("\(number)")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                    .frame(width: 24, alignment: .center)

                                ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                                    lessonCell(day: day, number: number)
                                        .frame(width: 132, alignment: .topLeading)
                                }
                            }
                        }
                    }
                    .padding()
                }
                .refreshable { await model.refresh() }
            }
        }
        .navigationTitle("Расписание")
    }

    private func dayHeader(_ day: DiaryDayDTO) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(dayTitle(day))
                .font(.subheadline.weight(.semibold))
            if let date = ScreenDate.parse(day.date) {
                Text(date, format: .dateTime.day().month(.abbreviated).locale(Locale(identifier: "ru_RU")))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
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

    @ViewBuilder
    private func lessonCell(day: DiaryDayDTO, number: Int) -> some View {
        if let slot = lesson(day: day, number: number) {
            let isHighlighted = highlighted?.date == day.date && highlighted?.number == number
            VStack(alignment: .leading, spacing: 3) {
                Text(slot.subjectTitle ?? "—")
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(2)
                HStack(spacing: 4) {
                    if let time = slot.startTime, !time.isEmpty {
                        Text(time)
                    }
                    if let room = slot.roomId, !room.isEmpty {
                        Text("каб. \(room)")
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                isHighlighted
                    ? Color.accentColor.opacity(0.18)
                    : Color(.secondarySystemBackground),
                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
            )
            .overlay {
                if isHighlighted {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(Color.accentColor, lineWidth: 1.5)
                }
            }
        }
    }

    private func lesson(day: DiaryDayDTO, number: Int) -> LessonSlotDTO? {
        if let exact = day.slots.first(where: { $0.number == number }) {
            return exact
        }
        let index = number - 1
        guard day.slots.indices.contains(index) else { return nil }
        let slot = day.slots[index]
        return slot.number == nil ? slot : nil
    }

    private func parseMinutes(_ raw: String?) -> Int? {
        guard let raw else { return nil }
        let parts = raw.split(separator: ":")
        guard parts.count >= 2,
              let hours = Int(parts[0]),
              let minutes = Int(parts[1]) else { return nil }
        return hours * 60 + minutes
    }

    private func currentMinutes() -> Int {
        let components = Calendar.current.dateComponents([.hour, .minute], from: Date())
        return (components.hour ?? 0) * 60 + (components.minute ?? 0)
    }
}

#Preview("Расписание — тёмная") {
    NavigationStack {
        ScheduleView(model: AppModel())
    }
    .preferredColorScheme(.dark)
}

#Preview("Расписание — светлая") {
    NavigationStack {
        ScheduleView(model: AppModel())
    }
    .preferredColorScheme(.light)
}
