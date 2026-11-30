import SwiftUI

@MainActor
@Observable
final class TaskComposerDraft {
    var title = ""
    var dueAt: Date?

    var trimmedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func save(in store: TaskStore) throws {
        try store.add(title: title, dueAt: dueAt)
        title = ""
        dueAt = nil
    }
}

struct TaskComposerView: View {
    let onSubmit: (TaskComposerDraft) -> Void
    @State private var draft = TaskComposerDraft()
    @State private var draftDate = Date()
    @State private var showingDatePicker = false
    @FocusState private var editingTitle: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField("添加一项任务…", text: $draft.title)
                .textFieldStyle(.plain)
                .font(TaskTheme.primaryFont)
                .padding(.horizontal, 12)
                .frame(height: 36)
                .background(TaskTheme.panelBackground, in: RoundedRectangle(cornerRadius: TaskTheme.inputCornerRadius, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: TaskTheme.inputCornerRadius, style: .continuous)
                        .stroke(TaskTheme.softBorder, lineWidth: 1)
                }
                .focused($editingTitle)
                .accessibilityLabel("任务标题")
                .onChange(of: draft.title) { _, value in
                    if value.count > 80 { draft.title = String(value.prefix(80)) }
                }
                .onSubmit(submit)

            HStack {
                Button {
                    draftDate = draft.dueAt ?? Date()
                    showingDatePicker = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "calendar")
                        if let dueAt = draft.dueAt {
                            Text(dueAt.formatted(date: .abbreviated, time: .shortened))
                        } else {
                            Text("截止时间")
                        }
                    }
                    .font(TaskTheme.secondaryFont)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                }
                .buttonStyle(.borderless)
                .foregroundStyle(draft.dueAt == nil ? Color.secondary : TaskTheme.sage)
                .background(draft.dueAt == nil ? Color.clear : TaskTheme.sage.opacity(0.11), in: Capsule())
                .accessibilityLabel("设置截止时间")
                .accessibilityValue(draft.dueAt?.formatted(date: .abbreviated, time: .shortened) ?? "未设置")
                .popover(isPresented: $showingDatePicker) { dateEditor }

                Spacer()
                Button(action: submit) {
                    Label("添加", systemImage: "plus")
                }
                .buttonStyle(.borderedProminent)
                .tint(TaskTheme.sage)
                    .controlSize(.small)
                    .disabled(draft.trimmedTitle.isEmpty)
            }
        }
        .padding(11)
        .padding(.horizontal, 1)
        .background(TaskTheme.composerBackground, in: RoundedRectangle(cornerRadius: TaskTheme.composerCornerRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: TaskTheme.composerCornerRadius, style: .continuous)
                .stroke(TaskTheme.softBorder, lineWidth: 1)
        }
        .onReceive(NotificationCenter.default.publisher(for: .focusTaskInput)) { _ in
            showingDatePicker = false
            editingTitle = true
        }
        .onReceive(NotificationCenter.default.publisher(for: .clearTaskInputFocus)) { _ in
            showingDatePicker = false
            editingTitle = false
        }
    }

    private var dateEditor: some View {
        VStack(alignment: .leading, spacing: 12) {
            DatePicker("截止时间", selection: $draftDate, displayedComponents: [.date, .hourAndMinute])
                .accessibilityLabel("截止日期和时间")
            HStack {
                if draft.dueAt != nil {
                    Button("移除截止时间") {
                        draft.dueAt = nil
                        showingDatePicker = false
                    }
                }
                Spacer()
                Button("确定") {
                    draft.dueAt = draftDate
                    showingDatePicker = false
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(14)
        .fixedSize()
    }

    private func submit() {
        editingTitle = true
        guard !draft.trimmedTitle.isEmpty else { return }
        onSubmit(draft)
    }
}
