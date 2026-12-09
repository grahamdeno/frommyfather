import KeptCore
import SwiftUI

/// Writing a new note, or editing one. One decision: write, then Save.
struct WriteView: View {
    @Environment(NotebookStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let kind: NoteKind
    let editing: Note?

    @State private var parts: [NotePart] = []
    @State private var audience: Audience = .forThem
    @State private var prepared = false
    @FocusState private var focused: Int?

    private var title: String {
        if editing != nil { return Copy.Write.editTitle }
        switch kind {
        case .morning: return Copy.Write.morningTitle
        case .evening: return Copy.Write.eveningTitle
        case .free: return Copy.Write.noteTitle
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    ForEach(parts.indices, id: \.self) { index in
                        VStack(alignment: .leading, spacing: 6) {
                            if let label = parts[index].label {
                                Text(label).font(Theme.label).foregroundStyle(Theme.muted)
                            }
                            TextField(
                                parts[index].label ?? Copy.Write.freePlaceholder,
                                text: $parts[index].text,
                                axis: .vertical
                            )
                            .font(Theme.writing)
                            .foregroundStyle(Theme.ink)
                            .lineLimit(parts.count == 1 ? 8... : 2...)
                            .focused($focused, equals: index)
                            .accessibilityLabel(parts[index].label ?? Copy.Write.noteTitle)
                        }
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Picker(Copy.Write.forThem, selection: $audience) {
                            Text(Copy.Write.forThem).tag(Audience.forThem)
                            Text(Copy.Write.privateLabel).tag(Audience.private)
                        }
                        .pickerStyle(.segmented)
                        .frame(minHeight: Theme.minTarget)
                        Text(Copy.Write.audienceHint).font(Theme.label).foregroundStyle(Theme.muted)
                    }
                }
                .padding(Theme.pad)
            }
            .background(Theme.ground.ignoresSafeArea())
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Copy.Write.cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(Copy.Write.save) { save() }
                        .disabled(Note.isBlank(parts))
                }
            }
            .onAppear(perform: prepare)
        }
        .interactiveDismissDisabled(!Note.isBlank(parts))
    }

    private func prepare() {
        guard !prepared else { return }
        prepared = true
        if let editing, let existing = store.parts(of: editing) {
            parts = existing
            audience = editing.audience
        } else {
            parts = Prompts.blankParts(for: kind)
        }
        focused = 0
    }

    private func save() {
        let saved: Bool
        if let editing {
            saved = store.update(editing.id, audience: audience, parts: parts)
        } else {
            saved = store.add(kind: kind, audience: audience, parts: parts)
        }
        if saved {
            Haptics.saved()
            dismiss()
        }
    }
}

enum Haptics {
    @MainActor static func saved() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}
