import SwiftUI

// MARK: - 倒数日 / 纪念日专属全屏详情页
struct CountdownDetailView: View {
    @Environment(\.appTheme) private var theme
    let event: CountdownEvent
    @ObservedObject var store: WorkbenchStore
    var isCompact: Bool = false
    let onBack: () -> Void
    let onEdit: () -> Void
    let onOpenPoster: () -> Void

    @State private var copiedToastVisible: Bool = false
    @State private var isAddingCustomDay: Bool = false
    @State private var customDayInput: String = ""
    @State private var testNotificationToastVisible: Bool = false

    private func updateEvent(_ mutate: (inout CountdownEvent) -> Void) {
        var updated = event
        mutate(&updated)
        store.updateCountdown(updated)
    }

    private var themeColor: Color {
        event.swiftUIColor
    }

    private var isAnniversary: Bool {
        event.isElapsedAnniversary(from: store.nowDate)
    }

    private var elapsedDays: Int {
        event.elapsedAnniversaryDays(from: store.nowDate)
    }

    private var naturalDiff: Int {
        event.daysDifference(from: store.nowDate)
    }

    private var workdays: Int {
        abs(event.workingDaysDifference(from: store.nowDate))
    }

    var body: some View {
        VStack(spacing: 0) {
            // 1. 顶部固定导航操作栏
            topHeaderBar
                .padding(.horizontal, isCompact ? 12 : 16)
                .padding(.top, isCompact ? 10 : 16)
                .padding(.bottom, isCompact ? 8 : 12)

            Rectangle()
                .fill(theme.hairline)
                .frame(height: 1)

            // 2. 详情核心多维展示滚动区
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: isCompact ? 12 : 16) {
                    heroCard
                    customReminderSection
                    timeMetricsBentoGrid
                    milestoneTimelineSection
                    storyAndQuoteSection
                }
                .padding(.horizontal, isCompact ? 12 : 16)
                .padding(.vertical, isCompact ? 12 : 16)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Rectangle()
                .fill(theme.hairline)
                .frame(height: 1)

            // 3. 底部快捷操作底栏
            bottomActionBar
                .padding(.horizontal, isCompact ? 12 : 16)
                .padding(.vertical, isCompact ? 8 : 12)
                .background(theme.surface())
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.canvas)
    }

    // MARK: - 顶部导航栏
    private var topHeaderBar: some View {
        let accent = theme.accent
        return HStack(spacing: 8) {
            Button(action: onBack) {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: isCompact ? 11 : 12, weight: .bold))
                    Text(isAnniversary ? "纪念日" : "倒数日")
                        .font(.system(size: isCompact ? 12 : 13, weight: .semibold))
                }
                .foregroundStyle(accent)
                .padding(.horizontal, 9)
                .padding(.vertical, 4.5)
                .background(
                    Capsule().fill(theme.accentSoft)
                )
            }
            .buttonStyle(.tactile)

            Spacer()

            HStack(spacing: 6) {
                Button(action: onOpenPoster) {
                    Image(systemName: "photo")
                        .font(.system(size: isCompact ? 11 : 12, weight: .medium))
                        .foregroundStyle(themeColor)
                        .frame(width: isCompact ? 26 : 28, height: isCompact ? 26 : 28)
                        .background(Circle().fill(themeColor.opacity(0.14)))
                }
                .buttonStyle(.tactile)
                .help("生成精美分享海报")

                Button(action: {
                    store.setPrimaryMenuBarEvent(event)
                }) {
                    let isPrim = store.primaryMenuBarEvent?.id == event.id
                    Image(systemName: isPrim ? "hourglass.bottomhalf.filled" : "hourglass")
                        .font(.system(size: isCompact ? 11 : 12, weight: .medium))
                        .foregroundStyle(isPrim ? accent : theme.inkSecondary)
                        .frame(width: isCompact ? 26 : 28, height: isCompact ? 26 : 28)
                        .background(Circle().fill(isPrim ? theme.accentSoft : theme.pillInactive))
                }
                .buttonStyle(.tactile)
                .help("设为常驻菜单栏首选显示")

                Button(action: {
                    store.togglePin(event)
                }) {
                    Image(systemName: event.isPinned ? "pin.fill" : "pin")
                        .font(.system(size: isCompact ? 11 : 12, weight: .medium))
                        .foregroundStyle(event.isPinned ? theme.ochreAmber : theme.inkSecondary)
                        .frame(width: isCompact ? 26 : 28, height: isCompact ? 26 : 28)
                        .background(Circle().fill(event.isPinned ? theme.ochreAmber.opacity(0.16) : theme.pillInactive))
                }
                .buttonStyle(.tactile)
                .help("切换列表置顶状态")

                Button(action: onEdit) {
                    Image(systemName: "pencil")
                        .font(.system(size: isCompact ? 11 : 12, weight: .medium))
                        .foregroundStyle(theme.inkSecondary)
                        .frame(width: isCompact ? 26 : 28, height: isCompact ? 26 : 28)
                        .background(Circle().fill(theme.pillInactive))
                }
                .buttonStyle(.tactile)
                .help("编辑此倒数日/纪念日")

                Button(action: {
                    store.deleteCountdown(event)
                    onBack()
                }) {
                    Image(systemName: "trash")
                        .font(.system(size: isCompact ? 11 : 12, weight: .medium))
                        .foregroundStyle(theme.destructive)
                        .frame(width: isCompact ? 26 : 28, height: isCompact ? 26 : 28)
                        .background(Circle().fill(theme.destructiveSoft))
                }
                .buttonStyle(.tactile)
                .help("删除此事件")
            }
        }
    }

    // MARK: - 核心高光数字与英雄卡
    private var heroCard: some View {
        VStack(spacing: isCompact ? 10 : 12) {
            HStack {
                HStack(spacing: 5) {
                    Image(systemName: event.icon)
                        .font(.system(size: 13, weight: .bold))
                    Text(event.category.rawValue)
                        .font(.system(size: 11, weight: .semibold))
                }
                .foregroundStyle(themeColor)
                .padding(.horizontal, 9)
                .padding(.vertical, 3.5)
                .background(
                    Capsule().fill(themeColor.opacity(store.isDarkMode ? 0.24 : 0.13))
                )

                if event.isPinned {
                    HStack(spacing: 3) {
                        Image(systemName: "pin.fill")
                            .font(.system(size: 9))
                        Text("已置顶")
                            .font(.system(size: 10, weight: .semibold))
                    }
                    .foregroundStyle(theme.ochreAmber)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2.5)
                    .background(Capsule().fill(theme.ochreAmber.opacity(0.14)))
                }

                Spacer()

                Text(CountdownEvent.constellation(for: event.targetDate))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(theme.inkSecondary)
            }

            Text(event.title)
                .font(theme.titleFont(size: isCompact ? 18 : 22, weight: .semibold))
                .tracking(-0.3)
                .foregroundStyle(theme.inkPrimary)
                .multilineTextAlignment(.center)
                .lineLimit(2)

            HStack(alignment: .firstTextBaseline, spacing: 4) {
                if isAnniversary {
                    Text(event.includesToday ? "第" : "已")
                        .font(.system(size: isCompact ? 15 : 17, weight: .medium))
                        .foregroundStyle(theme.inkSecondary)

                    Text("\(elapsedDays)")
                        .font(theme.numberFont(size: isCompact ? 46 : 54, weight: .bold))
                        .foregroundStyle(themeColor)
                        .contentTransition(.numericText())

                    Text("天")
                        .font(.system(size: isCompact ? 15 : 17, weight: .medium))
                        .foregroundStyle(theme.inkSecondary)
                } else if naturalDiff == 0 {
                    HStack(spacing: AppThemeTokens.Spacing.sm) {
                        Image(systemName: "sparkles")
                            .font(.system(size: isCompact ? 22 : 26, weight: .semibold))
                        Text("就是今天")
                            .font(theme.titleFont(size: isCompact ? 32 : 38, weight: .bold))
                    }
                    .foregroundStyle(themeColor)
                } else {
                    Text("还有")
                        .font(.system(size: isCompact ? 15 : 17, weight: .medium))
                        .foregroundStyle(theme.inkSecondary)

                    Text("\(abs(naturalDiff))")
                        .font(theme.numberFont(size: isCompact ? 46 : 54, weight: .bold))
                        .foregroundStyle(themeColor)
                        .contentTransition(.numericText())

                    Text("天")
                        .font(.system(size: isCompact ? 15 : 17, weight: .medium))
                        .foregroundStyle(theme.inkSecondary)
                }
            }

            Text(fullDateFormattedString)
                .font(.system(size: isCompact ? 11 : 12))
                .foregroundStyle(theme.inkSecondary)
                .multilineTextAlignment(.center)

            VStack(spacing: 5) {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(theme.pillInactive)
                            .frame(height: 6)

                        Capsule()
                            .fill(themeColor)
                            .frame(width: max(geo.size.width * event.progress(at: store.nowDate), 8), height: 6)
                    }
                }
                .frame(height: 6)

                if isAnniversary {
                    if let milestone = event.nextAnniversaryMilestone(from: store.nowDate) {
                        HStack {
                            Text("已满 \(milestone.previousDaysCount) 天")
                                .font(.system(size: 9.5))
                                .foregroundStyle(theme.inkMuted)
                            Spacer()
                            Text(milestone.daysLeft == 0 ? "今天达成 \(milestone.title)" : "距 \(milestone.title) 还有 \(milestone.daysLeft) 天")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(themeColor)
                            Spacer()
                            Text("目标 \(milestone.targetDaysCount) 天")
                                .font(.system(size: 9.5))
                                .foregroundStyle(theme.inkMuted)
                        }
                    }
                } else {
                    HStack {
                        Text("起始日")
                            .font(.system(size: 9.5))
                            .foregroundStyle(theme.inkMuted)
                        Spacer()
                        Text("有效工作日 \(workdays) 天")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(themeColor)
                        Spacer()
                        Text("推进率 \(Int(event.progress(at: store.nowDate) * 100))%")
                            .font(.system(size: 9.5))
                            .foregroundStyle(theme.inkMuted)
                    }
                }
            }
            .padding(.top, 4)
        }
        .padding(AppThemeTokens.Spacing.lg)
        .themedCard(
            cornerRadius: theme.heroCardRadius,
            borderColor: theme.style == .editorialPaper ? themeColor.opacity(store.isDarkMode ? 0.35 : 0.25) : nil
        )
        .editorialSpotlight(isDark: store.isDarkMode, cornerRadius: theme.heroCardRadius, tint: themeColor)
    }

    // MARK: - 自定义提醒与系统通知设置
    private var customReminderSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            // 标题与总开关
            HStack {
                HStack(spacing: 5) {
                    Image(systemName: "bell.badge.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(event.reminderEnabled ? themeColor : .secondary)

                    Text("自定义提醒与通知")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundStyle(.primary)
                }

                Spacer()

                Toggle("", isOn: Binding(
                    get: { event.reminderEnabled },
                    set: { val in
                        updateEvent { $0.reminderEnabled = val }
                    }
                ))
                .toggleStyle(EditorialBouncyToggleStyle(isDark: store.isDarkMode, accent: themeColor, expandsLabel: false))
                .labelsHidden()
            }

            if event.reminderEnabled {
                VStack(alignment: .leading, spacing: 10) {
                    Divider()
                        .overlay(Color.primary.opacity(0.06))

                    // 1. 提醒天数配置 (普通倒数日 vs 纪念日)
                    if isAnniversary {
                        // 纪念日专属提醒配置
                        VStack(alignment: .leading, spacing: 8) {
                            // 里程碑当天达成提醒开关
                            HStack {
                                HStack(spacing: 4) {
                                    Image(systemName: "sparkles")
                                        .font(.system(size: 10.5, weight: .semibold))
                                        .foregroundStyle(themeColor)
                                    Text("里程碑达成当天提醒 (满百天 / 整周年)")
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundStyle(.primary)
                                }
                                Spacer()
                                Toggle("", isOn: Binding(
                                    get: { event.milestoneReminderEnabled },
                                    set: { val in updateEvent { $0.milestoneReminderEnabled = val } }
                                ))
                                .toggleStyle(EditorialBouncyToggleStyle(isDark: store.isDarkMode, accent: themeColor, expandsLabel: false))
                                .labelsHidden()
                            }

                            // 里程碑提前筹备提醒胶囊
                            VStack(alignment: .leading, spacing: 6) {
                                HStack(spacing: 4) {
                                    Image(systemName: "gift.fill")
                                        .font(.system(size: 10, weight: .semibold))
                                        .foregroundStyle(themeColor)
                                    Text("里程碑前筹备提醒 (准备礼物 / 约会)：")
                                }
                                .font(.system(size: 10.5))
                                .foregroundStyle(.secondary)

                                let columns = [
                                    GridItem(.flexible(), spacing: 6),
                                    GridItem(.flexible(), spacing: 6),
                                    GridItem(.flexible(), spacing: 6)
                                ]

                                LazyVGrid(columns: columns, spacing: 6) {
                                    ForEach([1, 3, 7, 15, 30], id: \.self) { days in
                                        let isSel = event.milestoneAdvanceReminderDays.contains(days)
                                        reminderPillButton(title: "提前 \(days) 天", isSelected: isSel) {
                                            updateEvent {
                                                if isSel {
                                                    $0.milestoneAdvanceReminderDays.removeAll { $0 == days }
                                                } else {
                                                    $0.milestoneAdvanceReminderDays.append(days)
                                                    $0.milestoneAdvanceReminderDays.sort()
                                                }
                                            }
                                        }
                                    }

                                    // 添加自定义天数入口
                                    addCustomDayButton
                                }

                                // 用户额外自定义的天数标签列表
                                let customDays = event.milestoneAdvanceReminderDays.filter { ![1, 3, 7, 15, 30].contains($0) }
                                if !customDays.isEmpty {
                                    HStack(spacing: 5) {
                                        Text("自定义：")
                                            .font(.system(size: 9.5))
                                            .foregroundStyle(.tertiary)
                                        ForEach(customDays, id: \.self) { cDay in
                                            customReminderPill(days: cDay) {
                                                updateEvent {
                                                    $0.milestoneAdvanceReminderDays.removeAll { $0 == cDay }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    } else {
                        // 普通倒数日提醒配置
                        VStack(alignment: .leading, spacing: 6) {
                            Text("提前通知天数设置：")
                                .font(.system(size: 10.5))
                                .foregroundStyle(.secondary)

                            let columns = [
                                GridItem(.flexible(), spacing: 6),
                                GridItem(.flexible(), spacing: 6),
                                GridItem(.flexible(), spacing: 6)
                            ]

                            LazyVGrid(columns: columns, spacing: 6) {
                                ForEach([0, 1, 3, 7, 15, 30], id: \.self) { days in
                                    let isSel = event.advanceReminderDays.contains(days)
                                    let title = days == 0 ? "目标日当天" : "提前 \(days) 天"
                                    reminderPillButton(title: title, isSelected: isSel) {
                                        updateEvent {
                                            if isSel {
                                                $0.advanceReminderDays.removeAll { $0 == days }
                                            } else {
                                                $0.advanceReminderDays.append(days)
                                                $0.advanceReminderDays.sort()
                                            }
                                        }
                                    }
                                }
                            }

                            // 用户额外自定义的天数标签列表 + 入口
                            let customDays = event.advanceReminderDays.filter { ![0, 1, 3, 7, 15, 30].contains($0) }
                            HStack(spacing: 6) {
                                ForEach(customDays, id: \.self) { cDay in
                                    customReminderPill(days: cDay) {
                                        updateEvent {
                                            $0.advanceReminderDays.removeAll { $0 == cDay }
                                        }
                                    }
                                }
                                addCustomDayButton
                            }
                        }
                    }

                    // 2. 展开的自定义天数快捷输入条
                    if isAddingCustomDay {
                        HStack(spacing: 6) {
                            Text("提前")
                                .font(theme.bodyFont(size: 11))
                                .foregroundStyle(theme.inkSecondary)

                            TextField("天数", text: $customDayInput)
                                .textFieldStyle(.plain)
                                .font(theme.bodyFont(size: 11.5, weight: .bold))
                                .foregroundStyle(theme.inkPrimary)
                                .frame(width: 48)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .fill(theme.surfaceElevated)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .strokeBorder(theme.hairline, lineWidth: 1)
                                )

                            Text("天提醒")
                                .font(theme.bodyFont(size: 11))
                                .foregroundStyle(theme.inkSecondary)

                            Button("添加") {
                                if let days = Int(customDayInput.trimmingCharacters(in: .whitespacesAndNewlines)), days > 0 {
                                    updateEvent {
                                        if isAnniversary {
                                            if !$0.milestoneAdvanceReminderDays.contains(days) {
                                                $0.milestoneAdvanceReminderDays.append(days)
                                                $0.milestoneAdvanceReminderDays.sort()
                                            }
                                        } else {
                                            if !$0.advanceReminderDays.contains(days) {
                                                $0.advanceReminderDays.append(days)
                                                $0.advanceReminderDays.sort()
                                            }
                                        }
                                    }
                                    customDayInput = ""
                                    withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                                        isAddingCustomDay = false
                                    }
                                }
                            }
                            .buttonStyle(.tactile)
                            .font(theme.bodyFont(size: 10.5, weight: .bold))
                            .foregroundStyle(theme.onAccent)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(theme.accent))

                            Button("取消") {
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                                    isAddingCustomDay = false
                                }
                            }
                            .buttonStyle(.tactile)
                            .font(theme.bodyFont(size: 10.5, weight: .medium))
                            .foregroundStyle(theme.inkSecondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(theme.pillInactive))
                        }
                        .padding(8)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(theme.surface())
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(theme.hairline, lineWidth: 1)
                        )
                    }

                    Divider()
                        .overlay(Color.primary.opacity(0.06))

                    // 3. 每日提醒时间段
                    HStack {
                        Text("🕒 每日提醒时间：")
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)

                        Spacer()

                        Menu {
                            ForEach([8, 9, 10, 12, 18, 20, 21], id: \.self) { hr in
                                Button("\(String(format: "%02d:00", hr)) \(hr < 12 ? "上午" : (hr < 18 ? "下午" : "晚上"))") {
                                    updateEvent {
                                        $0.reminderTimeHour = hr
                                        $0.reminderTimeMinute = 0
                                    }
                                }
                            }
                        } label: {
                            HStack(spacing: 3) {
                                Text(String(format: "%02d:%02d", event.reminderTimeHour, event.reminderTimeMinute))
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                Image(systemName: "chevron.up.chevron.down")
                                    .font(.system(size: 8))
                            }
                            .foregroundStyle(themeColor)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(themeColor.opacity(0.12)))
                        }
                        .menuStyle(.borderlessButton)
                        .fixedSize()
                    }

                    // 4. 下次提醒预告与测试通知
                    HStack {
                        if let nextText = event.nextUpcomingReminderDescription(from: store.nowDate) {
                            HStack(spacing: 4) {
                                Image(systemName: "clock")
                                    .font(.system(size: 9.5))
                                Text("下次提醒：\(nextText)")
                                    .font(.system(size: 10, weight: .medium))
                            }
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        } else {
                            Text("已设定提醒规则")
                                .font(.system(size: 10))
                                .foregroundStyle(.tertiary)
                        }

                        Spacer()

                        Button(action: {
                            store.sendTestNotification(for: event)
                            withAnimation(.easeInOut(duration: 0.2)) {
                                testNotificationToastVisible = true
                            }
                            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    testNotificationToastVisible = false
                                }
                            }
                        }) {
                            HStack(spacing: 3) {
                                Image(systemName: "bell.badge")
                                    .font(.system(size: 9))
                                Text(testNotificationToastVisible ? "✓ 已发送测试" : "测试提醒")
                                    .font(.system(size: 9.5, weight: .semibold))
                            }
                            .foregroundStyle(testNotificationToastVisible ? theme.positive : themeColor)
                            .padding(.horizontal, 6.5)
                            .padding(.vertical, 2.5)
                            .background(
                                Capsule().fill(testNotificationToastVisible ? theme.positive.opacity(0.14) : themeColor.opacity(0.12))
                            )
                        }
                        .buttonStyle(.tactile)
                    }
                }
            } else {
                Text("开启后将在目标日或里程碑来临前，通过 macOS 系统通知中心准时发出提醒。")
                    .font(.system(size: 10))
                    .foregroundStyle(theme.inkSecondary)
            }
        }
        .padding(12)
        .themedCard(cornerRadius: 14)
    }

    private func reminderPillButton(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 3) {
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 8, weight: .heavy))
                }
                Text(title)
                    .font(.system(size: isCompact ? 10 : 10.5, weight: isSelected ? .semibold : .medium))
            }
            .foregroundStyle(isSelected ? theme.onAccent : theme.inkSecondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 5)
            .background(
                Capsule()
                    .fill(isSelected ? themeColor : theme.pillInactive)
            )
        }
        .buttonStyle(.tactile)
    }

    private func customReminderPill(days: Int, onDelete: @escaping () -> Void) -> some View {
        HStack(spacing: 3) {
            Text("提前 \(days) 天")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(themeColor)

            Button(action: onDelete) {
                Image(systemName: "xmark")
                    .font(.system(size: 7.5, weight: .bold))
                    .foregroundStyle(themeColor.opacity(0.8))
            }
            .buttonStyle(.tactile)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 3.5)
        .background(Capsule().fill(themeColor.opacity(0.14)))
        .capsuleBorder(themeColor.opacity(0.35), lineWidth: 0.8)
    }

    private var addCustomDayButton: some View {
        Button(action: {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                isAddingCustomDay.toggle()
            }
        }) {
            HStack(spacing: 2.5) {
                Image(systemName: "plus")
                    .font(.system(size: 8, weight: .bold))
                Text("自定义")
                    .font(.system(size: 10, weight: .medium))
            }
            .foregroundStyle(theme.inkSecondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Capsule().fill(theme.pillInactive))
        }
        .buttonStyle(.tactile)
    }

    // MARK: - 多维时光量化看板 (Bento 网格)
    private var timeMetricsBentoGrid: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("时光度量")
                .font(theme.eyebrowFont(size: 10.5, weight: .semibold))
                .tracking(1.3)
                .foregroundStyle(theme.inkSecondary)

            let columns = [
                GridItem(.flexible(), spacing: 8),
                GridItem(.flexible(), spacing: 8)
            ]

            if isAnniversary {
                let bd = event.anniversaryTimeBreakdown(from: store.nowDate)
                LazyVGrid(columns: columns, spacing: 8) {
                    metricCard(
                        icon: "calendar.badge.clock",
                        label: "周数进度",
                        value: "\(bd.weeks) 周 \(bd.remainingDaysInWeek) 天",
                        highlightColor: themeColor
                    )
                    metricCard(
                        icon: "moon.fill",
                        label: "月年换算",
                        value: bd.years > 0 ? "\(bd.years)年\(bd.months)月\(bd.remainingDaysInMonth)天" : "\(bd.months)月\(bd.remainingDaysInMonth)天",
                        highlightColor: theme.mutedPlum
                    )
                    metricCard(
                        icon: "briefcase.fill",
                        label: "有效工作日",
                        value: "\(bd.workdays) 天",
                        highlightColor: AppThemeTokens.Palette.slateOcean
                    )
                    metricCard(
                        icon: "beach.umbrella.fill",
                        label: "周末与假期",
                        value: "\(bd.weekendsAndHolidays) 天",
                        highlightColor: theme.positive
                    )
                    metricCard(
                        icon: "clock.fill",
                        label: "累计小时",
                        value: "\(bd.totalHours) 小时",
                        highlightColor: theme.ochreAmber
                    )
                    metricCard(
                        icon: "heart.fill",
                        label: "浪漫心跳",
                        value: String(format: "~%.1f 万次", bd.estimatedHeartbeatsMillions),
                        highlightColor: theme.accent
                    )
                }
            } else {
                LazyVGrid(columns: columns, spacing: 8) {
                    metricCard(
                        icon: "calendar.badge.clock",
                        label: "剩余周数",
                        value: "\(naturalDiff / 7) 周 \(abs(naturalDiff % 7)) 天",
                        highlightColor: themeColor
                    )
                    metricCard(
                        icon: "briefcase.fill",
                        label: "工作日倒计",
                        value: "\(workdays) 工作日",
                        highlightColor: AppThemeTokens.Palette.slateOcean
                    )
                    metricCard(
                        icon: "beach.umbrella.fill",
                        label: "剩余周末",
                        value: "\(max(0, naturalDiff - workdays)) 天",
                        highlightColor: theme.positive
                    )
                    metricCard(
                        icon: "clock.fill",
                        label: "剩余小时",
                        value: "\(abs(naturalDiff) * 24) 小时",
                        highlightColor: theme.ochreAmber
                    )
                }
            }
        }
    }

    private func metricCard(icon: String, label: String, value: String, highlightColor: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(highlightColor)
                Text(label)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(theme.inkSecondary)
            }

            Text(value)
                .font(theme.titleFont(size: isCompact ? 12.5 : 13.5, weight: .semibold))
                .foregroundStyle(theme.inkPrimary)
                .contentTransition(.numericText())
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .themedCard(cornerRadius: 12)
    }

    // MARK: - 里程碑时光轴
    private var milestoneTimelineSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(isAnniversary ? "纪念日里程碑路线图" : "倒计时冲刺阶段")
                    .font(theme.eyebrowFont(size: 10.5, weight: .semibold))
                    .tracking(1.3)
                    .foregroundStyle(theme.inkSecondary)

                Spacer()

                if isAnniversary {
                    Text("百天 · 周年 · 专属节点")
                        .font(.system(size: 9.5))
                        .foregroundStyle(theme.inkMuted)
                }
            }

            if isAnniversary {
                let records = event.allAnniversaryMilestones(from: store.nowDate)
                VStack(spacing: 6) {
                    ForEach(records) { record in
                        milestoneRowView(record: record)
                    }
                }
            } else {
                VStack(spacing: 6) {
                    futureMilestoneRow(
                        title: "起始设立",
                        dateStr: LunarCalendarHelper.shortDateFormatter.string(from: event.startDate),
                        status: naturalDiff >= 0 ? "已启程" : "已过",
                        isPassed: true
                    )
                    if naturalDiff > 10 {
                        futureMilestoneRow(
                            title: "倒计时 10 天冲刺",
                            dateStr: dateString(daysBeforeTarget: 10),
                            status: naturalDiff <= 10 ? "已进入冲刺" : "未到达",
                            isPassed: naturalDiff <= 10
                        )
                    }
                    if naturalDiff > 3 {
                        futureMilestoneRow(
                            title: "倒计时 3 天冲刺",
                            dateStr: dateString(daysBeforeTarget: 3),
                            status: naturalDiff <= 3 ? "最后准备" : "未到达",
                            isPassed: naturalDiff <= 3
                        )
                    }
                    futureMilestoneRow(
                        title: "目标日到来",
                        dateStr: LunarCalendarHelper.shortDateFormatter.string(from: event.targetDate),
                        status: naturalDiff == 0 ? "就是今天" : "距今 \(naturalDiff) 天",
                        isPassed: naturalDiff <= 0,
                        isTarget: true
                    )
                }
            }
        }
    }

    private func milestoneRowView(record: CountdownEvent.AnniversaryMilestoneRecord) -> some View {
        let df = LunarCalendarHelper.shortDateFormatter
        let dateStr = df.string(from: record.targetDate)

        return HStack(spacing: 8) {
            if record.isCompleted {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(theme.positive)
            } else if record.isCurrentTarget {
                Image(systemName: "target")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(themeColor)
            } else {
                Image(systemName: "circle.dashed")
                    .font(.system(size: 12))
                    .foregroundStyle(theme.inkMuted)
            }

            VStack(alignment: .leading, spacing: 1.5) {
                HStack(spacing: 4) {
                    Text(record.title)
                        .font(.system(size: isCompact ? 11.5 : 12, weight: record.isCurrentTarget ? .bold : .semibold))
                        .foregroundStyle(record.isCurrentTarget ? themeColor : theme.inkPrimary)

                    if record.isCurrentTarget {
                        Text("当前目标")
                            .font(.system(size: 8.5, weight: .bold))
                            .foregroundStyle(.white) // fixed-dark-surface
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1.5)
                            .background(Capsule().fill(themeColor))
                    }
                }

                Text(dateStr)
                    .font(.system(size: 9.5))
                    .foregroundStyle(theme.inkSecondary)
            }

            Spacer()

            if record.isCompleted {
                Text("已达成")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(theme.positive)
            } else if record.daysLeft == 0 {
                HStack(spacing: 3) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 9.5, weight: .semibold))
                    Text("今天达成")
                }
                .font(.system(size: 10.5, weight: .bold))
                .foregroundStyle(themeColor)
            } else {
                Text("还有 \(record.daysLeft) 天")
                    .font(.system(size: 10.5, weight: record.isCurrentTarget ? .bold : .medium))
                    .foregroundStyle(record.isCurrentTarget ? themeColor : theme.inkSecondary)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7.5)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(record.isCurrentTarget ? themeColor.opacity(store.isDarkMode ? 0.16 : 0.08) : theme.surface())
        )
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(record.isCurrentTarget ? themeColor.opacity(0.4) : theme.hairline, lineWidth: 1)
        )
    }

    private func futureMilestoneRow(title: String, dateStr: String, status: String, isPassed: Bool, isTarget: Bool = false) -> some View {
        HStack(spacing: 8) {
            Image(systemName: isPassed ? "checkmark.circle.fill" : (isTarget ? "flag.fill" : "circle"))
                .font(.system(size: 12))
                .foregroundStyle(isPassed ? theme.positive : (isTarget ? themeColor : theme.inkMuted))

            VStack(alignment: .leading, spacing: 1.5) {
                Text(title)
                    .font(.system(size: 11.5, weight: isTarget ? .bold : .medium))
                    .foregroundStyle(theme.inkPrimary)
                Text(dateStr)
                    .font(.system(size: 9.5))
                    .foregroundStyle(theme.inkSecondary)
            }

            Spacer()

            Text(status)
                .font(.system(size: 10.5, weight: isTarget ? .bold : .medium))
                .foregroundStyle(isTarget ? themeColor : theme.inkSecondary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .themedCard(cornerRadius: 11)
    }

    private func dateString(daysBeforeTarget: Int) -> String {
        let cal = Calendar.current
        let d = cal.date(byAdding: .day, value: -daysBeforeTarget, to: event.targetDate) ?? event.targetDate
        return LunarCalendarHelper.shortDateFormatter.string(from: d)
    }

    // MARK: - 专属寄语与文案一键复制
    private var storyAndQuoteSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("专属印记与寄语")
                    .font(theme.eyebrowFont(size: 10.5, weight: .semibold))
                    .tracking(1.3)
                    .foregroundStyle(theme.inkSecondary)

                Spacer()

                if copiedToastVisible {
                    Text("✓ 已复制到剪贴板")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundStyle(theme.positive)
                        .transition(.opacity)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("“\(customCelebrationQuote)”")
                    .font(theme.titleFont(size: 12, weight: .regular))
                    .italic()
                    .foregroundStyle(theme.inkPrimary.opacity(0.88))
                    .lineSpacing(4)

                HStack {
                    Spacer()

                    Button(action: copyCelebrationText) {
                        HStack(spacing: 4) {
                            Image(systemName: "doc.on.doc")
                                .font(.system(size: 9.5))
                            Text("复制纪念文案")
                                .font(.system(size: 10, weight: .semibold))
                        }
                        .foregroundStyle(themeColor)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(themeColor.opacity(0.12)))
                    }
                    .buttonStyle(.tactile)
                }
            }
            .padding(12)
            .themedCard(cornerRadius: 14)
        }
    }

    private var customCelebrationQuote: String {
        if isAnniversary {
            let nextText = event.milestoneBadgeText(from: store.nowDate) ?? ""
            return "今天是【\(event.title)】的第 \(elapsedDays) 天\(nextText.isEmpty ? "" : "（\(nextText)）")。每一个被深情记录的日子，都是漫长岁月里闪闪发光的坐标。"
        } else {
            return "距离【\(event.title)】还有 \(naturalDiff) 天（有效工作日 \(workdays) 天）。路虽远，行则将至；事虽难，做则必成。"
        }
    }

    private func copyCelebrationText() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(customCelebrationQuote, forType: .string)
        withAnimation(.easeInOut(duration: 0.2)) {
            copiedToastVisible = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
            withAnimation(.easeInOut(duration: 0.2)) {
                copiedToastVisible = false
            }
        }
    }

    // MARK: - 底部快捷操作底栏
    private var bottomActionBar: some View {
        let accent = theme.accent
        return HStack(spacing: 8) {
            Button(action: {
                store.focusAndPulse(on: event)
            }) {
                HStack(spacing: 5) {
                    Image(systemName: "calendar")
                        .font(.system(size: 11, weight: .semibold))
                    Text("在日历中定位")
                        .font(.system(size: isCompact ? 11 : 12, weight: .medium))
                }
                .foregroundStyle(theme.inkPrimary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, isCompact ? 7 : 8.5)
                .background(
                    Capsule()
                        .fill(theme.pillInactive)
                )
            }
            .buttonStyle(.tactile)

            Button(action: onOpenPoster) {
                HStack(spacing: 5) {
                    Image(systemName: "photo.on.rectangle")
                        .font(.system(size: 11, weight: .bold))
                    Text("生成专属海报")
                        .font(.system(size: isCompact ? 11 : 12, weight: .semibold))
                }
                .foregroundStyle(theme.onPrimaryButton)
                .frame(maxWidth: .infinity)
                .padding(.vertical, isCompact ? 7 : 8.5)
                .background(
                    Capsule()
                        .fill(theme.primaryButtonFill)
                )
                .shadow(color: accent.opacity(0.28), radius: 4, x: 0, y: 2)
            }
            .buttonStyle(.tactile)
        }
    }

    // 格式化日期文案
    private var fullDateFormattedString: String {
        let df = DateFormatter()
        df.locale = Locale(identifier: "zh_CN")
        df.dateFormat = "yyyy年M月d日 EEEE"
        let baseDate = isAnniversary ? event.targetDate : event.nextOccurrenceDate(from: store.nowDate)
        let gStr = df.string(from: baseDate)
        let lunar = LunarCalendarHelper.fullLunarMonthDay(for: baseDate)
        let prefix = isAnniversary ? "始于" : "目标日"
        return "\(prefix) \(gStr) · 农历\(lunar)"
    }
}
