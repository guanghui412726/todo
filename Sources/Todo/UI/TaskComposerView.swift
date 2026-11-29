import SwiftUI

struct TaskComposerView: View {
    let onSubmit: (String, Date?) -> Bool
    @State private var title = ""
    @State private var dueAt: Date?
    @State private var draftDate = Date()
    @State private var showingDatePicker = false
    @FocusState private var editingTitle: Bool

    private var trimmedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField("添加一项任务…", text: $title)
                .textFieldStyle(.plain)
                .font(TaskTheme.primaryFont)
                .focused($editingTitle)
                .accessibilityLabel("任务标题")
                .onChange(of: title) { _, value in
                    if value.count > 80 { title = String(value.prefix(80)) }
                }
                .onSubmit(submit)

            HStack {
                Button {
                    draftDate = dueAt ?? Date()
                    showingDatePicker = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "calendar")
                        if let dueAt {
                            Text(dueAt.formatted(date: .abbreviated, time: .shortened))
                        } else {
                            Text("截止时间")
                        }
                    }
                    .font(TaskTheme.secondaryFont)
                }
                .buttonStyle(.borderless)
                .foregroundStyle(dueAt == nil ? Color.secondary : TaskTheme.sage)
                .accessibilityLabel("设置截止时间")
                .accessibilityValue(dueAt?.formatted(date: .abbreviated, time: .shortened) ?? "未设置")
                .popover(isPresented: $showingDatePicker) { dateEditor }

                Spacer()
                Button("添加", action: submit)
                    .controlSize(.small)
                    .disabled(trimmedTitle.isEmpty)
            }
        }
        .padding(11)
        .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 8))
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
                if dueAt != nil {
                    Button("移除截止时间") {
                        dueAt = nil
                        showingDatePicker = false
                    }
                }
                Spacer()
                Button("确定") {
                    dueAt = draftDate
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
        guard !trimmedTitle.isEmpty, onSubmit(trimmedTitle, dueAt) else { return }
        title = ""
        dueAt = nil
    }
}
