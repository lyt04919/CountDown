import SwiftUI

// MARK: - 倒数日 / 纪念日专属全屏详情页
struct CountdownDetailView: View {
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
            // 1. 顶部固定导航操作栏 (< 返回 + 标题 + 快捷操作)
            topHeaderBar
                .padding(.horizontal, isCompact ? 12 : 16)
                .padding(.top, isCompact ? 10 : 16)
                .padding(.bottom, isCompact ? 8 : 12)

            Divider()
                .overlay(Color.primary.opacity(0.06))

            // 2. 详情核心多维展示滚动区
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: isCompact ? 12 : 16) {
                    // 核心高光数字与进度英雄卡
                    heroCard

                    // 自定义提醒与系统通知配置 (支持提前X天/里程碑自定义)
                    customReminderSection

                    // 多维时光量化看板 (Bento 网格)
                    timeMetricsBentoGrid

                    // 里程碑时光轴 (纪念日节点全览 / 倒数冲刺规划)
                    milestoneTimelineSection

                    // 专属寄语与日历印记 (含一键复制文案)
                    storyAndQuoteSection
                }
                .padding(.horizontal, isCompact ? 12 : 16)
                .padding(.vertical, isCompact ? 12 : 16)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Divider()
                .overlay(Color.primary.opacity(0.06))

            // 3. 底部快捷操作底栏 (生成分享海报 + 日历定位)
            bottomActionBar
                .padding(.horizontal, isCompact ? 12 : 16)
                .padding(.vertical, isCompact ? 8 : 12)
                .background(Color.primary.opacity(store.isDarkMode ? 0.04 : 0.02))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: isCompact ? 0 : 18, style: .continuous)
                .fill(Color.primary.opacity(store.isDarkMode ? 0.03 : 0.015))
        )
    }

    // MARK: - 顶部导航栏
    private var topHeaderBar: some View {
        HStack(spacing: 8) {
            Button(action: onBack) {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: isCompact ? 11 : 12, weight: .bold))
                    Text(isAnniversary ? "纪念日" : "倒数日")
                        .font(.system(size: isCompact ? 12 : 13, weight: .semibold))
                }
                .foregroundStyle(Color(hex: "#2563EB"))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    Capsule().fill(Color(hex: "#2563EB").opacity(0.08))
                )
            }
            .buttonStyle(.plain)

            Spacer()

            // 快捷操作工具组
            HStack(spacing: 6) {
                // 生成分享海报
                Button(action: onOpenPoster) {
                    Image(systemName: "photo")
                        .font(.system(size: isCompact ? 11 : 12, weight: .medium))
                        .foregroundStyle(themeColor)
                        .frame(width: isCompact ? 26 : 28, height: isCompact ? 26 : 28)
                        .background(Circle().fill(themeColor.opacity(0.12)))
                }
                .buttonStyle(.plain)
                .help("生成精美分享海报")

                // 设为菜单栏首选
                Button(action: {
                    store.setPrimaryMenuBarEvent(event)
                }) {
                    Image(systemName: store.primaryMenuBarEvent?.id == event.id ? "hourglass.bottomhalf.filled" : "hourglass")
                        .font(.system(size: isCompact ? 11 : 12, weight: .medium))
                        .foregroundStyle(store.primaryMenuBarEvent?.id == event.id ? Color(hex: "#2563EB") : .secondary)
                        .frame(width: isCompact ? 26 : 28, height: isCompact ? 26 : 28)
                        .background(Circle().fill(Color.primary.opacity(store.primaryMenuBarEvent?.id == event.id ? 0.12 : 0.05)))
                }
                .buttonStyle(.plain)
                .help("设为常驻菜单栏首选显示")

                // 置顶开关
                Button(action: {
                    store.togglePin(event)
                }) {
                    Image(systemName: event.isPinned ? "pin.fill" : "pin")
                        .font(.system(size: isCompact ? 11 : 12, weight: .medium))
                        .foregroundStyle(event.isPinned ? Color(hex: "#F59E0B") : .secondary)
                        .frame(width: isCompact ? 26 : 28, height: isCompact ? 26 : 28)
                        .background(Circle().fill(Color.primary.opacity(event.isPinned ? 0.12 : 0.05)))
                }
                .buttonStyle(.plain)
                .help("切换列表置顶状态")

                // 编辑
                Button(action: onEdit) {
                    Image(systemName: "pencil")
                        .font(.system(size: isCompact ? 11 : 12, weight: .medium))
                        .foregroundStyle(.secondary)
                        .frame(width: isCompact ? 26 : 28, height: isCompact ? 26 : 28)
                        .background(Circle().fill(Color.primary.opacity(0.06)))
                }
                .buttonStyle(.plain)
                .help("编辑此倒数日/纪念日")

                // 删除
                Button(action: {
                    store.deleteCountdown(event)
                    onBack()
                }) {
                    Image(systemName: "trash")
                        .font(.system(size: isCompact ? 11 : 12, weight: .medium))
                        .foregroundStyle(Color(hex: "#EF4444"))
                        .frame(width: isCompact ? 26 : 28, height: isCompact ? 26 : 28)
                        .background(Circle().fill(Color(hex: "#EF4444").opacity(0.1)))
                }
                .buttonStyle(.plain)
                .help("删除此事件")
            }
        }
    }

    // MARK: - 核心高光数字与英雄卡
    private var heroCard: some View {
        VStack(spacing: isCompact ? 10 : 12) {
            // 头部类别与置顶标签
            HStack {
                HStack(spacing: 5) {
                    Image(systemName: event.icon)
                        .font(.system(size: 13, weight: .bold))
                    Text(event.category.rawValue)
                        .font(.system(size: 11, weight: .semibold))
                }
                .foregroundStyle(themeColor)
                .padding(.horizontal, 8)
                .padding(.vertical, 3.5)
                .background(
                    Capsule().fill(themeColor.opacity(store.isDarkMode ? 0.25 : 0.12))
                )

                if event.isPinned {
                    HStack(spacing: 3) {
                        Image(systemName: "pin.fill")
                            .font(.system(size: 9))
                        Text("已置顶")
                            .font(.system(size: 10, weight: .semibold))
                    }
                    .foregroundStyle(Color(hex: "#F59E0B"))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2.5)
                    .background(Capsule().fill(Color(hex: "#F59E0B").opacity(0.12)))
                }

                Spacer()

                // 星座或节气小贴士
                Text(CountdownEvent.constellation(for: event.targetDate))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
            }

            // 标题
            Text(event.title)
                .font(.system(size: isCompact ? 18 : 20, weight: .bold, design: .rounded))
                .foregroundStyle(.primary)
                .multilineTextAlignment(.center)
                .lineLimit(2)

            // 大字号核心天数
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                if isAnniversary {
                    Text(event.includesToday ? "第" : "已")
                        .font(.system(size: isCompact ? 15 : 17, weight: .bold))
                        .foregroundStyle(.secondary)

                    Text("\(elapsedDays)")
                        .font(.system(size: isCompact ? 46 : 52, weight: .heavy, design: .rounded))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [themeColor, themeColor.opacity(0.8)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )

                    Text("天")
                        .font(.system(size: isCompact ? 15 : 17, weight: .bold))
                        .foregroundStyle(.secondary)
                } else if naturalDiff == 0 {
                    Text("就是今天 🎉")
                        .font(.system(size: isCompact ? 32 : 38, weight: .heavy, design: .rounded))
                        .foregroundStyle(themeColor)
                } else {
                    Text("还有")
                        .font(.system(size: isCompact ? 15 : 17, weight: .bold))
                        .foregroundStyle(.secondary)

                    Text("\(abs(naturalDiff))")
                        .font(.system(size: isCompact ? 46 : 52, weight: .heavy, design: .rounded))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [themeColor, themeColor.opacity(0.8)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )

                    Text("天")
                        .font(.system(size: isCompact ? 15 : 17, weight: .bold))
                        .foregroundStyle(.secondary)
                }
            }

            // 起始/目标日期副标题
            Text(fullDateFormattedString)
                .font(.system(size: isCompact ? 11 : 12))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            // 阶段推进进度条与里程碑提示
            VStack(spacing: 5) {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.primary.opacity(store.isDarkMode ? 0.1 : 0.06))
                            .frame(height: 6)

                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [themeColor.opacity(0.7), themeColor],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: max(geo.size.width * event.progress(at: store.nowDate), 8), height: 6)
                    }
                }
                .frame(height: 6)

                // 进度条下方里程碑状态说明
                if isAnniversary {
                    if let milestone = event.nextAnniversaryMilestone(from: store.nowDate) {
                        HStack {
                            Text("已满 \(milestone.previousDaysCount) 天")
                                .font(.system(size: 9.5))
                                .foregroundStyle(.tertiary)
                            Spacer()
                            Text(milestone.daysLeft == 0 ? "🎉 今天达成 \(milestone.title)！" : "距 \(milestone.title) 还有 \(milestone.daysLeft) 天")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(themeColor)
                            Spacer()
                            Text("目标 \(milestone.targetDaysCount) 天")
                                .font(.system(size: 9.5))
                                .foregroundStyle(.tertiary)
                        }
                    }
                } else {
                    HStack {
                        Text("起始日")
                            .font(.system(size: 9.5))
                            .foregroundStyle(.tertiary)
                        Spacer()
                        Text("有效工作日 \(workdays) 天")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(themeColor)
                        Spacer()
                        Text("推进率 \(Int(event.progress(at: store.nowDate) * 100))%")
                            .font(.system(size: 9.5))
                            .foregroundStyle(.tertiary)
                    }
                }
            }
            .padding(.top, 4)
        }
        .padding(isCompact ? 14 : 16)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            themeColor.opacity(store.isDarkMode ? 0.18 : 0.08),
                            Color.primary.opacity(store.isDarkMode ? 0.05 : 0.02)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(themeColor.opacity(store.isDarkMode ? 0.3 : 0.18), lineWidth: 1)
        )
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
                .toggleStyle(.switch)
                .labelsHidden()
                .scaleEffect(0.75)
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
                                    Text("🎉")
                                    Text("里程碑达成当天提醒 (满百天 / 整周年)")
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundStyle(.primary)
                                }
                                Spacer()
                                Toggle("", isOn: Binding(
                                    get: { event.milestoneReminderEnabled },
                                    set: { val in updateEvent { $0.milestoneReminderEnabled = val } }
                                ))
                                .toggleStyle(.switch)
                                .labelsHidden()
                                .scaleEffect(0.7)
                            }

                            // 里程碑提前筹备提醒胶囊
                            VStack(alignment: .leading, spacing: 6) {
                                Text("🎁 里程碑前筹备提醒 (准备礼物 / 约会)：")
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
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)

                            TextField("天数", text: $customDayInput)
                                .textFieldStyle(.plain)
                                .font(.system(size: 11.5, weight: .bold))
                                .frame(width: 48)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .background(RoundedRectangle(cornerRadius: 6).fill(Color.primary.opacity(0.06)))

                            Text("天提醒")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)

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
                            .buttonStyle(.plain)
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundStyle(Color(hex: "#2563EB"))

                            Button("取消") {
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                                    isAddingCustomDay = false
                                }
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                        }
                        .padding(6)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.04)))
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
                            .foregroundStyle(testNotificationToastVisible ? Color(hex: "#10B981") : themeColor)
                            .padding(.horizontal, 6.5)
                            .padding(.vertical, 2.5)
                            .background(
                                Capsule().fill(testNotificationToastVisible ? Color(hex: "#10B981").opacity(0.12) : themeColor.opacity(0.1))
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            } else {
                Text("开启后将在目标日或里程碑来临前，通过 macOS 系统通知中心准时发出提醒。")
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.primary.opacity(store.isDarkMode ? 0.05 : 0.025))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.white.opacity(store.isDarkMode ? 0.08 : 0.5), lineWidth: 0.8)
        )
    }

    private func reminderPillButton(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 3) {
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 8, weight: .heavy))
                }
                Text(title)
                    .font(.system(size: isCompact ? 10 : 10.5, weight: isSelected ? .bold : .medium))
            }
            .foregroundStyle(isSelected ? themeColor : .secondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(isSelected ? themeColor.opacity(store.isDarkMode ? 0.22 : 0.12) : Color.primary.opacity(store.isDarkMode ? 0.06 : 0.035))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(isSelected ? themeColor.opacity(0.4) : Color.white.opacity(store.isDarkMode ? 0.06 : 0.3), lineWidth: 0.8)
            )
        }
        .buttonStyle(.plain)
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
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 3.5)
        .background(Capsule().fill(themeColor.opacity(0.14)))
        .overlay(Capsule().strokeBorder(themeColor.opacity(0.35), lineWidth: 0.8))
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
            .foregroundStyle(.secondary)
            .padding(.horizontal, 7)
            .padding(.vertical, 4)
            .background(Capsule().fill(Color.primary.opacity(store.isDarkMode ? 0.08 : 0.04)))
            .overlay(Capsule().strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.8))
        }
        .buttonStyle(.plain)
    }

    // MARK: - 多维时光量化看板 (Bento 网格)
    private var timeMetricsBentoGrid: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("时光度量")
                .font(.system(size: 11.5, weight: .bold))
                .foregroundStyle(.secondary)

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
                        highlightColor: Color(hex: "#8B5CF6")
                    )
                    metricCard(
                        icon: "briefcase.fill",
                        label: "有效工作日",
                        value: "\(bd.workdays) 天",
                        highlightColor: Color(hex: "#2563EB")
                    )
                    metricCard(
                        icon: "beach.umbrella.fill",
                        label: "周末与假期",
                        value: "\(bd.weekendsAndHolidays) 天",
                        highlightColor: Color(hex: "#10B981")
                    )
                    metricCard(
                        icon: "clock.fill",
                        label: "累计小时",
                        value: "\(bd.totalHours) 小时",
                        highlightColor: Color(hex: "#F59E0B")
                    )
                    metricCard(
                        icon: "heart.fill",
                        label: "浪漫心跳",
                        value: String(format: "~%.1f 万次", bd.estimatedHeartbeatsMillions),
                        highlightColor: Color(hex: "#EC4899")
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
                        highlightColor: Color(hex: "#2563EB")
                    )
                    metricCard(
                        icon: "beach.umbrella.fill",
                        label: "剩余周末",
                        value: "\(max(0, naturalDiff - workdays)) 天",
                        highlightColor: Color(hex: "#10B981")
                    )
                    metricCard(
                        icon: "clock.fill",
                        label: "剩余小时",
                        value: "\(abs(naturalDiff) * 24) 小时",
                        highlightColor: Color(hex: "#F59E0B")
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
                    .foregroundStyle(.secondary)
            }

            Text(value)
                .font(.system(size: isCompact ? 12 : 13, weight: .bold, design: .rounded))
                .foregroundStyle(.primary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.primary.opacity(store.isDarkMode ? 0.06 : 0.035))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.white.opacity(store.isDarkMode ? 0.08 : 0.6), lineWidth: 0.8)
        )
    }

    // MARK: - 里程碑时光轴
    private var milestoneTimelineSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(isAnniversary ? "纪念日里程碑路线图" : "倒计时冲刺阶段")
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundStyle(.secondary)

                Spacer()

                if isAnniversary {
                    Text("百天 · 周年 · 专属节点")
                        .font(.system(size: 9.5))
                        .foregroundStyle(.tertiary)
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
                // 未来倒数日通用阶段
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
                        status: naturalDiff == 0 ? "🎉 就是今天！" : "距今 \(naturalDiff) 天",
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
            // 状态图标
            if record.isCompleted {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(Color(hex: "#10B981"))
            } else if record.isCurrentTarget {
                Image(systemName: "target")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(themeColor)
            } else {
                Image(systemName: "circle.dashed")
                    .font(.system(size: 12))
                    .foregroundStyle(.tertiary)
            }

            VStack(alignment: .leading, spacing: 1.5) {
                HStack(spacing: 4) {
                    Text(record.title)
                        .font(.system(size: isCompact ? 11.5 : 12, weight: record.isCurrentTarget ? .bold : .semibold))
                        .foregroundStyle(record.isCurrentTarget ? themeColor : .primary)

                    if record.isCurrentTarget {
                        Text("当前目标")
                            .font(.system(size: 8.5, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 4.5)
                            .padding(.vertical, 1.5)
                            .background(Capsule().fill(themeColor))
                    }
                }

                Text(dateStr)
                    .font(.system(size: 9.5))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if record.isCompleted {
                Text("已达成")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(Color(hex: "#10B981"))
            } else if record.daysLeft == 0 {
                Text("🎉 今天达成")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundStyle(themeColor)
            } else {
                Text("还有 \(record.daysLeft) 天")
                    .font(.system(size: 10.5, weight: record.isCurrentTarget ? .bold : .medium, design: .rounded))
                    .foregroundStyle(record.isCurrentTarget ? themeColor : .secondary)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(
                    record.isCurrentTarget
                        ? themeColor.opacity(store.isDarkMode ? 0.15 : 0.08)
                        : Color.primary.opacity(store.isDarkMode ? 0.04 : 0.02)
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(
                    record.isCurrentTarget
                        ? themeColor.opacity(0.35)
                        : Color.white.opacity(store.isDarkMode ? 0.06 : 0.4),
                    lineWidth: 1
                )
        )
    }

    private func futureMilestoneRow(title: String, dateStr: String, status: String, isPassed: Bool, isTarget: Bool = false) -> some View {
        HStack(spacing: 8) {
            Image(systemName: isPassed ? "checkmark.circle.fill" : (isTarget ? "flag.fill" : "circle"))
                .font(.system(size: 12))
                .foregroundStyle(isPassed ? Color(hex: "#10B981") : (isTarget ? themeColor : Color.secondary.opacity(0.5)))

            VStack(alignment: .leading, spacing: 1.5) {
                Text(title)
                    .font(.system(size: 11.5, weight: isTarget ? .bold : .medium))
                    .foregroundStyle(.primary)
                Text(dateStr)
                    .font(.system(size: 9.5))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Text(status)
                .font(.system(size: 10.5, weight: isTarget ? .bold : .medium))
                .foregroundStyle(isTarget ? themeColor : .secondary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6.5)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.primary.opacity(store.isDarkMode ? 0.04 : 0.02))
        )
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
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundStyle(.secondary)

                Spacer()

                if copiedToastVisible {
                    Text("✓ 已复制到剪贴板")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundStyle(Color(hex: "#10B981"))
                        .transition(.opacity)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("“\(customCelebrationQuote)”")
                    .font(.system(size: 11.5, weight: .medium, design: .serif))
                    .italic()
                    .foregroundStyle(.primary.opacity(0.85))
                    .lineSpacing(3)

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
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(themeColor.opacity(0.12)))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.primary.opacity(store.isDarkMode ? 0.05 : 0.025))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Color.white.opacity(store.isDarkMode ? 0.08 : 0.5), lineWidth: 0.8)
            )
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
        HStack(spacing: 8) {
            // 在主日历中定位
            Button(action: {
                store.focusAndPulse(on: event)
            }) {
                HStack(spacing: 5) {
                    Image(systemName: "calendar")
                        .font(.system(size: 11, weight: .bold))
                    Text("在日历中定位")
                        .font(.system(size: isCompact ? 11 : 12, weight: .semibold))
                }
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, isCompact ? 7 : 8.5)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.primary.opacity(store.isDarkMode ? 0.1 : 0.06))
                )
            }
            .buttonStyle(.plain)

            // 生成分享海报
            Button(action: onOpenPoster) {
                HStack(spacing: 5) {
                    Image(systemName: "photo.on.rectangle")
                        .font(.system(size: 11, weight: .bold))
                    Text("生成专属海报")
                        .font(.system(size: isCompact ? 11 : 12, weight: .bold))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, isCompact ? 7 : 8.5)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [themeColor, themeColor.opacity(0.85)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                )
                .shadow(color: themeColor.opacity(0.3), radius: 4, x: 0, y: 2)
            }
            .buttonStyle(.plain)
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
