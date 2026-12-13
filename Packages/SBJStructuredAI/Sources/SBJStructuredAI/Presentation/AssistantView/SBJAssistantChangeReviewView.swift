import SwiftUI
import SBJLocalization

/// Read-only presentation of the complete deterministic change receipt.
@MainActor
struct SBJAssistantChangeReviewView: View {
    let vocabulary: SBJAssistantVocabulary

    let proposal: SBJStructuralChangeSummary

    var body: some View {
        let presentation = SBJAssistantChangePresentation(proposal)
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(Array(presentation.groups.enumerated()), id: \.offset) { _, group in
                    groupView(group)
                }
                DisclosureGroup(vocabulary.exactChanges.title) {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(Array(proposal.changes.enumerated()), id: \.offset) { _, change in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(change.field).font(.caption.weight(.semibold))
                                Text("\(vocabulary.currentValue.title): \(change.oldValue)")
                                Text("\(vocabulary.proposedValue.title): \(change.proposedValue)")
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .font(.caption)
#if !os(watchOS) && !os(tvOS)
                    .textSelection(.enabled)
#endif
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxHeight: 260)
    }

    private func groupView(_ group: SBJAssistantChangePresentation.Group) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if !group.parent.isEmpty {
                Text(group.parent).font(.subheadline.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !group.memberAddress.isEmpty {
                Text(group.memberAddress).font(.caption).foregroundStyle(.secondary)
            }
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 8) {
                GridRow {
                    Text(vocabulary.resolvedField.title)
                    Text(vocabulary.currentValue.title)
                    Text(vocabulary.proposedValue.title)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                Divider().gridCellUnsizedAxes(.horizontal)
                ForEach(Array(group.rows.enumerated()), id: \.offset) { _, row in
                    GridRow(alignment: .top) {
                        Text(row.name)
                            .font(.subheadline)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        valueView(row.change.oldValue, label: vocabulary.currentValue.title)
                        valueView(row.change.proposedValue, label: vocabulary.proposedValue.title)
                            .fontWeight(.semibold)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("\(row.change.field), \(vocabulary.currentValue.title): \(row.change.oldValue), \(vocabulary.proposedValue.title): \(row.change.proposedValue)")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
#if !os(watchOS) && !os(tvOS)
        .textSelection(.enabled)
#endif
    }

    private func valueView(_ exact: String, label: String) -> some View {
        Text(SBJAssistantChangePresentation.displayValue(exact))
            .font(.subheadline)
            .monospacedDigit()
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityLabel("\(label): \(exact)")
    }
}
