#if DEBUG && canImport(SwiftUI) && os(macOS)
import SwiftUI
import SBJStructure
import SBJLocalization
import SBJStructuredAI

@MainActor
private struct InformationSourcePlayground: View {
    private enum Breadth: String, CaseIterable, Identifiable {
        case discovery, outline, catalog, complete
        var id: Self { self }
        func policy(depth: Int) -> SBJAIInitialSchema {
            switch self {
            case .discovery: .discovery
            case .outline: .outline(depth: depth)
            case .catalog: .catalog
            case .complete: .complete
            }
        }
    }

    private enum Nomenclature: String, CaseIterable, Identifiable {
        case onDemand, essential, complete
        var id: Self { self }
        var policy: SBJAINomenclatureDisclosure {
            switch self {
            case .onDemand: .onDemand
            case .essential: .essential
            case .complete: .complete
            }
        }
    }

    @State private var execution = SBJSampleExecutionInspection()
    @State private var targetServings = 8
    @State private var printCopies = 2
    @State private var showExecution = false
    @State private var inspector = SBJStaticSchemaInspection(type: SBJStructureSampleModel.self)
    @State private var breadth: Breadth = .catalog
    @State private var nomenclature: Nomenclature = .essential
    @State private var depth = 1
    @State private var selectedID: Int?
    @State private var sample = SBJStructureSampleModel()
    @State private var runtimeOperation: SBJStaticSchemaInspection.RuntimeOperation = .value
    @State private var allMembers = false
    @State private var runtimeResult: SBJStaticSchemaInspection.RuntimeResult?
    @State private var showsYAML = false
    @State private var anchors = false

    var body: some View {
        VStack(alignment: .leading) {
            HStack {
                Picker("Schema", selection: $breadth) {
                    ForEach(Breadth.allCases) { item in Text(item.rawValue).tag(item) }
                }
                if breadth == .outline {
                    Stepper("Depth: \(depth)", value: $depth, in: 1...8)
                }
                Picker("Nomenclature", selection: $nomenclature) {
                    ForEach(Nomenclature.allCases) { item in Text(item.rawValue).tag(item) }
                }
            }
            .padding()
            HStack {
                Toggle("Execution demo", isOn: $showExecution)
                Toggle("YAML representation", isOn: $showsYAML)
                if showsYAML {
                    Toggle("Use anchors", isOn: $anchors)
                }
                Spacer()
            }
            .padding(.horizontal)
            Divider()
            if showExecution {
                executionContent
            } else if showsYAML {
                encodedProjectionContent
            } else {
                projectionContent
            }
        }
        .frame(minWidth: 760, minHeight: 560)
        .onChange(of: selectedID) { _, _ in runtimeResult = nil }
        .onChange(of: runtimeOperation) { _, _ in runtimeResult = nil }
        .onChange(of: allMembers) { _, _ in runtimeResult = nil }
    }

    private var executionContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Independent deterministic sample execution").font(.headline)
                Text("Servings: \(execution.sample.servings) · Revision: \(execution.revision) · Simulated printed copies: \(execution.simulatedPrints)")
                Stepper("Target servings: \(targetServings)", value: $targetServings, in: 0...25)
                Button("Propose servings assignment") { Task { await execution.proposeServings(targetServings) } }.disabled(execution.review != nil)
                Stepper("Print copies: \(printCopies)", value: $printCopies, in: 0...6)
                Button("Propose simulated print") { Task { await execution.proposePrint(printCopies) } }.disabled(execution.review != nil)
                if let review = execution.review {
                    switch review.content {
                    case .document(let changes):
                        ForEach(Array(changes.enumerated()), id: \.offset) { entry in
                            Text(verbatim: entry.element.address + ": " + (entry.element.before ?? "—") + " → " + (entry.element.after ?? "—"))
                        }
                    case .command(let request):
                        Text(verbatim: request.destination.title + " · " + String(decoding: request.selection.arguments, as: UTF8.self))
                    }
                    HStack {
                        Button("Reject") { Task { await execution.resolve(.reject) } }
                        Button("Approve") { Task { await execution.resolve(.approve) } }
                    }
                }
                Button("Invalidate by external revision change") { execution.externalChange() }
                Text(verbatim: execution.result).font(.caption.monospaced()).textSelection(.enabled)
            }.padding()
        }
    }

    @ViewBuilder
    private var encodedProjectionContent: some View {
        if let encoded = try? inspector.encodeSchema(schema: breadth.policy(depth: depth),
                                                     nomenclature: nomenclature.policy, anchors: anchors) {
            Text("\(encoded.utf8Bytes) UTF-8 bytes · \(encoded.characterCount) characters · Not a token count")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.horizontal)
            ScrollView([.vertical, .horizontal]) {
                Text(encoded.text)
                    .font(.system(.caption, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
            }
        } else {
            Text("The selected static projection could not be encoded.")
                .foregroundStyle(.secondary)
                .padding()
        }
    }

    @ViewBuilder
    private var projectionContent: some View {
        if let rows = try? inspector.rows(schema: breadth.policy(depth: depth), nomenclature: nomenclature.policy) {
            HSplitView {
                List(selection: $selectedID) {
                    ForEach(rows) { row in
                        declarationRow(row).tag(row.id)
                    }
                }
                .frame(minWidth: 300)
                ScrollView {
                    if let selectedID, rows.contains(where: { $0.id == selectedID }), let detail = inspector.inspect(ordinal: selectedID) {
                        VStack(alignment: .leading, spacing: 0) {
                            declarationDetail(detail)
                            Divider()
                            runtimeControls(ordinal: selectedID)
                        }
                    } else {
                        Text("Select a declaration to inspect its complete static metadata.")
                            .foregroundStyle(.secondary)
                            .padding()
                    }
                }
                .frame(minWidth: 320)
            }
            Text("\(rows.count) projected static declarations · Runtime reads on demand · No LLM")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.horizontal)
                .padding(.bottom)
        } else {
            Text("The requested projection is not available.")
                .foregroundStyle(.secondary)
                .padding()
        }
    }

    private func runtimeControls(ordinal: Int) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Runtime Information").font(.headline)
            Text("Selecting a declaration does not read its live value. Submit an explicit request to the sample document.")
                .font(.caption).foregroundStyle(.secondary)
            Picker("Request", selection: $runtimeOperation) {
                ForEach(SBJStaticSchemaInspection.RuntimeOperation.allCases) { operation in
                    Text(operation.rawValue.capitalized).tag(operation)
                }
            }
            Toggle("Select all members at every collection layer", isOn: $allMembers)
            HStack {
                Button("Request") { Task { await requestRuntime(ordinal: ordinal, offset: 0) } }
                Button("Clear") { runtimeResult = nil }.disabled(runtimeResult == nil)
                if let offset = runtimeResult?.nextOffset {
                    Button("Next page") { Task { await requestRuntime(ordinal: ordinal, offset: offset) } }
                }
            }
            if let result = runtimeResult {
                Text(result.status).font(.caption).foregroundStyle(.secondary)
                ForEach(Array(result.rows.enumerated()), id: \.offset) { _, text in
                    Text(text).font(.system(.caption, design: .monospaced)).textSelection(.enabled)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
    }

    private func requestRuntime(ordinal: Int, offset: Int) async {
        runtimeResult = await inspector.runtime(ordinal: ordinal, instance: sample, operation: runtimeOperation,
                                          allMembers: allMembers, offset: offset, limit: 10)
    }

    private func declarationRow(_ row: SBJStaticSchemaInspection.Row) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(row.title ?? row.path)
            Text("#\(row.id) · \(row.typeName)").font(.caption).foregroundStyle(.secondary)
            if !row.aliases.isEmpty { Text(row.aliases.joined(separator: ", ")).font(.caption) }
            if row.hasUndisclosedChildren { Text(row.isTruncated ? "Expansion limited" : "More declarations available").font(.caption).foregroundStyle(.secondary) }
        }
        .padding(.leading, CGFloat(row.depth) * 10)
    }

    private func declarationDetail(_ detail: SBJStaticSchemaInspection.Detail) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("On-demand inspection").font(.caption).foregroundStyle(.secondary)
            Text(detail.title).font(.headline)
            Text(detail.path).font(.system(.caption, design: .monospaced))
            Text(detail.typeName)
            Text(detail.isWritable ? "Structurally writable" : "Read only")
            if detail.isAtomic { Text("Atomic declaration") }
            if detail.isTruncated { Text("Further expansion is limited.") }
            if !detail.aliases.isEmpty { Text(detail.aliases.joined(separator: ", ")) }
            if let summary = detail.summary { Text(summary) }
            if let details = detail.details { Text(details) }
            if !detail.constraints.isEmpty {
                Text("Constraints").font(.headline)
                ForEach(Array(detail.constraints.enumerated()), id: \.offset) { _, text in Text(text).font(.caption) }
            }
            if !detail.methods.isEmpty {
                Text("Methods").font(.headline)
                ForEach(Array(detail.methods.enumerated()), id: \.offset) { _, text in Text(text).font(.caption) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .textSelection(.enabled)
        .padding()
    }
}

#Preview("Information Source") {
    InformationSourcePlayground()
}
#endif
