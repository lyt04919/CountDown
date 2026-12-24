import SwiftUI

// MARK: - 待办事项编辑弹窗视图
struct TodoEditSheetView: View {
    @Environment(\.appTheme) private var theme
    let originalTodo: TodoItem
    let isDarkMode: Bool
    var isCompact: Bool = false
    let onSave: (TodoItem) -> Void
    let onDelete: () -> Void
    let onCancel: () -> Void

    @State private var title: String
    @State private var notes: String
    @State private var priority: TodoPriority
    @State private var hasDueDate: Bool
    @State private var scheduledDate: Date
    @State private var hasSpecificTime: Bool
    @State private var reminderEnabled: Bool
    @State private var timeValue: Date
    @State private var isDatePickerPopoverPresented: Bool = false

    init(
        todo: TodoItem,
        isDarkMode: Bool,
        isCompact: Bool = false,
        onSave: @escaping (TodoItem) -> Void,
        onDelete: @escaping () -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.originalTodo = todo
        self.isDarkMode = isDarkMode
        self.isCompact = isCompact
        self.onSave = onSave
        self.onDelete = onDelete
        self.onCancel = onCancel

        _title = State(initialValue: todo.title)
        _notes = State(initialValue: todo.notes)
        _priority = State(initialValue: todo.priority)
        _hasDueDate = State(initialValue: todo.dueDate != nil)
        _scheduledDate = State(initialValue: todo.scheduledDate)
        _hasSpecificTime = State(initialValue: todo.hasSpecificTime)
        _reminderEnabled = State(initialValue: todo.reminderEnabled)

        var comps = Calendar.current.dateComponents([.year, .month, .day], from: todo.scheduledDate)
        comps.hour = todo.reminderTimeHour
        comps.minute = todo.reminderTimeMinute
        _timeValue = State(initialValue: Calendar.current.date(from: comps) ?? todo.scheduledDate)
    }

    var body: some View {
        let accent = theme.accent
        VStack(alignment: .leading, spacing: 14) {
            // 顶部标题栏
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "checklist")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Color(hex: priority.colorHex))
                    Text("编辑待办")
                        .font(theme.titleFont(size: 15, weight: .semibold))
                        .foregroundStyle(theme.inkPrimary)
                }

                Spacer()

                if originalTodo.completedPomodoros > 0 {
                    HStack(spacing: 4) {
                        Image(systemName: "timer")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(accent)
                        Text("×\(originalTodo.completedPomodoros)")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(accent)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(theme.accentSoft))
                }

                Button(action: onCancel) {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(theme.inkSecondary)
                        .frame(width: 22, height: 22)
                        .background(Circle().fill(theme.pillInactive))
                }
                .buttonStyle(.tactile)
                .keyboardShortcut(.cancelAction)
            }

            Rectangle()
                .fill(theme.hairline)
                .frame(height: 1)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    // 1. 标题输入
                    VStack(alignment: .leading, spacing: 5) {
                Text("待办内容")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(theme.inkSecondary)

                TextField("输入待办事项...", text: $title)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13.5, weight: .medium))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(theme.surface())
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .strokeBorder(theme.hairline, lineWidth: 1)
                    )
            }

            // 2. 优先级胶囊选择
            VStack(alignment: .leading, spacing: 5) {
                Text("优先级")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(theme.inkSecondary)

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
                                    .font(.system(size: 12, weight: isSel ? .semibold : .medium))
                            }
                            .foregroundStyle(isSel ? priColor : theme.inkSecondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6.5)
                            .background(
                                Capsule()
                                    .fill(isSel ? priColor.opacity(isDarkMode ? 0.22 : 0.13) : theme.pillInactive)
                            )
                            .capsuleBorder(isSel ? priColor.opacity(0.55) : Color.clear, lineWidth: 1)
                        }
                        .buttonStyle(.tactile)
                    }
                }
            }

            // 3. 计划日期与快捷改期
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Toggle("截止日期", isOn: $hasDueDate)
                        .font(.system(size: 11, weight: .semibold))
                        .toggleStyle(EditorialBouncyToggleStyle(isDark: isDarkMode))
                    Spacer()
                    Button(action: {
                        withAnimation(.spring(response: 0.24, dampingFraction: 0.85)) {
                            isDatePickerPopoverPresented.toggle()
                        }
                    }) {
                        HStack(spacing: 5) {
                            Image(systemName: "calendar")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(accent)
                            Text(hasDueDate ? formattedScheduledDate : "无截止日期")
                                .font(theme.numberFont(size: 11.5, weight: .semibold))
                                .foregroundStyle(theme.inkPrimary)
                            Image(systemName: isDatePickerPopoverPresented ? "chevron.up" : "chevron.down")
                                .font(.system(size: 8.5, weight: .bold))
                                .foregroundStyle(theme.inkSecondary)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(
                            Capsule().fill(theme.surface())
                        )
                        .capsuleBorder(theme.hairline, lineWidth: 1)
                    }
                    .buttonStyle(.tactile)
                    .disabled(!hasDueDate)
                }

                if hasDueDate && isDatePickerPopoverPresented {
                    TodoMiniCalendarPicker(
                        selectedDate: $scheduledDate,
                        referenceDate: Date(),
                        isDarkMode: isDarkMode
                    )
                    .transition(.opacity.combined(with: .scale(scale: 0.97, anchor: .top)))
                }

                HStack(spacing: 6) {
                    quickDateChip(title: "今天", offsetDays: 0)
                    quickDateChip(title: "明天", offsetDays: 1)
                    quickDateChip(title: "后天", offsetDays: 2)
                    quickNextMondayChip()
                }
                .disabled(!hasDueDate)
            }

            // 4. 时间点与系统通知提醒
            VStack(alignment: .leading, spacing: 8) {
                Toggle(isOn: $hasSpecificTime.animation(.spring(response: 0.25, dampingFraction: 0.85))) {
                    HStack(spacing: 5) {
                        Image(systemName: "clock")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(theme.inkSecondary)
                        Text("指定具体时间")
                            .font(.system(size: 12, weight: .medium))
                    }
                }
                .toggleStyle(EditorialBouncyToggleStyle(isDark: isDarkMode))

                if hasDueDate && hasSpecificTime {
                    Rectangle()
                        .fill(theme.hairline)
                        .frame(height: 1)

                    EditorialTimePicker(
                        timeValue: $timeValue,
                        isDarkMode: isDarkMode,
                        label: "提醒时间",
                        showsPresets: true
                    )

                    Toggle(isOn: $reminderEnabled) {
                        HStack(spacing: 5) {
                            Image(systemName: "bell.badge")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(accent)
                            Text("到点弹出 macOS 横幅提醒")
                                .font(.system(size: 11.5))
                                .foregroundStyle(theme.inkSecondary)
                        }
                    }
                    .toggleStyle(EditorialBouncyToggleStyle(isDark: isDarkMode))
                }
            }
            .disabled(!hasDueDate)
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(theme.surface())
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(theme.hairline, lineWidth: 1)
            )

            // 5. 备注
            VStack(alignment: .leading, spacing: 5) {
                Text("备注（可选）")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(theme.inkSecondary)

                TextField("补充说明、清单或链接...", text: $notes)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 7.5)
                    .background(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(theme.surface())
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .strokeBorder(theme.hairline, lineWidth: 1)
                    )
                    }
                }
            }
            // 底部按钮栏
            HStack(spacing: 8) {
                Button(role: .destructive, action: onDelete) {
                    HStack(spacing: 4) {
                        Image(systemName: "trash")
                            .font(.system(size: 11))
                        Text("删除")
                            .font(.system(size: 12, weight: .medium))
                    }
                    .foregroundStyle(theme.destructive)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6.5)
                    .background(
                        Capsule()
                            .fill(theme.destructiveSoft)
                    )
                }
                .buttonStyle(.tactile)

                Spacer()

                Button(action: onCancel) {
                    Text("取消")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(theme.inkSecondary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6.5)
                        .background(
                            Capsule()
                                .fill(theme.pillInactive)
                        )
                }
                .buttonStyle(.tactile)

                Button(action: saveChanges) {
                    Text("保存")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(theme.onPrimaryButton)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 6.5)
                        .background(
                            Capsule()
                                .fill(theme.primaryButtonFill)
                        )
                }
                .buttonStyle(.tactile)
                .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(isCompact ? 14 : 18)
        .frame(maxWidth: .infinity)
        .background(theme.canvas)
        .tint(accent)
    }

    private func quickDateChip(title: String, offsetDays: Int) -> some View {
        let cal = Calendar.current
        let target = cal.date(byAdding: .day, value: offsetDays, to: cal.startOfDay(for: Date())) ?? Date()
        let isSelected = cal.isDate(scheduledDate, inSameDayAs: target)
        let accent = theme.accent

        return Button(action: {
            scheduledDate = target
        }) {
            Text(title)
                .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
                .foregroundStyle(isSelected ? theme.onAccent : theme.inkSecondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 4.5)
                .background(
                    Capsule().fill(isSelected ? accent : theme.pillInactive)
                )
        }
        .buttonStyle(.tactile)
    }

    private func quickNextMondayChip() -> some View {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let weekday = cal.component(.weekday, from: today) // 1=Sun, 2=Mon...
        let daysUntilMonday = (9 - weekday) % 7 == 0 ? 7 : (9 - weekday) % 7
        let nextMonday = cal.date(byAdding: .day, value: daysUntilMonday, to: today) ?? today
        let isSelected = cal.isDate(scheduledDate, inSameDayAs: nextMonday)
        let accent = theme.accent

        return Button(action: {
            scheduledDate = nextMonday
        }) {
            Text("下周一")
                .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
                .foregroundStyle(isSelected ? theme.onAccent : theme.inkSecondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 4.5)
                .background(
                    Capsule().fill(isSelected ? accent : theme.pillInactive)
                )
        }
        .buttonStyle(.tactile)
    }

    private var formattedScheduledDate: String {
        let df = DateFormatter()
        df.locale = Locale(identifier: "zh_CN")
        df.dateFormat = "yyyy年M月d日"
        return df.string(from: scheduledDate)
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
        updated.hasDueDate = hasDueDate
        updated.hasSpecificTime = hasDueDate && hasSpecificTime
        updated.reminderTimeHour = comps.hour ?? 9
        updated.reminderTimeMinute = comps.minute ?? 0
        updated.reminderEnabled = hasDueDate && hasSpecificTime && reminderEnabled
        onSave(updated)
    }
}
