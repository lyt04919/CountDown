import SwiftUI
import AppKit

// MARK: - 主窗口根视图（融合左日历 64% + 右面板 36% + 弥散极光毛玻璃画布）
struct MainWorkbenchView: View {
    @ObservedObject var store: WorkbenchStore
    var isCompact: Bool = false

    var body: some View {
        ZStack(alignment: .center) {
            // 基础工作台双栏内容
            ZStack(alignment: .topTrailing) {
                // 1. 底层原生 macOS 毛玻璃 + 冷暖双色弥散光斑
                backgroundGlassCanvas

                // 2. 双栏工作台主体
                HStack(spacing: 0) {
                    LeftCalendarPane(store: store, isCompact: isCompact)
                        .frame(minWidth: isCompact ? 405 : 560, maxWidth: .infinity, maxHeight: .infinity)

                    if !store.isSidebarCollapsed {
                        Divider()
                            .overlay(Color.primary.opacity(0.065))

                        RightSidebarPane(store: store, isCompact: isCompact)
                            .frame(width: isCompact ? 314 : 375)
                            .frame(maxHeight: .infinity)
                            .transition(.move(edge: .trailing).combined(with: .opacity))
                    }
                }

                // 3. 当右侧栏被收起时，右上角轻巧的展开按钮
                if store.isSidebarCollapsed {
                    Button(action: {
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.85)) {
                            store.isSidebarCollapsed = false
                        }
                    }) {
                        Label("展开面板", systemImage: "sidebar.right")
                            .font(.system(size: isCompact ? 11 : 12, weight: .semibold))
                            .padding(.horizontal, isCompact ? 8 : 10)
                            .padding(.vertical, isCompact ? 4.5 : 6)
                            .background(.ultraThinMaterial, in: Capsule())
                            .overlay(Capsule().strokeBorder(Color.white.opacity(0.4), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .padding(.top, isCompact ? 12 : 24)
                    .padding(.trailing, isCompact ? 12 : 20)
                }
            }

            // 4. 偏好设置面板（常驻窗口内模态浮层，坚固防脱出，绝不与 macOS MenuBarExtra 冲突）
            if store.isPreferencesSheetPresented {
                Color.black.opacity(store.isDarkMode ? 0.48 : 0.28)
                    .ignoresSafeArea()
                    .transition(.opacity)
                    .onTapGesture {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                            store.isPreferencesSheetPresented = false
                        }
                    }

                SettingsSheetView(store: store)
                    .transition(.asymmetric(
                        insertion: .scale(scale: 0.96).combined(with: .opacity),
                        removal: .scale(scale: 0.98).combined(with: .opacity)
                    ))
            }

            // 5. 分享海报生成工坊模态浮层（纯窗口内原生浮层，点击关闭仅退出海报，绝不触碰并关闭主日历）
            if let event = store.posterTargetEvent {
                Color.black.opacity(store.isDarkMode ? 0.52 : 0.32)
                    .ignoresSafeArea()
                    .transition(.opacity)
                    .onTapGesture {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                            store.posterTargetEvent = nil
                        }
                    }

                PosterStudioSheet(
                    event: event,
                    referenceDate: store.nowDate,
                    onClose: {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                            store.posterTargetEvent = nil
                        }
                    }
                )
                .background(
                    ZStack {
                        VisualEffectBlur(material: .popover, blendingMode: .withinWindow)
                        (store.isDarkMode
                            ? Color(red: 0.12, green: 0.13, blue: 0.18).opacity(0.96)
                            : Color(red: 0.98, green: 0.985, blue: 0.995).opacity(0.97))
                    }
                )
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .shadow(color: Color.black.opacity(store.isDarkMode ? 0.45 : 0.22), radius: 30, x: 0, y: 12)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(Color.primary.opacity(store.isDarkMode ? 0.14 : 0.08), lineWidth: 1)
                )
                .transition(.asymmetric(
                    insertion: .scale(scale: 0.96).combined(with: .opacity),
                    removal: .scale(scale: 0.98).combined(with: .opacity)
                ))
            }
        }
        .background {
            if !isCompact {
                WindowConfigurator(isFloatingOnTop: store.isWindowPinnedOnTop)
            }
        }
        .preferredColorScheme(store.isDarkMode ? .dark : .light)
    }

    // MARK: - 弥散极光毛玻璃背景画布
    private var backgroundGlassCanvas: some View {
        ZStack {
            VisualEffectBlur(material: .hudWindow, blendingMode: .behindWindow)
                .ignoresSafeArea()

            // 半透明底色覆盖层
            (store.isDarkMode
                ? Color(red: 0.09, green: 0.10, blue: 0.14).opacity(0.82)
                : Color(red: 0.965, green: 0.973, blue: 0.992).opacity(0.84))
                .ignoresSafeArea()

            // 弥散光斑
            GeometryReader { geo in
                Circle()
                    .fill(Color(hex: "#3B82F6").opacity(store.isDarkMode ? 0.16 : 0.12))
                    .frame(width: isCompact ? 220 : 320, height: isCompact ? 220 : 320)
                    .blur(radius: isCompact ? 45 : 65)
                    .offset(x: isCompact ? 60 : 120, y: isCompact ? -30 : -60)

                Circle()
                    .fill(Color(hex: "#FB923C").opacity(store.isDarkMode ? 0.14 : 0.16))
                    .frame(width: isCompact ? 240 : 340, height: isCompact ? 240 : 340)
                    .blur(radius: isCompact ? 50 : 70)
                    .offset(x: geo.size.width - (isCompact ? 180 : 260), y: geo.size.height - (isCompact ? 150 : 220))
            }
            .allowsHitTesting(false)
        }
    }
}

// MARK: - 原生 AppKit 独立桌面大窗口管理器（按需手动呼出，默认关闭，绝不在后台自动弹出遮挡壁纸）
@MainActor
final class MainWindowManager: NSObject, NSWindowDelegate {
    static let shared = MainWindowManager()
    private var window: NSWindow?
    private(set) var hasUserEverExpanded: Bool = false

    func markExpandedByUser() {
        hasUserEverExpanded = true
    }

    func show(store: WorkbenchStore) {
        hasUserEverExpanded = true
        // 1. 立即隐藏上方菜单栏日历浮窗，杜绝重叠遮挡
        dismissMenuBarWindows()

        // 2. 如果窗口已存在，精准居中于屏幕并呼至最前台
        if let existing = window {
            existing.level = store.isWindowPinnedOnTop ? .floating : .normal
            centerWindowOnActiveScreen(existing)
            existing.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
                self?.dismissMenuBarWindows()
            }
            return
        }

        // 3. 构建独立桌面大窗口
        let contentView = MainWorkbenchView(store: store, isCompact: false)
            .frame(minWidth: 960, idealWidth: 1040, minHeight: 620, idealHeight: 650)

        let hostingController = NSHostingController(rootView: contentView)
        let newWindow = NSWindow(contentViewController: hostingController)
        newWindow.title = "CountDown 倒数日历"
        newWindow.titlebarAppearsTransparent = true
        newWindow.titleVisibility = .hidden
        newWindow.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        newWindow.isOpaque = false
        newWindow.backgroundColor = .clear
        newWindow.isMovableByWindowBackground = true
        newWindow.level = store.isWindowPinnedOnTop ? .floating : .normal
        newWindow.delegate = self

        self.window = newWindow

        // 关键：在居中前赋予明确的初始化窗口内容尺寸，杜绝未布局前的 1x32 错误尺寸
        newWindow.setContentSize(NSSize(width: 1040, height: 650))

        // 4. 精确居中于当前主屏幕可用工作区中央（避开顶部菜单栏与底部程序坞）
        centerWindowOnActiveScreen(newWindow)

        newWindow.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        // 5. 延迟一帧再次确保菜单栏弹窗彻底关闭
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
            self?.dismissMenuBarWindows()
        }
    }

    private func dismissMenuBarWindows() {
        for w in NSApp.windows where w != self.window {
            w.orderOut(nil)
        }
        NSApp.sendAction(#selector(NSPopover.performClose(_:)), to: nil, from: nil)
    }

    private func centerWindowOnActiveScreen(_ win: NSWindow) {
        let screen = NSScreen.main ?? NSScreen.screens.first ?? win.screen
        guard let screen = screen else {
            win.center()
            return
        }
        let visibleFrame = screen.visibleFrame
        var windowSize = win.frame.size
        if windowSize.width < 500 || windowSize.height < 400 {
            windowSize = CGSize(width: 1040, height: 650)
            win.setContentSize(windowSize)
        }
        let newOrigin = CGPoint(
            x: visibleFrame.origin.x + max((visibleFrame.width - windowSize.width) / 2.0, 0),
            y: visibleFrame.origin.y + max((visibleFrame.height - windowSize.height) / 2.0, 0)
        )
        win.setFrameOrigin(newOrigin)
    }

    func close() {
        window?.orderOut(nil)
        hasUserEverExpanded = false
    }

    func windowWillClose(_ notification: Notification) {
        window = nil
        hasUserEverExpanded = false
    }

    var isWindowVisible: Bool {
        return window?.isVisible ?? false
    }
}

// MARK: - 原生 AppKit 全屏沉浸专注窗口管理器 (Zen Mode)
@MainActor
final class ZenWindowManager: NSObject, NSWindowDelegate {
    static let shared = ZenWindowManager()
    private var window: NSWindow?
    private weak var store: WorkbenchStore?
    private var wasMainWindowOpen: Bool = false
    private var isClosing: Bool = false

    func show(store: WorkbenchStore) {
        self.store = store
        self.isClosing = false
        self.wasMainWindowOpen = MainWindowManager.shared.isWindowVisible
        store.isZenModeActive = true

        // 1. 关闭普通桌面主窗口，避免重叠
        MainWindowManager.shared.close()

        // 2. 彻底隐藏菜单栏小窗及其他辅助窗口，确保全屏沉浸纯净
        for win in NSApp.windows where win != self.window {
            win.orderOut(nil)
        }

        if let existing = window {
            existing.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            if !existing.styleMask.contains(.fullScreen) {
                existing.toggleFullScreen(nil)
            }
            return
        }

        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return }

        let zenView = ZenModeOverlayView(store: store)
            .preferredColorScheme(.dark)
            .ignoresSafeArea()

        let hostingController = NSHostingController(rootView: zenView)
        let newWindow = NSWindow(
            contentRect: screen.frame,
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        newWindow.title = "CountDown 沉浸专注"
        newWindow.titlebarAppearsTransparent = true
        newWindow.titleVisibility = .hidden
        newWindow.isOpaque = true
        newWindow.backgroundColor = NSColor(red: 0.04, green: 0.04, blue: 0.05, alpha: 1.0)
        newWindow.contentViewController = hostingController
        newWindow.isMovableByWindowBackground = true
        newWindow.collectionBehavior = [.fullScreenPrimary, .canJoinAllSpaces]
        newWindow.delegate = self

        self.window = newWindow
        newWindow.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        // 自动平滑进入 macOS 原生全屏
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self, weak newWindow] in
            guard let self = self, !self.isClosing, let win = newWindow, self.window === win else { return }
            if !win.styleMask.contains(.fullScreen) {
                win.toggleFullScreen(nil)
            }
        }
    }

    func close() {
        guard !isClosing else { return }
        isClosing = true
        store?.isZenModeActive = false

        guard let win = window else {
            isClosing = false
            return
        }

        if win.styleMask.contains(.fullScreen) {
            win.toggleFullScreen(nil)
            // 统一由 windowDidExitFullScreen 收口隐藏与主窗口恢复
        } else {
            finishClosing(win)
        }
    }

    private func finishClosing(_ win: NSWindow) {
        win.orderOut(nil)
        if self.window === win {
            self.window = nil
        }
        self.isClosing = false
        if wasMainWindowOpen, let store = self.store {
            wasMainWindowOpen = false
            MainWindowManager.shared.show(store: store)
        }
    }

    func windowWillClose(_ notification: Notification) {
        store?.isZenModeActive = false
        window = nil
        isClosing = false
        if wasMainWindowOpen, let store = self.store {
            wasMainWindowOpen = false
            MainWindowManager.shared.show(store: store)
        }
    }

    func windowDidExitFullScreen(_ notification: Notification) {
        guard let win = (notification.object as? NSWindow) ?? self.window else { return }
        store?.isZenModeActive = false
        finishClosing(win)
    }
}

// MARK: - 原生 AppKit 代理（常驻菜单栏 Accessory 模式，不在 Dock 显示，支持重新打开与小组件深链唤起）
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    weak var store: WorkbenchStore? {
        didSet {
            if let url = pendingDeepLinkURL, let store = store {
                pendingDeepLinkURL = nil
                DispatchQueue.main.async {
                    self.handleDeepLink(url, store: store)
                }
            }
        }
    }
    private var pendingDeepLinkURL: URL?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        // 关键：启动时不打开任何独立桌面窗口，保持桌面清爽干净
        closeAllDesktopWindows()
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        guard let url = urls.first(where: { $0.scheme?.lowercased() == "countdown" }) else { return }
        if let store = store {
            handleDeepLink(url, store: store)
        } else {
            pendingDeepLinkURL = url
        }
    }

    private func handleDeepLink(_ url: URL, store: WorkbenchStore) {
        MainWindowManager.shared.show(store: store)
        store.openFromDeepLink(url)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        // 用户再次从访达/Spotlight 打开应用时的调度逻辑：
        // 1. 如果用户主动点击过放大按钮展开了大窗口，且大窗口未被关闭，则激活大窗口
        if MainWindowManager.shared.hasUserEverExpanded && MainWindowManager.shared.isWindowVisible {
            if let store = store {
                MainWindowManager.shared.show(store: store)
            }
        } else {
            // 2. 否则（没有点击放大按钮时），严格打开菜单栏中下拉的紧凑页面，绝不打开放大后的页面
            openMenuBarDropdown()
        }
        return true
    }

    func openMenuBarDropdown() {
        // 如果菜单栏浮窗已经处于展开状态，保持前台即可
        if store?.isCompactMenuBarPresented == true {
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        // 1. 尝试使用 NSSceneStatusItem 私有扩展接口激活状态栏会话 (macOS 13+)
        let sel = Selector(("_statusItems"))
        if NSStatusBar.system.responds(to: sel),
           let result = NSStatusBar.system.perform(sel),
           let ptrArray = result.takeUnretainedValue() as? NSPointerArray {
            for i in 0..<ptrArray.count {
                if let ptr = ptrArray.pointer(at: i) {
                    let obj = Unmanaged<AnyObject>.fromOpaque(ptr).takeUnretainedValue()
                    let reqSel = Selector(("_requestExpandedInterfaceSession"))
                    if obj.responds(to: reqSel) {
                        _ = obj.perform(reqSel)
                    }
                }
            }
        }

        // 2. 通过状态栏按钮模拟点击
        if let btn = findStatusBarButton() {
            btn.performClick(nil)
        }

        // 3. AppleScript 瞬时兜底模拟点击系统状态栏图标（确保 100% 呼出菜单栏下拉）
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
            guard let self = self, self.store?.isCompactMenuBarPresented != true else { return }
            let script = """
            tell application "System Events"
                tell process "CountDown"
                    if exists (menu bar item 1 of menu bar 2) then
                        click menu bar item 1 of menu bar 2
                    end if
                end tell
            end tell
            """
            if let appleScript = NSAppleScript(source: script) {
                var err: NSDictionary?
                appleScript.executeAndReturnError(&err)
            }
        }
    }

    private func findStatusBarButton() -> NSStatusBarButton? {
        let sel = Selector(("_statusItems"))
        if NSStatusBar.system.responds(to: sel),
           let result = NSStatusBar.system.perform(sel),
           let ptrArray = result.takeUnretainedValue() as? NSPointerArray {
            for i in 0..<ptrArray.count {
                if let ptr = ptrArray.pointer(at: i) {
                    let obj = Unmanaged<AnyObject>.fromOpaque(ptr).takeUnretainedValue()
                    if let item = obj as? NSStatusItem, let btn = item.button {
                        return btn
                    }
                }
            }
        }
        for win in NSApp.windows where win.className.contains("StatusBar") {
            if let cv = win.contentView {
                func search(in view: NSView) -> NSStatusBarButton? {
                    if let btn = view as? NSStatusBarButton { return btn }
                    for sub in view.subviews {
                        if let found = search(in: sub) { return found }
                    }
                    return nil
                }
                if let btn = search(in: cv) {
                    return btn
                }
            }
        }
        return nil
    }

    func closeAllDesktopWindows() {
        MainWindowManager.shared.close()
        ZenWindowManager.shared.close()
        for window in NSApp.windows where !window.className.contains("StatusBar") {
            window.orderOut(nil)
        }
    }
}

// MARK: - macOS 原生应用入口（仅常驻菜单栏 MenuBarExtra，按需呼出独立大窗口）
@main
struct CountDownApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var store = WorkbenchStore()

    init() {
        NSApplication.shared.setActivationPolicy(.accessory)
    }

    var body: some Scene {
        // 电脑顶部 macOS 菜单栏常驻图标 (MenuBarExtra - 直接挂载紧凑双栏日历工作台)
        MenuBarExtra {
            MainWorkbenchView(store: store, isCompact: true)
                .frame(width: 720, height: 485)
                .onAppear {
                    store.isCompactMenuBarPresented = true
                    appDelegate.store = store
                    // 菜单栏打开时，坚决不显示后面的独立大窗口，保证桌面干净
                    MainWindowManager.shared.close()
                    if store.isFocusRunning {
                        store.mainTab = .focusTimer
                    }
                }
                .onDisappear {
                    store.isCompactMenuBarPresented = false
                }
        } label: {
            menuBarLabelView
                .onAppear {
                    appDelegate.store = store
                }
        }
        .menuBarExtraStyle(.window)
    }

    @ViewBuilder
    private var menuBarLabelView: some View {
        if store.isFocusRunning && (store.menuBarTitleStyle == .smart || store.menuBarTitleStyle == .iconOnly) {
            HStack(spacing: 4) {
                Image(systemName: store.currentPomodoroPhase.icon)
                Text("\(store.currentPomodoroPhase.rawValue) \(store.formattedFocusTimer)")
            }
        } else {
            switch store.menuBarTitleStyle {
            case .smart:
                if let primary = store.primaryMenuBarEvent {
                    let diff = primary.daysDifference(from: store.nowDate)
                    let isElapsed = primary.isElapsedAnniversary(from: store.nowDate)
                    HStack(spacing: 3) {
                        Image(systemName: primary.icon)
                        if isElapsed {
                            Text("\(primary.title) \(primary.includesToday ? "第" : "已")\(primary.elapsedAnniversaryDays(from: store.nowDate))d")
                        } else {
                            Text("\(primary.title) \(diff >= 0 ? "\(diff)d" : "\(abs(diff))d前")")
                        }
                    }
                } else {
                    Label("CountDown", systemImage: "hourglass")
                }
            case .pinnedCountdown:
                if let primary = store.primaryMenuBarEvent {
                    let diff = primary.daysDifference(from: store.nowDate)
                    let isElapsed = primary.isElapsedAnniversary(from: store.nowDate)
                    HStack(spacing: 3) {
                        Image(systemName: primary.icon)
                        if isElapsed {
                            Text("\(primary.title) \(primary.includesToday ? "第" : "已")\(primary.elapsedAnniversaryDays(from: store.nowDate))天")
                        } else {
                            Text("\(primary.title) \(diff >= 0 ? "\(diff)天" : "\(abs(diff))天前")")
                        }
                    }
                } else {
                    HStack(spacing: 3) {
                        Image(systemName: "hourglass")
                        Text("无置顶")
                    }
                }
            case .todayLunar:
                let lunar = LunarCalendarHelper.fullLunarMonthDay(for: store.nowDate)
                let term = LunarCalendarHelper.solarTerm(for: store.nowDate)
                HStack(spacing: 3) {
                    Image(systemName: "moon.stars.fill")
                    Text(term != nil ? "\(lunar) · \(term!)" : lunar)
                }
            case .todayDate:
                HStack(spacing: 3) {
                    Image(systemName: "calendar")
                    Text(formattedTodayChinese)
                }
            case .iconOnly:
                Image(systemName: "hourglass")
            }
        }
    }

    private var formattedTodayChinese: String {
        let df = DateFormatter()
        df.locale = Locale(identifier: "zh_CN")
        df.dateFormat = "M月d日 E"
        return df.string(from: store.nowDate)
    }
}
