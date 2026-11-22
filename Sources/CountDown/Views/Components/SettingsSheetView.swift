import SwiftUI
import EventKit

// MARK: - 偏好设置面板选项卡
enum SettingsTab: String, CaseIterable, Identifiable {
    case general = "常规"
    case menuBar = "菜单栏"
    case holidays = "日历与节假日"
    case themes = "时钟与皮肤"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .general: return "gearshape"
        case .menuBar: return "menubar.rectangle"
        case .holidays: return "calendar.badge.clock"
        case .themes: return "paintpalette"
        }
    }
}

// MARK: - 原生 macOS 偏好设置窗口视图
struct SettingsSheetView: View {
    @ObservedObject var store: WorkbenchStore
    @ObservedObject private var holidayService = ChinaHolidayService.shared
    @ObservedObject private var eventService = SystemEventService.shared
    @ObservedObject private var launchService = LaunchAtLoginService.shared

    @State private var currentTab: SettingsTab = .general

    var body: some View {
        VStack(spacing: 0) {
            // 顶部选项卡导航
            HStack(spacing: 6) {
                ForEach(SettingsTab.allCases) { tab in
                    let isSel = currentTab == tab
                    Button(action: {
                        withAnimation(.spring(response: 0.22, dampingFraction: 0.85)) {
                            currentTab = tab
                        }
                    }) {
                        HStack(spacing: 6) {
                            Image(systemName: tab.icon)
                                .font(.system(size: 12, weight: isSel ? .bold : .medium))
                            Text(tab.rawValue)
                                .font(.system(size: 12.5, weight: isSel ? .semibold : .medium))
                        }
                        .foregroundStyle(isSel ? Color.primary : Color.secondary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(isSel ? Color.primary.opacity(store.isDarkMode ? 0.12 : 0.08) : Color.clear)
                        )
                    }
                    .buttonStyle(.plain)
                }

                Spacer()

                Button(action: {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                        store.isPreferencesSheetPresented = false
                    }
                }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 24, height: 24)
                        .background(Circle().fill(Color.primary.opacity(0.06)))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 12)

            Divider()
                .overlay(Color.primary.opacity(0.08))

            // 主体内容区
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    switch currentTab {
                    case .general:
                        generalSection
                    case .menuBar:
                        menuBarSection
                    case .holidays:
                        holidaysSection
                    case .themes:
                        themesSection
                    }
                }
                .padding(24)
            }
        }
        .frame(width: 560, height: 470)
        .onAppear {
            if let tab = SettingsTab(rawValue: store.preferredSettingsTabRaw) {
                currentTab = tab
            }
            store.preferredSettingsTabRaw = SettingsTab.general.rawValue
        }
        .background(
            ZStack {
                VisualEffectBlur(material: .popover, blendingMode: .withinWindow)
                (store.isDarkMode
                    ? Color(red: 0.12, green: 0.13, blue: 0.18).opacity(0.96)
                    : Color(red: 0.98, green: 0.985, blue: 0.995).opacity(0.97))
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .shadow(color: Color.black.opacity(store.isDarkMode ? 0.45 : 0.22), radius: 30, x: 0, y: 12)
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.primary.opacity(store.isDarkMode ? 0.14 : 0.08), lineWidth: 1)
        )
    }

    // MARK: - 1. 常规设置
    private var generalSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            settingGroupTitle("系统与启动")

            Toggle(isOn: Binding(
                get: { launchService.isEnabled },
                set: { launchService.setEnabled($0) }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("开机静默自动启动")
                        .font(.system(size: 13, weight: .medium))
                    Text("Mac 开机登录后自动常驻菜单栏，无弹窗打扰")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }
            .toggleStyle(.switch)

            Divider()

            settingGroupTitle("日历视图偏好")

            Toggle(isOn: $store.isWindowPinnedOnTop) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("桌面大窗口始终置顶")
                        .font(.system(size: 13, weight: .medium))
                    Text("开启后独立桌面窗口将始终浮于其他应用程序上方")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }
            .toggleStyle(.switch)

            Toggle(isOn: $store.showWeekNumbers) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("显示日历周数列 (周44, 周45...)")
                        .font(.system(size: 13, weight: .medium))
                    Text("在左侧月历网格最左侧标注当前周次")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }
            .toggleStyle(.switch)

            Toggle(isOn: $store.showWorkdaysOnly) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("默认以「工作日」计算剩余天数")
                        .font(.system(size: 13, weight: .medium))
                    Text("自动结合中国法定节假日与调休补班精准计算有效工作日")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }
            .toggleStyle(.switch)
        }
    }

    // MARK: - 2. 菜单栏显示
    private var menuBarSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            settingGroupTitle("顶部菜单栏标题模式")

            ForEach(MenuBarTitleStyle.allCases) { style in
                let isSel = store.menuBarTitleStyle == style
                Button(action: {
                    store.menuBarTitleStyle = style
                }) {
                    HStack(spacing: 12) {
                        Image(systemName: isSel ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 15))
                            .foregroundStyle(isSel ? Color(hex: "#2563EB") : .secondary)

                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Image(systemName: style.icon)
                                    .font(.system(size: 12))
                                    .foregroundStyle(isSel ? Color(hex: "#2563EB") : .secondary)
                                Text(style.shortLabel)
                                    .font(.system(size: 13, weight: isSel ? .bold : .medium))
                            }
                            Text(style.rawValue)
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                        }

                        Spacer()
                    }
                    .padding(12)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(isSel ? Color(hex: "#2563EB").opacity(store.isDarkMode ? 0.16 : 0.08) : Color.primary.opacity(0.03))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(isSel ? Color(hex: "#2563EB").opacity(0.4) : Color.primary.opacity(0.06), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - 3. 日历与节假日
    private var holidaysSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            settingGroupTitle("系统「日历」与「提醒事项」EventKit 同步")

            VStack(alignment: .leading, spacing: 12) {
                // 1. 苹果日历权限
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("苹果「日历」读写权限")
                            .font(.system(size: 13, weight: .medium))
                        Text(eventService.isCalendarAuthorized ? "已授权，可将倒数日镜像写入系统日历并读取外部日程" : "需要授权访问 macOS 原生日历")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    if eventService.isCalendarAuthorized {
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(Color(hex: "#10B981"))
                            Text("已授权")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(Color(hex: "#10B981"))
                        }
                    } else {
                        HStack(spacing: 6) {
                            Button("系统设置") {
                                eventService.openSystemPrivacySettings(for: .event)
                            }
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                            .buttonStyle(.plain)

                            Button("授权日历") {
                                Task {
                                    let granted = await eventService.requestCalendarAccess()
                                    if granted {
                                        eventService.syncCountdownsToCalendar = true
                                        eventService.showExternalCalendarDots = true
                                        store.triggerAppleSyncNow()
                                    }
                                }
                            }
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4.5)
                            .background(Capsule().fill(Color(hex: "#2563EB")))
                            .buttonStyle(.plain)
                        }
                    }
                }

                // 2. 苹果提醒事项权限
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("苹果「提醒事项」读写权限")
                            .font(.system(size: 13, weight: .medium))
                        Text(eventService.isRemindersAuthorized ? "已授权，待办事项支持与提醒事项/iPhone 双向同步" : "需要授权访问 macOS 提醒事项以双向同步待办")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    if eventService.isRemindersAuthorized {
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(Color(hex: "#10B981"))
                            Text("已授权")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(Color(hex: "#10B981"))
                        }
                    } else {
                        HStack(spacing: 6) {
                            Button("系统设置") {
                                eventService.openSystemPrivacySettings(for: .reminder)
                            }
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                            .buttonStyle(.plain)

                            Button("授权提醒事项") {
                                Task {
                                    let granted = await eventService.requestRemindersAccess()
                                    if granted {
                                        eventService.syncTodosToReminders = true
                                        store.triggerAppleSyncNow()
                                    }
                                }
                            }
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4.5)
                            .background(Capsule().fill(Color(hex: "#F9572A")))
                            .buttonStyle(.plain)
                        }
                    }
                }

                Divider()

                // 3. 同步功能开关
                Toggle(isOn: Binding(
                    get: { eventService.syncCountdownsToCalendar },
                    set: { newValue in
                        eventService.syncCountdownsToCalendar = newValue
                        if newValue {
                            Task {
                                if !eventService.isCalendarAuthorized {
                                    _ = await eventService.requestCalendarAccess()
                                }
                                store.triggerAppleSyncNow()
                            }
                        }
                    }
                )) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("同步倒数日到「苹果日历」")
                            .font(.system(size: 13, weight: .medium))
                        Text("自动写入全天日程，支持农历滚动展开与纪念日里程碑")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }
                .toggleStyle(.switch)

                if eventService.isCalendarAuthorized && eventService.syncCountdownsToCalendar && !eventService.availableCalendars.isEmpty {
                    HStack {
                        Text("目标日历")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Picker("", selection: Binding(
                            get: { eventService.targetCalendarId ?? "" },
                            set: { newId in
                                if !newId.isEmpty {
                                    eventService.selectTargetCalendar(id: newId)
                                }
                            }
                        )) {
                            ForEach(eventService.availableCalendars) { cal in
                                Text("\(cal.title) (\(cal.sourceTitle))").tag(cal.id)
                            }
                        }
                        .labelsHidden()
                        .frame(maxWidth: 260)
                    }
                }

                Toggle(isOn: Binding(
                    get: { eventService.syncTodosToReminders },
                    set: { newValue in
                        eventService.syncTodosToReminders = newValue
                        if newValue {
                            Task {
                                if !eventService.isRemindersAuthorized {
                                    _ = await eventService.requestRemindersAccess()
                                }
                                store.triggerAppleSyncNow()
                            }
                        }
                    }
                )) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("双向同步待办到「苹果提醒事项」")
                            .font(.system(size: 13, weight: .medium))
                        Text("macOS 15+/iOS 18+ 日历原生可见，勾选与改期自动双向回流")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }
                .toggleStyle(.switch)

                if eventService.isRemindersAuthorized && eventService.syncTodosToReminders && !eventService.availableReminderLists.isEmpty {
                    HStack {
                        Text("目标提醒列表")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Picker("", selection: Binding(
                            get: { eventService.targetReminderListId ?? "" },
                            set: { newId in
                                if !newId.isEmpty {
                                    eventService.selectTargetReminderList(id: newId)
                                }
                            }
                        )) {
                            ForEach(eventService.availableReminderLists) { list in
                                Text("\(list.title) (\(list.sourceTitle))").tag(list.id)
                            }
                        }
                        .labelsHidden()
                        .frame(maxWidth: 260)
                    }
                }

                Toggle(isOn: Binding(
                    get: { eventService.showExternalCalendarDots },
                    set: { newValue in
                        eventService.showExternalCalendarDots = newValue
                        if newValue {
                            Task {
                                if !eventService.isCalendarAuthorized {
                                    _ = await eventService.requestCalendarAccess()
                                }
                                await eventService.fetchEventsForCurrentMonth(referenceDate: store.displayedMonthDate)
                            }
                        }
                    }
                )) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("在月历中显示其他苹果日历日程（紫点）")
                            .font(.system(size: 13, weight: .medium))
                        Text("自动排除 CountDown 专用日历，避免重复打点")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }
                .toggleStyle(.switch)

                // 4. 同步状态与手动触发
                HStack {
                    if let err = eventService.lastSyncError {
                        Text("同步异常：\(err)")
                            .font(.system(size: 11))
                            .foregroundStyle(Color(hex: "#EF4444"))
                            .lineLimit(1)
                    } else if let last = eventService.lastSyncTime {
                        Text("上次同步时间：\(formatDate(last))")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    } else {
                        Text("开启同步后将自动连接苹果日历与提醒事项")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Button(action: {
                        store.triggerAppleSyncNow()
                    }) {
                        HStack(spacing: 4) {
                            if eventService.isSyncing {
                                ProgressView()
                                    .controlSize(.small)
                            } else {
                                Image(systemName: "arrow.triangle.2.circlepath")
                            }
                            Text(eventService.isSyncing ? "正在同步..." : "立即同步")
                        }
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(Color(hex: "#2563EB"))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(Color(hex: "#2563EB").opacity(0.12)))
                    }
                    .buttonStyle(.plain)
                    .disabled(eventService.isSyncing)
                }
            }

            Divider()

            settingGroupTitle("中国法定节假日与调休校准")

            Toggle(isOn: $holidayService.isAutoSyncEnabled) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("自动网络校准法定节假日与调休")
                        .font(.system(size: 13, weight: .medium))
                    Text("每年自动同步最新国务院放假调休安排，并在日历标注「休/班」")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }
            .toggleStyle(.switch)

            HStack {
                if let last = holidayService.lastSyncDate {
                    Text("上次同步时间: \(formatDate(last))")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                } else {
                    Text("内置离线高精度放假调休底表生效中")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button(action: {
                    Task {
                        await holidayService.syncHolidayScheduleIfNeeded(force: true)
                    }
                }) {
                    HStack(spacing: 4) {
                        if holidayService.isSyncing {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Image(systemName: "arrow.triangle.2.circlepath")
                        }
                        Text(holidayService.isSyncing ? "正在校准..." : "立即校准调休")
                    }
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(Color(hex: "#2563EB"))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(Color(hex: "#2563EB").opacity(0.12)))
                }
                .buttonStyle(.plain)
                .disabled(holidayService.isSyncing)
            }
        }
    }

    // MARK: - 4. 时钟与皮肤主题
    private var themesSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            settingGroupTitle("全屏沉浸专注时钟皮肤")

            HStack(spacing: 12) {
                ForEach(ZenClockSkin.allCases, id: \.self) { skin in
                    let isSel = store.zenClockSkin == skin
                    Button(action: {
                        store.zenClockSkin = skin
                    }) {
                        HStack(spacing: 6) {
                            Image(systemName: skin == .flipClock ? "square.split.2x1" : "circle")
                            Text(skin.rawValue)
                                .font(.system(size: 12.5, weight: isSel ? .bold : .medium))
                        }
                        .foregroundStyle(isSel ? Color.white : Color.primary)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(
                            Capsule().fill(isSel ? Color(hex: "#2563EB") : Color.primary.opacity(0.06))
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            Divider()

            settingGroupTitle("时钟配色主题库")

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                ForEach(ZenClockTheme.allCases) { theme in
                    let isSel = store.zenClockTheme == theme
                    Button(action: {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                            store.zenClockTheme = theme
                        }
                    }) {
                        HStack(spacing: 10) {
                            // 颜色预览小样
                            ZStack {
                                Circle()
                                    .fill(
                                        LinearGradient(
                                            colors: [theme.textColor, theme.accentColor],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                    .frame(width: 22, height: 22)
                            }

                            VStack(alignment: .leading, spacing: 2) {
                                Text(theme.rawValue)
                                    .font(.system(size: 12.5, weight: isSel ? .bold : .medium))
                                    .foregroundStyle(isSel ? Color.primary : .secondary)
                            }

                            Spacer()

                            if isSel {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(Color(hex: "#2563EB"))
                            }
                        }
                        .padding(10)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(isSel ? Color(hex: "#2563EB").opacity(store.isDarkMode ? 0.16 : 0.08) : Color.primary.opacity(0.03))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(isSel ? Color(hex: "#2563EB").opacity(0.4) : Color.primary.opacity(0.06), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func settingGroupTitle(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 11.5, weight: .bold))
            .foregroundStyle(.secondary)
            .padding(.top, 4)
    }

    private func formatDate(_ date: Date) -> String {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd HH:mm"
        return df.string(from: date)
    }
}
