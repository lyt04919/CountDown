import SwiftUI

// MARK: - 待办事项编辑弹窗视图
struct TodoEditSheetView: View {
    let originalTodo: TodoItem
    let isDarkMode: Bool
    let onSave: (TodoItem) -> Void
    let onDelete: () -> Void
    let onCancel: () -> Void

    @State private var title: String
    @State private var notes: String
    @State private var priority: TodoPriority
    @State private var scheduledDate: Date
    @State private var hasSpecificTime: Bool
    @State private var reminderEnabled: Bool
    @State private var timeValue: Date

    init(
        todo: TodoItem,
        isDarkMode: Bool,
        onSave: @escaping (TodoItem) -> Void,
        onDelete: @escaping () -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.originalTodo = todo
        self.isDarkMode = isDarkMode
        self.onSave = onSave
        self.onDelete = onDelete
        self.onCancel = onCancel

        _title = State(initialValue: todo.title)
        _notes = State(initialValue: todo.notes)
        _priority = State(initialValue: todo.priority)
        _scheduledDate = State(initialValue: todo.scheduledDate)
        _hasSpecificTime = State(initialValue: todo.hasSpecificTime)
        _reminderEnabled = State(initialValue: todo.reminderEnabled)

        var comps = Calendar.current.dateComponents([.year, .month, .day], from: todo.scheduledDate)
        comps.hour = todo.reminderTimeHour
        comps.minute = todo.reminderTimeMinute
        _timeValue = State(initialValue: Calendar.current.date(from: comps) ?? todo.scheduledDate)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // 顶部标题栏
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "checklist")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Color(hex: priority.colorHex))
                    Text("编辑待办")
                        .font(.system(size: 14, weight: .bold))
                }

                Spacer()

                if originalTodo.completedPomodoros > 0 {
                    HStack(spacing: 3) {
                        Text("🍅")
                            .font(.system(size: 11))
                        Text("×\(originalTodo.completedPomodoros)")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(Color(hex: "#F9572A"))
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Color(hex: "#F9572A").opacity(0.12)))
                }

                Button(action: onCancel) {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 22, height: 22)
                        .background(Circle().fill(Color.primary.opacity(0.06)))
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.cancelAction)
            }

            Divider()
                .overlay(Color.primary.opacity(0.08))

            // 1. 标题输入
            VStack(alignment: .leading, spacing: 5) {
                Text("待办内容")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)

                TextField("输入待办事项...", text: $title)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13.5, weight: .medium))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Color.primary.opacity(isDarkMode ? 0.08 : 0.045))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.8)
                    )
            }

            // 2. 优先级胶囊选择
            VStack(alignment: .leading, spacing: 5) {
                Text("优先级")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)

                HStack(spacing: 8) {
                    ForEach(TodoPriority.allCases) { pri in
                        let isSel = priority == pri
                        let priColor = Color(hex: pri.colorHex)
                        Button(action: {
                            withAnimation(.spring(response: 0.22, dampingFraction: 0.85)) {
                                priority = pri
                            }
                        }) {
                            HStack(spacing: 5) {
                                Circle()
                                    .fill(priColor)
                                    .frame(width: 7, height: 7)
                                Text(pri.rawValue)
                                    .font(.system(size: 12, weight: isSel ? .bold : .medium))
                            }
                            .foregroundStyle(isSel ? priColor : .secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6.5)
                            .background(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(isSel ? priColor.opacity(isDarkMode ? 0.2 : 0.12) : Color.primary.opacity(0.04))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .strokeBorder(isSel ? priColor.opacity(0.55) : Color.clear, lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            // 3. 计划日期与快捷改期
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("计划日期")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    DatePicker("", selection: $scheduledDate, displayedComponents: .date)
                        .labelsHidden()
                        .datePickerStyle(.compact)
                        .controlSize(.small)
                }

                HStack(spacing: 6) {
                    quickDateChip(title: "今天", offsetDays: 0)
                    quickDateChip(title: "明天", offsetDays: 1)
                    quickDateChip(title: "后天", offsetDays: 2)
                    quickNextMondayChip()
                }
            }

            // 4. 时间点与系统通知提醒
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Toggle(isOn: $hasSpecificTime.animation(.spring(response: 0.25, dampingFraction: 0.85))) {
                        HStack(spacing: 5) {
                            Image(systemName: "clock")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.secondary)
                            Text("指定具体时间")
                                .font(.system(size: 12, weight: .medium))
                        }
                    }
                    .toggleStyle(.switch)
                    .controlSize(.mini)

                    Spacer()

                    if hasSpecificTime {
                        DatePicker("", selection: $timeValue, displayedComponents: .hourAndMinute)
                            .labelsHidden()
                            .controlSize(.small)
                    }
                }

                if hasSpecificTime {
                    Toggle(isOn: $reminderEnabled) {
                        HStack(spacing: 5) {
                            Image(systemName: "bell.badge")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(Color(hex: "#2563EB"))
                            Text("到点弹出 macOS 横幅提醒")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                    .padding(.leading, 4)
                }
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.primary.opacity(isDarkMode ? 0.06 : 0.035))
            )

            // 5. 备注
            VStack(alignment: .leading, spacing: 5) {
                Text("备注（可选）")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)

                TextField("补充说明、清单或链接...", text: $notes)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 7.5)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Color.primary.opacity(isDarkMode ? 0.08 : 0.045))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.8)
                    )
            }

            Spacer(minLength: 2)

            // 底部按钮栏
            HStack(spacing: 8) {
                Button(role: .destructive, action: onDelete) {
                    HStack(spacing: 4) {
                        Image(systemName: "trash")
                            .font(.system(size: 11))
                        Text("删除")
                            .font(.system(size: 12, weight: .medium))
                    }
                    .foregroundStyle(Color(hex: "#EF4444"))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6.5)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color(hex: "#EF4444").opacity(0.1))
                    )
                }
                .buttonStyle(.plain)

                Spacer()

                Button(action: onCancel) {
                    Text("取消")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6.5)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(Color.primary.opacity(0.06))
                        )
                }
                .buttonStyle(.plain)

                Button(action: saveChanges) {
                    Text("保存")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 6.5)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(Color(hex: "#2563EB"))
                        )
                }
                .buttonStyle(.plain)
                .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(18)
        .frame(width: 350)
    }

    private func quickDateChip(title: String, offsetDays: Int) -> some View {
        let cal = Calendar.current
        let target = cal.date(byAdding: .day, value: offsetDays, to: cal.startOfDay(for: Date())) ?? Date()
        let isSelected = cal.isDate(scheduledDate, inSameDayAs: target)

        return Button(action: {
            scheduledDate = target
        }) {
            Text(title)
                .font(.system(size: 11, weight: isSelected ? .bold : .medium))
                .foregroundStyle(isSelected ? Color(hex: "#2563EB") : .secondary)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(
                    Capsule().fill(isSelected ? Color(hex: "#2563EB").opacity(0.14) : Color.primary.opacity(0.05))
                )
        }
        .buttonStyle(.plain)
    }

    private func quickNextMondayChip() -> some View {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let weekday = cal.component(.weekday, from: today) // 1=Sun, 2=Mon...
        let daysUntilMonday = (9 - weekday) % 7 == 0 ? 7 : (9 - weekday) % 7
        let nextMonday = cal.date(byAdding: .day, value: daysUntilMonday, to: today) ?? today
        let isSelected = cal.isDate(scheduledDate, inSameDayAs: nextMonday)

        return Button(action: {
            scheduledDate = nextMonday
        }) {
            Text("下周一")
                .font(.system(size: 11, weight: isSelected ? .bold : .medium))
                .foregroundStyle(isSelected ? Color(hex: "#2563EB") : .secondary)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(
                    Capsule().fill(isSelected ? Color(hex: "#2563EB").opacity(0.14) : Color.primary.opacity(0.05))
                )
        }
        .buttonStyle(.plain)
    }

    private func saveChanges() {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let comps = Calendar.current.dateComponents([.hour, .minute], from: timeValue)
        var updated = originalTodo
        updated.title = trimmed
        updated.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.priority = priority
        updated.priorityColorHex = priority.colorHex
        updated.scheduledDate = scheduledDate
        updated.hasSpecificTime = hasSpecificTime
        updated.reminderTimeHour = comps.hour ?? 9
        updated.reminderTimeMinute = comps.minute ?? 0
        updated.reminderEnabled = hasSpecificTime ? reminderEnabled : false
        onSave(updated)
    }
}
