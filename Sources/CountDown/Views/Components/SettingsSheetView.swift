import SwiftUI
import EventKit

// MARK: - 偏好设置面板选项卡
enum SettingsTab: String, CaseIterable, Identifiable {
    case general = "常规"
    case menuBar = "菜单栏"
    case holidays = "日历与节假日"
    case themes = "外观与时钟"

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

    @Environment(\.appTheme) private var theme
    var isCompact: Bool = false
    @State private var currentTab: SettingsTab = .general
    @Namespace private var settingsTabNamespace

    private static let versionLabel: String = {
        let bundle = Bundle.main
        guard let version = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String else {
            return "开发运行"
        }
        guard let build = bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String else {
            return "版本 \(version)"
        }
        return "版本 \(version) · 构建 \(build)"
    }()

    var body: some View {
        let accent = theme.accent
        let tabFill: Color = theme.style == .native ? (theme.isDark ? Color(hex: "#45454B") : Color.white) : accent
        let tabFg: Color = theme.style == .native ? theme.inkPrimary : theme.onAccent
        return VStack(spacing: 0) {
            // 顶部选项卡导航
            HStack(spacing: theme.usesSquiggleIndicator ? 12 : 6) {
                ForEach(SettingsTab.allCases) { tab in
                    let isSel = currentTab == tab
                    Button(action: {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) {
                            currentTab = tab
                        }
                    }) {
                        if theme.usesSquiggleIndicator {
                            VStack(spacing: 3) {
                                HStack(spacing: 5) {
                                    Image(systemName: tab.icon)
                                        .font(.system(size: 11.5, weight: isSel ? .semibold : .regular))
                                    Text(tab.rawValue)
                                        .font(.system(size: 12.5, weight: isSel ? .bold : .regular, design: .serif))
                                        .lineLimit(1)
                                }
                                .fixedSize(horizontal: true, vertical: false)
                                .foregroundStyle(isSel ? theme.inkPrimary : theme.inkSecondary)

                                if isSel {
                                    SquiggleLine(amplitude: 1.4, wavelength: 7.5)
                                        .stroke(theme.inkPrimary, style: StrokeStyle(lineWidth: 1.35, lineCap: .round))
                                        .frame(width: 48, height: 4)
                                        .matchedGeometryEffect(id: "settingsTabSquiggle", in: settingsTabNamespace)
                                } else {
                                    Color.clear.frame(height: 4)
                                }
                            }
                            .padding(.vertical, 3)
                        } else {
                            HStack(spacing: 5.5) {
                                Image(systemName: tab.icon)
                                    .font(.system(size: 11.5, weight: isSel ? .semibold : .medium))
                                Text(tab.rawValue)
                                    .font(.system(size: 12, weight: isSel ? .semibold : .medium))
                                    .lineLimit(1)
                            }
                            .fixedSize(horizontal: true, vertical: false)
                            .foregroundStyle(isSel ? tabFg : theme.inkSecondary)
                            .padding(.horizontal, 13)
                            .padding(.vertical, 6.5)
                            .background {
                                if isSel {
                                    Capsule()
                                        .fill(tabFill)
                                        .shadow(color: theme.style == .native ? Color.black.opacity(0.08) : .clear, radius: 2.5, y: 1)
                                        .matchedGeometryEffect(id: "settingsTabPill", in: settingsTabNamespace)
                                } else {
                                    Capsule()
                                        .fill(theme.pillInactive)
                                }
                            }
                        }
                    }
                    .buttonStyle(.tactile)
                }

                Spacer()

                Button(action: {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                        store.isPreferencesSheetPresented = false
                    }
                }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(theme.style == .butterHatch ? theme.inkPrimary : theme.inkSecondary)
                        .frame(width: 24, height: 24)
                        .background(Circle().fill(theme.style == .butterHatch ? theme.surface() : theme.pillInactive))
                        .overlay(
                            Circle().strokeBorder(theme.style == .butterHatch ? theme.outline : .clear, lineWidth: 1.2)
                        )
                }
                .buttonStyle(.tactile)
                .keyboardShortcut(.cancelAction)
            }
            .padding(.horizontal, isCompact ? 16 : 20)
            .padding(.top, isCompact ? 11 : 16)
            .padding(.bottom, isCompact ? 9 : 12)
            .background(theme.usesGlassPanels ? theme.surface().opacity(0.75) : theme.surface())

            Rectangle()
                .fill(theme.hairline)
                .frame(height: 1)

            // 主体内容区
            ScrollView(.vertical, showsIndicators: true) {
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
                .padding(.horizontal, isCompact ? 18 : 24)
                .padding(.top, isCompact ? 14 : 20)
                .padding(.bottom, 28)
            }
            .overlay(alignment: .bottom) {
                LinearGradient(
                    colors: [theme.canvas.opacity(0.0), theme.canvas.opacity(0.92)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 22)
                .allowsHitTesting(false)
            }
            Rectangle()
                .fill(theme.hairline)
                .frame(height: 1)

            Text(Self.versionLabel)
                .font(.system(size: 11).monospacedDigit())
                .foregroundStyle(theme.inkSecondary)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.horizontal, 20)
                .padding(.vertical, 8)
                .background(theme.usesGlassPanels ? theme.surface().opacity(0.55) : theme.canvas)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear {
            if let tab = SettingsTab(rawValue: store.preferredSettingsTabRaw) {
                currentTab = tab
            }
            store.preferredSettingsTabRaw = SettingsTab.general.rawValue
        }
        .tint(accent)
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
            .toggleStyle(EditorialBouncyToggleStyle(isDark: store.isDarkMode))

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
            .toggleStyle(EditorialBouncyToggleStyle(isDark: store.isDarkMode))

            Toggle(isOn: $store.showWeekNumbers) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("显示日历周数列 (周44, 周45...)")
                        .font(.system(size: 13, weight: .medium))
                    Text("在左侧月历网格最左侧标注当前周次")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }
            .toggleStyle(EditorialBouncyToggleStyle(isDark: store.isDarkMode))

            Toggle(isOn: $store.showWorkdaysOnly) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("默认以「工作日」计算剩余天数")
                        .font(.system(size: 13, weight: .medium))
                    Text("自动结合中国法定节假日与调休补班精准计算有效工作日")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }
            .toggleStyle(EditorialBouncyToggleStyle(isDark: store.isDarkMode))
        }
    }

    // MARK: - 2. 菜单栏显示
    private var menuBarSection: some View {
        let accent = theme.accent
        return VStack(alignment: .leading, spacing: 14) {
            // 实时预览条
            VStack(alignment: .leading, spacing: 6) {
                settingGroupTitle("实时预览")
                HStack {
                    Spacer()
                    menuBarLivePreviewPill
                    Spacer()
                }
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(theme.surface())
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(theme.hairline, lineWidth: 1)
                )
            }

            // 常驻倒数日选择与显示开关
            VStack(alignment: .leading, spacing: 10) {
                settingGroupTitle("显示内容与格式")

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("常驻展示的倒数日")
                                .font(.system(size: 13, weight: .medium))
                            Text("可指定固定某个倒数日，或由系统自动优先展示")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        Menu {
                            Button(action: {
                                store.clearPrimaryMenuBarEvent()
                            }) {
                                HStack {
                                    Text("自动优选（置顶/最近）")
                                    if store.userSelectedPrimaryEventId == nil {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                            if !store.countdowns.isEmpty {
                                Divider()
                                ForEach(store.countdowns) { evt in
                                    Button(action: {
                                        store.setPrimaryMenuBarEvent(evt)
                                    }) {
                                        HStack {
                                            Text(evt.title)
                                            if store.userSelectedPrimaryEventId == evt.id {
                                                Image(systemName: "checkmark")
                                            }
                                        }
                                    }
                                }
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Text(store.userSelectedPrimaryEventId == nil ? "自动优选" : (store.primaryMenuBarEvent?.title ?? "自动优选"))
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundStyle(theme.inkPrimary)
                                    .lineLimit(1)
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 8.5, weight: .bold))
                                    .foregroundStyle(theme.inkSecondary)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(theme.pillInactive))
                            .capsuleBorder(theme.hairline, lineWidth: 0.8)
                        }
                        .menuStyle(.borderlessButton)
                        .menuIndicator(.hidden)
                        .fixedSize(horizontal: true, vertical: false)
                    }

                    Divider()

                    Toggle(isOn: $store.menuBarShowIcon) {
                        Text("显示前置图标")
                            .font(.system(size: 12.5, weight: .medium))
                    }
                    .toggleStyle(EditorialBouncyToggleStyle(isDark: store.isDarkMode))

                    Toggle(isOn: $store.menuBarUseShortUnit) {
                        Text("天数使用简短单位 (如 339d 替代 339天)")
                            .font(.system(size: 12.5, weight: .medium))
                    }
                    .toggleStyle(EditorialBouncyToggleStyle(isDark: store.isDarkMode))
                }
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(theme.surface())
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(theme.hairline, lineWidth: 1)
                )
            }

            settingGroupTitle("顶部菜单栏标题模式")

            ForEach(MenuBarTitleStyle.allCases) { style in
                let isSel = store.menuBarTitleStyle == style
                VStack(alignment: .leading, spacing: 8) {
                    Button(action: {
                        store.menuBarTitleStyle = style
                    }) {
                        HStack(spacing: 12) {
                            Image(systemName: isSel ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 15))
                                .foregroundStyle(isSel ? accent : theme.inkMuted)

                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Image(systemName: style.icon)
                                        .font(.system(size: 12))
                                        .foregroundStyle(isSel ? accent : theme.inkSecondary)
                                    Text(style.shortLabel)
                                        .font(theme.titleFont(size: 13.5, weight: isSel ? .semibold : .medium))
                                        .foregroundStyle(theme.inkPrimary)
                                }
                                Text(style.rawValue)
                                    .font(.system(size: 11))
                                    .foregroundStyle(theme.inkSecondary)
                            }

                            Spacer()
                        }
                        .padding(12)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(isSel ? theme.accentSoft : theme.surface())
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(isSel ? accent.opacity(0.55) : theme.hairline, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.tactile)

                    if style == .custom && isSel {
                        VStack(alignment: .leading, spacing: 8) {
                            TextField("输入自定义文案或模板，例如 {title} · {days}天", text: $store.menuBarCustomTemplate)
                                .textFieldStyle(.plain)
                                .font(.system(size: 12.5, weight: .medium))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 7.5)
                                .background(
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .fill(theme.surface())
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .strokeBorder(theme.hairline, lineWidth: 1)
                                )

                            HStack(spacing: 6) {
                                Text("插入变量:")
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(theme.inkSecondary)
                                templateTokenChip(label: "名称", token: "{title}")
                                templateTokenChip(label: "天数", token: "{days}")
                                templateTokenChip(label: "日期", token: "{date}")
                                templateTokenChip(label: "农历", token: "{lunar}")
                                templateTokenChip(label: "星期", token: "{weekday}")
                            }
                        }
                        .padding(.horizontal, 6)
                    }
                }
            }
        }
    }

    private func templateTokenChip(label: String, token: String) -> some View {
        Button(action: {
            if store.menuBarCustomTemplate.isEmpty || store.menuBarCustomTemplate.hasSuffix(" ") {
                store.menuBarCustomTemplate += token
            } else {
                store.menuBarCustomTemplate += " " + token
            }
        }) {
            Text("+ \(label)")
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(theme.inkPrimary)
                .padding(.horizontal, 8)
                .padding(.vertical, 3.5)
                .background(Capsule().fill(theme.pillInactive))
        }
        .buttonStyle(.tactile)
    }

    @ViewBuilder
    private var menuBarLivePreviewPill: some View {
        let unit = store.menuBarUseShortUnit ? "d" : "天"
        let text: String = {
            switch store.menuBarTitleStyle {
            case .smart, .pinnedCountdown:
                if let primary = store.primaryMenuBarEvent {
                    let diff = primary.daysDifference(from: store.nowDate)
                    let isElapsed = primary.isElapsedAnniversary(from: store.nowDate)
                    if isElapsed {
                        return "\(primary.title) \(primary.includesToday ? "第" : "已")\(primary.elapsedAnniversaryDays(from: store.nowDate))\(unit)"
                    } else {
                        return "\(primary.title) \(diff >= 0 ? "\(diff)\(unit)" : "\(abs(diff))\(unit)前")"
                    }
                }
                return store.menuBarTitleStyle == .smart ? "CountDown" : "无置顶"
            case .todayLunar:
                let lunar = LunarCalendarHelper.fullLunarMonthDay(for: store.nowDate)
                let term = LunarCalendarHelper.solarTerm(for: store.nowDate)
                return term != nil ? "\(lunar) · \(term!)" : lunar
            case .todayDate:
                let df = DateFormatter()
                df.locale = Locale(identifier: "zh_CN")
                df.dateFormat = "M月d日 E"
                return df.string(from: store.nowDate)
            case .custom:
                let res = store.formattedMenuBarCustomText(for: store.nowDate)
                return res.isEmpty ? "CountDown" : res
            case .iconOnly:
                return ""
            }
        }()
        let iconName: String = {
            switch store.menuBarTitleStyle {
            case .smart, .pinnedCountdown, .custom:
                return store.primaryMenuBarEvent?.icon ?? "hourglass"
            case .todayLunar:
                return "moon.stars.fill"
            case .todayDate:
                return "calendar"
            case .iconOnly:
                return "hourglass"
            }
        }()

        HStack(spacing: 4) {
            if store.menuBarShowIcon || store.menuBarTitleStyle == .iconOnly {
                Image(systemName: iconName)
                    .font(.system(size: 11.5, weight: .semibold))
            }
            if !text.isEmpty {
                Text(text)
                    .font(.system(size: 12, weight: .medium))
            }
        }
        .foregroundStyle(.white) // fixed-dark-surface
        .padding(.horizontal, 11)
        .padding(.vertical, 4.5)
        .background(Capsule().fill(Color(hex: "#3D6373")))
    }

    // MARK: - 3. 日历与节假日
    private var holidaysSection: some View {
        let accent = theme.accent
        return VStack(alignment: .leading, spacing: 16) {
            settingGroupTitle("系统「日历」与「提醒事项」EventKit 同步")

            VStack(alignment: .leading, spacing: 12) {
                // 1. 苹果日历权限
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("苹果「日历」读写权限")
                            .font(.system(size: 13, weight: .medium))
                        Text(eventService.isCalendarAuthorized ? "已授权，可将倒数日镜像写入系统日历并读取外部日程" : "需要授权访问 macOS 原生日历")
                            .font(.system(size: 11))
                            .foregroundStyle(theme.inkSecondary)
                    }

                    Spacer()

                    if eventService.isCalendarAuthorized {
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(theme.positive)
                            Text("已授权")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(theme.positive)
                        }
                    } else {
                        HStack(spacing: 6) {
                            Button("系统设置") {
                                eventService.openSystemPrivacySettings(for: .event)
                            }
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(theme.inkSecondary)
                            .buttonStyle(.tactile)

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
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(theme.onPrimaryButton)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(theme.primaryButtonFill))
                            .buttonStyle(.tactile)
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
                            .foregroundStyle(theme.inkSecondary)
                    }

                    Spacer()

                    if eventService.isRemindersAuthorized {
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(theme.positive)
                            Text("已授权")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(theme.positive)
                        }
                    } else {
                        HStack(spacing: 6) {
                            Button("系统设置") {
                                eventService.openSystemPrivacySettings(for: .reminder)
                            }
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(theme.inkSecondary)
                            .buttonStyle(.tactile)

                            Button("授权提醒事项") {
                                Task {
                                    let granted = await eventService.requestRemindersAccess()
                                    if granted {
                                        eventService.syncTodosToReminders = true
                                        store.triggerAppleSyncNow()
                                    }
                                }
                            }
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(theme.onPrimaryButton)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(theme.primaryButtonFill))
                            .buttonStyle(.tactile)
                        }
                    }
                }

                Rectangle().fill(theme.hairline).frame(height: 1)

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
                            .foregroundStyle(theme.inkSecondary)
                    }
                }
                .toggleStyle(EditorialBouncyToggleStyle(isDark: store.isDarkMode))

                if eventService.isCalendarAuthorized && eventService.syncCountdownsToCalendar && !eventService.availableCalendars.isEmpty {
                    let selectedCal = eventService.availableCalendars.first(where: { $0.id == eventService.targetCalendarId }) ?? eventService.availableCalendars.first
                    HStack {
                        Text("目标日历")
                            .font(.system(size: 12))
                            .foregroundStyle(theme.inkSecondary)
                        Spacer()
                        Menu {
                            ForEach(eventService.availableCalendars) { cal in
                                Button(action: {
                                    eventService.selectTargetCalendar(id: cal.id)
                                }) {
                                    HStack {
                                        Text("\(cal.title) (\(cal.sourceTitle))")
                                        if cal.id == eventService.targetCalendarId {
                                            Image(systemName: "checkmark")
                                        }
                                    }
                                }
                            }
                        } label: {
                            HStack(spacing: 5) {
                                if let selectedCal {
                                    Circle()
                                        .fill(Color(hex: selectedCal.colorHex))
                                        .frame(width: 7, height: 7)
                                }
                                Text(selectedCal.map { "\($0.title) (\($0.sourceTitle))" } ?? "选择日历")
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundStyle(theme.inkPrimary)
                                    .lineLimit(1)
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 8.5, weight: .bold))
                                    .foregroundStyle(theme.inkSecondary)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(theme.pillInactive))
                            .capsuleBorder(theme.hairline, lineWidth: 0.8)
                        }
                        .menuStyle(.borderlessButton)
                        .menuIndicator(.hidden)
                        .fixedSize(horizontal: true, vertical: false)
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
                            .foregroundStyle(theme.inkSecondary)
                    }
                }
                .toggleStyle(EditorialBouncyToggleStyle(isDark: store.isDarkMode))

                if eventService.isRemindersAuthorized && eventService.syncTodosToReminders && !eventService.availableReminderLists.isEmpty {
                    let selectedList = eventService.availableReminderLists.first(where: { $0.id == eventService.targetReminderListId }) ?? eventService.availableReminderLists.first
                    HStack {
                        Text("目标提醒列表")
                            .font(.system(size: 12))
                            .foregroundStyle(theme.inkSecondary)
                        Spacer()
                        Menu {
                            ForEach(eventService.availableReminderLists) { list in
                                Button(action: {
                                    eventService.selectTargetReminderList(id: list.id)
                                }) {
                                    HStack {
                                        Text("\(list.title) (\(list.sourceTitle))")
                                        if list.id == eventService.targetReminderListId {
                                            Image(systemName: "checkmark")
                                        }
                                    }
                                }
                            }
                        } label: {
                            HStack(spacing: 5) {
                                if let selectedList {
                                    Circle()
                                        .fill(Color(hex: selectedList.colorHex))
                                        .frame(width: 7, height: 7)
                                }
                                Text(selectedList.map { "\($0.title) (\($0.sourceTitle))" } ?? "选择提醒列表")
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundStyle(theme.inkPrimary)
                                    .lineLimit(1)
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 8.5, weight: .bold))
                                    .foregroundStyle(theme.inkSecondary)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(theme.pillInactive))
                            .capsuleBorder(theme.hairline, lineWidth: 0.8)
                        }
                        .menuStyle(.borderlessButton)
                        .menuIndicator(.hidden)
                        .fixedSize(horizontal: true, vertical: false)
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
                            .foregroundStyle(theme.inkSecondary)
                    }
                }
                .toggleStyle(EditorialBouncyToggleStyle(isDark: store.isDarkMode))

                // 4. 同步状态与手动触发
                HStack {
                    if let err = eventService.lastSyncError {
                        Text("同步异常：\(err)")
                            .font(.system(size: 11))
                            .foregroundStyle(theme.destructive)
                            .lineLimit(1)
                    } else if let last = eventService.lastSyncTime {
                        Text("上次同步时间：\(formatDate(last))")
                            .font(.system(size: 11))
                            .foregroundStyle(theme.inkSecondary)
                    } else {
                        Text("开启同步后将自动连接苹果日历与提醒事项")
                            .font(.system(size: 11))
                            .foregroundStyle(theme.inkSecondary)
                    }

                    Spacer()

                    Button(action: {
                        store.triggerAppleSyncNow()
                    }) {
                        HStack(spacing: 4) {
                            if eventService.isSyncing {
                                EditorialShimmerView(isDark: store.isDarkMode, cornerRadius: 999)
                                    .frame(width: 44, height: 10)
                            } else {
                                Image(systemName: "arrow.triangle.2.circlepath")
                            }
                            Text(eventService.isSyncing ? "正在同步..." : "立即同步")
                        }
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(accent)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(theme.accentSoft))
                    }
                    .buttonStyle(.tactile)
                    .disabled(eventService.isSyncing)
                }
            }

            Rectangle().fill(theme.hairline).frame(height: 1)

            settingGroupTitle("中国法定节假日与调休校准")

            Toggle(isOn: $holidayService.isAutoSyncEnabled) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("自动网络校准法定节假日与调休")
                        .font(.system(size: 13, weight: .medium))
                    Text("每年自动同步最新国务院放假调休安排，并在日历标注「休/班」")
                        .font(.system(size: 11))
                        .foregroundStyle(theme.inkSecondary)
                }
            }
            .toggleStyle(EditorialBouncyToggleStyle(isDark: store.isDarkMode))

            HStack {
                if let last = holidayService.lastSyncDate {
                    Text("上次同步时间: \(formatDate(last))")
                        .font(.system(size: 11))
                        .foregroundStyle(theme.inkSecondary)
                } else {
                    Text("内置离线高精度放假调休底表生效中")
                        .font(.system(size: 11))
                        .foregroundStyle(theme.inkSecondary)
                }

                Spacer()

                Button(action: {
                    Task {
                        await holidayService.syncHolidayScheduleIfNeeded(force: true)
                    }
                }) {
                    HStack(spacing: 4) {
                        if holidayService.isSyncing {
                            EditorialShimmerView(isDark: store.isDarkMode, cornerRadius: 999)
                                .frame(width: 44, height: 10)
                        } else {
                            Image(systemName: "arrow.triangle.2.circlepath")
                        }
                        Text(holidayService.isSyncing ? "正在校准..." : "立即校准调休")
                    }
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(accent)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(theme.accentSoft))
                }
                .buttonStyle(.tactile)
                .disabled(holidayService.isSyncing)
            }
        }
    }

    // MARK: - 4. 界面设计风格与专注时钟皮肤
    private var themesSection: some View {
        let accent = theme.accent
        return VStack(alignment: .leading, spacing: 16) {
            HStack {
                settingGroupTitle("界面设计风格")
                Spacer()
                Button(action: {
                    withAnimation(.easeInOut(duration: 0.22)) {
                        store.isDarkMode.toggle()
                    }
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: store.isDarkMode ? "moon.fill" : "sun.max.fill")
                            .font(.system(size: 10.5, weight: .semibold))
                        Text(store.isDarkMode ? "外观：深色" : "外观：浅色")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(theme.inkPrimary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(theme.pillInactive))
                    .capsuleBorder(theme.hairline, lineWidth: 0.8)
                }
                .buttonStyle(.tactile)
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(AppDesignStyle.allCases) { style in
                    designStyleCard(style: style)
                }
            }

            Rectangle().fill(theme.hairline).frame(height: 1)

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
                                .font(.system(size: 12.5, weight: isSel ? .semibold : .medium))
                        }
                        .foregroundStyle(isSel ? (theme.style == .native ? theme.onPrimaryButton : theme.onAccent) : theme.inkSecondary)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(
                            Capsule().fill(isSel ? (theme.style == .native ? theme.primaryButtonFill : accent) : theme.pillInactive)
                        )
                    }
                    .buttonStyle(.tactile)
                }
            }

            Rectangle().fill(theme.hairline).frame(height: 1)

            settingGroupTitle("时钟配色主题库")

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                ForEach(ZenClockTheme.allCases) { clockTheme in
                    let isSel = store.zenClockTheme == clockTheme
                    Button(action: {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                            store.zenClockTheme = clockTheme
                        }
                    }) {
                        HStack(spacing: 10) {
                            Circle()
                                .fill(
                                    LinearGradient(
                                        colors: [clockTheme.textColor, clockTheme.accentColor],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .frame(width: 22, height: 22)

                            Text(clockTheme.rawValue)
                                .font(theme.titleFont(size: 13, weight: isSel ? .semibold : .medium))
                                .foregroundStyle(isSel ? theme.inkPrimary : theme.inkSecondary)

                            Spacer()

                            if isSel {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(accent)
                            }
                        }
                        .padding(10)
                        .background(
                            RoundedRectangle(cornerRadius: theme.compactCardRadius, style: .continuous)
                                .fill(isSel ? theme.accentSoft : theme.surface())
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: theme.compactCardRadius, style: .continuous)
                                .strokeBorder(isSel ? accent.opacity(0.6) : theme.hairline, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.tactile)
                }
            }
        }
    }

    private func designStyleCard(style: AppDesignStyle) -> some View {
        let isSel = store.appDesignStyle == style
        let previewTokens = AppThemeTokens(style: style, isDark: store.isDarkMode)

        return Button(action: {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                store.appDesignStyle = style
            }
        }) {
            VStack(alignment: .leading, spacing: 8) {
                // 实时微型界面预览图
                styleMiniPreview(tokens: previewTokens)
                    .frame(height: 68)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(previewTokens.hairline, lineWidth: 0.8)
                    )

                HStack(alignment: .center, spacing: 6) {
                    Text(style.displayName)
                        .font(previewTokens.titleFont(size: 13.5, weight: .bold))
                        .foregroundStyle(theme.inkPrimary)
                        .lineLimit(1)

                    Text(style.shortBadge)
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(isSel ? (theme.style == .native ? theme.onPrimaryButton : theme.onAccent) : theme.inkSecondary)
                        .padding(.horizontal, 5.5)
                        .padding(.vertical, 1.5)
                        .background(Capsule().fill(isSel ? (theme.style == .native ? theme.primaryButtonFill : theme.accent) : theme.pillInactive))

                    Spacer(minLength: 2)

                    if isSel {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(theme.accent)
                    }
                }

                Text(style.tagline)
                    .font(.system(size: 10.5))
                    .foregroundStyle(theme.inkSecondary)
                    .lineLimit(1)
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isSel ? (style == .native ? (theme.isDark ? Color(hex: "#35353A").opacity(0.85) : Color.white.opacity(0.92)) : theme.accentSoft) : theme.surface())
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(isSel ? theme.accent.opacity(theme.isDark && theme.style == .basaltPeriod ? 0.72 : 0.95) : theme.hairline, lineWidth: isSel ? 1.4 : 1)
            )
        }
        .buttonStyle(.tactile(scale: 0.98))
    }

    @ViewBuilder
    private func styleMiniPreview(tokens: AppThemeTokens) -> some View {
        ZStack {
            // 背景画布
            switch tokens.style {
            case .editorialPaper:
                LinearGradient(colors: tokens.canvasGradientColors, startPoint: .topLeading, endPoint: .bottomTrailing)
            case .butterHatch:
                tokens.canvas
            case .native:
                ZStack {
                    tokens.canvas
                    LinearGradient(
                        colors: [tokens.nativeMistColor.opacity(0.95), .clear],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    Circle()
                        .fill(tokens.nativeGlowColor.opacity(tokens.isDark ? 0.25 : 0.55))
                        .frame(width: 72, height: 72)
                        .blur(radius: 18)
                        .offset(x: 68, y: -22)
                }
            case .basaltPeriod:
                tokens.canvas
            }

            // 缩略双栏内容
            HStack(spacing: 8) {
                // 左栏：迷你月历块
                VStack(alignment: .leading, spacing: 5) {
                    Text(tokens.formattedDisplayTitle("11月"))
                        .font(tokens.titleFont(size: 11, weight: .bold))
                        .foregroundStyle(tokens.inkPrimary)

                    HStack(spacing: 4) {
                        ForEach(0..<4, id: \.self) { i in
                            let isToday = i == 1
                            RoundedRectangle(cornerRadius: tokens.style == .butterHatch ? 3 : 4, style: .continuous)
                                .fill(
                                    isToday
                                        ? (tokens.style == .basaltPeriod ? Color.clear : (tokens.style == .butterHatch ? Color(hex: "#F8E098") : tokens.accentSoft))
                                        : (tokens.style == .basaltPeriod ? (tokens.isDark ? Color(hex: "#2B2D30") : Color(hex: "#DCDCDE")) : tokens.pillInactive.opacity(0.65))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: tokens.style == .butterHatch ? 3 : 4, style: .continuous)
                                        .strokeBorder(isToday ? (tokens.style == .butterHatch ? tokens.inkPrimary : (tokens.style == .basaltPeriod ? tokens.inkPrimary : tokens.accent)) : .clear, lineWidth: 1)
                                )
                                .frame(width: 12, height: 14)
                        }
                    }

                    Spacer(minLength: 0)

                    if tokens.style == .butterHatch {
                        SquiggleLine(amplitude: 1.2, wavelength: 6)
                            .stroke(tokens.inkPrimary, lineWidth: 1.1)
                            .frame(width: 44, height: 4)
                    } else {
                        Capsule()
                            .fill(tokens.accent)
                            .frame(width: 30, height: 3)
                    }
                }
                .padding(8)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(
                    RoundedRectangle(cornerRadius: tokens.style == .native ? 12 : 8, style: .continuous)
                        .fill(tokens.style == .basaltPeriod ? Color.clear : (tokens.style == .butterHatch ? tokens.sheetSurface : tokens.surface()))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: tokens.style == .native ? 12 : 8, style: .continuous)
                        .strokeBorder(tokens.style == .basaltPeriod ? Color.clear : (tokens.style == .native ? Color.white.opacity(0.75) : tokens.hairline), lineWidth: 0.7)
                )

                // 右栏：迷你焦点卡
                VStack(alignment: .leading, spacing: 4) {
                    if tokens.style == .basaltPeriod {
                        // 玄武岩单黑卡
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 3) {
                                Circle().fill(Color(hex: "#B49BE6")).frame(width: 6, height: 6)
                                Spacer()
                            }
                            Text("12d.")
                                .font(tokens.numberFont(size: 14, weight: .bold))
                                .foregroundStyle(.white) // fixed-dark-surface
                            Capsule()
                                .fill(Color.white)
                                .frame(width: 24, height: 5)
                        }
                        .padding(7)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(LinearGradient(colors: tokens.heroSlabGradient, startPoint: .topTrailing, endPoint: .bottomLeading))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(tokens.isDark ? Color(hex: "#2A2C2E") : .clear, lineWidth: 1)
                        )
                    } else if tokens.style == .butterHatch {
                        // Butter Hatch 贴纸 + 3:4 画牌
                        HStack(spacing: 5) {
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .fill(Color(hex: "#97A59A"))
                                .frame(width: 16, height: 22)
                                .rotationEffect(.degrees(-4))
                            VStack(alignment: .leading, spacing: 2) {
                                Circle().fill(Color(hex: "#218871")).frame(width: 4, height: 4)
                                Text("12d")
                                    .font(tokens.numberFont(size: 13, weight: .bold))
                                    .foregroundStyle(tokens.inkPrimary)
                                Capsule().fill(tokens.inkPrimary).frame(width: 22, height: 2.5)
                            }
                        }
                        .padding(7)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(tokens.surface())
                                .shadow(color: tokens.shadowColor(), radius: 3, y: 2)
                        )
                        .rotationEffect(.degrees(1.5))
                    } else {
                        // Editorial / Native 焦点卡
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(alignment: .firstTextBaseline, spacing: 2) {
                                Text("12")
                                    .font(tokens.numberFont(size: 15, weight: .bold))
                                    .foregroundStyle(tokens.style == .native ? tokens.inkPrimary : tokens.accent)
                                Text("天")
                                    .font(.system(size: 7.5, weight: .medium))
                                    .foregroundStyle(tokens.inkSecondary)
                            }
                            ZStack(alignment: .leading) {
                                Capsule().fill(tokens.pillInactive).frame(height: 3)
                                Capsule().fill(tokens.accent).frame(width: 26, height: 3)
                                if tokens.style == .native {
                                    Circle()
                                        .fill(tokens.accent)
                                        .frame(width: 5, height: 5)
                                        .offset(x: 24)
                                }
                            }
                            if tokens.style == .native {
                                Capsule()
                                    .fill(tokens.primaryButtonFill)
                                    .frame(width: 28, height: 6)
                            }
                        }
                        .padding(7)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: tokens.style == .native ? 12 : 8, style: .continuous)
                                .fill(tokens.surface())
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: tokens.style == .native ? 12 : 8, style: .continuous)
                                .strokeBorder(tokens.style == .native ? Color.white.opacity(0.8) : tokens.hairline, lineWidth: 0.7)
                        )
                    }
                }
                .frame(width: 78)
            }
            .padding(8)
        }
    }

    private func settingGroupTitle(_ title: String) -> some View {
        Text(title)
            .font(theme.eyebrowFont(size: 10.5, weight: .semibold))
            .tracking(theme.style == .native ? 0 : 1.4)
            .foregroundStyle(theme.inkSecondary)
            .padding(.top, 4)
    }

    private func formatDate(_ date: Date) -> String {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd HH:mm"
        return df.string(from: date)
    }
}
