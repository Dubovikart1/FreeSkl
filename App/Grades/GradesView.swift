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
                List(rows) { row in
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
                .refreshable { await model.refresh() }
            }
        }
        .navigationTitle("Оценки")
    }

    private func title(for key: String) -> String {
        model.subjects.first { subject in
            subject.id == key || subject.uuid == key
        }?.subjectTitle ?? key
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
