import SwiftUI

// MARK: - 右栏：三合一胶囊分段控制器 + 倒数日卡片列表 + 待办清单 + 沉浸专注计时
struct RightSidebarPane: View {
    @ObservedObject var store: WorkbenchStore
    @ObservedObject private var systemEvents = SystemEventService.shared
    var isCompact: Bool = false

    @Environment(\.appTheme) private var theme

    // 快速新建倒数日状态
    @State private var isAddingExpanded: Bool = false
    @State private var newTitle: String = ""
    @State private var newDate: Date = Calendar.current.date(byAdding: .day, value: 7, to: Date()) ?? Date()
    @State private var newCategory: EventCategory = .custom
    @State private var newColorHex: String = "#B85D3B"
    @State private var newIcon: String = "heart.fill"
    @State private var isNewPinned: Bool = false

    // 快速新建待办状态
    @State private var newTodoTitle: String = ""
    @State private var newTodoPriority: TodoPriority = .normal
    @State private var isCompletedTodosExpanded: Bool = true
    @State private var isDraftDatePopoverPresented: Bool = false
    @State private var isSelectedDatePopoverPresented: Bool = false
    @State private var draftHasSpecificTime: Bool = false
    @State private var draftTimeValue: Date = Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: Date()) ?? Date()
    @State private var isPosterEmptyPopoverPresented: Bool = false
    @State private var isScheduleFilterPopoverPresented: Bool = false
    @FocusState private var isTodoInputFocused: Bool
    @Namespace private var topTabNamespace
    @Namespace private var todoFilterNamespace
    @Namespace private var categoryFilterNamespace

    private let presetPalette: [(icon: String, hex: String)] = [
        ("heart.fill", "#B85D3B"),
        ("leaf.fill", "#5C8A6D"),
        ("gift.fill", "#7A637A"),
        ("sparkles", "#C68B3E"),
        ("airplane", "#3D6373"),
        ("creditcard.fill", "#8B6F56"),
        ("briefcase.fill", "#5E646B"),
        ("flag.fill", "#B94A3E")
    ]

    var body: some View {
        VStack(spacing: 0) {
            if store.isAddCountdownViewActive {
                // 1:1 严格对齐参考图的「添加倒数日」全屏面板
                AddOrEditCountdownView(
                    store: store,
                    initialDate: store.addCountdownPreloadedDate,
                    isCompact: isCompact,
                    onSave: {
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.85)) {
                            store.isAddCountdownViewActive = false
                        }
                    },
                    onCancel: {
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.85)) {
                            store.isAddCountdownViewActive = false
                        }
                    }
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .trailing).combined(with: .opacity)
                ))
            } else if let detailEvent = store.selectedDetailEvent {
                // 纪念日 / 倒数日专属全屏详情页
                CountdownDetailView(
                    event: detailEvent,
                    store: store,
                    isCompact: isCompact,
                    onBack: {
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.85)) {
                            store.selectedDetailEventId = nil
                        }
                    },
                    onEdit: {
                        store.editingEvent = detailEvent
                    },
                    onOpenPoster: {
                        store.posterTargetEvent = detailEvent
                    }
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .trailing).combined(with: .opacity)
                ))
            } else {
                // 1. 顶部工具栏：[⏳ 倒数日 | ☑️ 待办 | 🔥 计时] 三合一胶囊 + 右侧折叠/海报图标
                sidebarTopToolbar
                    .padding(.bottom, isCompact ? 8 : 14)

                // 2. 主体四视图切换（附带平滑渐隐缩放过渡）
                ZStack {
                    switch store.mainTab {
                    case .schedule:
                        scheduleSection
                            .transition(.opacity.combined(with: .scale(scale: 0.985)))
                    case .countdown:
                        countdownSection
                            .transition(.opacity.combined(with: .scale(scale: 0.985)))
                    case .todo:
                        todoSection
                            .transition(.opacity.combined(with: .scale(scale: 0.985)))
                    case .focusTimer:
                        focusTimerFullSection
                            .transition(.opacity.combined(with: .scale(scale: 0.985)))
                    }
                }
                .animation(.spring(response: 0.26, dampingFraction: 0.88), value: store.mainTab)

                // 3. 当处于倒数日或待办页面时，底部常驻微型专注条
                if store.mainTab != .focusTimer {
                    if theme.usesSquiggleIndicator {
                        SquiggleLine(amplitude: 1.5, wavelength: 14)
                            .stroke(theme.inkPrimary.opacity(0.65), style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
                            .frame(height: 5)
                            .padding(.vertical, isCompact ? 3 : 6)
                    } else {
                        Rectangle()
                            .fill(theme.divider)
                            .frame(height: 1)
                            .padding(.vertical, isCompact ? 4 : 8)
                    }

                    focusTimerMiniBar
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, (store.isAddCountdownViewActive || store.selectedDetailEventId != nil) ? 0 : (isCompact ? 10 : 20))
        .padding(.top, (store.isAddCountdownViewActive || store.selectedDetailEventId != nil) ? 0 : (isCompact ? 12 : 26))
        .padding(.bottom, (store.isAddCountdownViewActive || store.selectedDetailEventId != nil) ? 0 : (isCompact ? 8 : 16))
        .onChange(of: store.shouldFocusTodoInput) { _, shouldFocus in
            if shouldFocus {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                    isTodoInputFocused = true
                    store.shouldFocusTodoInput = false
                }
            }
        }
    }

    // MARK: - 顶部三合一胶囊切换与工具栏
    private var sidebarTopToolbar: some View {
        HStack(spacing: isCompact ? 4 : 6) {
            // 书卷 / 波浪线 / 毛玻璃 / 玄武岩 四合一分段切换器
            HStack(spacing: theme.usesSquiggleIndicator ? (isCompact ? 8 : 12) : 1) {
                capsuleTabButton(
                    title: "日程",
                    systemImage: "calendar",
                    isSelected: store.mainTab == .schedule
                ) {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.82)) {
                        store.mainTab = .schedule
                    }
                }

                capsuleTabButton(
                    title: "倒数日",
                    systemImage: "hourglass",
                    isSelected: store.mainTab == .countdown
                ) {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.82)) {
                        store.mainTab = .countdown
                    }
                }

                capsuleTabButton(
                    title: "待办",
                    systemImage: "checklist",
                    isSelected: store.mainTab == .todo
                ) {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.82)) {
                        store.mainTab = .todo
                    }
                }

                capsuleTabButton(
                    title: "计时",
                    systemImage: "flame.fill",
                    isSelected: store.mainTab == .focusTimer
                ) {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.82)) {
                        store.mainTab = .focusTimer
                    }
                }
            }
            .padding(theme.usesSquiggleIndicator ? 0 : 3)
            .background {
                if !theme.usesSquiggleIndicator {
                    Capsule().fill(theme.pillInactive)
                }
            }
            .capsuleBorder(theme.usesSquiggleIndicator ? .clear : theme.hairline, lineWidth: 0.8)

            Spacer(minLength: isCompact ? 2 : 8)

            // 右上角功能按钮组
            HStack(spacing: isCompact ? 4 : 6) {
                if isCompact {
                    toolbarIconButton(
                        systemImage: "arrow.up.left.and.arrow.down.right",
                        isActive: false,
                        help: "在独立桌面大窗口中打开"
                    ) {
                        MainWindowManager.shared.show(store: store)
                    }

                    posterToolbarButton
                        .opacity(store.mainTab == .countdown ? 1.0 : 0.0)
                        .allowsHitTesting(store.mainTab == .countdown)

                    Menu {
                        Button(action: {
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                                store.isPreferencesSheetPresented = true
                            }
                        }) {
                            Label("偏好设置... (⌘,)", systemImage: "gearshape")
                        }

                        Divider()

                        Button(action: {
                            withAnimation(.easeInOut(duration: 0.25)) {
                                store.isDarkMode.toggle()
                            }
                        }) {
                            Label(store.isDarkMode ? "切换到浅色模式" : "切换到深色模式", systemImage: store.isDarkMode ? "sun.max" : "moon")
                        }

                        Button(action: {
                            MainWindowManager.shared.show(store: store)
                        }) {
                            Label("在独立桌面大窗口中打开", systemImage: "arrow.up.left.and.arrow.down.right")
                        }

                        Divider()

                        Button(role: .destructive, action: {
                            NSApplication.shared.terminate(nil)
                        }) {
                            Label("退出 CountDown (⌘Q)", systemImage: "power")
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.system(size: isCompact ? 10.5 : 12, weight: .bold))
                            .foregroundStyle(theme.inkSecondary)
                            .frame(width: isCompact ? 22 : 28, height: isCompact ? 22 : 28)
                            .background(
                                RoundedRectangle(cornerRadius: isCompact ? 6 : 8, style: .continuous)
                                    .fill(theme.surface())
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: isCompact ? 6 : 8, style: .continuous)
                                    .strokeBorder(theme.hairline, lineWidth: 1)
                            )
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .frame(width: isCompact ? 22 : 28, height: isCompact ? 22 : 28)
                    .help("更多选项与设置")
                } else {
                    toolbarIconButton(
                        systemImage: store.isWindowPinnedOnTop ? "pin.fill" : "pin",
                        isActive: store.isWindowPinnedOnTop,
                        help: "将主窗口置顶在所有窗口最前方"
                    ) {
                        store.isWindowPinnedOnTop.toggle()
                    }

                    posterToolbarButton
                        .opacity(store.mainTab == .countdown ? 1.0 : 0.0)
                        .allowsHitTesting(store.mainTab == .countdown)

                    toolbarIconButton(
                        systemImage: "sidebar.right",
                        isActive: store.isSidebarCollapsed,
                        help: "收起/展开右侧面板"
                    ) {
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.85)) {
                            store.isSidebarCollapsed.toggle()
                        }
                    }
                }
            }
        }
    }

    private func capsuleTabButton(title: String, systemImage: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        let accent = theme.accent
        return Button(action: action) {
            if theme.usesSquiggleIndicator {
                // Butter Hatch：无底槽纯文字 + 手绘波浪下划线
                VStack(spacing: 3) {
                    Text(title)
                        .font(.system(size: isCompact ? 12.5 : 13.5, weight: isSelected ? .bold : .regular, design: .serif))
                        .lineLimit(1)
                        .foregroundStyle(isSelected ? theme.inkPrimary : theme.inkSecondary)

                    if isSelected {
                        SquiggleLine(amplitude: 1.5, wavelength: 7.5)
                            .stroke(theme.inkPrimary, style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
                            .frame(width: max(CGFloat(title.count) * 11, 22), height: 4)
                            .matchedGeometryEffect(id: "topTabSquiggle", in: topTabNamespace)
                    } else {
                        Color.clear.frame(height: 4)
                    }
                }
                .padding(.vertical, 2)
                .contentShape(Rectangle())
            } else {
                Text(title)
                    .font(.system(size: isCompact ? 12 : 12.5, weight: isSelected ? .semibold : .medium))
                    .lineLimit(1)
                    .foregroundStyle(
                        isSelected
                            ? (theme.usesWhiteRaisedSegment ? theme.inkPrimary : theme.onAccent)
                            : theme.inkSecondary
                    )
                    .padding(.horizontal, isCompact ? 8.5 : 11.5)
                    .padding(.vertical, isCompact ? 5 : 6)
                    .background {
                        if isSelected {
                            if theme.usesWhiteRaisedSegment {
                                // Native：白色微凸滑块胶囊
                                Capsule()
                                    .fill(theme.isDark ? Color(hex: "#45454B") : Color.white)
                                    .shadow(color: Color.black.opacity(theme.isDark ? 0.25 : 0.08), radius: 2.5, x: 0, y: 1)
                                    .matchedGeometryEffect(id: "topTabPill", in: topTabNamespace)
                            } else {
                                Capsule()
                                    .fill(accent)
                                    .shadow(color: theme.isFlatNoShadowCards ? .clear : accent.opacity(0.24), radius: 3, x: 0, y: 1)
                                    .matchedGeometryEffect(id: "topTabPill", in: topTabNamespace)
                            }
                        }
                    }
                    .contentShape(Capsule())
            }
        }
        .buttonStyle(.plain)
    }

    private var todoSyncStatusButton: some View {
        let isConnected = systemEvents.isRemindersAuthorized && systemEvents.syncTodosToReminders
        let statusColor = isConnected ? theme.positive : theme.accent
        return Button(action: {
            if isConnected {
                store.triggerAppleSyncNow()
            } else {
                Task {
                    let granted = systemEvents.isRemindersAuthorized
                        ? true
                        : await systemEvents.requestRemindersAccess()
                    if granted {
                        systemEvents.syncTodosToReminders = true
                        store.triggerAppleSyncNow()
                    } else {
                        store.preferredSettingsTabRaw = "日历与节假日"
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                            store.isPreferencesSheetPresented = true
                        }
                    }
                }
            }
        }) {
            HStack(spacing: 5) {
                Circle()
                    .fill(statusColor)
                    .frame(width: 5.5, height: 5.5)
                Image(systemName: "arrow.triangle.2.circlepath")
                    .font(.system(size: isCompact ? 9 : 10, weight: .semibold))
                if !isConnected {
                    Text(isCompact ? "同步" : "同步")
                        .font(.system(size: isCompact ? 9.5 : 10.5, weight: .semibold))
                        .lineLimit(1)
                }
            }
            .foregroundStyle(statusColor)
            .padding(.horizontal, isCompact ? 5.5 : 7)
            .padding(.vertical, 4)
            .background(
                Capsule().fill(statusColor.opacity(store.isDarkMode ? 0.18 : 0.12))
            )
        }
        .buttonStyle(.plain)
        .help(isConnected
              ? "已连接苹果「提醒事项」（点击立即同步）"
              : "尚未连接苹果「提醒事项」，点击授权并开启待办双向同步")
    }

    private func todoModeTabButton(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        let accent = theme.accent
        let fillColor: Color = theme.usesWhiteRaisedSegment
            ? (theme.isDark ? Color(hex: "#45454B") : Color.white)
            : accent
        let fgColor: Color = theme.usesWhiteRaisedSegment ? theme.inkPrimary : theme.onAccent
        return Button(action: action) {
            Text(title)
                .font(.system(size: isCompact ? 10 : 11.5, weight: isSelected ? .semibold : .medium))
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
                .foregroundStyle(isSelected ? fgColor : theme.inkSecondary)
                .padding(.horizontal, isCompact ? 7 : 10)
                .padding(.vertical, isCompact ? 3.5 : 4.5)
                .background {
                    if isSelected {
                        Capsule()
                            .fill(fillColor)
                            .shadow(color: theme.usesWhiteRaisedSegment ? Color.black.opacity(0.08) : (theme.isFlatNoShadowCards ? .clear : accent.opacity(0.22)), radius: 2.5, x: 0, y: 1)
                            .matchedGeometryEffect(id: "todoFilterPill", in: todoFilterNamespace)
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func toolbarIconButton(systemImage: String, isActive: Bool, help: String, action: @escaping () -> Void) -> some View {
        let accent = theme.accent
        let btnSize: CGFloat = isCompact ? 22 : 28
        let isCircular = theme.usesRoundKeyButtons
        return Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: isCompact ? 10.5 : 12.5, weight: theme.style == .butterHatch ? .semibold : .medium))
                .foregroundStyle(isActive ? accent : (theme.style == .butterHatch ? theme.inkPrimary : theme.inkSecondary))
                .frame(width: btnSize, height: btnSize)
                .background {
                    if isCircular {
                        Circle().fill(isActive ? theme.accentSoft : theme.surface())
                    } else {
                        RoundedRectangle(cornerRadius: isCompact ? 6 : 8, style: .continuous)
                            .fill(isActive ? theme.accentSoft : theme.surface())
                    }
                }
                .overlay {
                    let strokeCol = isActive
                        ? accent.opacity(0.75)
                        : (theme.style == .butterHatch || theme.style == .basaltPeriod ? theme.outline : theme.hairline)
                    let strokeW: CGFloat = theme.style == .butterHatch ? 1.3 : (theme.usesGlassPanels ? 0.65 : 1.0)
                    if isCircular {
                        Circle().strokeBorder(strokeCol, lineWidth: strokeW)
                    } else {
                        RoundedRectangle(cornerRadius: isCompact ? 6 : 8, style: .continuous)
                            .strokeBorder(strokeCol, lineWidth: strokeW)
                    }
                }
                .shadow(color: theme.usesGlassPanels ? theme.shadowColor() : .clear, radius: 6, x: 0, y: 2)
                .contentShape(Rectangle())
        }
        .buttonStyle(.tactile)
        .help(help)
    }

    private var posterToolbarButton: some View {
        let hasCountdown = (store.primaryMenuBarEvent ?? store.countdowns.first) != nil
        let accent = theme.accent

        return toolbarIconButton(
            systemImage: "photo.artframe",
            isActive: isPosterEmptyPopoverPresented,
            help: hasCountdown ? "打开分享海报工坊" : "分享海报工坊（需先添加倒数日）"
        ) {
            if let target = store.primaryMenuBarEvent ?? store.countdowns.first {
                withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                    store.posterTargetEvent = target
                }
            } else {
                isPosterEmptyPopoverPresented = true
            }
        }
        .opacity(hasCountdown ? 1.0 : 0.55)
        .popover(isPresented: $isPosterEmptyPopoverPresented, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    Image(systemName: "photo.artframe")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(accent)
                    Text("暂无可生成的海报")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(theme.inkPrimary)
                }

                Text("分享海报需要基于倒数日生成，请先添加一个倒数日。")
                    .font(.system(size: 11.5))
                    .foregroundStyle(theme.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                HStack {
                    Spacer()
                    Button(action: {
                        isPosterEmptyPopoverPresented = false
                        store.prepareAddCountdown(for: store.selectedDate)
                    }) {
                        Text("添加倒数日")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(theme.onPrimaryButton)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(theme.primaryButtonFill))
                    }
                    .buttonStyle(.tactile)
                }
            }
            .padding(14)
            .frame(width: 220)
            .environment(\.appTheme, theme)
        }
    }

    // MARK: - 日程主面板（系统日历双向绑定）
    private var scheduleSection: some View {
        let accent = theme.accent
        let isUpcomingMode = store.scheduleScopeMode == .upcoming14Days
        let upcomingGroups = systemEvents.upcomingScheduleGroups(from: store.nowDate, days: 14)
        let daySchedules = systemEvents.schedules(on: store.selectedDate)

        return VStack(alignment: .leading, spacing: isCompact ? 8 : 10) {
            // 1. 顶部子工具栏（近 14 天 / 选中日期 切换 + 新建 + 日历筛选）
            HStack(spacing: 6) {
                if isUpcomingMode {
                    Button(action: {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                            store.scheduleScopeMode = .selectedDay
                        }
                    }) {
                        HStack(spacing: 5) {
                            Image(systemName: "calendar")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(accent)
                            Text("近 14 天")
                                .font(.system(size: isCompact ? 12.5 : 13.5, weight: .semibold))
                                .foregroundStyle(theme.inkPrimary)
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4.5)
                        .background(Capsule().fill(theme.pillInactive))
                    }
                    .buttonStyle(.tactile)
                    .help("点击切换为仅查看选中日期日程")
                } else {
                    HStack(spacing: 4) {
                        Button(action: { shiftSelectedDay(by: -1) }) {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(theme.inkSecondary)
                                .frame(width: 22, height: 22)
                                .background(Circle().fill(theme.pillInactive))
                        }
                        .buttonStyle(.tactile)
                        .help("前一天")

                        Button(action: {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                store.scheduleScopeMode = .upcoming14Days
                                store.selectedDate = store.nowDate
                                store.displayedMonthDate = store.nowDate
                            }
                        }) {
                            HStack(spacing: 4) {
                                Image(systemName: "calendar")
                                    .font(.system(size: 11.5, weight: .semibold))
                                Text(LunarCalendarHelper.shortMonthDayFormatter.string(from: store.selectedDate))
                                    .font(.system(size: isCompact ? 12.5 : 13.5, weight: .semibold))
                            }
                            .foregroundStyle(accent)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(theme.accentSoft))
                        }
                        .buttonStyle(.tactile)
                        .help("点击返回「近 14 天」日程视图")

                        Button(action: { shiftSelectedDay(by: 1) }) {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(theme.inkSecondary)
                                .frame(width: 22, height: 22)
                                .background(Circle().fill(theme.pillInactive))
                        }
                        .buttonStyle(.tactile)
                        .help("后一天")

                        Button(action: {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                store.scheduleScopeMode = .upcoming14Days
                                store.selectedDate = store.nowDate
                                store.displayedMonthDate = store.nowDate
                            }
                        }) {
                            Text("近 14 天")
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(theme.inkSecondary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3.5)
                                .background(Capsule().fill(theme.pillInactive))
                        }
                        .buttonStyle(.tactile)
                    }
                }

                Spacer()

                if systemEvents.isCalendarAuthorized {
                    Button(action: {
                        let targetDate = isUpcomingMode ? store.nowDate : store.selectedDate
                        store.prepareAddSchedule(for: targetDate)
                    }) {
                        Image(systemName: "plus")
                            .font(.system(size: isCompact ? 11 : 12.5, weight: .semibold))
                            .foregroundStyle(theme.inkPrimary)
                            .frame(width: isCompact ? 24 : 28, height: isCompact ? 24 : 28)
                            .background(Circle().fill(theme.surface()))
                            .overlay(Circle().strokeBorder(theme.hairline, lineWidth: 1))
                    }
                    .buttonStyle(.tactile)
                    .help("新建日程并同步到系统日历")

                    Button(action: { isScheduleFilterPopoverPresented.toggle() }) {
                        Image(systemName: "line.3.horizontal.decrease.circle")
                            .font(.system(size: isCompact ? 12 : 13.5, weight: .medium))
                            .foregroundStyle(
                                systemEvents.hiddenScheduleCalendarIds.isEmpty
                                    ? theme.inkSecondary
                                    : accent
                            )
                            .frame(width: isCompact ? 24 : 28, height: isCompact ? 24 : 28)
                            .background(Circle().fill(theme.surface()))
                            .overlay(Circle().strokeBorder(theme.hairline, lineWidth: 1))
                    }
                    .buttonStyle(.tactile)
                    .help("筛选要显示的系统日历与刷新")
                    .popover(isPresented: $isScheduleFilterPopoverPresented, arrowEdge: .bottom) {
                        scheduleCalendarFilterPopover
                            .environment(\.appTheme, theme)
                    }
                }
            }

            Rectangle()
                .fill(theme.hairline)
                .frame(height: 1)

            // 2. 主体内容区
            if !systemEvents.isCalendarAuthorized {
                VStack(spacing: 12) {
                    Image(systemName: "calendar.badge.clock")
                        .font(.system(size: 28, weight: .medium))
                        .foregroundStyle(accent)

                    Text("连接苹果「日历」双向同步")
                        .font(theme.titleFont(size: 14, weight: .semibold))
                        .foregroundStyle(theme.inkPrimary)

                    Text("授权后可自动读取 iCloud / 系统日历中的日程安排；在本软件新建或修改日程也会实时同步写入系统日历。")
                        .font(.system(size: 11.5))
                        .foregroundStyle(theme.inkSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack(spacing: 8) {
                        Button("授权连接日历") {
                            Task {
                                _ = await systemEvents.requestCalendarAccess()
                            }
                        }
                        .buttonStyle(.tactile)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(theme.onPrimaryButton)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(theme.primaryButtonFill))

                        Button("系统隐私设置") {
                            systemEvents.openSystemPrivacySettings(for: .event)
                        }
                        .buttonStyle(.tactile)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(theme.inkPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(theme.pillInactive))
                    }
                }
                .padding(18)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .themedCard(cornerRadius: 16)
            } else if isUpcomingMode {
                if upcomingGroups.isEmpty {
                    scheduleEmptyStateView(
                        message: "近 14 天暂无系统日程",
                        targetDate: store.nowDate,
                        accent: accent
                    )
                } else {
                    ScrollView(.vertical, showsIndicators: false) {
                        LazyVStack(alignment: .leading, spacing: isCompact ? 12 : 14) {
                            ForEach(upcomingGroups, id: \.date) { group in
                                VStack(alignment: .leading, spacing: isCompact ? 6 : 8) {
                                    Text(scheduleSectionHeaderTitle(for: group.date))
                                        .font(.system(size: isCompact ? 12 : 12.5, weight: .medium))
                                        .foregroundStyle(theme.inkSecondary)
                                        .padding(.horizontal, 2)

                                    VStack(spacing: isCompact ? 6 : 8) {
                                        ForEach(group.items) { item in
                                            ScheduleEventRow(
                                                item: item,
                                                referenceDay: group.date,
                                                isDarkMode: store.isDarkMode,
                                                isCompact: isCompact,
                                                onTap: {
                                                    withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                                        store.editingScheduleDraft = CalendarScheduleDraft.fromItem(item)
                                                    }
                                                },
                                                onDelete: item.isEditable ? {
                                                    try? systemEvents.deleteSchedule(item: item, span: .thisEvent)
                                                } : nil
                                            )
                                        }
                                    }
                                }
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }
            } else {
                HStack {
                    Text("日程")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(theme.inkSecondary)

                    Text("· \(daySchedules.count) 项")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(theme.inkMuted)

                    Spacer()

                    if let err = systemEvents.lastSyncError {
                        Text(err)
                            .font(.system(size: 10))
                            .foregroundStyle(theme.destructive)
                            .lineLimit(1)
                    } else {
                        Text("已双向同步")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(theme.positive)
                    }
                }

                if daySchedules.isEmpty {
                    scheduleEmptyStateView(
                        message: "当日暂无系统日程",
                        targetDate: store.selectedDate,
                        accent: accent
                    )
                } else {
                    ScrollView(.vertical, showsIndicators: false) {
                        LazyVStack(spacing: isCompact ? 6 : 8) {
                            ForEach(daySchedules) { item in
                                ScheduleEventRow(
                                    item: item,
                                    referenceDay: store.selectedDate,
                                    isDarkMode: store.isDarkMode,
                                    isCompact: isCompact,
                                    onTap: {
                                        withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                            store.editingScheduleDraft = CalendarScheduleDraft.fromItem(item)
                                        }
                                    },
                                    onDelete: item.isEditable ? {
                                        try? systemEvents.deleteSchedule(item: item, span: .thisEvent)
                                    } : nil
                                )
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }
            }
        }
    }

    private func scheduleEmptyStateView(message: String, targetDate: Date, accent: Color) -> some View {
        VStack(spacing: 10) {
            Image(systemName: "calendar")
                .font(.system(size: 24))
                .foregroundStyle(theme.inkMuted)

            Text(message)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(theme.inkSecondary)

            Button(action: {
                store.prepareAddSchedule(for: targetDate)
            }) {
                HStack(spacing: 4) {
                    Image(systemName: "plus")
                        .font(.system(size: 10, weight: .bold))
                    Text("新建日程")
                        .font(.system(size: 11.5, weight: .semibold))
                }
                .foregroundStyle(theme.onPrimaryButton)
                .padding(.horizontal, 13)
                .padding(.vertical, 6)
                .background(Capsule().fill(theme.primaryButtonFill))
            }
            .buttonStyle(.tactile)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.vertical, 24)
    }

    private func scheduleSectionHeaderTitle(for date: Date) -> String {
        let cal = Calendar.current
        let today = cal.startOfDay(for: store.nowDate)
        let target = cal.startOfDay(for: date)
        let offset = cal.dateComponents([.day], from: today, to: target).day ?? 0
        let base = LunarCalendarHelper.monthDayWeekdayFormatter.string(from: date)
        switch offset {
        case 0: return "今天 · \(base)"
        case 1: return "明天 · \(base)"
        case 2: return "后天 · \(base)"
        default: return base
        }
    }

    private var scheduleCalendarFilterPopover: some View {
        let accent = theme.accent
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("系统日历显示筛选")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(theme.inkPrimary)
                Spacer()
                Button("刷新") {
                    systemEvents.refreshContainers()
                    systemEvents.fetchSchedules(around: store.displayedMonthDate)
                }
                .buttonStyle(.plain)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(accent)
            }

            Rectangle()
                .fill(theme.hairline)
                .frame(height: 1)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(systemEvents.allEventCalendars) { cal in
                        let isVisible = !systemEvents.hiddenScheduleCalendarIds.contains(cal.id)
                        Button(action: {
                            systemEvents.toggleScheduleCalendarVisibility(cal.id)
                        }) {
                            HStack(spacing: 8) {
                                Circle()
                                    .fill(Color(hex: cal.colorHex))
                                    .frame(width: 8, height: 8)

                                VStack(alignment: .leading, spacing: 1) {
                                    Text(cal.title)
                                        .font(.system(size: 11.5, weight: .medium))
                                        .foregroundStyle(theme.inkPrimary)
                                        .lineLimit(1)
                                    Text(cal.allowsModifications ? cal.sourceTitle : "\(cal.sourceTitle) · 只读")
                                        .font(.system(size: 9.5))
                                        .foregroundStyle(theme.inkSecondary)
                                        .lineLimit(1)
                                }

                                Spacer()

                                Image(systemName: isVisible ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 13))
                                    .foregroundStyle(isVisible ? accent : theme.inkMuted)
                            }
                            .padding(.vertical, 3)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .frame(maxHeight: 220)
        }
        .padding(14)
        .frame(width: 240)
        .background(theme.canvas)
    }

    // MARK: - 倒数日主面板（横向二级分类栏 + 智能添加框 + 卡片列表）
    private var countdownSection: some View {
        let accent = theme.accent
        return VStack(spacing: isCompact ? 8 : 11) {
            // 1. 二级分类标签独占一整行，常规宽度全量展示绝不裁切
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: theme.usesSquiggleIndicator ? (isCompact ? 9 : 12) : (isCompact ? 3.5 : 4.5)) {
                    ForEach(EventCategory.allCases) { category in
                        let active = store.selectedCategory == category
                        Button(action: {
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) {
                                store.selectedCategory = category
                            }
                        }) {
                            if theme.usesSquiggleIndicator {
                                VStack(spacing: 2.5) {
                                    Text(category.rawValue)
                                        .font(.system(size: isCompact ? 11.5 : 12.5, weight: active ? .bold : .regular, design: .serif))
                                        .lineLimit(1)
                                        .fixedSize(horizontal: true, vertical: false)
                                        .foregroundStyle(active ? theme.inkPrimary : theme.inkSecondary)
                                    if active {
                                        SquiggleLine(amplitude: 1.3, wavelength: 7)
                                            .stroke(theme.inkPrimary, style: StrokeStyle(lineWidth: 1.25, lineCap: .round))
                                            .frame(width: max(CGFloat(category.rawValue.count) * 10, 18), height: 3.5)
                                            .matchedGeometryEffect(id: "categoryFilterSquiggle", in: categoryFilterNamespace)
                                    } else {
                                        Color.clear.frame(height: 3.5)
                                    }
                                }
                                .padding(.vertical, 2)
                            } else {
                                Text(category.rawValue)
                                    .font(.system(size: isCompact ? 10.5 : 11, weight: active ? .semibold : .medium))
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)
                                    .foregroundStyle(
                                        active
                                            ? (theme.usesWhiteRaisedSegment ? theme.inkPrimary : (theme.style == .basaltPeriod ? theme.inkPrimary : theme.onAccent))
                                            : theme.inkSecondary
                                    )
                                    .padding(.horizontal, isCompact ? 7 : 8.5)
                                    .padding(.vertical, isCompact ? 3.5 : 4.5)
                                    .background {
                                        if active {
                                            if theme.usesWhiteRaisedSegment {
                                                Capsule()
                                                    .fill(theme.isDark ? Color(hex: "#45454B") : Color.white)
                                                    .shadow(color: Color.black.opacity(theme.isDark ? 0.22 : 0.08), radius: 2, x: 0, y: 1)
                                                    .matchedGeometryEffect(id: "categoryFilterPill", in: categoryFilterNamespace)
                                            } else if theme.style == .basaltPeriod {
                                                Capsule()
                                                    .fill(theme.surface())
                                                    .capsuleBorder(theme.inkPrimary, lineWidth: 1.1)
                                                    .matchedGeometryEffect(id: "categoryFilterPill", in: categoryFilterNamespace)
                                            } else {
                                                Capsule()
                                                    .fill(accent)
                                                    .matchedGeometryEffect(id: "categoryFilterPill", in: categoryFilterNamespace)
                                            }
                                        } else {
                                            Capsule()
                                                .fill(theme.style == .basaltPeriod ? .clear : theme.pillInactive)
                                        }
                                    }
                            }
                        }
                        .buttonStyle(.tactile)
                    }
                }
                .padding(.horizontal, 1)
            }
            .padding(.bottom, 1)

            // 2. 「+ 添加倒数日」入口卡片（收敛主按钮权重：仅保留底部「开始」为主实心胶囊）
            Button(action: {
                store.addCountdownPreloadedDate = store.selectedDate
                store.selectedDetailEventId = nil
                withAnimation(.spring(response: 0.32, dampingFraction: 0.85)) {
                    store.isAddCountdownViewActive = true
                }
            }) {
                if theme.style == .butterHatch {
                    HStack(spacing: 8) {
                        Image(systemName: "plus")
                            .font(.system(size: isCompact ? 10 : 11.5, weight: .bold))
                            .foregroundStyle(theme.inkPrimary)
                        Text("添加倒数日")
                            .font(theme.titleFont(size: isCompact ? 13 : 14, weight: .bold))
                            .foregroundStyle(theme.inkPrimary)
                        Spacer()
                        Text("自定义 · 公农历")
                            .font(theme.asideFont(size: isCompact ? 10 : 11))
                            .foregroundStyle(theme.inkSecondary)
                    }
                    .padding(.horizontal, isCompact ? 14 : 18)
                    .padding(.vertical, isCompact ? 8.5 : 10)
                    .background(Capsule(style: .circular).fill(theme.surface()))
                    .overlay(Capsule(style: .circular).inset(by: 0.75).stroke(theme.outline, lineWidth: 1.3))
                    .padding(1.5)
                } else {
                    HStack(spacing: isCompact ? 8 : 10) {
                        ZStack {
                            Circle()
                                .fill(theme.style == .basaltPeriod ? theme.pillInactive : (theme.usesGlassPanels ? theme.accentSoft : theme.primaryButtonFill))
                                .frame(width: isCompact ? 20 : 24, height: isCompact ? 20 : 24)

                            Image(systemName: "plus")
                                .font(.system(size: isCompact ? 9.5 : 11, weight: .bold))
                                .foregroundStyle(theme.style == .basaltPeriod ? theme.inkPrimary : (theme.usesGlassPanels ? theme.accent : theme.onPrimaryButton))
                        }

                        Text("添加倒数日...")
                            .font(theme.titleFont(size: isCompact ? 12.5 : 13.5, weight: .semibold))
                            .foregroundStyle(theme.inkPrimary)

                        Spacer()

                        Text("自定义 · 公农历")
                            .font(.system(size: isCompact ? 10 : 11))
                            .foregroundStyle(theme.inkSecondary)

                        Image(systemName: "chevron.right")
                            .font(.system(size: isCompact ? 9.5 : 10.5, weight: .bold))
                            .foregroundStyle(theme.inkMuted)
                    }
                    .padding(.horizontal, isCompact ? 10 : 13)
                    .padding(.vertical, isCompact ? 8 : 10)
                    .themedCard(cornerRadius: isCompact ? theme.compactCardRadius : theme.cardRadius)
                    .editorialSpotlight(isDark: store.isDarkMode, cornerRadius: isCompact ? theme.compactCardRadius : theme.cardRadius)
                }
            }
            .buttonStyle(.tactile(scale: 0.985))

            // 3. 搜索过滤 + 仅工作日 + 多维排序工具条
            HStack(spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(theme.inkSecondary)

                    TextField("搜索倒数日...", text: $store.countdownSearchText)
                        .textFieldStyle(.plain)
                        .font(.system(size: isCompact ? 11 : 11.5))

                    if !store.countdownSearchText.isEmpty {
                        Button(action: { store.countdownSearchText = "" }) {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 10))
                                .foregroundStyle(theme.inkSecondary)
                        }
                        .buttonStyle(.tactile)
                    }
                }
                .padding(.horizontal, isCompact ? 8 : 10)
                .padding(.vertical, isCompact ? 5 : 6)
                .background(
                    RoundedRectangle(cornerRadius: isCompact ? 9 : 11, style: .continuous)
                        .fill(theme.surface())
                )
                .overlay(
                    RoundedRectangle(cornerRadius: isCompact ? 9 : 11, style: .continuous)
                        .strokeBorder(theme.hairline, lineWidth: 1)
                )

                // 自然日 / 仅工作日 切换（低调克制，不抢主按钮层级）
                Button(action: {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                        store.showWorkdaysOnly.toggle()
                    }
                }) {
                    HStack(spacing: 3) {
                        Image(systemName: store.showWorkdaysOnly ? "briefcase.fill" : "calendar")
                            .font(.system(size: isCompact ? 9 : 10))
                        Text(store.showWorkdaysOnly ? "工作日" : "自然日")
                            .font(.system(size: isCompact ? 10 : 10.5, weight: .semibold))
                            .lineLimit(1)
                    }
                    .padding(.horizontal, isCompact ? 7 : 8.5)
                    .padding(.vertical, isCompact ? 5 : 6)
                    .background(
                        RoundedRectangle(cornerRadius: isCompact ? 9 : 11, style: .continuous)
                            .fill(store.showWorkdaysOnly ? (theme.style == .editorialPaper ? accent : (theme.style == .butterHatch ? theme.surface() : theme.pillInactive)) : theme.surface())
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: isCompact ? 9 : 11, style: .continuous)
                            .strokeBorder(store.showWorkdaysOnly ? (theme.style == .editorialPaper ? accent : (theme.style == .butterHatch ? theme.outline : theme.inkSecondary.opacity(0.4))) : theme.hairline, lineWidth: theme.style == .butterHatch && store.showWorkdaysOnly ? 1.2 : 1)
                    )
                    .foregroundStyle(store.showWorkdaysOnly ? (theme.style == .editorialPaper ? theme.onAccent : (theme.style == .native ? theme.inkPrimary : theme.inkPrimary)) : theme.inkSecondary)
                }
                .buttonStyle(.tactile)
                .fixedSize()
                .help("点击切换：按自然日计算 / 仅算工作日")

                Menu {
                    ForEach(CountdownSortOption.allCases) { opt in
                        Button(action: {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                                store.countdownSortOption = opt
                            }
                        }) {
                            HStack {
                                Label(opt.rawValue, systemImage: opt.icon)
                                if store.countdownSortOption == opt {
                                    Spacer()
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: store.countdownSortOption.icon)
                            .font(.system(size: isCompact ? 9.5 : 10))
                        Text(isCompact ? "排序" : store.countdownSortOption.rawValue)
                            .font(.system(size: isCompact ? 10 : 10.5, weight: .semibold))
                    }
                    .padding(.horizontal, isCompact ? 7 : 8.5)
                    .padding(.vertical, isCompact ? 5 : 6)
                    .background(
                        RoundedRectangle(cornerRadius: isCompact ? 9 : 11, style: .continuous)
                            .fill(theme.surface())
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: isCompact ? 9 : 11, style: .continuous)
                            .strokeBorder(theme.hairline, lineWidth: 1)
                    )
                    .foregroundStyle(theme.inkSecondary)
                }
                .menuStyle(.borderlessButton)
                .tint(theme.inkSecondary)
                .fixedSize()
            }

            // 倒数日卡片滚动列表（含各风格专属空状态卡片）
            ScrollView(.vertical, showsIndicators: false) {
                if store.filteredCountdowns.isEmpty {
                    countdownEmptyStateView
                        .padding(.top, 12)
                } else {
                    LazyVStack(spacing: theme.usesPlainListRows ? 4 : (isCompact ? AppThemeTokens.Spacing.sm : AppThemeTokens.Spacing.md)) {
                        ForEach(store.filteredCountdowns) { event in
                            let isHeroCard = store.countdownSearchText.isEmpty && event.id == store.filteredCountdowns.first?.id
                            CountdownCardRow(
                                event: event,
                                nowDate: store.nowDate,
                                showWorkdaysOnly: store.showWorkdaysOnly,
                                isDarkMode: store.isDarkMode,
                                isPrimary: store.primaryMenuBarEvent?.id == event.id,
                                isCompact: isCompact,
                                isHero: isHeroCard,
                                onSelect: {
                                    store.focusAndPulse(on: event)
                                    withAnimation(.spring(response: 0.32, dampingFraction: 0.85)) {
                                        store.selectedDetailEventId = event.id
                                    }
                                },
                                onOpenPoster: {
                                    store.posterTargetEvent = event
                                },
                                onEdit: {
                                    store.editingEvent = event
                                },
                                onTogglePin: {
                                    store.togglePin(event)
                                },
                                onSetPrimary: {
                                    store.setPrimaryMenuBarEvent(event)
                                },
                                onMoveUp: {
                                    store.moveCountdownUp(event)
                                },
                                onMoveDown: {
                                    store.moveCountdownDown(event)
                                },
                                onMoveToTop: {
                                    store.moveCountdownToTop(event)
                                },
                                onDelete: {
                                    store.deleteCountdown(event)
                                }
                            )
                            .onDrag {
                                store.draggingCountdownId = event.id
                                return NSItemProvider(object: event.id.uuidString as NSString)
                            }
                            .onDrop(of: ["public.utf8-plain-text", "public.plain-text", "public.text"], delegate: CountdownCardDropDelegate(item: event, store: store))
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }

    @ViewBuilder
    private var countdownEmptyStateView: some View {
        let message = store.countdownSearchText.isEmpty ? "当前分类暂无倒数日" : "未找到匹配「\(store.countdownSearchText)」的倒数日"
        switch theme.style {
        case .basaltPeriod:
            // 玄武岩单黑卡 CTA（句号标题 + 纯白反差胶囊）
            VStack(spacing: 14) {
                BasaltSlabEmblem(iconName: "hourglass", size: 46)
                VStack(spacing: 4) {
                    Text("倒数日")
                        .font(theme.eyebrowFont(size: 9.5, weight: .semibold))
                        .tracking(2.6)
                        .foregroundStyle(Color.white.opacity(0.55)) // fixed-dark-surface
                    Text(store.countdownSearchText.isEmpty ? "暂无倒数日." : "未找到结果.")
                        .font(theme.titleFont(size: 20, weight: .bold))
                        .foregroundStyle(.white) // fixed-dark-surface
                }
                Button(action: {
                    store.addCountdownPreloadedDate = store.selectedDate
                    store.selectedDetailEventId = nil
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.85)) {
                        store.isAddCountdownViewActive = true
                    }
                }) {
                    Text("新建倒数日")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color(hex: "#161718"))
                        .padding(.horizontal, 18)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(Color(hex: "#F6F6F6")))
                }
                .buttonStyle(.tactile)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 32)
            .padding(.horizontal, 18)
            .background(
                RoundedRectangle(cornerRadius: theme.heroCardRadius, style: .continuous)
                    .fill(LinearGradient(colors: theme.heroSlabGradient, startPoint: .topTrailing, endPoint: .bottomLeading))
                    .overlay(
                        RoundedRectangle(cornerRadius: theme.heroCardRadius, style: .continuous)
                            .strokeBorder(store.isDarkMode ? Color(hex: "#36383A") : .clear, lineWidth: 1)
                    )
            )
            .shadow(color: Color.black.opacity(0.10), radius: 12, x: 0, y: 6)

        case .butterHatch:
            // Butter Hatch 轻微倾斜贴纸便签 + 燕尾书签 + 3:4 画牌
            VStack(spacing: 12) {
                ButterPicturePlate(
                    iconName: "bookmark",
                    plateColor: Color(hex: "#97A59A"),
                    isDark: store.isDarkMode,
                    width: 44,
                    height: 56,
                    isTilted: true
                )
                Text(message)
                    .font(theme.titleFont(size: 14, weight: .bold))
                    .foregroundStyle(theme.inkPrimary)
                SquiggleLine(amplitude: 1.5, wavelength: 9)
                    .stroke(theme.inkPrimary.opacity(0.75), style: StrokeStyle(lineWidth: 1.3, lineCap: .round))
                    .frame(width: 68, height: 5)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 28)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(theme.surface())
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(theme.hairline, lineWidth: 0.9))
                    .shadow(color: theme.shadowColor(), radius: 10, x: 0, y: 5)
            )
            .overlay(alignment: .topTrailing) {
                BookmarkRibbonBadge(isDark: store.isDarkMode)
                    .offset(x: -18, y: -6)
            }
            .rotationEffect(.degrees(-1.2))
            .padding(.horizontal, 6)
            .padding(.top, 8)

        case .native:
            VStack(spacing: 8) {
                Image(systemName: "hourglass")
                    .font(.system(size: 24, weight: .regular))
                    .foregroundStyle(theme.inkSecondary)
                Text(message)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(theme.inkSecondary)
            }
            .frame(maxWidth: .infinity, minHeight: 140)
            .padding(.vertical, 24)
            .themedCard(cornerRadius: theme.heroCardRadius)

        case .editorialPaper:
            VStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 24))
                    .foregroundStyle(theme.inkMuted)
                Text(message)
                    .font(.system(size: 12))
                    .foregroundStyle(theme.inkSecondary)
            }
            .frame(maxWidth: .infinity, minHeight: 120)
            .padding(.vertical, 24)
        }
    }

    // MARK: - 待办清单面板 (含三态筛选、全日期选择器、自然语言录入、逾期顺延与丝滑动画)
    private var todoSection: some View {
        let stats = store.todoCompletionStats
        let pct = Int(stats.ratio * 100)
        let activeItems = store.activeFilteredTodos
        let completedItems = store.completedFilteredTodos

        return VStack(spacing: isCompact ? 8 : 10) {
            // 1. 待办视图切换（今日 | 选中日期 | 全部）与作用域完成率统计
            HStack(spacing: 6) {
                HStack(spacing: 2) {
                    todoModeTabButton(title: "今日", isSelected: store.todoFilterMode == .today) {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                            store.todoFilterMode = .today
                            store.todoDraftDate = store.nowDate
                        }
                    }

                    todoModeTabButton(title: "所选", isSelected: store.todoFilterMode == .selectedDay) {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                            store.todoFilterMode = .selectedDay
                            store.todoDraftDate = store.selectedDate
                        }
                    }

                    todoModeTabButton(title: "全部", isSelected: store.todoFilterMode == .all) {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                            store.todoFilterMode = .all
                        }
                    }
                }
                .padding(3)
                .background(
                    Capsule().fill(theme.pillInactive)
                )
                .capsuleBorder(theme.hairline, lineWidth: 0.8)

                Spacer(minLength: 2)

                // 完成率微胶囊
                HStack(spacing: 4) {
                    Circle()
                        .stroke(theme.pillInactive, lineWidth: 2)
                        .frame(width: 12, height: 12)
                        .overlay(
                            Circle()
                                .trim(from: 0, to: CGFloat(stats.ratio))
                                .stroke(theme.positive, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                                .animation(.spring(response: 0.4, dampingFraction: 0.82), value: stats.ratio)
                        )

                    Text(stats.total == 0 ? "0/0" : "\(stats.completed)/\(stats.total) · \(pct)%")
                        .font(.system(size: isCompact ? 10 : 11, weight: .semibold))
                        .foregroundStyle(theme.inkSecondary)
                        .contentTransition(.numericText())
                        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: stats.completed)
                        .lineLimit(1)
                }
                .padding(.horizontal, isCompact ? 6 : 8)
                .padding(.vertical, 4)
                .background(
                    Capsule().fill(theme.surface())
                )
                .capsuleBorder(theme.hairline, lineWidth: 0.8)
                .help("当前视图完成进度：\(stats.completed)/\(stats.total)（\(pct)%）")

                todoSyncStatusButton
            }

            // 1.5「选中日期」专属任意日期导航条
            if store.todoFilterMode == .selectedDay {
                let accent = theme.accent
                HStack(spacing: 6) {
                    Button(action: { shiftSelectedDay(by: -1) }) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(theme.inkSecondary)
                            .frame(width: 22, height: 22)
                            .background(Circle().fill(theme.pillInactive))
                    }
                    .buttonStyle(.tactile)
                    .help("查看前一天")

                    Button(action: { isSelectedDatePopoverPresented = true }) {
                        HStack(spacing: 4) {
                            Image(systemName: "calendar")
                                .font(.system(size: 10, weight: .semibold))
                            Text(LunarCalendarHelper.monthDayWeekdayFormatter.string(from: store.selectedDate))
                                .font(.system(size: 11, weight: .semibold))
                            Image(systemName: "chevron.down")
                                .font(.system(size: 8.5, weight: .bold))
                                .opacity(0.65)
                        }
                        .foregroundStyle(accent)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(theme.accentSoft))
                    }
                    .buttonStyle(.tactile)
                    .popover(isPresented: $isSelectedDatePopoverPresented, arrowEdge: .bottom) {
                        TodoSelectedDatePopover(
                            selectedDate: Binding(
                                get: { store.selectedDate },
                                set: { newDate in
                                    withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                        store.selectedDate = newDate
                                        store.displayedMonthDate = newDate
                                        store.todoDraftDate = newDate
                                    }
                                }
                            ),
                            referenceDate: store.nowDate,
                            isDarkMode: store.isDarkMode,
                            onDone: { isSelectedDatePopoverPresented = false }
                        )
                        .environment(\.appTheme, theme)
                    }
                    .help("点击选择任意日期查看待办")

                    Button(action: { shiftSelectedDay(by: 1) }) {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(theme.inkSecondary)
                            .frame(width: 22, height: 22)
                            .background(Circle().fill(theme.pillInactive))
                    }
                    .buttonStyle(.tactile)
                    .help("查看后一天")

                    Spacer()

                    if !Calendar.current.isDate(store.selectedDate, inSameDayAs: store.nowDate) {
                        Button(action: {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                store.selectedDate = store.nowDate
                                store.displayedMonthDate = store.nowDate
                                store.todoDraftDate = store.nowDate
                            }
                        }) {
                            Text("回今天")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(theme.inkSecondary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3.5)
                                .background(Capsule().fill(theme.pillInactive))
                        }
                        .buttonStyle(.tactile)
                        .transition(.opacity.combined(with: .scale(scale: 0.92)))
                    }
                }
                .padding(.horizontal, 2)
                .transition(.asymmetric(
                    insertion: .move(edge: .top).combined(with: .opacity),
                    removal: .opacity
                ))
            }

            // 2. 新建待办录入框
            let accent = theme.accent
            HStack(spacing: 6) {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: isCompact ? 14 : 15))
                    .foregroundStyle(Color(hex: newTodoPriority.colorHex))

                TextField(
                    isCompact ? "添加待办，如 !高 明早9点" : "添加待办，如 !高 明早9点 开会",
                    text: $newTodoTitle
                )
                .textFieldStyle(.plain)
                .font(.system(size: isCompact ? 11.5 : 12))
                .focused($isTodoInputFocused)
                .onSubmit {
                    submitQuickTodo()
                }

                Button(action: {
                    isDraftDatePopoverPresented = true
                }) {
                    HStack(spacing: 3) {
                        Image(systemName: draftHasSpecificTime ? "bell.badge" : "calendar")
                            .font(.system(size: 9.5, weight: .semibold))
                        Text(draftDatePillLabel)
                            .font(.system(size: 10.5, weight: .semibold))
                            .lineLimit(1)
                    }
                    .foregroundStyle(theme.style == .butterHatch ? theme.inkPrimary : accent)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3.5)
                    .background(Capsule().fill(theme.style == .butterHatch ? theme.pillInactive : theme.accentSoft))
                }
                .buttonStyle(.plain)
                .fixedSize()
                .popover(isPresented: $isDraftDatePopoverPresented, arrowEdge: .bottom) {
                    TodoDraftDateTimePopover(
                        date: $store.todoDraftDate,
                        hasSpecificTime: $draftHasSpecificTime,
                        timeValue: $draftTimeValue,
                        referenceDate: store.nowDate,
                        calendarSelectedDate: store.selectedDate,
                        isDarkMode: store.isDarkMode,
                        onDone: {
                            isDraftDatePopoverPresented = false
                            isTodoInputFocused = true
                        }
                    )
                    .environment(\.appTheme, theme)
                }
                .help("点击选择任意日期与提醒时间")

                Menu {
                    ForEach(TodoPriority.allCases) { pri in
                        Button(action: { newTodoPriority = pri }) {
                            HStack {
                                Text(pri.rawValue)
                                if newTodoPriority == pri {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 3) {
                        Circle()
                            .fill(Color(hex: newTodoPriority.colorHex))
                            .frame(width: 6, height: 6)
                        Text(newTodoPriority.shortLabel)
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundStyle(Color(hex: newTodoPriority.colorHex))
                        Image(systemName: "chevron.down")
                            .font(.system(size: 7, weight: .bold))
                            .foregroundStyle(Color(hex: newTodoPriority.colorHex).opacity(0.75))
                    }
                    .padding(.horizontal, 6.5)
                    .padding(.vertical, 3.5)
                    .background(Capsule().fill(Color(hex: newTodoPriority.colorHex).opacity(0.14)))
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .help("设置默认优先级（也可输入 !高 / !中）")
            }
            .padding(.horizontal, isCompact ? 9 : 11)
            .padding(.vertical, isCompact ? 6.5 : 8.5)
            .background(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(theme.surface())
            )
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .strokeBorder(
                        isTodoInputFocused ? accent.opacity(0.65) : theme.hairline,
                        lineWidth: 1
                    )
                    .animation(.easeInOut(duration: 0.16), value: isTodoInputFocused)
            )

            // 3. 逾期待办快捷顺延横幅
            if store.overdueVisibleTodosCount > 0 {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 10.5))
                        .foregroundStyle(theme.destructive)
                    Text("有 \(store.overdueVisibleTodosCount) 项待办已逾期")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(theme.destructive)
                        .contentTransition(.numericText())

                    Spacer()

                    Button(action: {
                        store.rescheduleAllOverdueToToday()
                    }) {
                        Text("全部顺延到今天")
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundStyle(theme.onDestructive)
                            .padding(.horizontal, 8.5)
                            .padding(.vertical, 3.5)
                            .background(Capsule().fill(theme.destructive))
                    }
                    .buttonStyle(.tactile)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6.5)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(theme.destructiveSoft)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(theme.destructive.opacity(0.28), lineWidth: 1)
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .top).combined(with: .opacity),
                    removal: .opacity.combined(with: .scale(scale: 0.96))
                ))
            }

            // 4. 待办卡片列表
            if activeItems.isEmpty && completedItems.isEmpty {
                VStack(spacing: 10) {
                    Spacer(minLength: 18)
                    Image(systemName: "checklist")
                        .font(.system(size: isCompact ? 26 : 32, weight: .light))
                        .foregroundStyle(accent.opacity(0.55))

                    VStack(spacing: 4) {
                        Text(todoEmptyTitle)
                            .font(theme.titleFont(size: isCompact ? 13 : 14.5, weight: .semibold))
                            .foregroundStyle(theme.inkPrimary)
                        Text("点击日期胶囊可选择任意一天，或输入「!高 下周五 14:30」")
                            .font(.system(size: 10.5))
                            .foregroundStyle(theme.inkSecondary)
                            .multilineTextAlignment(.center)
                    }

                    Button(action: {
                        isTodoInputFocused = true
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: "plus")
                                .font(.system(size: 10, weight: .bold))
                            Text("新建一条待办")
                                .font(.system(size: 11, weight: .semibold))
                        }
                        .foregroundStyle(theme.onAccent)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(accent))
                    }
                    .buttonStyle(.tactile)
                    Spacer(minLength: 18)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.horizontal, 12)
                .transition(.opacity.combined(with: .scale(scale: 0.98)))
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: isCompact ? 6.5 : 8) {
                        ForEach(activeItems) { item in
                            TodoCardRow(
                                item: item,
                                referenceDate: store.nowDate,
                                isDarkMode: store.isDarkMode,
                                isCompact: isCompact,
                                isFocusing: store.linkedFocusTodoId == item.id,
                                onToggle: { store.toggleTodo(item) },
                                onFocusCalendar: { store.focusCalendarOnTodo(item) },
                                onEdit: {
                                    withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                        store.editingTodo = item
                                    }
                                },
                                onStartFocus: {
                                    store.startFocus(for: item)
                                    withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                                        store.mainTab = .focusTimer
                                    }
                                },
                                onReschedule: { newDate in
                                    store.rescheduleTodo(item, to: newDate)
                                },
                                onDelete: { store.deleteTodo(item) }
                            )
                            .transition(.asymmetric(
                                insertion: .opacity.combined(with: .move(edge: .top)),
                                removal: .opacity.combined(with: .scale(scale: 0.95))
                            ))
                        }

                        if !completedItems.isEmpty {
                            HStack(spacing: 6) {
                                Button(action: {
                                    withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                                        isCompletedTodosExpanded.toggle()
                                    }
                                }) {
                                    HStack(spacing: 4) {
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 9.5, weight: .bold))
                                            .rotationEffect(.degrees(isCompletedTodosExpanded ? 90 : 0))
                                        Text("已完成 (\(completedItems.count))")
                                            .font(.system(size: 11, weight: .semibold))
                                            .contentTransition(.numericText())
                                    }
                                    .foregroundStyle(theme.inkSecondary)
                                }
                                .buttonStyle(.tactile)

                                Spacer()

                                Button(action: {
                                    store.clearCompletedTodos()
                                }) {
                                    Text("清空已完成")
                                        .font(.system(size: 10.5, weight: .medium))
                                        .foregroundStyle(theme.inkSecondary)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(Capsule().fill(theme.pillInactive))
                                }
                                .buttonStyle(.tactile)
                            }
                            .padding(.top, activeItems.isEmpty ? 2 : 8)
                            .padding(.horizontal, 4)

                            if isCompletedTodosExpanded {
                                VStack(spacing: isCompact ? 6.5 : 8) {
                                    ForEach(completedItems) { item in
                                        TodoCardRow(
                                            item: item,
                                            referenceDate: store.nowDate,
                                            isDarkMode: store.isDarkMode,
                                            isCompact: isCompact,
                                            isFocusing: store.linkedFocusTodoId == item.id,
                                            onToggle: { store.toggleTodo(item) },
                                            onFocusCalendar: { store.focusCalendarOnTodo(item) },
                                            onEdit: {
                                    withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                        store.editingTodo = item
                                    }
                                },
                                            onStartFocus: {
                                                store.startFocus(for: item)
                                                withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                                                    store.mainTab = .focusTimer
                                                }
                                            },
                                            onReschedule: { newDate in
                                                store.rescheduleTodo(item, to: newDate)
                                            },
                                            onDelete: { store.deleteTodo(item) }
                                        )
                                        .transition(.asymmetric(
                                            insertion: .opacity.combined(with: .move(edge: .top)),
                                            removal: .opacity.combined(with: .scale(scale: 0.95))
                                        ))
                                    }
                                }
                                .transition(.opacity.combined(with: .move(edge: .top)))
                            }
                        }
                    }
                    .padding(.vertical, 2)
                    .animation(.spring(response: 0.34, dampingFraction: 0.85), value: activeItems.map(\.id))
                    .animation(.spring(response: 0.34, dampingFraction: 0.85), value: completedItems.map(\.id))
                    .animation(.spring(response: 0.3, dampingFraction: 0.85), value: isCompletedTodosExpanded)
                }
            }
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.85), value: store.todoFilterMode)
        .animation(.spring(response: 0.3, dampingFraction: 0.85), value: store.overdueVisibleTodosCount)
    }

    private var draftDateShortLabel: String {
        let cal = Calendar.current
        let today = cal.startOfDay(for: store.nowDate)
        let draft = cal.startOfDay(for: store.todoDraftDate)
        let diff = cal.dateComponents([.day], from: today, to: draft).day ?? 0
        switch diff {
        case 0: return "今天"
        case 1: return "明天"
        case 2: return "后天"
        case -1: return "昨天"
        default: return LunarCalendarHelper.shortMonthDayFormatter.string(from: store.todoDraftDate)
        }
    }

    private var draftDatePillLabel: String {
        if draftHasSpecificTime {
            let comps = Calendar.current.dateComponents([.hour, .minute], from: draftTimeValue)
            let timeStr = String(format: "%02d:%02d", comps.hour ?? 9, comps.minute ?? 0)
            return "\(draftDateShortLabel) \(timeStr)"
        }
        return draftDateShortLabel
    }

    private var todoEmptyTitle: String {
        switch store.todoFilterMode {
        case .today:
            return "今日暂无待办，轻装前行"
        case .selectedDay:
            return "\(LunarCalendarHelper.shortMonthDayFormatter.string(from: store.selectedDate)) 暂无待办"
        case .all:
            return "待办清单还是空的"
        }
    }

    private func shiftSelectedDay(by days: Int) {
        guard let next = Calendar.current.date(byAdding: .day, value: days, to: store.selectedDate) else { return }
        withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
            store.selectedDate = next
            store.displayedMonthDate = next
            store.todoDraftDate = next
        }
    }

    private func submitQuickTodo() {
        let trimmed = newTodoTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let parsed = store.parseTodoNaturalLanguageInput(
            trimmed,
            defaultDate: store.todoDraftDate,
            defaultPriority: newTodoPriority
        )
        let timeComps = Calendar.current.dateComponents([.hour, .minute], from: draftTimeValue)
        let useTime = parsed.hasSpecificTime || draftHasSpecificTime
        let hour = parsed.hasSpecificTime ? parsed.hour : (timeComps.hour ?? 9)
        let minute = parsed.hasSpecificTime ? parsed.minute : (timeComps.minute ?? 0)

        store.addTodo(
            title: parsed.title,
            priority: parsed.priority,
            scheduledDate: parsed.date,
            hasSpecificTime: useTime,
            reminderTimeHour: hour,
            reminderTimeMinute: minute,
            reminderEnabled: useTime
        )

        // 若在「今日」视图下添加了其他日期的待办，自动切换到对应日期视图确保立即可见
        if store.todoFilterMode == .today && !Calendar.current.isDate(parsed.date, inSameDayAs: store.nowDate) {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                store.selectedDate = parsed.date
                store.displayedMonthDate = parsed.date
                store.todoFilterMode = .selectedDay
            }
        }

        newTodoTitle = ""
        draftHasSpecificTime = false
    }

    // MARK: - 沉浸式专注番茄钟大面板
    private var focusTimerFullSection: some View {
        FocusTimerPanelView(
            store: store,
            isCompact: isCompact,
            showZenModeButton: true,
            showOverviewSwitch: true,
            onSwitchToOverview: {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                    store.mainTab = .countdown
                }
            }
        )
        .frame(maxHeight: .infinity)
    }

    private var focusThemeColor: Color {
        switch theme.style {
        case .editorialPaper:
            return Color(hex: store.currentPomodoroPhase.themeColorHex)
        case .butterHatch:
            return store.currentPomodoroPhase == .focus ? theme.inkPrimary : theme.positive
        case .native:
            return theme.accent
        case .basaltPeriod:
            return theme.inkPrimary
        }
    }

    // MARK: - 底部常驻微型专注条
    private var focusTimerMiniBar: some View {
        let themeColor = focusThemeColor
        let btnFill: Color = (store.currentPomodoroPhase == .focus && theme.style == .native) ? theme.primaryButtonFill : themeColor
        let btnInk: Color = {
            if store.currentPomodoroPhase == .focus && theme.style == .native { return theme.onPrimaryButton }
            if theme.style == .butterHatch || theme.style == .basaltPeriod {
                return theme.onAccent
            }
            return theme.onAccent
        }()
        let subtitleText: String = {
            if let linked = store.linkedFocusTodo, store.currentPomodoroPhase == .focus {
                return "专注 · \(linked.title)"
            }
            return "\(store.currentPomodoroPhase.rawValue)番茄钟"
        }()

        let isFocusDone = (store.currentPomodoroPhase == .focus && store.focusCompletedCelebration)
        let isBreakDone = (store.currentPomodoroPhase != .focus && (store.focusRemainingSeconds <= 0 || store.focusCompletedCelebration))

        return HStack(spacing: isCompact ? 6 : 10) {
            Button(action: {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                    store.mainTab = .focusTimer
                }
            }) {
                HStack(spacing: isCompact ? 5 : 8) {
                    ZStack {
                        if theme.usesMonochromeIcons {
                            Image(systemName: store.currentPomodoroPhase.icon)
                                .font(.system(size: isCompact ? 11 : 13, weight: .semibold))
                                .foregroundStyle(themeColor)
                        } else {
                            Circle()
                                .fill(theme.style == .butterHatch ? Color(hex: "#F8E098").opacity(store.isDarkMode ? 0.25 : 0.72) : themeColor.opacity(0.14))
                                .frame(width: isCompact ? 20 : 24, height: isCompact ? 20 : 24)
                            Image(systemName: store.currentPomodoroPhase.icon)
                                .font(.system(size: isCompact ? 9 : 11, weight: .bold))
                                .foregroundStyle(theme.style == .butterHatch ? theme.inkPrimary : themeColor)
                        }
                    }

                    VStack(alignment: .leading, spacing: 0.5) {
                        Text(subtitleText)
                            .font(.system(size: isCompact ? 9 : 10, weight: .medium))
                            .foregroundStyle(theme.inkSecondary)
                            .lineLimit(1)
                        Text(store.formattedFocusTimer)
                            .font(theme.numberFont(size: theme.style == .native ? (isCompact ? 13.5 : 15.5) : (isCompact ? 11.5 : 13), weight: theme.style == .native ? .medium : .bold))
                            .foregroundStyle(theme.inkPrimary)
                    }
                }
            }
            .buttonStyle(.plain)

            Spacer()

            if isFocusDone {
                let nextBreak = store.nextBreakPhase
                Button(action: { store.startBreakPhase() }) {
                    HStack(spacing: 3) {
                        Image(systemName: nextBreak.icon)
                            .font(.system(size: isCompact ? 8.5 : 10, weight: .bold))
                        Text("去\(nextBreak.rawValue)")
                            .font(.system(size: isCompact ? 10 : 11.5, weight: .bold))
                    }
                    .foregroundStyle(theme.onAccent)
                    .padding(.horizontal, isCompact ? 9 : 13)
                    .padding(.vertical, isCompact ? 4 : 5)
                    .background(Capsule().fill(theme.style == .editorialPaper ? Color(hex: nextBreak.themeColorHex) : theme.positive))
                }
                .buttonStyle(.plain)
            } else if isBreakDone {
                Button(action: { store.startNextFocusRound(autoStart: true) }) {
                    HStack(spacing: 3) {
                        Image(systemName: "flame.fill")
                            .font(.system(size: isCompact ? 8.5 : 10, weight: .bold))
                        Text("下一轮")
                            .font(.system(size: isCompact ? 10 : 11.5, weight: .bold))
                    }
                    .foregroundStyle(btnInk)
                    .padding(.horizontal, isCompact ? 9 : 13)
                    .padding(.vertical, isCompact ? 4 : 5)
                    .background(Capsule().fill(btnFill))
                }
                .buttonStyle(.plain)
            } else {
                Button(action: { store.toggleFocusTimer() }) {
                    HStack(spacing: 3) {
                        Image(systemName: store.isFocusRunning ? "pause.fill" : "play.fill")
                            .font(.system(size: isCompact ? 8.5 : 10, weight: .bold))
                        Text(
                            store.isFocusRunning
                                ? "暂停"
                                : (store.focusRemainingSeconds < store.currentPhaseTotalSeconds ? "继续" : "开始")
                        )
                        .font(.system(size: isCompact ? 10 : 11.5, weight: .bold))
                    }
                    .foregroundStyle(btnInk)
                    .padding(.horizontal, isCompact ? 9 : 13)
                    .padding(.vertical, isCompact ? 4 : 5)
                    .background(Capsule().fill(btnFill))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, isCompact ? 9 : 14)
        .padding(.vertical, isCompact ? 6 : 9)
        .themedCard(cornerRadius: isCompact ? theme.compactCardRadius : theme.cardRadius)
    }
}

// MARK: - 倒数日卡片组件（支持 暖纸书卷 / Butter Hatch 贴纸与画牌 / Native 磨砂玻璃 / Basalt 玄武岩黑卡与鹅卵石）
struct CountdownCardRow: View {
    let event: CountdownEvent
    let nowDate: Date
    let showWorkdaysOnly: Bool
    let isDarkMode: Bool
    let isPrimary: Bool
    var isCompact: Bool = false
    var isHero: Bool = false
    let onSelect: () -> Void
    let onOpenPoster: () -> Void
    let onEdit: () -> Void
    let onTogglePin: () -> Void
    let onSetPrimary: () -> Void
    let onMoveUp: () -> Void
    let onMoveDown: () -> Void
    let onMoveToTop: () -> Void
    let onDelete: () -> Void

    @Environment(\.appTheme) private var theme
    @State private var isHovered = false

    var body: some View {
        let naturalDiff = event.daysDifference(from: nowDate)
        let workDiff = event.workingDaysDifference(from: nowDate)
        let displayedDiff = showWorkdaysOnly ? workDiff : naturalDiff
        let isAnniversaryMode = event.isElapsedAnniversary(from: nowDate)
        let elapsedDays = event.elapsedAnniversaryDays(from: nowDate)
        let milestoneText = event.milestoneBadgeText(from: nowDate)
        let isBasaltSlab = isHero && theme.usesHeroSlab
        let isButterHero = isHero && theme.usesPicturePlates
        let isButterPlainRow = !isHero && theme.usesPlainListRows

        let baseColor: Color = {
            switch theme.style {
            case .editorialPaper: return event.swiftUIColor
            case .butterHatch: return theme.inkPrimary
            case .native: return isHero ? theme.accent : theme.inkPrimary
            case .basaltPeriod: return isBasaltSlab ? Color.white : theme.inkPrimary
            }
        }()

        let plateColor = theme.butterPlateColor(for: event.id.uuidString)
        let badgeColor = theme.basaltBadgeColor(for: event.id.uuidString)
        let primaryInk = isBasaltSlab ? Color.white : theme.inkPrimary
        let secondaryInk = isBasaltSlab ? Color.white.opacity(0.65) : theme.inkSecondary
        let cardCorner: CGFloat = isHero ? theme.heroCardRadius : (isCompact ? theme.compactCardRadius : theme.cardRadius)
        let progressRatio = CGFloat(event.progress(at: nowDate))

        Button(action: onSelect) {
            VStack(spacing: 0) {
                if isHero && !isCompact {
                    HStack(spacing: AppThemeTokens.Spacing.xs) {
                        if isButterHero {
                            Circle()
                                .fill(theme.positive)
                                .frame(width: 6, height: 6)
                            Text(event.isPinned ? "PINNED · 置顶焦点" : "NEXT · 焦点倒数")
                                .font(theme.eyebrowFont(size: 8.5, weight: .semibold))
                                .tracking(1.6)
                                .foregroundStyle(theme.positive)
                        } else if isBasaltSlab {
                            Text(event.isPinned ? "置顶焦点" : "下一项")
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(Color.white.opacity(0.62))
                        } else {
                            Text(event.isPinned ? "PINNED · 置顶焦点" : "NEXT · 焦点倒数")
                                .font(theme.eyebrowFont(size: 8.5, weight: .semibold))
                                .tracking(theme.style == .native ? 0.2 : 1.8)
                                .foregroundStyle(baseColor)
                        }
                        Spacer()
                        Text(event.category.rawValue)
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(isBasaltSlab ? Color(hex: "#161718") : theme.inkSecondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(
                                Capsule(style: .circular).fill(isBasaltSlab ? Color.white : (theme.style == .butterHatch ? theme.sheetSurface : theme.pillInactive))
                            )
                            .capsuleBorder(theme.style == .butterHatch ? theme.hairline : .clear, lineWidth: 0.7)
                            .padding(.trailing, isButterHero ? 36 : 0)
                    }
                    .padding(.horizontal, AppThemeTokens.Spacing.lg)
                    .padding(.top, AppThemeTokens.Spacing.md)
                    .padding(.bottom, AppThemeTokens.Spacing.xs)
                }

                HStack(spacing: AppThemeTokens.Spacing.md) {
                    // 1. 左侧图标 / 画牌 / 粉彩徽章 / 玄武岩徽标
                    leadingVisual(
                        isBasaltSlab: isBasaltSlab,
                        isButterHero: isButterHero,
                        plateColor: plateColor,
                        badgeColor: badgeColor,
                        baseColor: baseColor
                    )

                    // 2. 中间标题与副标题
                    VStack(alignment: .leading, spacing: isCompact ? 2 : AppThemeTokens.Spacing.xs) {
                        HStack(spacing: AppThemeTokens.Spacing.xs) {
                            if event.isPinned {
                                Image(systemName: "pin.fill")
                                    .font(.system(size: isCompact ? 9 : 10, weight: .bold))
                                    .foregroundStyle(isBasaltSlab ? Color.white.opacity(0.85) : (theme.usesMonochromeIcons ? theme.accent : theme.ochreAmber))
                            }

                            Text(isBasaltSlab ? theme.formattedDisplayTitle(event.title) : event.title)
                                .font(theme.titleFont(size: isHero ? (isCompact ? 13.5 : 16) : (isCompact ? 13 : 14), weight: .semibold))
                                .tracking(theme.titleTracking(for: isHero ? 16 : 14))
                                .foregroundStyle(primaryInk)
                                .lineLimit(1)
                        }

                        Text(event.displaySubtitle(from: nowDate))
                            .font(theme.asideFont(size: isCompact ? 10 : 11.5))
                            .foregroundStyle(secondaryInk)
                            .lineLimit(1)
                    }

                    Spacer(minLength: AppThemeTokens.Spacing.sm)

                    // 3. 右侧大字号天数
                    VStack(alignment: .trailing, spacing: 2) {
                        HStack(alignment: .firstTextBaseline, spacing: 2.5) {
                            if isAnniversaryMode {
                                Text(event.includesToday ? "第" : "已")
                                    .font(.system(size: isCompact ? 10.5 : 11.5, weight: .medium))
                                    .foregroundStyle(secondaryInk)

                                Text("\(elapsedDays)")
                                    .font(theme.numberFont(size: isHero ? (isCompact ? 22 : 30) : (isCompact ? 18 : 22), weight: .bold))
                                    .foregroundStyle(theme.style == .native ? theme.inkPrimary : baseColor)
                                    .contentTransition(.numericText())

                                Text("天")
                                    .font(.system(size: isCompact ? 10.5 : 11.5, weight: .medium))
                                    .foregroundStyle(secondaryInk)
                            } else if naturalDiff == 0 {
                                Text(isBasaltSlab ? "今天." : "今天")
                                    .font(theme.titleFont(size: isHero ? (isCompact ? 18 : 22) : (isCompact ? 16 : 18), weight: .bold))
                                    .foregroundStyle(theme.style == .native ? theme.accent : baseColor)
                            } else {
                                Text("\(abs(displayedDiff))")
                                    .font(theme.numberFont(size: isHero ? (isCompact ? 22 : 30) : (isCompact ? 18 : 22), weight: .bold))
                                    .foregroundStyle(theme.style == .native ? theme.inkPrimary : baseColor)
                                    .contentTransition(.numericText())

                                Text(showWorkdaysOnly ? "工作日" : "天后")
                                    .font(.system(size: isCompact ? 10 : 11, weight: .medium))
                                    .foregroundStyle(secondaryInk)
                            }
                        }

                        ZStack(alignment: .trailing) {
                            if isHovered {
                                HStack(spacing: 4) {
                                    Button(action: onTogglePin) {
                                        Image(systemName: event.isPinned ? "pin.fill" : "pin")
                                            .font(.system(size: 9.5))
                                            .foregroundStyle(isBasaltSlab ? Color(hex: "#161718") : (event.isPinned ? theme.ochreAmber : theme.inkSecondary))
                                            .frame(width: 18, height: 18)
                                            .background(Circle().fill(isBasaltSlab ? Color.white : (event.isPinned ? theme.accentSoft : theme.pillInactive)))
                                    }
                                    .buttonStyle(.tactile)
                                    .help(event.isPinned ? "取消置顶" : "置顶此倒数日")

                                    Button(action: onOpenPoster) {
                                        Image(systemName: "photo")
                                            .font(.system(size: 9.5))
                                            .foregroundStyle(isBasaltSlab ? Color(hex: "#161718") : baseColor)
                                            .frame(width: 18, height: 18)
                                            .background(Circle().fill(isBasaltSlab ? Color.white : theme.accentSoft))
                                    }
                                    .buttonStyle(.tactile)
                                    .help("生成分享海报")

                                    Button(action: onEdit) {
                                        Image(systemName: "pencil")
                                            .font(.system(size: 9.5))
                                            .foregroundStyle(isBasaltSlab ? Color(hex: "#161718") : theme.inkSecondary)
                                            .frame(width: 18, height: 18)
                                            .background(Circle().fill(isBasaltSlab ? Color.white.opacity(0.9) : theme.pillInactive))
                                    }
                                    .buttonStyle(.tactile)
                                    .help("编辑倒数日")

                                    Button(action: onDelete) {
                                        Image(systemName: "trash")
                                            .font(.system(size: 9.5))
                                            .foregroundStyle(isBasaltSlab ? Color(hex: "#161718") : theme.destructive)
                                            .frame(width: 18, height: 18)
                                            .background(Circle().fill(isBasaltSlab ? Color.white.opacity(0.9) : theme.destructiveSoft))
                                    }
                                    .buttonStyle(.tactile)
                                    .help("删除")
                                }
                                .transition(.opacity)
                            } else if isAnniversaryMode, let badge = milestoneText {
                                Text(badge)
                                    .font(.system(size: isCompact ? 9 : 10, weight: .semibold))
                                    .foregroundStyle(isBasaltSlab ? Color.white.opacity(0.75) : (theme.style == .native ? theme.accent : baseColor.opacity(0.85)))
                                    .lineLimit(1)
                                    .transition(.opacity)
                            } else if !isAnniversaryMode && naturalDiff > 0 && !showWorkdaysOnly {
                                Text("\(abs(workDiff)) 工作日")
                                    .font(.system(size: isCompact ? 9 : 10, weight: .medium))
                                    .foregroundStyle(isBasaltSlab ? Color.white.opacity(0.72) : (theme.style == .native && isHero ? theme.accent : secondaryInk))
                                    .transition(.opacity)
                            } else {
                                Text(" ")
                                    .font(.system(size: 9))
                            }
                        }
                        .frame(height: 18)
                    }
                }
                .padding(.horizontal, isButterPlainRow ? 4 : (isHero ? AppThemeTokens.Spacing.lg : AppThemeTokens.Spacing.md))
                .padding(.top, isHero ? (isCompact ? AppThemeTokens.Spacing.sm : AppThemeTokens.Spacing.xs) : (isCompact ? AppThemeTokens.Spacing.sm : AppThemeTokens.Spacing.md))
                .padding(.bottom, isHero ? AppThemeTokens.Spacing.sm : (isCompact ? 6 : AppThemeTokens.Spacing.sm))

                // 4. 进度条
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(isBasaltSlab ? Color.white.opacity(0.22) : theme.pillInactive)
                        .frame(height: isHero ? 4 : 3)

                    GeometryReader { barGeo in
                        let fillWidth = max(4, barGeo.size.width * progressRatio)
                        ZStack(alignment: .trailing) {
                            Capsule()
                                .fill(isBasaltSlab ? Color.white : (theme.style == .native && !isHero ? theme.inkMuted : baseColor))
                                .frame(width: fillWidth, height: isHero ? 4 : 3)

                            if theme.usesNowMarker && isHero {
                                NowMarkerDot(color: theme.accent, glowColor: theme.spotColor, size: 5.5)
                                    .offset(x: 3)
                            }
                        }
                    }
                    .frame(height: isHero ? 4 : 3)
                }
                .padding(.horizontal, isButterPlainRow ? 4 : (isHero ? AppThemeTokens.Spacing.lg : AppThemeTokens.Spacing.md))
                .padding(.bottom, isButterPlainRow ? 8 : (isHero ? AppThemeTokens.Spacing.md : (isCompact ? 6 : AppThemeTokens.Spacing.sm)))

                if isButterPlainRow {
                    Rectangle()
                        .fill(theme.hairline)
                        .frame(height: 1)
                        .padding(.leading, 46)
                }
            }
            .background {
                if isBasaltSlab {
                    // Basalt Period：全界面唯一的黑→炭灰斜向渐变石碑卡
                    RoundedRectangle(cornerRadius: cardCorner, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: theme.heroSlabGradient,
                                startPoint: .topTrailing,
                                endPoint: .bottomLeading
                            )
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: cardCorner, style: .continuous)
                                .strokeBorder(isDarkMode ? Color(hex: "#36383A") : .clear, lineWidth: 1)
                        )
                        .shadow(color: Color.black.opacity(isHovered ? 0.18 : 0.11), radius: isHovered ? 16 : 12, x: 0, y: 6)
                }
            }
            .overlay(alignment: .topTrailing) {
                if isButterHero {
                    // Butter Hatch：右上角悬挂淡黄错位燕尾书签旗
                    BookmarkRibbonBadge(isDark: isDarkMode)
                        .offset(x: -18, y: -5)
                }
            }
            .modifier(CountdownSurfaceSwitchModifier(
                isBasaltSlab: isBasaltSlab,
                isButterPlainRow: isButterPlainRow,
                isHero: isHero,
                cardCorner: cardCorner,
                isHovered: isHovered,
                borderColor: isButterHero ? (isDarkMode ? Color(hex: "#EFE8D6").opacity(0.18) : Color(hex: "#222322").opacity(0.14)) : (isHero && theme.style == .editorialPaper ? event.swiftUIColor.opacity(isDarkMode ? 0.42 : 0.28) : nil),
                spotlightTint: baseColor,
                isDarkMode: isDarkMode
            ))
        }
        .buttonStyle(.tactile(scale: 0.98))
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.15)) {
                isHovered = hovering
            }
        }
        .contextMenu {
            Button("查看详情与里程碑") { onSelect() }
            Button(event.isPinned ? "取消置顶" : "置顶") { onTogglePin() }
            Button(isPrimary ? "当前已为菜单栏首选" : "设为菜单栏首选显示") { onSetPrimary() }
            Divider()
            Button("上移 (⌥↑)") { onMoveUp() }
            Button("下移 (⌥↓)") { onMoveDown() }
            Button("置于列表顶部") { onMoveToTop() }
            Divider()
            Button("编辑...") { onEdit() }
            Button("生成分享海报...") { onOpenPoster() }
            Divider()
            Button("删除", role: .destructive) { onDelete() }
        }
    }

    @ViewBuilder
    private func leadingVisual(
        isBasaltSlab: Bool,
        isButterHero: Bool,
        plateColor: Color,
        badgeColor: Color,
        baseColor: Color
    ) -> some View {
        switch theme.style {
        case .editorialPaper:
            ZStack {
                RoundedRectangle(cornerRadius: isHero ? 14 : (isCompact ? 10 : 12), style: .continuous)
                    .fill(baseColor.opacity(isDarkMode ? 0.22 : 0.12))
                    .frame(width: isHero ? (isCompact ? 40 : 48) : (isCompact ? 36 : 42), height: isHero ? (isCompact ? 40 : 48) : (isCompact ? 36 : 42))
                    .overlay(
                        RoundedRectangle(cornerRadius: isHero ? 14 : (isCompact ? 10 : 12), style: .continuous)
                            .strokeBorder(baseColor.opacity(isDarkMode ? 0.35 : 0.22), lineWidth: 0.8)
                    )
                Image(systemName: event.icon)
                    .font(.system(size: isHero ? (isCompact ? 17 : 20) : (isCompact ? 15 : 17), weight: .semibold))
                    .foregroundStyle(baseColor)
            }

        case .butterHatch:
            ButterPicturePlate(
                iconName: event.icon,
                plateColor: plateColor,
                isDark: isDarkMode,
                width: isButterHero ? (isCompact ? 36 : 44) : (isCompact ? 28 : 34),
                height: isButterHero ? (isCompact ? 46 : 56) : (isCompact ? 36 : 44),
                isTilted: isButterHero
            )

        case .native:
            // Native 规范：裸露线性图标，不套彩色方盒
            Image(systemName: event.icon)
                .font(.system(size: isHero ? (isCompact ? 20 : 22) : 18, weight: .medium))
                .foregroundStyle(isHero ? theme.accent : theme.inkSecondary)
                .frame(width: isCompact ? 26 : 30, height: isCompact ? 26 : 30)

        case .basaltPeriod:
            if isBasaltSlab {
                BasaltSlabEmblem(iconName: event.icon, size: isCompact ? 38 : 46)
            } else {
                // Basalt Period 规范：柔和粉彩圆形徽章（克制尺寸）
                ZStack {
                    Circle()
                        .fill(badgeColor.opacity(isDarkMode ? 0.85 : 1.0))
                        .frame(width: isCompact ? 34 : 38, height: isCompact ? 34 : 38)
                    Image(systemName: event.icon)
                        .font(.system(size: isCompact ? 14 : 15.5, weight: .semibold))
                        .foregroundStyle(Color(hex: "#1C1D1E"))
                }
            }
        }
    }
}

private struct CountdownSurfaceSwitchModifier: ViewModifier {
    let isBasaltSlab: Bool
    let isButterPlainRow: Bool
    let isHero: Bool
    let cardCorner: CGFloat
    let isHovered: Bool
    let borderColor: Color?
    let spotlightTint: Color
    let isDarkMode: Bool

    func body(content: Content) -> some View {
        if isBasaltSlab {
            content
        } else if isButterPlainRow {
            content
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(isHovered ? Color.black.opacity(isDarkMode ? 0.14 : 0.03) : .clear)
                )
        } else {
            content
                .themedCard(cornerRadius: cardCorner, isHovered: isHovered, borderColor: borderColor)
                .editorialSpotlight(isDark: isDarkMode, cornerRadius: cardCorner, tint: spotlightTint)
        }
    }
}

// MARK: - 倒数日卡片原生拖拽排序代理
struct CountdownCardDropDelegate: DropDelegate {
    let item: CountdownEvent
    let store: WorkbenchStore

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: .move)
    }

    func performDrop(info: DropInfo) -> Bool {
        defer { store.draggingCountdownId = nil }

        // 1. 优先使用 store.draggingCountdownId 同步瞬时重排
        if let draggedId = store.draggingCountdownId, draggedId != item.id {
            store.reorderCountdown(draggedId: draggedId, targetId: item.id)
            return true
        }

        // 2. 兜底异步提取 itemProvider
        guard let provider = info.itemProviders(for: ["public.utf8-plain-text", "public.plain-text", "public.text"]).first else { return false }
        _ = provider.loadObject(ofClass: NSString.self) { stringObj, _ in
            if let str = stringObj as? NSString,
               let draggedId = UUID(uuidString: str as String),
               draggedId != item.id {
                DispatchQueue.main.async {
                    store.reorderCountdown(draggedId: draggedId, targetId: item.id)
                }
            }
        }
        return true
    }
}

// MARK: - 升级版待办卡片组件（防布局抖动悬浮操作栏、无延迟单击定位、图标替换动画、快捷改期与任意日期编辑）
struct TodoCardRow: View {
    let item: TodoItem
    let referenceDate: Date
    let isDarkMode: Bool
    var isCompact: Bool = false
    var isFocusing: Bool = false
    let onToggle: () -> Void
    let onFocusCalendar: () -> Void
    let onEdit: () -> Void
    let onStartFocus: () -> Void
    let onReschedule: (Date) -> Void
    let onDelete: () -> Void

    @Environment(\.appTheme) private var theme
    @State private var isHovered: Bool = false

    private var isOverdue: Bool {
        item.isOverdue(relativeTo: referenceDate)
    }

    private var overdueDaysCount: Int {
        item.overdueDays(relativeTo: referenceDate)
    }

    private var accentColor: Color {
        if item.isCompleted {
            return theme.positive
        }
        return isOverdue ? theme.destructive : Color(hex: item.priorityColorHex)
    }

    private var cardBackgroundColor: Color {
        if isFocusing {
            return theme.accentSoft
        }
        if item.isCompleted {
            return theme.surface().opacity(isDarkMode ? 0.7 : 0.72)
        }
        return theme.surface(isHovered: isHovered)
    }

    private var cardBorderColor: Color {
        let accent = theme.accent
        if isFocusing {
            return accent.opacity(isHovered ? 0.65 : 0.45)
        }
        if isOverdue {
            return theme.destructive.opacity(isHovered ? 0.55 : 0.35)
        }
        if isHovered {
            return accent.opacity(0.35)
        }
        return theme.hairline
    }

    var body: some View {
        let accent = theme.accent
        HStack(spacing: isCompact ? AppThemeTokens.Spacing.sm : AppThemeTokens.Spacing.md) {
            Button(action: {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) {
                    onToggle()
                }
            }) {
                EditorialAnimatedCheckmark(
                    isChecked: item.isCompleted,
                    size: isCompact ? 16 : 18,
                    isDark: isDarkMode,
                    uncheckedColor: isOverdue ? theme.destructive : Color(hex: item.priorityColorHex)
                )
                .contentShape(Circle())
            }
            .buttonStyle(.tactile(scale: 0.9))

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Text(item.title)
                        .font(.system(size: isCompact ? 12.5 : 13, weight: .medium))
                        .strikethrough(item.isCompleted)
                        .foregroundStyle(item.isCompleted ? theme.inkSecondary : theme.inkPrimary)
                        .lineLimit(2)

                    if isFocusing && !item.isCompleted {
                        Text("专注中")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(accent)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1.5)
                            .background(Capsule().fill(theme.accentSoft))
                    }
                }

                if !item.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text(item.notes)
                        .font(.system(size: 10.5))
                        .foregroundStyle(theme.inkSecondary)
                        .lineLimit(1)
                }

                HStack(spacing: 5) {
                    HStack(spacing: 3) {
                        if isOverdue {
                            Text("\(item.dynamicDateLabel(relativeTo: referenceDate)) · 逾期\(overdueDaysCount)天")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(theme.destructive)
                        } else {
                            Text(item.dynamicDateLabel(relativeTo: referenceDate))
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(Calendar.current.isDate(item.scheduledDate, inSameDayAs: referenceDate) ? accent : theme.inkSecondary)
                        }
                    }

                    Text(item.priority.rawValue)
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(Color(hex: item.priorityColorHex))
                        .padding(.horizontal, 5.5)
                        .padding(.vertical, 1)
                        .background(
                            Capsule().fill(Color(hex: item.priorityColorHex).opacity(isDarkMode ? 0.2 : 0.12))
                        )

                    if item.reminderEnabled && !item.isCompleted {
                        Image(systemName: "bell.fill")
                            .font(.system(size: 9))
                            .foregroundStyle(accent)
                            .help("已开启 \(item.formattedTimeString) 系统提醒")
                    }

                    if item.completedPomodoros > 0 {
                        HStack(spacing: 2) {
                            Image(systemName: "timer")
                                .font(.system(size: 8.5, weight: .semibold))
                                .foregroundStyle(accent)
                            Text("×\(item.completedPomodoros)")
                                .font(.system(size: 9.5, weight: .bold))
                                .foregroundStyle(accent)
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(theme.accentSoft))
                        .help("已为此待办完成 \(item.completedPomodoros) 个专注番茄钟")
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture {
                onFocusCalendar()
            }

            if !item.isCompleted {
                Button(action: onStartFocus) {
                    HStack(spacing: 2.5) {
                        Image(systemName: "flame.fill")
                            .font(.system(size: 8.5))
                        if !isCompact {
                            Text("专注")
                                .font(.system(size: 10, weight: .bold))
                        }
                    }
                    .foregroundStyle(theme.style == .butterHatch ? theme.inkPrimary : accent)
                    .padding(.horizontal, isCompact ? 6.5 : 8)
                    .padding(.vertical, 4)
                    .background(
                        Capsule().fill(theme.style == .butterHatch ? theme.surface() : theme.accentSoft)
                    )
                    .capsuleBorder(theme.style == .butterHatch ? theme.outline : .clear, lineWidth: 1.0)
                }
                .buttonStyle(.plain)
                .opacity(isHovered ? 0 : 1)
                .allowsHitTesting(!isHovered)
                .help("为此待办开启专注计时")
            }
        }
        .padding(.horizontal, theme.usesPlainListRows ? 4 : (isCompact ? 10 : 12))
        .padding(.vertical, isCompact ? 7.5 : 9.5)
        .modifier(TodoRowSurfaceModifier(
            isPlain: theme.usesPlainListRows,
            isHovered: isHovered,
            cornerRadius: theme.usesGlassPanels ? 22 : (theme.style == .basaltPeriod ? 20 : 14),
            borderColor: cardBorderColor,
            hairline: theme.hairline,
            isDarkMode: isDarkMode
        ))
        .overlay(alignment: .trailing) {
            HStack(spacing: 4) {
                if !item.isCompleted {
                    Button(action: onStartFocus) {
                        HStack(spacing: 2.5) {
                            Image(systemName: "flame.fill")
                                .font(.system(size: 8.5))
                            Text("专注")
                                .font(.system(size: 10, weight: .bold))
                        }
                        .foregroundStyle(theme.onAccent)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            Capsule().fill(accent)
                        )
                    }
                    .buttonStyle(.tactile)
                    .help("为此待办开启专注计时")
                }

                Button(action: onEdit) {
                    Image(systemName: "pencil")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(theme.inkSecondary)
                        .frame(width: 22, height: 22)
                        .background(Circle().fill(theme.pillInactive))
                }
                .buttonStyle(.plain)
                .help("编辑待办详情、任意日期与提醒")

                Button(action: onDelete) {
                    Image(systemName: "trash")
                        .font(.system(size: 10.5))
                        .foregroundStyle(theme.destructive)
                        .frame(width: 22, height: 22)
                        .background(Circle().fill(theme.destructiveSoft))
                }
                .buttonStyle(.plain)
                .help("删除待办")
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .background(
                Capsule()
                    .fill(theme.surfaceElevated)
                    .shadow(color: theme.shadowColor(isHovered: true), radius: 5, y: 1.5)
            )
            .capsuleBorder(theme.hairline, lineWidth: 0.8)
            .padding(.trailing, isCompact ? 8 : 10)
            .opacity(isHovered ? 1 : 0)
            .scaleEffect(isHovered ? 1 : 0.94, anchor: .trailing)
            .allowsHitTesting(isHovered)
        }
        .opacity(item.isCompleted ? 0.78 : 1.0)
        .animation(.spring(response: 0.24, dampingFraction: 0.85), value: item.isCompleted)
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.16)) {
                isHovered = hovering
            }
        }
        .contextMenu {
            Button("编辑详情与提醒...") { onEdit() }
            Button("在日历中定位") { onFocusCalendar() }
            if !item.isCompleted {
                Button("开启专注计时") { onStartFocus() }
            }
            Divider()
            Menu("快捷改期") {
                Button("顺延到今天") {
                    onReschedule(Calendar.current.startOfDay(for: referenceDate))
                }
                Button("顺延到明天") {
                    let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: referenceDate) ?? referenceDate
                    onReschedule(tomorrow)
                }
                Button("顺延到后天") {
                    let dayAfter = Calendar.current.date(byAdding: .day, value: 2, to: referenceDate) ?? referenceDate
                    onReschedule(dayAfter)
                }
                Button("推迟到下周一") {
                    let cal = Calendar.current
                    let today = cal.startOfDay(for: referenceDate)
                    let weekday = cal.component(.weekday, from: today)
                    let offset = weekday == 2 ? 7 : ((9 - weekday) % 7)
                    let nextMon = cal.date(byAdding: .day, value: max(1, offset), to: today) ?? today
                    onReschedule(nextMon)
                }
                Divider()
                Button("选择任意日期...") {
                    onEdit()
                }
            }
            Button(item.isCompleted ? "标记为未完成" : "标记为已完成") { onToggle() }
            Divider()
            Button("删除", role: .destructive) { onDelete() }
        }
    }
}

private struct TodoRowSurfaceModifier: ViewModifier {
    let isPlain: Bool
    let isHovered: Bool
    let cornerRadius: CGFloat
    let borderColor: Color
    let hairline: Color
    let isDarkMode: Bool

    func body(content: Content) -> some View {
        if isPlain {
            content
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(isHovered ? Color.black.opacity(isDarkMode ? 0.14 : 0.03) : .clear)
                )
                .overlay(alignment: .bottom) {
                    Rectangle().fill(hairline).frame(height: 1).padding(.leading, 28)
                }
        } else {
            content
                .themedCard(cornerRadius: cornerRadius, isHovered: isHovered, borderColor: borderColor)
        }
    }
}

// MARK: - 任意日期浏览选择器弹窗（「选中日期」筛选项）
private struct TodoSelectedDatePopover: View {
    @Environment(\.appTheme) private var theme
    @Binding var selectedDate: Date
    let referenceDate: Date
    var isDarkMode: Bool = false
    let onDone: () -> Void

    private var nextMondayDate: Date {
        let cal = Calendar.current
        let today = cal.startOfDay(for: referenceDate)
        let weekday = cal.component(.weekday, from: today)
        let offset = weekday == 2 ? 7 : ((9 - weekday) % 7)
        return cal.date(byAdding: .day, value: max(1, offset), to: today) ?? today
    }

    var body: some View {
        let accent = theme.accent
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "calendar")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(accent)
                    Text("选择要查看的日期")
                        .font(theme.titleFont(size: 14, weight: .semibold))
                        .foregroundStyle(theme.inkPrimary)
                }
                Spacer()
                Button(action: onDone) {
                    Text("完成")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(theme.onAccent)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 4.5)
                        .background(Capsule().fill(accent))
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 5) {
                quickChip("今天", target: Calendar.current.startOfDay(for: referenceDate))
                quickChip("明天", target: Calendar.current.date(byAdding: .day, value: 1, to: referenceDate) ?? referenceDate)
                quickChip("后天", target: Calendar.current.date(byAdding: .day, value: 2, to: referenceDate) ?? referenceDate)
                quickChip("下周一", target: nextMondayDate)
                quickChip("下周", target: Calendar.current.date(byAdding: .day, value: 7, to: referenceDate) ?? referenceDate)
            }

            TodoMiniCalendarPicker(
                selectedDate: $selectedDate,
                referenceDate: referenceDate,
                isDarkMode: isDarkMode
            )
        }
        .padding(14)
        .frame(width: 288)
        .background(theme.canvas)
    }

    private func quickChip(_ title: String, target: Date) -> some View {
        let isSelected = Calendar.current.isDate(selectedDate, inSameDayAs: target)
        let accent = theme.accent
        return Button(action: {
            withAnimation(.spring(response: 0.22, dampingFraction: 0.85)) {
                selectedDate = target
            }
            onDone()
        }) {
            Text(title)
                .font(.system(size: 10.5, weight: isSelected ? .semibold : .medium))
                .foregroundStyle(isSelected ? theme.onAccent : theme.inkSecondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 5)
                .background(
                    Capsule().fill(isSelected ? accent : theme.pillInactive)
                )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 任意日期与时间选择器弹窗（快捷录入区）
private struct TodoDraftDateTimePopover: View {
    @Environment(\.appTheme) private var theme
    @Binding var date: Date
    @Binding var hasSpecificTime: Bool
    @Binding var timeValue: Date
    let referenceDate: Date
    let calendarSelectedDate: Date
    var isDarkMode: Bool = false
    let onDone: () -> Void

    private var nextMondayDate: Date {
        let cal = Calendar.current
        let today = cal.startOfDay(for: referenceDate)
        let weekday = cal.component(.weekday, from: today)
        let offset = weekday == 2 ? 7 : ((9 - weekday) % 7)
        return cal.date(byAdding: .day, value: max(1, offset), to: today) ?? today
    }

    var body: some View {
        let accent = theme.accent
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "calendar.badge.plus")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(accent)
                    Text("设置计划日期与时间")
                        .font(theme.titleFont(size: 14, weight: .semibold))
                        .foregroundStyle(theme.inkPrimary)
                }
                Spacer()
                Button(action: onDone) {
                    Text("完成")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(theme.onAccent)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 4.5)
                        .background(Capsule().fill(accent))
                }
                .buttonStyle(.plain)
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 5) {
                    quickChip("今天", target: Calendar.current.startOfDay(for: referenceDate))
                    quickChip("明天", target: Calendar.current.date(byAdding: .day, value: 1, to: referenceDate) ?? referenceDate)
                    quickChip("后天", target: Calendar.current.date(byAdding: .day, value: 2, to: referenceDate) ?? referenceDate)
                    quickChip("下周一", target: nextMondayDate)
                    quickChip("下周", target: Calendar.current.date(byAdding: .day, value: 7, to: referenceDate) ?? referenceDate)
                }

                if !Calendar.current.isDate(calendarSelectedDate, inSameDayAs: referenceDate) {
                    let isCalSel = Calendar.current.isDate(date, inSameDayAs: calendarSelectedDate)
                    Button(action: {
                        withAnimation(.spring(response: 0.22, dampingFraction: 0.85)) {
                            date = calendarSelectedDate
                        }
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: "scope")
                                .font(.system(size: 10, weight: .semibold))
                            Text("跟随日历选中日（\(LunarCalendarHelper.shortMonthDayFormatter.string(from: calendarSelectedDate))）")
                                .font(.system(size: 10.5, weight: isCalSel ? .semibold : .medium))
                        }
                        .foregroundStyle(isCalSel ? theme.onAccent : accent)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                        .background(
                            Capsule().fill(isCalSel ? accent : theme.accentSoft)
                        )
                    }
                    .buttonStyle(.tactile)
                }
            }

            TodoMiniCalendarPicker(
                selectedDate: $date,
                referenceDate: referenceDate,
                isDarkMode: isDarkMode
            )

            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: hasSpecificTime ? "bell.badge.fill" : "clock")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(hasSpecificTime ? accent : theme.inkSecondary)
                    Text("指定时间并提醒")
                        .font(.system(size: 11.5, weight: .medium))
                    Spacer()
                    Toggle("", isOn: $hasSpecificTime.animation(.spring(response: 0.24, dampingFraction: 0.85)))
                        .labelsHidden()
                        .toggleStyle(EditorialBouncyToggleStyle(isDark: isDarkMode, expandsLabel: false))
                }

                if hasSpecificTime {
                    Rectangle()
                        .fill(theme.hairline)
                        .frame(height: 1)
                    EditorialTimePicker(
                        timeValue: $timeValue,
                        isDarkMode: isDarkMode,
                        label: "提醒时间",
                        showsPresets: true
                    )
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(theme.surface())
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(theme.hairline, lineWidth: 0.8)
            )
        }
        .padding(14)
        .frame(width: 288)
        .background(theme.canvas)
        .tint(accent)
    }

    private func quickChip(_ title: String, target: Date) -> some View {
        let isSelected = Calendar.current.isDate(date, inSameDayAs: target)
        let accent = theme.accent
        return Button(action: {
            withAnimation(.spring(response: 0.22, dampingFraction: 0.85)) {
                date = target
            }
        }) {
            Text(title)
                .font(.system(size: 10.5, weight: isSelected ? .semibold : .medium))
                .foregroundStyle(isSelected ? theme.onAccent : theme.inkSecondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 5)
                .background(
                    Capsule().fill(isSelected ? accent : theme.pillInactive)
                )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 统一美观的 7 列迷你日历组件
struct TodoMiniCalendarPicker: View {
    @Environment(\.appTheme) private var theme
    @Binding var selectedDate: Date
    let referenceDate: Date
    var isDarkMode: Bool = false

    @State private var displayedMonth: Date
    @State private var hoveredDay: Date?

    private let weekdayLabels = ["一", "二", "三", "四", "五", "六", "日"]
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 7)

    private var gregorianMondayFirst: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.locale = Locale(identifier: "zh_CN")
        cal.firstWeekday = 2
        return cal
    }

    init(selectedDate: Binding<Date>, referenceDate: Date, isDarkMode: Bool = false) {
        self._selectedDate = selectedDate
        self.referenceDate = referenceDate
        self.isDarkMode = isDarkMode
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 2
        let comps = cal.dateComponents([.year, .month], from: selectedDate.wrappedValue)
        self._displayedMonth = State(initialValue: cal.date(from: comps) ?? selectedDate.wrappedValue)
    }

    private var displayedYear: Int {
        gregorianMondayFirst.component(.year, from: displayedMonth)
    }

    private var displayedMonthNumber: Int {
        gregorianMondayFirst.component(.month, from: displayedMonth)
    }

    private var yearOptions: [Int] {
        let base = gregorianMondayFirst.component(.year, from: referenceDate)
        return Array((base - 5)...(base + 10))
    }

    private var isViewingCurrentMonth: Bool {
        gregorianMondayFirst.isDate(displayedMonth, equalTo: referenceDate, toGranularity: .month)
    }

    private struct GridDay: Identifiable {
        let id: String
        let date: Date
        let dayNumber: Int
        let isCurrentMonth: Bool
    }

    private var gridDays: [GridDay] {
        let cal = gregorianMondayFirst
        guard let monthStart = cal.date(from: cal.dateComponents([.year, .month], from: displayedMonth)) else {
            return []
        }
        let weekday = cal.component(.weekday, from: monthStart)
        let leadingOffset = (weekday + 5) % 7
        guard let gridStart = cal.date(byAdding: .day, value: -leadingOffset, to: monthStart) else {
            return []
        }

        var result: [GridDay] = []
        result.reserveCapacity(42)
        for index in 0..<42 {
            if let date = cal.date(byAdding: .day, value: index, to: gridStart) {
                let dayNum = cal.component(.day, from: date)
                let inMonth = cal.isDate(date, equalTo: monthStart, toGranularity: .month)
                result.append(GridDay(
                    id: "\(index)-\(cal.component(.year, from: date))-\(cal.component(.month, from: date))-\(dayNum)",
                    date: date,
                    dayNumber: dayNum,
                    isCurrentMonth: inMonth
                ))
            }
        }
        return result
    }

    var body: some View {
        let accent = theme.accent
        VStack(spacing: 8) {
            HStack(spacing: 4) {
                Button(action: { shiftMonth(by: -1) }) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(theme.inkSecondary)
                        .frame(width: 24, height: 24)
                        .background(Circle().fill(theme.pillInactive))
                }
                .buttonStyle(.plain)
                .help("上个月")

                Spacer(minLength: 4)

                HStack(spacing: 4) {
                    Menu {
                        ForEach(yearOptions, id: \.self) { yr in
                            Button("\(String(yr))年") {
                                jumpTo(year: yr, month: displayedMonthNumber)
                            }
                        }
                    } label: {
                        HStack(spacing: 3) {
                            Text("\(String(displayedYear))年")
                                .font(theme.titleFont(size: 13, weight: .semibold))
                                .monospacedDigit()
                            Image(systemName: "chevron.down")
                                .font(.system(size: 8, weight: .bold))
                                .foregroundStyle(theme.inkSecondary)
                        }
                        .frame(width: 68, height: 24)
                        .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(theme.pillInactive))
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .frame(width: 68, height: 24)

                    Menu {
                        ForEach(1...12, id: \.self) { m in
                            Button("\(m)月") {
                                jumpTo(year: displayedYear, month: m)
                            }
                        }
                    } label: {
                        HStack(spacing: 3) {
                            Text("\(displayedMonthNumber)月")
                                .font(theme.titleFont(size: 13, weight: .semibold))
                                .monospacedDigit()
                            Image(systemName: "chevron.down")
                                .font(.system(size: 8, weight: .bold))
                                .foregroundStyle(theme.inkSecondary)
                        }
                        .frame(width: 52, height: 24)
                        .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(theme.pillInactive))
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .frame(width: 52, height: 24)
                }

                Spacer(minLength: 4)

                Button(action: {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                        let comps = gregorianMondayFirst.dateComponents([.year, .month], from: referenceDate)
                        displayedMonth = gregorianMondayFirst.date(from: comps) ?? referenceDate
                    }
                }) {
                    Text("今")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(accent)
                        .frame(width: 22, height: 22)
                        .background(Circle().fill(theme.accentSoft))
                }
                .buttonStyle(.tactile)
                .help("回到本月")
                .opacity(isViewingCurrentMonth ? 0 : 1)
                .allowsHitTesting(!isViewingCurrentMonth)

                Button(action: { shiftMonth(by: 1) }) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(theme.inkSecondary)
                        .frame(width: 24, height: 24)
                        .background(Circle().fill(theme.pillInactive))
                }
                .buttonStyle(.plain)
                .help("下个月")
            }
            .frame(height: 28)

            LazyVGrid(columns: columns, spacing: 2) {
                ForEach(weekdayLabels, id: \.self) { label in
                    Text(label)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle((label == "六" || label == "日") ? accent : theme.inkSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.bottom, 2)
                }
            }

            LazyVGrid(columns: columns, spacing: 3) {
                ForEach(gridDays) { item in
                    let isSelected = gregorianMondayFirst.isDate(item.date, inSameDayAs: selectedDate)
                    let isToday = gregorianMondayFirst.isDate(item.date, inSameDayAs: referenceDate)
                    let isHoveredCell = hoveredDay.map { gregorianMondayFirst.isDate($0, inSameDayAs: item.date) } ?? false

                    Button(action: {
                        withAnimation(.spring(response: 0.22, dampingFraction: 0.85)) {
                            selectedDate = item.date
                            if !item.isCurrentMonth {
                                let comps = gregorianMondayFirst.dateComponents([.year, .month], from: item.date)
                                displayedMonth = gregorianMondayFirst.date(from: comps) ?? item.date
                            }
                        }
                    }) {
                        Text("\(item.dayNumber)")
                            .font(theme.numberFont(size: 12, weight: isSelected || isToday ? .bold : .medium))
                            .foregroundStyle(
                                isSelected
                                    ? theme.onAccent
                                    : (isToday
                                        ? accent
                                        : (item.isCurrentMonth ? theme.inkPrimary : theme.inkMuted.opacity(0.45)))
                            )
                            .frame(maxWidth: .infinity)
                            .frame(height: 28)
                            .background(
                                Circle()
                                    .fill(
                                        isSelected
                                            ? accent
                                            : (isToday
                                                ? theme.accentSoft
                                                : (isHoveredCell ? theme.pillInactive : Color.clear))
                                    )
                                    .frame(width: 28, height: 28)
                            )
                            .overlay(
                                Circle()
                                    .strokeBorder(
                                        isToday && !isSelected ? accent.opacity(0.6) : Color.clear,
                                        lineWidth: 1
                                    )
                                    .frame(width: 28, height: 28)
                            )
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.tactile)
                    .onHover { hovering in
                        hoveredDay = hovering ? item.date : nil
                    }
                }
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(theme.surface())
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(theme.hairline, lineWidth: 0.8)
        )
        .onChange(of: selectedDate) { _, newDate in
            let cal = gregorianMondayFirst
            if !cal.isDate(newDate, equalTo: displayedMonth, toGranularity: .month) {
                withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                    let comps = cal.dateComponents([.year, .month], from: newDate)
                    displayedMonth = cal.date(from: comps) ?? newDate
                }
            }
        }
    }

    private func shiftMonth(by delta: Int) {
        guard let next = gregorianMondayFirst.date(byAdding: .month, value: delta, to: displayedMonth) else { return }
        withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
            displayedMonth = next
        }
    }

    private func jumpTo(year: Int, month: Int) {
        guard let target = gregorianMondayFirst.date(from: DateComponents(year: year, month: month, day: 1)) else { return }
        withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
            displayedMonth = target
        }
    }
}

// MARK: - 日程列表单行卡片
private struct ScheduleEventRow: View {
    let item: CalendarScheduleItem
    let referenceDay: Date
    let isDarkMode: Bool
    var isCompact: Bool = false
    let onTap: () -> Void
    let onDelete: (() -> Void)?

    @Environment(\.appTheme) private var theme
    @State private var isHovered: Bool = false

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: isCompact ? 9 : 11) {
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(theme.usesMonochromeIcons ? theme.accent : Color(hex: item.calendarColorHex))
                    .frame(width: 3.5, height: isCompact ? 34 : 38)

                VStack(alignment: .leading, spacing: 3) {
                    Text(item.title)
                        .font(.system(size: isCompact ? 13.5 : 14, weight: .semibold))
                        .foregroundStyle(theme.inkPrimary)
                        .lineLimit(1)

                    Text(item.subtitleLine(on: referenceDay))
                        .font(.system(size: isCompact ? 11.5 : 12))
                        .foregroundStyle(theme.inkSecondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                HStack(spacing: 4) {
                    if !item.isEditable {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(theme.inkMuted)
                    }
                    if item.isRecurring {
                        Image(systemName: "repeat")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(theme.inkMuted)
                    }
                }
            }
            .padding(.horizontal, isCompact ? 11 : 13)
            .padding(.vertical, isCompact ? 9 : 11)
            .themedCard(
                cornerRadius: theme.cardRadius,
                isHovered: isHovered
            )
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.14)) {
                isHovered = hovering
            }
        }
        .contextMenu {
            Button(item.isEditable ? "编辑日程..." : "查看详情...") {
                onTap()
            }
            if let onDelete {
                Divider()
                Button("删除日程", role: .destructive) {
                    onDelete()
                }
            }
        }
    }
}

