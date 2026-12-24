import SwiftUI
import EventKit

// MARK: - 日程新建 / 编辑 / 只读详情窗口内模态视图（暖纸书卷设计语言）
struct ScheduleEditSheetView: View {
    @Environment(\.appTheme) private var theme
    let originalDraft: CalendarScheduleDraft
    let calendars: [CalendarContainerOption]
    let isDarkMode: Bool
    var isCompact: Bool = false
    let onSave: (CalendarScheduleDraft, EKSpan) throws -> Void
    let onDelete: ((CalendarScheduleItem, EKSpan) throws -> Void)?
    let onCancel: () -> Void

    @State private var draft: CalendarScheduleDraft
    @State private var selectedSpan: EKSpan = .thisEvent
    @State private var errorMessage: String? = nil
    @State private var isStartDatePopoverPresented: Bool = false
    @State private var isEndDatePopoverPresented: Bool = false

    private static let dateDisplayFormatter: DateFormatter = {
        let df = DateFormatter()
        df.locale = Locale(identifier: "zh_CN")
        df.dateFormat = "yyyy年M月d日"
        return df
    }()

    private static let compactDateDisplayFormatter: DateFormatter = {
        let df = DateFormatter()
        df.locale = Locale(identifier: "zh_CN")
        df.dateFormat = "yyyy/M/d"
        return df
    }()

    init(
        draft: CalendarScheduleDraft,
        calendars: [CalendarContainerOption],
        isDarkMode: Bool,
        isCompact: Bool = false,
        onSave: @escaping (CalendarScheduleDraft, EKSpan) throws -> Void,
        onDelete: ((CalendarScheduleItem, EKSpan) throws -> Void)? = nil,
        onCancel: @escaping () -> Void
    ) {
        self.originalDraft = draft
        self.calendars = calendars
        self.isDarkMode = isDarkMode
        self.isCompact = isCompact
        self.onSave = onSave
        self.onDelete = onDelete
        self.onCancel = onCancel
        _draft = State(initialValue: draft)
    }

    private var isCreating: Bool {
        originalDraft.existingItem == nil
    }

    private var isEditable: Bool {
        originalDraft.existingItem?.isEditable ?? true
    }

    private var headerTitle: String {
        if isCreating { return "新建日程" }
        return isEditable ? "编辑日程" : "日程详情（只读）"
    }

    private var selectedCalendarOption: CalendarContainerOption? {
        calendars.first(where: { $0.id == draft.calendarIdentifier })
    }

    private var activeCalendarColorHex: String {
        if let cal = selectedCalendarOption {
            return cal.colorHex
        }
        return originalDraft.existingItem?.calendarColorHex ?? "#3D6373"
    }

    private var selectedCalendarDisplayTitle: String {
        if let cal = selectedCalendarOption {
            return "\(cal.title) (\(cal.sourceTitle))"
        }
        if let existing = originalDraft.existingItem {
            return existing.calendarTitle
        }
        return "默认日历"
    }

    var body: some View {
        let accent = theme.accent
        VStack(alignment: .leading, spacing: 12) {
            // 1. 顶部标题栏
            HStack {
                HStack(spacing: 7) {
                    Circle()
                        .fill(Color(hex: activeCalendarColorHex))
                        .frame(width: 9, height: 9)
                    Text(headerTitle)
                        .font(theme.titleFont(size: 15, weight: .semibold))
                        .foregroundStyle(theme.inkPrimary)
                }

                Spacer()

                if let existing = originalDraft.existingItem, !existing.isEditable {
                    Text(existing.calendarTitle)
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(theme.inkSecondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(theme.pillInactive))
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

            // 2. 表单内容
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 12) {
                    // 标题
                    VStack(alignment: .leading, spacing: 5) {
                        Text("日程标题")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(theme.inkSecondary)

                        TextField("输入日程名称...", text: $draft.title)
                            .textFieldStyle(.plain)
                            .font(.system(size: 13.5, weight: .medium))
                            .disabled(!isEditable)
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

                    // 时间与全天设置卡片（书卷暖纸定制控件）
                    VStack(alignment: .leading, spacing: 9) {
                        Toggle(isOn: $draft.isAllDay.animation(.spring(response: 0.25, dampingFraction: 0.85))) {
                            HStack(spacing: 6) {
                                Image(systemName: "sun.max")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundStyle(accent)
                                Text("全天日程")
                                    .font(.system(size: 12.5, weight: .medium))
                                    .foregroundStyle(theme.inkPrimary)
                            }
                        }
                        .toggleStyle(EditorialBouncyToggleStyle(isDark: isDarkMode))
                        .disabled(!isEditable)

                        Rectangle()
                            .fill(theme.hairline)
                            .frame(height: 1)

                        // 开始时间行
                        dateTimeRow(
                            label: "开始",
                            date: $draft.startDate,
                            isPopoverPresented: $isStartDatePopoverPresented,
                            popoverTitle: "选择开始日期"
                        ) { newStart in
                            if draft.endDate < newStart {
                                draft.endDate = draft.isAllDay ? newStart : newStart.addingTimeInterval(3600)
                            }
                        }

                        // 结束时间行
                        dateTimeRow(
                            label: "结束",
                            date: $draft.endDate,
                            isPopoverPresented: $isEndDatePopoverPresented,
                            popoverTitle: "选择结束日期"
                        ) { newEnd in
                            if newEnd < draft.startDate {
                                draft.startDate = draft.isAllDay ? newEnd : newEnd.addingTimeInterval(-3600)
                            }
                        }

                        // 快捷时长胶囊
                        if !draft.isAllDay && isEditable {
                            HStack(spacing: 6) {
                                Text("时长")
                                    .font(.system(size: 10.5, weight: .medium))
                                    .foregroundStyle(theme.inkMuted)

                                Spacer()

                                durationChip(title: "30分钟", minutes: 30)
                                durationChip(title: "1小时", minutes: 60)
                                durationChip(title: "2小时", minutes: 120)
                                durationChip(title: "半天", minutes: 240)
                            }
                            .padding(.top, 2)
                        }
                    }
                    .padding(11)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(theme.surface())
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(theme.hairline, lineWidth: 1)
                    )

                    // 日历 / 重复 / 提醒卡片（书卷暖纸定制胶囊下拉）
                    VStack(alignment: .leading, spacing: 9) {
                        if !calendars.isEmpty {
                            HStack {
                                HStack(spacing: 6) {
                                    Image(systemName: "calendar")
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundStyle(Color(hex: activeCalendarColorHex))
                                    Text("所属日历")
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundStyle(theme.inkSecondary)
                                }

                                Spacer()

                                if isEditable {
                                    Menu {
                                        ForEach(calendars) { cal in
                                            Button(action: {
                                                draft.calendarIdentifier = cal.id
                                            }) {
                                                HStack {
                                                    Text("\(cal.title) (\(cal.sourceTitle))")
                                                    if cal.id == draft.calendarIdentifier {
                                                        Image(systemName: "checkmark")
                                                    }
                                                }
                                            }
                                        }
                                    } label: {
                                        editorialMenuPill(
                                            title: selectedCalendarDisplayTitle,
                                            leadingDotHex: activeCalendarColorHex,
                                            isHighlighted: false
                                        )
                                    }
                                    .menuStyle(.borderlessButton)
                                    .menuIndicator(.hidden)
                                    .fixedSize(horizontal: true, vertical: false)
                                } else {
                                    editorialMenuPill(
                                        title: selectedCalendarDisplayTitle,
                                        leadingDotHex: activeCalendarColorHex,
                                        isHighlighted: false,
                                        showChevron: false
                                    )
                                }
                            }

                            Rectangle()
                                .fill(theme.hairline)
                                .frame(height: 1)
                        }

                        // 重复周期
                        HStack {
                            HStack(spacing: 6) {
                                Image(systemName: "repeat")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(draft.recurrence != .none ? accent : theme.inkSecondary)
                                Text("重复周期")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(theme.inkSecondary)
                            }

                            Spacer()

                            if isEditable {
                                Menu {
                                    ForEach(CalendarScheduleRecurrence.allCases) { rec in
                                        Button(action: {
                                            draft.recurrence = rec
                                            draft.replacesRecurrence = true
                                        }) {
                                            HStack {
                                                Text(rec.rawValue)
                                                if rec == draft.recurrence {
                                                    Image(systemName: "checkmark")
                                                }
                                            }
                                        }
                                    }
                                } label: {
                                    editorialMenuPill(
                                        title: draft.recurrence.rawValue,
                                        isHighlighted: draft.recurrence != .none
                                    )
                                }
                                .menuStyle(.borderlessButton)
                                .menuIndicator(.hidden)
                                .fixedSize(horizontal: true, vertical: false)
                            } else {
                                editorialMenuPill(
                                    title: draft.recurrence.rawValue,
                                    isHighlighted: draft.recurrence != .none,
                                    showChevron: false
                                )
                            }
                        }

                        Rectangle()
                            .fill(theme.hairline)
                            .frame(height: 1)

                        // 日程提醒
                        HStack {
                            HStack(spacing: 6) {
                                Image(systemName: "bell")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(draft.alarmOption != .none ? accent : theme.inkSecondary)
                                Text("日程提醒")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(theme.inkSecondary)
                            }

                            Spacer()

                            if isEditable {
                                Menu {
                                    ForEach(CalendarScheduleAlarmOption.allCases) { opt in
                                        Button(action: {
                                            draft.alarmOption = opt
                                            draft.replacesAlarms = true
                                        }) {
                                            HStack {
                                                Text(opt.label)
                                                if opt == draft.alarmOption {
                                                    Image(systemName: "checkmark")
                                                }
                                            }
                                        }
                                    }
                                } label: {
                                    editorialMenuPill(
                                        title: draft.alarmOption.label,
                                        isHighlighted: draft.alarmOption != .none
                                    )
                                }
                                .menuStyle(.borderlessButton)
                                .menuIndicator(.hidden)
                                .fixedSize(horizontal: true, vertical: false)
                            } else {
                                editorialMenuPill(
                                    title: draft.alarmOption.label,
                                    isHighlighted: draft.alarmOption != .none,
                                    showChevron: false
                                )
                            }
                        }
                    }
                    .padding(11)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(theme.surface())
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(theme.hairline, lineWidth: 1)
                    )

                    // 地点
                    VStack(alignment: .leading, spacing: 5) {
                        Text("地点")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(theme.inkSecondary)

                        TextField("添加地点或会议链接...", text: $draft.location)
                            .textFieldStyle(.plain)
                            .font(.system(size: 12.5))
                            .disabled(!isEditable)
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

                    // 备注
                    VStack(alignment: .leading, spacing: 5) {
                        Text("备注")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(theme.inkSecondary)

                        TextEditor(text: $draft.notes)
                            .font(.system(size: 12.5))
                            .scrollContentBackground(.hidden)
                            .disabled(!isEditable)
                            .padding(6)
                            .frame(height: 60)
                            .background(
                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                    .fill(theme.surface())
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                    .strokeBorder(theme.hairline, lineWidth: 1)
                            )
                    }

                    // 重复日程修改作用域（书卷胶囊分段）
                    if isEditable, let existing = originalDraft.existingItem, existing.isRecurring {
                        HStack {
                            Text("应用范围")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(theme.inkSecondary)
                            Spacer()
                            HStack(spacing: 6) {
                                spanChip(title: "仅此日程", span: .thisEvent)
                                spanChip(title: "此日程及后续", span: .futureEvents)
                            }
                        }
                    }

                    if let errorMessage {
                        Text(errorMessage)
                            .font(.system(size: 11))
                            .foregroundStyle(theme.destructive)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            Rectangle()
                .fill(theme.hairline)
                .frame(height: 1)

            // 3. 底部按钮栏
            HStack(spacing: 8) {
                if isEditable, let existing = originalDraft.existingItem, let onDelete {
                    Button(action: {
                        do {
                            try onDelete(existing, selectedSpan)
                        } catch {
                            errorMessage = error.localizedDescription
                        }
                    }) {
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
                            Capsule().fill(theme.destructiveSoft)
                        )
                    }
                    .buttonStyle(.tactile)
                }

                Spacer()

                Button(action: onCancel) {
                    Text(isEditable ? "取消" : "关闭")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(theme.inkSecondary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6.5)
                        .background(
                            Capsule().fill(theme.pillInactive)
                        )
                }
                .buttonStyle(.tactile)

                if isEditable {
                    Button(action: {
                        do {
                            try onSave(draft, selectedSpan)
                        } catch {
                            errorMessage = error.localizedDescription
                        }
                    }) {
                        Text(isCreating ? "创建并同步" : "保存")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(theme.onPrimaryButton)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 6.5)
                            .background(Capsule().fill(theme.primaryButtonFill))
                    }
                    .buttonStyle(.tactile)
                    .disabled(draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .keyboardShortcut(.defaultAction)
                }
            }
        }
        .padding(isCompact ? 14 : 18)
        .frame(maxWidth: .infinity)
        .background(theme.canvas)
        .tint(accent)
    }

    // MARK: - 书卷风日期 + 时间选择行
    private func dateTimeRow(
        label: String,
        date: Binding<Date>,
        isPopoverPresented: Binding<Bool>,
        popoverTitle: String,
        onDateChange: @escaping (Date) -> Void
    ) -> some View {
        let accent = theme.accent
        let cal = Calendar.current
        let currentHour = cal.component(.hour, from: date.wrappedValue)
        let currentMinute = cal.component(.minute, from: date.wrappedValue)

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text(label)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(theme.inkSecondary)

                Spacer(minLength: 4)

                // 日期选择胶囊（内联展开书卷迷你月历，避免 NSPopover 导致 MenuBarExtra 失焦关闭）
                Button(action: {
                    if isEditable {
                        withAnimation(.spring(response: 0.24, dampingFraction: 0.85)) {
                            isPopoverPresented.wrappedValue.toggle()
                        }
                    }
                }) {
                    HStack(spacing: isCompact ? 4 : 5) {
                        Image(systemName: "calendar")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(accent)
                        Text((isCompact ? Self.compactDateDisplayFormatter : Self.dateDisplayFormatter).string(from: date.wrappedValue))
                            .font(theme.numberFont(size: 11.5, weight: .semibold))
                            .foregroundStyle(theme.inkPrimary)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                        if isEditable {
                            Image(systemName: isPopoverPresented.wrappedValue ? "chevron.up" : "chevron.down")
                                .font(.system(size: 8, weight: .bold))
                                .foregroundStyle(theme.inkSecondary)
                        }
                    }
                    .padding(.horizontal, isCompact ? 7 : 9)
                    .padding(.vertical, 5)
                    .background(
                        Capsule().fill(theme.pillInactive)
                    )
                    .capsuleBorder(theme.hairline, lineWidth: 0.8)
                }
                .buttonStyle(.tactile)
                .disabled(!isEditable)

                // 小时 : 分钟 选择器（非全天日程时展示）
                if !draft.isAllDay {
                    HStack(spacing: 3) {
                        Menu {
                            ForEach(0..<24, id: \.self) { h in
                                Button(String(format: "%02d 时", h)) {
                                    updateTimeComponent(for: date, hour: h, minute: currentMinute, onDateChange: onDateChange)
                                }
                            }
                        } label: {
                            timePill(text: String(format: "%02d", currentHour))
                        }
                        .menuStyle(.borderlessButton)
                        .menuIndicator(.hidden)
                        .frame(width: isCompact ? 38 : 44, height: 24)
                        .disabled(!isEditable)

                        Text(":")
                            .font(theme.numberFont(size: 12.5, weight: .bold))
                            .foregroundStyle(theme.inkSecondary)

                        Menu {
                            ForEach(Array(stride(from: 0, to: 60, by: 5)), id: \.self) { m in
                                Button(String(format: "%02d 分", m)) {
                                    updateTimeComponent(for: date, hour: currentHour, minute: m, onDateChange: onDateChange)
                                }
                            }
                        } label: {
                            timePill(text: String(format: "%02d", currentMinute))
                        }
                        .menuStyle(.borderlessButton)
                        .menuIndicator(.hidden)
                        .frame(width: isCompact ? 38 : 44, height: 24)
                        .disabled(!isEditable)
                    }
                }
            }

            if isPopoverPresented.wrappedValue {
                TodoMiniCalendarPicker(
                    selectedDate: Binding(
                        get: { date.wrappedValue },
                        set: { pickedDay in
                            var comps = cal.dateComponents([.year, .month, .day], from: pickedDay)
                            comps.hour = currentHour
                            comps.minute = currentMinute
                            comps.second = 0
                            let merged = cal.date(from: comps) ?? pickedDay
                            date.wrappedValue = merged
                            onDateChange(merged)
                        }
                    ),
                    referenceDate: Date(),
                    isDarkMode: isDarkMode
                )
                .transition(.opacity.combined(with: .scale(scale: 0.97, anchor: .top)))
            }
        }
    }

    private func timePill(text: String) -> some View {
        HStack(spacing: 2.5) {
            Text(text)
                .font(theme.numberFont(size: 12, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(theme.inkPrimary)
            if isEditable {
                Image(systemName: "chevron.down")
                    .font(.system(size: 7, weight: .bold))
                    .foregroundStyle(theme.inkSecondary)
            }
        }
        .frame(width: isCompact ? 38 : 44, height: 24)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(theme.pillInactive)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .strokeBorder(theme.hairline, lineWidth: 0.8)
        )
    }

    private func updateTimeComponent(
        for date: Binding<Date>,
        hour: Int,
        minute: Int,
        onDateChange: @escaping (Date) -> Void
    ) {
        let cal = Calendar.current
        var comps = cal.dateComponents([.year, .month, .day], from: date.wrappedValue)
        comps.hour = hour
        comps.minute = minute
        comps.second = 0
        if let updated = cal.date(from: comps) {
            date.wrappedValue = updated
            onDateChange(updated)
        }
    }

    private func durationChip(title: String, minutes: Int) -> some View {
        let accent = theme.accent
        let currentMinutes = Int(round(draft.endDate.timeIntervalSince(draft.startDate) / 60.0))
        let isSelected = currentMinutes == minutes

        return Button(action: {
            withAnimation(.spring(response: 0.22, dampingFraction: 0.85)) {
                draft.endDate = draft.startDate.addingTimeInterval(TimeInterval(minutes * 60))
            }
        }) {
            Text(title)
                .font(.system(size: 10.5, weight: isSelected ? .semibold : .medium))
                .foregroundStyle(isSelected ? theme.onAccent : theme.inkSecondary)
                .padding(.horizontal, 9)
                .padding(.vertical, 3.5)
                .background(
                    Capsule().fill(isSelected ? accent : theme.pillInactive)
                )
        }
        .buttonStyle(.tactile)
    }

    private func editorialMenuPill(
        title: String,
        leadingDotHex: String? = nil,
        isHighlighted: Bool,
        showChevron: Bool = true
    ) -> some View {
        let accent = theme.accent
        return HStack(spacing: 5) {
            if let leadingDotHex {
                Circle()
                    .fill(Color(hex: leadingDotHex))
                    .frame(width: 7, height: 7)
            }
            Text(title)
                .font(.system(size: 11.5, weight: isHighlighted ? .semibold : .medium))
                .foregroundStyle(isHighlighted ? accent : theme.inkPrimary)
                .lineLimit(1)
            if showChevron {
                Image(systemName: "chevron.down")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(isHighlighted ? accent : theme.inkSecondary)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(
            Capsule().fill(
                isHighlighted
                    ? theme.accentSoft
                    : theme.pillInactive
            )
        )
        .capsuleBorder(
            isHighlighted
                ? accent.opacity(0.45)
                : theme.hairline,
            lineWidth: 0.8
        )
    }

    private func spanChip(title: String, span: EKSpan) -> some View {
        let accent = theme.accent
        let isSelected = selectedSpan == span
        return Button(action: {
            withAnimation(.spring(response: 0.22, dampingFraction: 0.85)) {
                selectedSpan = span
            }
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
}
