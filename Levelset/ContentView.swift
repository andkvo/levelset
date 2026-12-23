import LevelsetCore
import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: LevelsetStore
    @State private var editing: Scale?
    @State private var code = ""

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if store.scales.isEmpty {
                        Text("Add a scale to share how you're doing.")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(store.scales) { scale in
                        ScaleRow(scale: scale) {
                            editing = scale
                        }
                    }
                    .onDelete { offsets in
                        let selected = offsets.map { store.scales[$0] }
                        Task {
                            for scale in selected { await store.delete(scale) }
                        }
                    }
                    Menu {
                        Button("Energy preset") {
                            editing = Scale(name: "Energy", labels: [
                                ScaleLabel(value: 0, text: "Tired"),
                                ScaleLabel(value: 50, text: "Somewhere in between"),
                                ScaleLabel(value: 100, text: "Energetic")
                            ])
                        } label: {
                            Label("Add a scale", systemImage: "plus")
                        }
                        Button("Custom scale") { editing = Scale(name: "") }
                    }
                } header: {
                    Text("My scales")
                } footer: {
                    Text("Move a slider, then release it to share your update. Swipe a scale to delete it.")
                }

                Section("Share with people") {
                    Text("Your share code")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text(store.shareCode)
                        .font(.footnote.monospaced())
                        .textSelection(.enabled)
                    ShareLink(item: store.shareCode, subject: Text("Follow me on Levelset"))
                    Button("Sync my scales") { Task { await store.sync() } }
                    Text("Shared scales are stored in a public iCloud database. Don't share sensitive information.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("Following") {
                    HStack {
                        TextField("Paste a share code", text: $code)
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                        Button("Follow") {
                            Task {
                                if await store.follow(code) { code = "" }
                            }
                        }
                    }
                    ForEach(store.following, id: \.self) { followedCode in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(followedCode).font(.caption.monospaced()).textSelection(.enabled)
                                Spacer()
                                Button("Unfollow", role: .destructive) {
                                    Task { await store.unfollow(followedCode) }
                                }
                                .font(.caption)
                            }
                            if let scales = store.updates[followedCode], !scales.isEmpty {
                                ForEach(scales) { scale in
                                    VStack(alignment: .leading) {
                                        Text("\(scale.name): \(scale.value)").font(.headline)
                                        LabelLine(labels: scale.sortedLabels)
                                    }
                                }
                            } else {
                                Text("No scales to show yet.").foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Levelset")
            .refreshable { await store.refresh() }
            .sheet(item: $editing) { scale in
                ScaleEditor(scale: scale) { updated in
                    Task { await store.save(updated) }
                }
            }
            .alert("Levelset", isPresented: Binding(
                get: { store.errorMessage != nil },
                set: { if !$0 { store.errorMessage = nil } }
            )) {
                Button("OK") { store.errorMessage = nil }
            } message: {
                Text(store.errorMessage ?? "")
            }
        }
    }
}

private struct ScaleRow: View {
    @EnvironmentObject private var store: LevelsetStore
    let scale: Scale
    let edit: () -> Void
    @State private var value: Double

    init(scale: Scale, edit: @escaping () -> Void) {
        self.scale = scale
        self.edit = edit
        _value = State(initialValue: Double(scale.value))
    }

    var body: some View {
        VStack(alignment: .leading) {
            HStack {
                Text(scale.name).font(.headline)
                Spacer()
                Text("\(Int(value))").monospacedDigit()
                Button("Edit", action: edit).buttonStyle(.borderless)
            }
            Slider(value: $value, in: 0...100, step: 1) { editing in
                if !editing {
                    var updated = scale
                    updated.value = Int(value)
                    Task { await store.save(updated) }
                }
            }
            .accessibilityLabel(scale.name)
            LabelLine(labels: scale.sortedLabels)
        }
        .onChange(of: scale.value) { value = Double($0) }
    }
}

private struct LabelLine: View {
    let labels: [ScaleLabel]

    var body: some View {
        if !labels.isEmpty {
            Text(labels.map { "\($0.value) \($0.text)" }.joined(separator: "  ·  "))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

private struct ScaleEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State var scale: Scale
    @State private var labelText = ""
    @State private var labelValue = 50
    let save: (Scale) -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section("Scale") {
                    TextField("Name", text: $scale.name)
                }
                Section("Labels") {
                    ForEach(scale.sortedLabels) { label in
                        HStack {
                            Text("\(label.value)").monospacedDigit()
                            Text(label.text)
                            Spacer()
                            Button(role: .destructive) {
                                scale.labels.removeAll { $0.id == label.id }
                            } label: {
                                Image(systemName: "minus.circle")
                            }
                            .accessibilityLabel("Remove \(label.text)")
                        }
                    }
                    TextField("Label", text: $labelText)
                    Stepper("Position: \(labelValue)", value: $labelValue, in: 0...100)
                    Button("Add label") {
                        scale.labels.append(ScaleLabel(value: labelValue, text: labelText.trimmingCharacters(in: .whitespacesAndNewlines)))
                        labelText = ""
                    }
                    .disabled(labelText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .navigationTitle("Edit scale")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        scale.name = scale.name.trimmingCharacters(in: .whitespacesAndNewlines)
                        save(scale)
                        dismiss()
                    }
                    .disabled(scale.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}
