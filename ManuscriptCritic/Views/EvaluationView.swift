import SwiftUI

struct EvaluationView: View {
    let evaluation: Evaluation

    var body: some View {
        if let report = evaluation.report {
            ReportView(report: report, evaluation: evaluation)
        } else {
            ContentUnavailableView("Couldn't read this evaluation", systemImage: "exclamationmark.triangle")
        }
    }
}

private struct ReportView: View {
    let report: EvaluationReport
    let evaluation: Evaluation

    var body: some View {
        List {
            Section {
                HStack(alignment: .top, spacing: 16) {
                    ScoreBadge(score: report.overallScore, large: true)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(report.market.readiness).font(.headline)
                        Text(report.logline).font(.subheadline).italic()
                    }
                }
                .padding(.vertical, 4)
                Text(report.summary)
            }

            Section {
                NavigationLink {
                    ChatView(evaluation: evaluation)
                } label: {
                    Label {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Discuss This Evaluation")
                            Text(evaluation.chatMessages.isEmpty
                                 ? "Ask questions, push back, or get help revising"
                                 : "\(evaluation.chatMessages.count) messages")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    } icon: {
                        Image(systemName: "bubble.left.and.bubble.right")
                    }
                }
            }

            Section("Revision Priorities") {
                ForEach(Array(report.revisionPriorities.enumerated()), id: \.offset) { i, item in
                    Label {
                        Text(item)
                    } icon: {
                        Text("\(i + 1)").font(.headline).foregroundStyle(.tint)
                    }
                }
            }

            Section("Categories") {
                ForEach(report.categories) { category in
                    NavigationLink {
                        CategoryDetailView(category: category, evaluation: evaluation)
                    } label: {
                        HStack {
                            Text(category.name)
                            Spacer()
                            ScoreBadge(score: category.score)
                        }
                    }
                }
            }

            Section("Market") {
                LabeledContent("Genre", value: report.market.apparentGenre)
                LabeledContent("Audience", value: report.market.targetAudience)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Comparable titles").font(.subheadline).foregroundStyle(.secondary)
                    ForEach(report.market.comparableTitles, id: \.self) { Text("• \($0)") }
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("Word count").font(.subheadline).foregroundStyle(.secondary)
                    Text(report.market.wordCountAssessment)
                }
            }

            Section {
                Text("\(evaluation.model.name) · \(evaluation.inputTokens.formatted()) input · \(evaluation.outputTokens.formatted()) output tokens")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Evaluation")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ShareLink(item: report.plainText) { Image(systemName: "square.and.arrow.up") }
            NavigationLink {
                ChatView(evaluation: evaluation)
            } label: {
                Image(systemName: "bubble.left.and.bubble.right")
            }
            .accessibilityLabel("Discuss")
        }
    }
}

private struct CategoryDetailView: View {
    let category: EvaluationReport.Category
    let evaluation: Evaluation

    var body: some View {
        List {
            Section {
                HStack {
                    ScoreBadge(score: category.score, large: true)
                    Text(category.assessment)
                }
            }
            if !category.strengths.isEmpty {
                Section("Strengths") {
                    ForEach(category.strengths, id: \.self) { Label($0, systemImage: "plus.circle").foregroundStyle(.primary) }
                }
            }
            if !category.weaknesses.isEmpty {
                Section("Weaknesses") {
                    ForEach(category.weaknesses, id: \.self) { Label($0, systemImage: "minus.circle") }
                }
            }
            if !category.examples.isEmpty {
                Section("From the Text") {
                    ForEach(category.examples) { ex in
                        VStack(alignment: .leading, spacing: 6) {
                            Text("“\(ex.quote)”").italic()
                            Text(ex.comment).font(.callout).foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 2)
                    }
                }
            }
            Section {
                NavigationLink {
                    ChatView(evaluation: evaluation, draft: "About \(category.name): ")
                } label: {
                    Label("Ask About \(category.name)", systemImage: "bubble.left")
                }
            }
        }
        .navigationTitle(category.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct ScoreBadge: View {
    let score: Int
    var large = false

    var body: some View {
        Text("\(score)")
            .font(large ? .title.bold() : .subheadline.bold())
            .monospacedDigit()
            .frame(width: large ? 56 : 32, height: large ? 56 : 32)
            .background(color.opacity(0.18), in: Circle())
            .foregroundStyle(color)
            .accessibilityLabel("Score \(score) out of 10")
    }

    private var color: Color {
        switch score {
        case ..<5: .red
        case 5..<7: .orange
        case 7..<9: .green
        default: .blue
        }
    }
}

extension EvaluationReport {
    /// A plain-text version for sharing or exporting.
    var plainText: String {
        var out = "OVERALL: \(overallScore)/10 — \(market.readiness)\n\n\(logline)\n\n\(summary)\n\n"
        out += "REVISION PRIORITIES\n"
        for (i, p) in revisionPriorities.enumerated() { out += "\(i + 1). \(p)\n" }
        for c in categories {
            out += "\n\(c.name.uppercased()) — \(c.score)/10\n\(c.assessment)\n"
            c.strengths.forEach { out += "+ \($0)\n" }
            c.weaknesses.forEach { out += "- \($0)\n" }
            c.examples.forEach { out += "  “\($0.quote)” — \($0.comment)\n" }
        }
        out += "\nMARKET\nGenre: \(market.apparentGenre)\nAudience: \(market.targetAudience)\n"
        out += "Comps: \(market.comparableTitles.joined(separator: "; "))\n\(market.wordCountAssessment)\n"
        return out
    }
}
