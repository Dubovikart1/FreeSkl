import SwiftUI
import FreeSklCore

struct GradesView: View {
    let model: AppModel

    private struct Row: Identifiable {
        let key: String
        let summary: SubjectSummary

        var id: String { key }
    }

    private var rows: [Row] {
        zip(model.summary, model.summarySubjectIds).map { summary, key in
            Row(key: key, summary: summary)
        }
    }

    private var hasFinalGrades: Bool {
        rows.contains {
            !$0.summary.quarterGrades.isEmpty || $0.summary.yearGrade != nil
        }
    }

    var body: some View {
        Group {
            if rows.isEmpty && model.isLoadingGrades {
                VStack(spacing: 12) {
                    ProgressView()
                    Text("Загрузка оценок…")
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if rows.isEmpty {
                ContentUnavailableView(
                    "Нет оценок",
                    systemImage: "chart.bar",
                    description: Text("Аналитика по предметам появится после загрузки.")
                )
            } else {
                List {
                    Section {
                        ForEach(rows) { row in
                            NavigationLink {
                                SubjectDetailView(
                                    model: model,
                                    subjectKey: row.key,
                                    summary: row.summary
                                )
                            } label: {
                                GradeRow(title: title(for: row.key), summary: row.summary)
                            }
                        }
                    }

                    if hasFinalGrades {
                        Section("Четвертные и годовые") {
                            FinalGradesHeader()
                            ForEach(rows) { row in
                                FinalGradesRow(
                                    title: title(for: row.key),
                                    summary: row.summary
                                )
                            }
                        }
                    }
                }
                .refreshable { await model.refresh() }
            }
        }
        .navigationTitle("Оценки")
    }

    private func title(for key: String) -> String {
        model.subjectTitle(for: key)
    }
}

private struct GradeRow: View {
    let title: String
    let summary: SubjectSummary

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.body.weight(.medium))
                Text("Отметок: \(summary.analytics.numericCount)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 0)

            Text(averageText)
                .font(.title3.weight(.semibold))
                .foregroundStyle(.tint)
                .monospacedDigit()
        }
        .padding(.vertical, 2)
    }

    private var averageText: String {
        guard let average = summary.analytics.average else { return "—" }
        return average.formatted(.number.precision(.fractionLength(1)))
    }
}

private enum FinalGradesLayout {
    static let spacing: CGFloat = 6
    static let quarterWidth: CGFloat = 28
    static let yearWidth: CGFloat = 34
    static let quarters: [Period] = [
        .firstQuarter, .secondQuarter, .thirdQuarter, .fourthQuarter,
    ]
}

private extension Period {
    var shortTitle: String {
        switch self {
        case .firstQuarter: return "I"
        case .secondQuarter: return "II"
        case .thirdQuarter: return "III"
        case .fourthQuarter: return "IV"
        case .exam: return "Экз."
        case .year: return "Год"
        }
    }
}

private struct FinalGradesHeader: View {
    var body: some View {
        HStack(spacing: FinalGradesLayout.spacing) {
            Text("Предмет")
                .frame(maxWidth: .infinity, alignment: .leading)

            ForEach(FinalGradesLayout.quarters, id: \.self) { period in
                Text(period.shortTitle)
                    .frame(width: FinalGradesLayout.quarterWidth)
            }

            Text("Год")
                .frame(width: FinalGradesLayout.yearWidth)
        }
        .font(.caption2.weight(.semibold))
        .foregroundStyle(.secondary)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }
}

private struct FinalGradesRow: View {
    let title: String
    let summary: SubjectSummary

    var body: some View {
        HStack(spacing: FinalGradesLayout.spacing) {
            Text(title)
                .font(.subheadline)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)

            ForEach(FinalGradesLayout.quarters, id: \.self) { period in
                FinalGradeCell(
                    value: summary.quarterGrades[period],
                    label: period.russianTitle
                )
                .frame(width: FinalGradesLayout.quarterWidth)
            }

            FinalGradeCell(value: summary.yearGrade, label: Period.year.russianTitle)
                .frame(width: FinalGradesLayout.yearWidth)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

private struct FinalGradeCell: View {
    let value: Int?
    let label: String

    var body: some View {
        Text(text)
            .font(.subheadline.weight(.medium).monospacedDigit())
            .foregroundStyle(value == nil ? Color.secondary : Color.primary)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .frame(maxWidth: .infinity)
            .accessibilityLabel("\(label): \(value.map(String.init) ?? "нет")")
    }

    private var text: String {
        value.map(String.init) ?? "—"
    }
}

#Preview("Итоговые — тёмная") {
    List {
        Section("Четвертные и годовые") {
            FinalGradesHeader()
            FinalGradesRow(
                title: "Математика",
                summary: SubjectSummary(
                    analytics: SubjectAnalytics(
                        average: 4.5,
                        numericCount: 8,
                        totalMarkCount: 10,
                        neededToReach: 2
                    ),
                    quarterGrades: [
                        .firstQuarter: 4,
                        .secondQuarter: 5,
                        .thirdQuarter: 4,
                    ],
                    yearGrade: 5,
                    examGrade: nil
                )
            )
            FinalGradesRow(
                title: "Белорусский язык",
                summary: SubjectSummary(
                    analytics: SubjectAnalytics(
                        average: 4.0,
                        numericCount: 6,
                        totalMarkCount: 6,
                        neededToReach: nil
                    ),
                    quarterGrades: [
                        .firstQuarter: 4,
                        .secondQuarter: 4,
                    ],
                    yearGrade: nil,
                    examGrade: nil
                )
            )
        }
    }
    .preferredColorScheme(.dark)
}

#Preview("Оценки — тёмная") {
    NavigationStack {
        GradesView(model: AppModel())
    }
    .preferredColorScheme(.dark)
}

#Preview("Оценки — светлая") {
    NavigationStack {
        GradesView(model: AppModel())
    }
    .preferredColorScheme(.light)
}
