import SwiftUI
import FreeSklCore

extension Period {
    var russianTitle: String {
        switch self {
        case .firstQuarter: return "I четверть"
        case .secondQuarter: return "II четверть"
        case .thirdQuarter: return "III четверть"
        case .fourthQuarter: return "IV четверть"
        case .exam: return "Экзамен"
        case .year: return "Год"
        }
    }
}

struct SubjectDetailView: View {
    let model: AppModel
    let subjectKey: String
    let summary: SubjectSummary

    private var title: String {
        model.subjects.first { subject in
            subject.id == subjectKey || subject.uuid == subjectKey
        }?.subjectTitle ?? subjectKey
    }

    private var marks: [DatedMark] {
        (model.subjectMarks[subjectKey] ?? []).sorted { $0.date < $1.date }
    }

    private var orderedQuarters: [(period: Period, grade: Int)] {
        Period.allCases.compactMap { period in
            summary.quarterGrades[period].map { (period: period, grade: $0) }
        }
    }

    var body: some View {
        List {
            Section("Средний балл") {
                HStack {
                    Text("Средний балл")
                    Spacer()
                    Text(averageText)
                        .font(.headline)
                        .monospacedDigit()
                }
                HStack {
                    Text("Числовых отметок")
                    Spacer()
                    Text("\(summary.analytics.numericCount)")
                        .foregroundStyle(.secondary)
                }
            }

            Section("До цели") {
                goalRow
            }

            Section("Отметки") {
                if marks.isEmpty {
                    Text("Нет отметок за текущий период.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(Array(marks.enumerated()), id: \.offset) { _, mark in
                        HStack(spacing: 12) {
                            MarkBadge(mark: mark.value)
                            Text(
                                mark.date,
                                format: .dateTime
                                    .day()
                                    .month(.abbreviated)
                                    .year()
                                    .locale(Locale(identifier: "ru_RU"))
                            )
                            .font(.subheadline)
                            Spacer(minLength: 0)
                        }
                    }
                }
            }

            Section("Итоговые оценки") {
                if orderedQuarters.isEmpty && summary.examGrade == nil && summary.yearGrade == nil {
                    Text("Итоговые оценки недоступны.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(Array(orderedQuarters.enumerated()), id: \.offset) { _, item in
                        HStack {
                            Text(item.period.russianTitle)
                            Spacer()
                            Text("\(item.grade)")
                                .foregroundStyle(.secondary)
                        }
                    }
                    if let exam = summary.examGrade {
                        HStack {
                            Text(Period.exam.russianTitle)
                            Spacer()
                            Text("\(exam)")
                                .foregroundStyle(.secondary)
                        }
                    }
                    if let year = summary.yearGrade {
                        HStack {
                            Text(Period.year.russianTitle)
                            Spacer()
                            Text("\(year)")
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private var goalRow: some View {
        if let needed = summary.analytics.neededToReach {
            if needed == 0 {
                Label("Цель достигнута", systemImage: "checkmark.seal.fill")
                    .foregroundStyle(.green)
            } else {
                Text("До цели — ещё \(needed)")
            }
        } else {
            Text("Цель недостижима")
                .foregroundStyle(.secondary)
        }
    }

    private var averageText: String {
        guard let average = summary.analytics.average else { return "—" }
        return average.formatted(.number.precision(.fractionLength(1)))
    }
}

private struct SubjectDetailPreview: View {
    let colorScheme: ColorScheme

    private static let summary = SubjectSummary(
        analytics: SubjectAnalytics(
            average: 4.5,
            numericCount: 8,
            totalMarkCount: 10,
            neededToReach: 2
        ),
        quarterGrades: [.firstQuarter: 4, .secondQuarter: 5],
        yearGrade: nil,
        examGrade: 5
    )

    var body: some View {
        NavigationStack {
            SubjectDetailView(model: AppModel(), subjectKey: "preview", summary: Self.summary)
        }
        .preferredColorScheme(colorScheme)
    }
}

#Preview("Предмет — тёмная") {
    SubjectDetailPreview(colorScheme: .dark)
}

#Preview("Предмет — светлая") {
    SubjectDetailPreview(colorScheme: .light)
}
