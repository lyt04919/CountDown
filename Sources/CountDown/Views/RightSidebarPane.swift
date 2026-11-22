import SwiftUI

// MARK: - 右栏：三合一胶囊分段控制器 + 倒数日卡片列表 + 待办清单 + 沉浸专注计时
struct RightSidebarPane: View {
    @ObservedObject var store: WorkbenchStore
    @ObservedObject private var systemEvents = SystemEventService.shared
    var isCompact: Bool = false

    // 快速新建倒数日状态
    @State private var isAddingExpanded: Bool = false
    @State private var newTitle: String = ""
    @State private var newDate: Date = Calendar.current.date(byAdding: .day, value: 7, to: Date()) ?? Date()
    @State private var newCategory: EventCategory = .custom
    @State private var newColorHex: String = "#F9572A"
    @State private var newIcon: String = "heart.fill"
    @State private var isNewPinned: Bool = false

    // 快速新建待办状态
    @State private var newTodoTitle: String = ""
    @State private var newTodoPriority: TodoPriority = .normal
    @State private var editingTodo: TodoItem? = nil
    @State private var isCompletedTodosExpanded: Bool = true
    @State private var isDraftDatePopoverPresented: Bool = false
    @State private var isSelectedDatePopoverPresented: Bool = false
    @State private var draftHasSpecificTime: Bool = false
    @State private var draftTimeValue: Date = Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: Date()) ?? Date()
    @FocusState private var isTodoInputFocused: Bool
    @Namespace private var topTabNamespace
    @Namespace private var todoFilterNamespace

    private let presetPalette: [(icon: String, hex: String)] = [
        ("heart.fill", "#F9572A"),
        ("leaf.fill", "#2563EB"),
        ("gift.fill", "#8B5CF6"),
        ("sparkles", "#10B981"),
        ("airplane", "#F59E0B"),
        ("creditcard.fill", "#EC4899"),
        ("briefcase.fill", "#3B82F6"),
        ("flag.fill", "#EF4444")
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

                // 2. 主体三视图切换（附带平滑渐隐缩放过渡）
                ZStack {
                    switch store.mainTab {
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
                    Divider()
                        .overlay(Color.primary.opacity(0.06))
                        .padding(.vertical, isCompact ? 4 : 8)

                    focusTimerMiniBar
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, (store.isAddCountdownViewActive || store.selectedDetailEventId != nil) ? 0 : (isCompact ? 10 : 20))
        .padding(.top, (store.isAddCountdownViewActive || store.selectedDetailEventId != nil) ? 0 : (isCompact ? 12 : 26))
        .padding(.bottom, (store.isAddCountdownViewActive || store.selectedDetailEventId != nil) ? 0 : (isCompact ? 8 : 16))
        .sheet(item: $store.editingEvent) { event in
            AddOrEditCountdownView(
                store: store,
                initialEvent: event,
                isCompact: false,
                onSave: {
                    store.editingEvent = nil
                },
                onCancel: {
                    store.editingEvent = nil
                }
            )
            .padding(14)
            .frame(width: 380, height: 600)
        }
        .sheet(item: $editingTodo) { todo in
            TodoEditSheetView(
                todo: todo,
                isDarkMode: store.isDarkMode,
                onSave: { updated in
                    store.updateTodo(updated)
                    editingTodo = nil
                },
                onDelete: {
                    store.deleteTodo(todo)
                    editingTodo = nil
                },
                onCancel: {
                    editingTodo = nil
                }
            )
        }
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
        HStack(spacing: 8) {
            // 苹果风三合一胶囊分段切换器
            HStack(spacing: 2) {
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
            .padding(3)
            .background(
                Capsule()
                    .fill(Color.primary.opacity(store.isDarkMode ? 0.10 : 0.055))
            )
            .overlay(
                Capsule()
                    .strokeBorder(Color.white.opacity(store.isDarkMode ? 0.1 : 0.5), lineWidth: 1)
            )

            Spacer()

            // 右上角功能按钮组
            HStack(spacing: isCompact ? 5 : 6) {
                if isCompact {
                    toolbarIconButton(
                        systemImage: "arrow.up.left.and.arrow.down.right",
                        isActive: false,
                        help: "在独立桌面大窗口中打开"
                    ) {
                        MainWindowManager.shared.show(store: store)
                    }

                    toolbarIconButton(
                        systemImage: "photo.artframe",
                        isActive: false,
                        help: "打开分享海报工坊"
                    ) {
                        store.posterTargetEvent = store.primaryMenuBarEvent
                    }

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
                            .foregroundStyle(.secondary)
                            .frame(width: isCompact ? 22 : 28, height: isCompact ? 22 : 28)
                            .background(
                                RoundedRectangle(cornerRadius: isCompact ? 6 : 8, style: .continuous)
                                    .fill(Color.primary.opacity(store.isDarkMode ? 0.08 : 0.045))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: isCompact ? 6 : 8, style: .continuous)
                                    .strokeBorder(Color.white.opacity(store.isDarkMode ? 0.1 : 0.6), lineWidth: 1)
                            )
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()
                    .help("更多选项与设置")
                } else {
                    toolbarIconButton(
                        systemImage: store.isWindowPinnedOnTop ? "pin.fill" : "pin",
                        isActive: store.isWindowPinnedOnTop,
                        help: "将主窗口置顶在所有窗口最前方"
                    ) {
                        store.isWindowPinnedOnTop.toggle()
                    }

                    toolbarIconButton(
                        systemImage: "photo.artframe",
                        isActive: false,
                        help: "打开分享海报工坊"
                    ) {
                        store.posterTargetEvent = store.primaryMenuBarEvent
                    }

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
        Button(action: action) {
            HStack(spacing: isCompact ? 3 : 4) {
                Image(systemName: systemImage)
                    .font(.system(size: isCompact ? 9.5 : 11, weight: .bold))
                Text(title)
                    .font(.system(size: isCompact ? 10.5 : 12, weight: isSelected ? .bold : .medium))
            }
            .foregroundStyle(isSelected ? (store.isDarkMode ? Color.white : Color(hex: "#1E293B")) : .secondary)
            .padding(.horizontal, isCompact ? 7 : 11)
            .padding(.vertical, isCompact ? 4 : 5.5)
            .background {
                if isSelected {
                    Capsule()
                        .fill(store.isDarkMode ? Color.white.opacity(0.18) : Color.white)
                        .shadow(color: Color.black.opacity(store.isDarkMode ? 0.25 : 0.08), radius: 2.5, x: 0, y: 1)
                        .matchedGeometryEffect(id: "topTabPill", in: topTabNamespace)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private var todoSyncStatusButton: some View {
        let isConnected = systemEvents.isRemindersAuthorized && systemEvents.syncTodosToReminders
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
            HStack(spacing: 3.5) {
                Circle()
                    .fill(isConnected ? Color(hex: "#10B981") : Color(hex: "#F9572A"))
                    .frame(width: 5.5, height: 5.5)
                Image(systemName: "arrow.triangle.2.circlepath")
                    .font(.system(size: isCompact ? 9 : 10, weight: .semibold))
                if !isConnected {
                    Text(isCompact ? "同步" : "连接提醒")
                        .font(.system(size: isCompact ? 9.5 : 10.5, weight: .semibold))
                }
            }
            .foregroundStyle(isConnected ? Color(hex: "#10B981") : Color(hex: "#F9572A"))
            .padding(.horizontal, isCompact ? 5.5 : 7)
            .padding(.vertical, 4)
            .background(
                Capsule().fill((isConnected ? Color(hex: "#10B981") : Color(hex: "#F9572A")).opacity(store.isDarkMode ? 0.16 : 0.10))
            )
        }
        .buttonStyle(.plain)
        .help(isConnected
              ? "已连接苹果「提醒事项」（点击立即同步）"
              : "尚未连接苹果「提醒事项」，点击授权并开启待办双向同步")
    }

    private func todoModeTabButton(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: isCompact ? 10 : 11.5, weight: isSelected ? .bold : .medium))
                .foregroundStyle(isSelected ? (store.isDarkMode ? Color.white : Color(hex: "#1E293B")) : .secondary)
                .padding(.horizontal, isCompact ? 7 : 11)
                .padding(.vertical, isCompact ? 3.5 : 4.5)
                .background {
                    if isSelected {
                        Capsule()
                            .fill(store.isDarkMode ? Color.white.opacity(0.18) : Color.white)
                            .shadow(color: Color.black.opacity(store.isDarkMode ? 0.25 : 0.08), radius: 2.5, x: 0, y: 1)
                            .matchedGeometryEffect(id: "todoFilterPill", in: todoFilterNamespace)
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func toolbarIconButton(systemImage: String, isActive: Bool, help: String, action: @escaping () -> Void) -> some View {
        let accentBlue = Color(hex: "#2563EB")
        let btnSize: CGFloat = isCompact ? 22 : 28
        return Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: isCompact ? 10.5 : 12.5, weight: .medium))
                .foregroundStyle(isActive ? accentBlue : .secondary)
                .frame(width: btnSize, height: btnSize)
                .background(
                    RoundedRectangle(cornerRadius: isCompact ? 6 : 8, style: .continuous)
                        .fill(isActive ? accentBlue.opacity(0.14) : Color.primary.opacity(store.isDarkMode ? 0.08 : 0.045))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: isCompact ? 6 : 8, style: .continuous)
                        .strokeBorder(isActive ? accentBlue.opacity(0.45) : Color.white.opacity(store.isDarkMode ? 0.1 : 0.6), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .help(help)
    }

    // MARK: - 倒数日主面板（横向二级分类栏 + 智能添加框 + 卡片列表）
    private var countdownSection: some View {
        VStack(spacing: isCompact ? 8 : 12) {
            // 二级分类标签与工作日/自然日切换
            HStack(spacing: 8) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: isCompact ? 4 : 6) {
                        ForEach(EventCategory.allCases) { category in
                            let active = store.selectedCategory == category
                            Button(action: {
                                withAnimation(.spring(response: 0.22, dampingFraction: 0.8)) {
                                    store.selectedCategory = category
                                }
                            }) {
                                Text(category.rawValue)
                                    .font(.system(size: isCompact ? 11 : 12, weight: active ? .bold : .medium))
                                    .foregroundStyle(active ? Color(hex: "#2563EB") : .secondary)
                                    .padding(.horizontal, isCompact ? 8 : 10)
                                    .padding(.vertical, isCompact ? 3.5 : 4.5)
                                    .background(
                                        Capsule()
                                            .fill(active ? Color(hex: "#2563EB").opacity(store.isDarkMode ? 0.22 : 0.12) : Color.clear)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 1)
                }

                // 自然日 / 仅工作日 切换胶囊
                Button(action: {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                        store.showWorkdaysOnly.toggle()
                    }
                }) {
                    HStack(spacing: 3) {
                        Image(systemName: store.showWorkdaysOnly ? "briefcase.fill" : "calendar")
                            .font(.system(size: isCompact ? 9.5 : 10.5))
                        Text(store.showWorkdaysOnly ? "仅工作日" : "自然日")
                            .font(.system(size: isCompact ? 10.5 : 11, weight: .semibold))
                    }
                    .padding(.horizontal, isCompact ? 7.5 : 9)
                    .padding(.vertical, isCompact ? 3.5 : 4.5)
                    .background(
                        Capsule().fill(store.showWorkdaysOnly ? Color(hex: "#2563EB").opacity(store.isDarkMode ? 0.24 : 0.12) : Color.primary.opacity(0.05))
                    )
                    .foregroundStyle(store.showWorkdaysOnly ? Color(hex: "#2563EB") : .secondary)
                }
                .buttonStyle(.plain)
                .help("点击切换：按自然日计算 / 仅算工作日")
            }
            .padding(.bottom, 1)

            // 「+ 添加倒数日」极简高质感入口胶囊
            Button(action: {
                store.addCountdownPreloadedDate = store.selectedDate
                store.selectedDetailEventId = nil
                withAnimation(.spring(response: 0.32, dampingFraction: 0.85)) {
                    store.isAddCountdownViewActive = true
                }
            }) {
                HStack(spacing: isCompact ? 8 : 10) {
                    ZStack {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [Color(hex: "#2563EB"), Color(hex: "#3B82F6")],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: isCompact ? 20 : 24, height: isCompact ? 20 : 24)

                        Image(systemName: "plus")
                            .font(.system(size: isCompact ? 9.5 : 11, weight: .bold))
                            .foregroundStyle(.white)
                    }

                    Text("添加倒数日...")
                        .font(.system(size: isCompact ? 12 : 13, weight: .semibold))
                        .foregroundStyle(.primary)

                    Spacer()

                    Text("自定义 · 公农历")
                        .font(.system(size: isCompact ? 10 : 11))
                        .foregroundStyle(.secondary.opacity(0.8))

                    Image(systemName: "chevron.right")
                        .font(.system(size: isCompact ? 9.5 : 10.5, weight: .bold))
                        .foregroundStyle(.tertiary)
                }
                .padding(.horizontal, isCompact ? 10 : 13)
                .padding(.vertical, isCompact ? 6.5 : 9)
                .background(
                    RoundedRectangle(cornerRadius: isCompact ? 10 : 14, style: .continuous)
                        .fill(Color.white.opacity(store.isDarkMode ? 0.07 : 0.72))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: isCompact ? 10 : 14, style: .continuous)
                        .strokeBorder(Color.white.opacity(store.isDarkMode ? 0.12 : 0.85), lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(store.isDarkMode ? 0.15 : 0.03), radius: 6, x: 0, y: 2)
            }
            .buttonStyle(.plain)

            // 搜索过滤与多维排序工具条
            HStack(spacing: 8) {
                // 搜索框
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)

                    TextField("搜索倒数日...", text: $store.countdownSearchText)
                        .textFieldStyle(.plain)
                        .font(.system(size: isCompact ? 11 : 11.5))

                    if !store.countdownSearchText.isEmpty {
                        Button(action: { store.countdownSearchText = "" }) {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, isCompact ? 8 : 9)
                .padding(.vertical, isCompact ? 4.5 : 5)
                .background(
                    RoundedRectangle(cornerRadius: isCompact ? 8 : 10, style: .continuous)
                        .fill(Color.primary.opacity(store.isDarkMode ? 0.08 : 0.04))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: isCompact ? 8 : 10, style: .continuous)
                        .strokeBorder(Color.white.opacity(store.isDarkMode ? 0.1 : 0.6), lineWidth: 0.8)
                )

                // 排序菜单按钮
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
                    HStack(spacing: 3.5) {
                        Image(systemName: store.countdownSortOption.icon)
                            .font(.system(size: isCompact ? 9.5 : 10.5))
                        Text(store.countdownSortOption.rawValue)
                            .font(.system(size: isCompact ? 10.5 : 11, weight: .semibold))
                    }
                    .padding(.horizontal, isCompact ? 7 : 8)
                    .padding(.vertical, isCompact ? 4.5 : 5)
                    .background(
                        RoundedRectangle(cornerRadius: isCompact ? 8 : 10, style: .continuous)
                            .fill(Color.primary.opacity(store.isDarkMode ? 0.08 : 0.04))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: isCompact ? 8 : 10, style: .continuous)
                            .strokeBorder(Color.white.opacity(store.isDarkMode ? 0.1 : 0.6), lineWidth: 0.8)
                    )
                    .foregroundStyle(.secondary)
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
            }

            // 倒数日卡片滚动列表
            ScrollView(.vertical, showsIndicators: false) {
                if store.filteredCountdowns.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 24))
                            .foregroundStyle(.tertiary)
                        Text(store.countdownSearchText.isEmpty ? "当前分类暂无倒数日" : "未找到匹配「\(store.countdownSearchText)」的倒数日")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: 120)
                    .padding(.vertical, 24)
                } else {
                    LazyVStack(spacing: isCompact ? 7 : 10) {
                        ForEach(store.filteredCountdowns) { event in
                            CountdownCardRow(
                                event: event,
                                nowDate: store.nowDate,
                                showWorkdaysOnly: store.showWorkdaysOnly,
                                isDarkMode: store.isDarkMode,
                                isPrimary: store.primaryMenuBarEvent?.id == event.id,
                                isCompact: isCompact,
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

                    todoModeTabButton(title: "选中日期", isSelected: store.todoFilterMode == .selectedDay) {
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
                    Capsule().fill(Color.primary.opacity(store.isDarkMode ? 0.09 : 0.055))
                )
                .overlay(
                    Capsule().strokeBorder(Color.white.opacity(store.isDarkMode ? 0.1 : 0.5), lineWidth: 1)
                )

                Spacer(minLength: 2)

                // 完成率微胶囊附带微环形进度条（按当前筛选作用域计算，数字与弧度平滑过渡）
                HStack(spacing: 4) {
                    Circle()
                        .stroke(Color.primary.opacity(0.12), lineWidth: 2)
                        .frame(width: 12, height: 12)
                        .overlay(
                            Circle()
                                .trim(from: 0, to: CGFloat(stats.ratio))
                                .stroke(Color(hex: "#10B981"), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                                .animation(.spring(response: 0.4, dampingFraction: 0.82), value: stats.ratio)
                        )

                    Text(stats.total == 0 ? "0/0" : "\(stats.completed)/\(stats.total) · \(pct)%")
                        .font(.system(size: isCompact ? 10 : 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(.secondary)
                        .contentTransition(.numericText())
                        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: stats.completed)
                        .lineLimit(1)
                }
                .padding(.horizontal, isCompact ? 6 : 8)
                .padding(.vertical, 4)
                .background(
                    Capsule().fill(Color.primary.opacity(store.isDarkMode ? 0.06 : 0.04))
                )
                .help("当前视图完成进度：\(stats.completed)/\(stats.total)（\(pct)%）")

                todoSyncStatusButton
            }

            // 1.5「选中日期」专属任意日期导航条（支持前后翻天或点击打开月历选任意天）
            if store.todoFilterMode == .selectedDay {
                HStack(spacing: 6) {
                    Button(action: { shiftSelectedDay(by: -1) }) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.secondary)
                            .frame(width: 22, height: 22)
                            .background(Circle().fill(Color.primary.opacity(0.05)))
                    }
                    .buttonStyle(.plain)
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
                        .foregroundStyle(Color(hex: "#2563EB"))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Color(hex: "#2563EB").opacity(store.isDarkMode ? 0.18 : 0.10)))
                    }
                    .buttonStyle(.plain)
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
                            onDone: { isSelectedDatePopoverPresented = false }
                        )
                    }
                    .help("点击选择任意日期查看待办")

                    Button(action: { shiftSelectedDay(by: 1) }) {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.secondary)
                            .frame(width: 22, height: 22)
                            .background(Circle().fill(Color.primary.opacity(0.05)))
                    }
                    .buttonStyle(.plain)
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
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3.5)
                                .background(Capsule().fill(Color.primary.opacity(0.06)))
                        }
                        .buttonStyle(.plain)
                        .transition(.opacity.combined(with: .scale(scale: 0.92)))
                    }
                }
                .padding(.horizontal, 2)
                .transition(.asymmetric(
                    insertion: .move(edge: .top).combined(with: .opacity),
                    removal: .opacity
                ))
            }

            // 2. 新建待办录入框（支持自然语言解析 + 任意日期与时间选择器 + 优先级胶囊）
            HStack(spacing: 6) {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: isCompact ? 14 : 15))
                    .foregroundStyle(Color(hex: newTodoPriority.colorHex))

                TextField(
                    isCompact ? "添加待办，支持 !高 明天 14:30..." : "添加待办（支持 !高 12月5日 14:30），回车保存...",
                    text: $newTodoTitle
                )
                .textFieldStyle(.plain)
                .font(.system(size: isCompact ? 12 : 12.5))
                .focused($isTodoInputFocused)
                .onSubmit {
                    submitQuickTodo()
                }

                // 全日期与时间弹出选择器（支持任意年月日 + 快捷日期 + 可选具体时间）
                Button(action: {
                    isDraftDatePopoverPresented = true
                }) {
                    HStack(spacing: 3) {
                        Image(systemName: draftHasSpecificTime ? "bell.badge" : "calendar")
                            .font(.system(size: 9.5, weight: .semibold))
                        Text(draftDatePillLabel)
                            .font(.system(size: 10.5, weight: .semibold))
                    }
                    .foregroundStyle(Color(hex: "#2563EB"))
                    .padding(.horizontal, 6.5)
                    .padding(.vertical, 3.5)
                    .background(Capsule().fill(Color(hex: "#2563EB").opacity(0.11)))
                }
                .buttonStyle(.plain)
                .popover(isPresented: $isDraftDatePopoverPresented, arrowEdge: .bottom) {
                    TodoDraftDateTimePopover(
                        date: $store.todoDraftDate,
                        hasSpecificTime: $draftHasSpecificTime,
                        timeValue: $draftTimeValue,
                        referenceDate: store.nowDate,
                        calendarSelectedDate: store.selectedDate,
                        onDone: {
                            isDraftDatePopoverPresented = false
                            isTodoInputFocused = true
                        }
                    )
                }
                .help("点击选择任意日期与提醒时间")

                // 优先级选择器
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
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3.5)
                    .background(Capsule().fill(Color(hex: newTodoPriority.colorHex).opacity(0.12)))
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .help("设置默认优先级（也可输入 !高 / !中）")
            }
            .padding(.horizontal, isCompact ? 9 : 11)
            .padding(.vertical, isCompact ? 6.5 : 8)
            .background(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(Color.primary.opacity(store.isDarkMode ? 0.09 : 0.045))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .strokeBorder(
                        isTodoInputFocused ? Color(hex: "#2563EB").opacity(0.45) : Color.clear,
                        lineWidth: 1
                    )
                    .animation(.easeInOut(duration: 0.16), value: isTodoInputFocused)
            )

            // 3. 逾期待办快捷顺延横幅
            if store.overdueVisibleTodosCount > 0 {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 10.5))
                        .foregroundStyle(Color(hex: "#F9572A"))
                    Text("有 \(store.overdueVisibleTodosCount) 项待办已逾期")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Color(hex: "#F9572A"))
                        .contentTransition(.numericText())

                    Spacer()

                    Button(action: {
                        store.rescheduleAllOverdueToToday()
                    }) {
                        Text("全部顺延到今天")
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3.5)
                            .background(Capsule().fill(Color(hex: "#F9572A")))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(Color(hex: "#F9572A").opacity(store.isDarkMode ? 0.16 : 0.09))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .strokeBorder(Color(hex: "#F9572A").opacity(0.25), lineWidth: 1)
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .top).combined(with: .opacity),
                    removal: .opacity.combined(with: .scale(scale: 0.96))
                ))
            }

            // 4. 待办卡片列表（空态 / 未完成列表 / 可折叠已完成分组）
            if activeItems.isEmpty && completedItems.isEmpty {
                VStack(spacing: 10) {
                    Spacer(minLength: 18)
                    Image(systemName: "checklist")
                        .font(.system(size: isCompact ? 26 : 32, weight: .light))
                        .foregroundStyle(Color(hex: "#2563EB").opacity(0.45))

                    VStack(spacing: 3) {
                        Text(todoEmptyTitle)
                            .font(.system(size: isCompact ? 12.5 : 13.5, weight: .semibold))
                            .foregroundStyle(.primary)
                        Text("点击日期胶囊可选择任意一天，或输入「!高 下周五 14:30」")
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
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
                        .foregroundStyle(Color(hex: "#2563EB"))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5.5)
                        .background(Capsule().fill(Color(hex: "#2563EB").opacity(0.11)))
                    }
                    .buttonStyle(.plain)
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
                                onEdit: { editingTodo = item },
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
                                    .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)

                                Spacer()

                                Button(action: {
                                    store.clearCompletedTodos()
                                }) {
                                    Text("清空已完成")
                                        .font(.system(size: 10.5, weight: .medium))
                                        .foregroundStyle(.secondary)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 2.5)
                                        .background(Capsule().fill(Color.primary.opacity(0.05)))
                                }
                                .buttonStyle(.plain)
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
                                            onEdit: { editingTodo = item },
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
            return "今日暂无待办，轻松一下 ✨"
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

    // MARK: - 底部常驻微型专注条（圆角14、精致毛玻璃质感、高亮胶囊主控）
    private var focusTimerMiniBar: some View {
        let themeColor = Color(hex: store.currentPomodoroPhase.themeColorHex)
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
                        Circle()
                            .fill(themeColor.opacity(0.14))
                            .frame(width: isCompact ? 20 : 24, height: isCompact ? 20 : 24)
                        Image(systemName: store.currentPomodoroPhase.icon)
                            .font(.system(size: isCompact ? 9 : 11, weight: .bold))
                            .foregroundStyle(themeColor)
                    }

                    VStack(alignment: .leading, spacing: 0.5) {
                        Text(subtitleText)
                            .font(.system(size: isCompact ? 9 : 10, weight: .medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        Text(store.formattedFocusTimer)
                            .font(.system(size: isCompact ? 11 : 12.5, weight: .heavy, design: .monospaced))
                            .foregroundStyle(.primary)
                    }
                }
            }
            .buttonStyle(.plain)

            Spacer()

            if isFocusDone {
                let nextBreak = store.nextBreakPhase
                let breakColor = Color(hex: nextBreak.themeColorHex)
                Button(action: { store.startBreakPhase() }) {
                    HStack(spacing: 3) {
                        Image(systemName: nextBreak.icon)
                            .font(.system(size: isCompact ? 8.5 : 10, weight: .bold))
                        Text("去\(nextBreak.rawValue)")
                            .font(.system(size: isCompact ? 10 : 11.5, weight: .bold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, isCompact ? 9 : 13)
                    .padding(.vertical, isCompact ? 4 : 5)
                    .background(Capsule().fill(breakColor))
                }
                .buttonStyle(.plain)
            } else if isBreakDone {
                let focusColor = Color(hex: PomodoroPhase.focus.themeColorHex)
                Button(action: { store.startNextFocusRound(autoStart: true) }) {
                    HStack(spacing: 3) {
                        Image(systemName: "flame.fill")
                            .font(.system(size: isCompact ? 8.5 : 10, weight: .bold))
                        Text("下一轮")
                            .font(.system(size: isCompact ? 10 : 11.5, weight: .bold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, isCompact ? 9 : 13)
                    .padding(.vertical, isCompact ? 4 : 5)
                    .background(Capsule().fill(focusColor))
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
                    .foregroundStyle(.white)
                    .padding(.horizontal, isCompact ? 9 : 13)
                    .padding(.vertical, isCompact ? 4 : 5)
                    .background(Capsule().fill(themeColor))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, isCompact ? 9 : 14)
        .padding(.vertical, isCompact ? 6 : 9)
        .background(
            RoundedRectangle(cornerRadius: isCompact ? 10 : 14, style: .continuous)
                .fill(Color.white.opacity(store.isDarkMode ? 0.08 : 0.72))
        )
        .overlay(
            RoundedRectangle(cornerRadius: isCompact ? 10 : 14, style: .continuous)
                .strokeBorder(Color.white.opacity(store.isDarkMode ? 0.12 : 0.85), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(store.isDarkMode ? 0.15 : 0.03), radius: 6, x: 0, y: 2)
    }
}

// MARK: - 倒数日卡片组件（零溢出胶囊进度条、无遮挡标题排版、平滑悬停操作）
struct CountdownCardRow: View {
    let event: CountdownEvent
    let nowDate: Date
    let showWorkdaysOnly: Bool
    let isDarkMode: Bool
    let isPrimary: Bool
    var isCompact: Bool = false
    let onSelect: () -> Void
    let onOpenPoster: () -> Void
    let onEdit: () -> Void
    let onTogglePin: () -> Void
    let onSetPrimary: () -> Void
    let onMoveUp: () -> Void
    let onMoveDown: () -> Void
    let onMoveToTop: () -> Void
    let onDelete: () -> Void

    @State private var isHovered = false

    var body: some View {
        let naturalDiff = event.daysDifference(from: nowDate)
        let workDiff = event.workingDaysDifference(from: nowDate)
        let displayedDiff = showWorkdaysOnly ? workDiff : naturalDiff
        let isAnniversaryMode = event.isElapsedAnniversary(from: nowDate)
        let elapsedDays = event.elapsedAnniversaryDays(from: nowDate)
        let milestoneText = event.milestoneBadgeText(from: nowDate)
        let themeColor = event.swiftUIColor

        Button(action: onSelect) {
            VStack(spacing: 0) {
                // 主内容行
                HStack(spacing: isCompact ? 10 : 12) {
                    // 1. 左侧图标盒（带微渐变与精致同色描边）
                    ZStack {
                        RoundedRectangle(cornerRadius: isCompact ? 10 : 12, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        themeColor.opacity(isDarkMode ? 0.28 : 0.16),
                                        themeColor.opacity(isDarkMode ? 0.14 : 0.07)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: isCompact ? 36 : 42, height: isCompact ? 36 : 42)
                            .overlay(
                                RoundedRectangle(cornerRadius: isCompact ? 10 : 12, style: .continuous)
                                    .strokeBorder(themeColor.opacity(isDarkMode ? 0.35 : 0.22), lineWidth: 0.8)
                            )

                        Image(systemName: event.icon)
                            .font(.system(size: isCompact ? 15 : 17, weight: .semibold))
                            .foregroundStyle(themeColor)
                    }

                    // 2. 中间标题与动态副标题（独占横向空间，绝不被工作日角标挤压省略）
                    VStack(alignment: .leading, spacing: isCompact ? 2 : 3.5) {
                        HStack(spacing: 4) {
                            if event.isPinned {
                                Image(systemName: "pin.fill")
                                    .font(.system(size: isCompact ? 9 : 10, weight: .bold))
                                    .foregroundStyle(Color(hex: "#F59E0B"))
                            }

                            Text(event.title)
                                .font(.system(size: isCompact ? 12.5 : 13.5, weight: .bold))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                        }

                        Text(event.displaySubtitle(from: nowDate))
                            .font(.system(size: isCompact ? 10 : 11))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 6)

                    // 3. 右侧：常驻大字号天数 + 悬停快捷按钮/里程碑或工作日提示
                    VStack(alignment: .trailing, spacing: 1.5) {
                        HStack(alignment: .firstTextBaseline, spacing: 2) {
                            if isAnniversaryMode {
                                Text(event.includesToday ? "第" : "已")
                                    .font(.system(size: isCompact ? 10.5 : 11.5, weight: .semibold))
                                    .foregroundStyle(.secondary)

                                Text("\(elapsedDays)")
                                    .font(.system(size: isCompact ? 18 : 21, weight: .heavy, design: .rounded))
                                    .foregroundStyle(themeColor)

                                Text("天")
                                    .font(.system(size: isCompact ? 10.5 : 11.5, weight: .semibold))
                                    .foregroundStyle(.secondary)
                            } else if naturalDiff == 0 {
                                Text("今天")
                                    .font(.system(size: isCompact ? 16 : 18, weight: .heavy, design: .rounded))
                                    .foregroundStyle(themeColor)
                            } else {
                                Text("\(abs(displayedDiff))")
                                    .font(.system(size: isCompact ? 18 : 21, weight: .heavy, design: .rounded))
                                    .foregroundStyle(themeColor)

                                Text(showWorkdaysOnly ? "工作日" : "天后")
                                    .font(.system(size: isCompact ? 10 : 11, weight: .medium))
                                    .foregroundStyle(.secondary)
                            }
                        }

                        // 下方：悬停时显示操作图标，平时显示纪念日下个节点或工作日提示，高度恒定18
                        ZStack(alignment: .trailing) {
                            if isHovered {
                                HStack(spacing: 4) {
                                    Button(action: onOpenPoster) {
                                        Image(systemName: "photo")
                                            .font(.system(size: 9.5))
                                            .foregroundStyle(themeColor)
                                            .frame(width: 18, height: 18)
                                            .background(Circle().fill(themeColor.opacity(0.12)))
                                    }
                                    .buttonStyle(.plain)
                                    .help("生成分享海报")

                                    Button(action: onEdit) {
                                        Image(systemName: "pencil")
                                            .font(.system(size: 9.5))
                                            .foregroundStyle(.secondary)
                                            .frame(width: 18, height: 18)
                                            .background(Circle().fill(Color.primary.opacity(0.06)))
                                    }
                                    .buttonStyle(.plain)
                                    .help("编辑倒数日")

                                    Button(action: onDelete) {
                                        Image(systemName: "trash")
                                            .font(.system(size: 9.5))
                                            .foregroundStyle(Color(hex: "#EF4444"))
                                            .frame(width: 18, height: 18)
                                            .background(Circle().fill(Color(hex: "#EF4444").opacity(0.1)))
                                    }
                                    .buttonStyle(.plain)
                                    .help("删除")
                                }
                                .transition(.opacity)
                            } else if isAnniversaryMode, let badge = milestoneText {
                                Text(badge)
                                    .font(.system(size: isCompact ? 9 : 10, weight: .semibold))
                                    .foregroundStyle(themeColor.opacity(0.9))
                                    .lineLimit(1)
                                    .transition(.opacity)
                            } else if !isAnniversaryMode && naturalDiff > 0 && !showWorkdaysOnly {
                                Text("\(abs(workDiff)) 工作日")
                                    .font(.system(size: isCompact ? 9 : 10, weight: .medium))
                                    .foregroundStyle(themeColor.opacity(0.85))
                                    .transition(.opacity)
                            } else {
                                Text(" ")
                                    .font(.system(size: 9))
                            }
                        }
                        .frame(height: 18)
                    }
                }
                .padding(.horizontal, isCompact ? 11 : 14)
                .padding(.top, isCompact ? 8 : 11)
                .padding(.bottom, isCompact ? 6 : 8)

                // 4. 底部精致进度胶囊（内缩式设计 + 背景轨道 + 平滑圆角，决不出界溢出）
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.primary.opacity(isDarkMode ? 0.08 : 0.045))
                        .frame(height: 2)

                    GeometryReader { barGeo in
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [themeColor.opacity(0.65), themeColor],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: max(4, barGeo.size.width * CGFloat(event.progress(at: nowDate))), height: 2)
                    }
                    .frame(height: 2)
                }
                .padding(.horizontal, isCompact ? 11 : 14)
                .padding(.bottom, isCompact ? 5 : 7)
            }
            .background(
                RoundedRectangle(cornerRadius: isCompact ? 12 : 16, style: .continuous)
                    .fill(Color.white.opacity(isDarkMode ? (isHovered ? 0.11 : 0.07) : (isHovered ? 0.96 : 0.78)))
            )
            .overlay(
                RoundedRectangle(cornerRadius: isCompact ? 12 : 16, style: .continuous)
                    .strokeBorder(
                        Color.white.opacity(isDarkMode ? 0.12 : 0.85),
                        lineWidth: 0.8
                    )
            )
            .clipShape(RoundedRectangle(cornerRadius: isCompact ? 12 : 16, style: .continuous))
            .shadow(
                color: Color.black.opacity(isDarkMode ? 0.25 : (isHovered ? 0.07 : 0.025)),
                radius: isHovered ? 8 : 4,
                x: 0,
                y: isHovered ? 3 : 1
            )
        }
        .buttonStyle(.plain)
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

    @State private var isHovered: Bool = false

    private var isOverdue: Bool {
        item.isOverdue(relativeTo: referenceDate)
    }

    private var overdueDaysCount: Int {
        item.overdueDays(relativeTo: referenceDate)
    }

    private var accentColor: Color {
        if item.isCompleted {
            return Color(hex: "#10B981")
        }
        return isOverdue ? Color(hex: "#EF4444") : Color(hex: item.priorityColorHex)
    }

    private var cardBackgroundColor: Color {
        if isFocusing {
            return Color(hex: "#F9572A").opacity(isDarkMode ? (isHovered ? 0.18 : 0.14) : (isHovered ? 0.09 : 0.06))
        }
        if isDarkMode {
            let base: Double = item.isCompleted ? 0.035 : 0.06
            return Color.white.opacity(isHovered ? base + 0.035 : base)
        } else {
            let base: Double = item.isCompleted ? 0.45 : 0.68
            return Color.white.opacity(isHovered ? min(0.92, base + 0.16) : base)
        }
    }

    private var cardBorderColor: Color {
        if isFocusing {
            return Color(hex: "#F9572A").opacity(isHovered ? 0.6 : 0.45)
        }
        if isOverdue {
            return Color(hex: "#EF4444").opacity(isHovered ? 0.48 : 0.32)
        }
        if isHovered {
            return isDarkMode ? Color.white.opacity(0.20) : Color(hex: "#2563EB").opacity(0.22)
        }
        return Color.white.opacity(isDarkMode ? 0.10 : 0.80)
    }

    var body: some View {
        HStack(spacing: isCompact ? 8 : 10) {
            // 完成勾选按钮（带弹性图标切换动画）
            Button(action: {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) {
                    onToggle()
                }
            }) {
                Image(systemName: item.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: isCompact ? 16 : 17.5, weight: .semibold))
                    .foregroundStyle(accentColor)
                    .contentTransition(.symbolEffect(.replace))
                    .scaleEffect(item.isCompleted ? 1.02 : 1.0)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)

            // 标题 + 元信息（单击零延迟定位日历；编辑请点击右侧编辑按钮或右键菜单）
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Text(item.title)
                        .font(.system(size: isCompact ? 12.5 : 13, weight: .medium))
                        .strikethrough(item.isCompleted)
                        .foregroundStyle(item.isCompleted ? .secondary : .primary)
                        .lineLimit(2)

                    if isFocusing && !item.isCompleted {
                        Text("专注中")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(Color(hex: "#F9572A"))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1.5)
                            .background(Capsule().fill(Color(hex: "#F9572A").opacity(0.14)))
                    }
                }

                // 备注预览（如有）
                if !item.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text(item.notes)
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                // 底部状态标签行：动态日期/逾期 · 优先级 · 闹钟 · 番茄钟数
                HStack(spacing: 5) {
                    HStack(spacing: 3) {
                        if isOverdue {
                            Text("\(item.dynamicDateLabel(relativeTo: referenceDate)) · 逾期\(overdueDaysCount)天")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(Color(hex: "#EF4444"))
                        } else {
                            Text(item.dynamicDateLabel(relativeTo: referenceDate))
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(Calendar.current.isDate(item.scheduledDate, inSameDayAs: referenceDate) ? Color(hex: "#2563EB") : .secondary)
                        }
                    }

                    Text(item.priority.rawValue)
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(Color(hex: item.priorityColorHex))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(
                            Capsule().fill(Color(hex: item.priorityColorHex).opacity(isDarkMode ? 0.18 : 0.10))
                        )

                    if item.reminderEnabled && !item.isCompleted {
                        Image(systemName: "bell.fill")
                            .font(.system(size: 9))
                            .foregroundStyle(Color(hex: "#2563EB"))
                            .help("已开启 \(item.formattedTimeString) 系统提醒")
                    }

                    if item.completedPomodoros > 0 {
                        HStack(spacing: 1.5) {
                            Text("🍅")
                                .font(.system(size: 9.5))
                            Text("×\(item.completedPomodoros)")
                                .font(.system(size: 9.5, weight: .bold, design: .rounded))
                                .foregroundStyle(Color(hex: "#F9572A"))
                        }
                        .padding(.horizontal, 4.5)
                        .padding(.vertical, 1)
                        .background(Capsule().fill(Color(hex: "#F9572A").opacity(0.10)))
                        .help("已为此待办完成 \(item.completedPomodoros) 个专注番茄钟")
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture {
                onFocusCalendar()
            }

            // 固定占位专注按钮（宽度恒定，悬浮时平滑淡出由悬浮操作胶囊接管，杜绝文字重排跳动）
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
                    .foregroundStyle(Color(hex: "#F9572A"))
                    .padding(.horizontal, isCompact ? 6 : 7.5)
                    .padding(.vertical, 3.5)
                    .background(
                        Capsule().fill(Color(hex: "#F9572A").opacity(isFocusing ? 0.22 : 0.12))
                    )
                }
                .buttonStyle(.plain)
                .opacity(isHovered ? 0 : 1)
                .allowsHitTesting(!isHovered)
                .help("为此待办开启专注计时")
            }
        }
        .padding(.horizontal, isCompact ? 10 : 12)
        .padding(.vertical, isCompact ? 7.5 : 9)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(cardBackgroundColor)
                .shadow(
                    color: Color.black.opacity(isHovered ? (isDarkMode ? 0.24 : 0.06) : 0),
                    radius: isHovered ? 6 : 0,
                    y: isHovered ? 2 : 0
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder(cardBorderColor, lineWidth: 1)
        )
        // 悬浮操作浮层：零布局重排，平滑淡入+缩放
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
                        .foregroundStyle(Color(hex: "#F9572A"))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .background(
                            Capsule().fill(Color(hex: "#F9572A").opacity(isFocusing ? 0.24 : 0.13))
                        )
                    }
                    .buttonStyle(.plain)
                    .help("为此待办开启专注计时")
                }

                Button(action: onEdit) {
                    Image(systemName: "pencil")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 22, height: 22)
                        .background(Circle().fill(Color.primary.opacity(0.07)))
                }
                .buttonStyle(.plain)
                .help("编辑待办详情、任意日期与提醒")

                Button(action: onDelete) {
                    Image(systemName: "trash")
                        .font(.system(size: 10.5))
                        .foregroundStyle(Color(hex: "#EF4444").opacity(0.8))
                        .frame(width: 22, height: 22)
                        .background(Circle().fill(Color(hex: "#EF4444").opacity(0.09)))
                }
                .buttonStyle(.plain)
                .help("删除待办")
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .background(
                Capsule()
                    .fill(isDarkMode ? Color(hex: "#1E222A").opacity(0.95) : Color.white.opacity(0.96))
                    .shadow(color: Color.black.opacity(isDarkMode ? 0.35 : 0.08), radius: 5, y: 1.5)
            )
            .overlay(
                Capsule()
                    .strokeBorder(Color.primary.opacity(isDarkMode ? 0.14 : 0.08), lineWidth: 0.7)
            )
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

// MARK: - 任意日期浏览选择器弹窗（「选中日期」筛选项）
private struct TodoSelectedDatePopover: View {
    @Binding var selectedDate: Date
    let referenceDate: Date
    let onDone: () -> Void

    private var nextMondayDate: Date {
        let cal = Calendar.current
        let today = cal.startOfDay(for: referenceDate)
        let weekday = cal.component(.weekday, from: today)
        let offset = weekday == 2 ? 7 : ((9 - weekday) % 7)
        return cal.date(byAdding: .day, value: max(1, offset), to: today) ?? today
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "calendar")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Color(hex: "#2563EB"))
                    Text("选择要查看的日期")
                        .font(.system(size: 13, weight: .bold))
                }
                Spacer()
                Button(action: onDone) {
                    Text("完成")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 4.5)
                        .background(Capsule().fill(Color(hex: "#2563EB")))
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
                referenceDate: referenceDate
            )
        }
        .padding(14)
        .frame(width: 288)
    }

    private func quickChip(_ title: String, target: Date) -> some View {
        let isSelected = Calendar.current.isDate(selectedDate, inSameDayAs: target)
        return Button(action: {
            withAnimation(.spring(response: 0.22, dampingFraction: 0.85)) {
                selectedDate = target
            }
            onDone()
        }) {
            Text(title)
                .font(.system(size: 10.5, weight: isSelected ? .bold : .medium))
                .foregroundStyle(isSelected ? .white : Color(hex: "#2563EB"))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 5)
                .background(
                    Capsule().fill(isSelected ? Color(hex: "#2563EB") : Color(hex: "#2563EB").opacity(0.11))
                )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 任意日期与时间选择器弹窗（快捷录入区）
private struct TodoDraftDateTimePopover: View {
    @Binding var date: Date
    @Binding var hasSpecificTime: Bool
    @Binding var timeValue: Date
    let referenceDate: Date
    let calendarSelectedDate: Date
    let onDone: () -> Void

    private var nextMondayDate: Date {
        let cal = Calendar.current
        let today = cal.startOfDay(for: referenceDate)
        let weekday = cal.component(.weekday, from: today)
        let offset = weekday == 2 ? 7 : ((9 - weekday) % 7)
        return cal.date(byAdding: .day, value: max(1, offset), to: today) ?? today
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "calendar.badge.plus")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Color(hex: "#2563EB"))
                    Text("设置计划日期与时间")
                        .font(.system(size: 13, weight: .bold))
                }
                Spacer()
                Button(action: onDone) {
                    Text("完成")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 4.5)
                        .background(Capsule().fill(Color(hex: "#2563EB")))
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
                                .font(.system(size: 10.5, weight: isCalSel ? .bold : .medium))
                        }
                        .foregroundStyle(isCalSel ? .white : Color(hex: "#2563EB"))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                        .background(
                            Capsule().fill(isCalSel ? Color(hex: "#2563EB") : Color(hex: "#2563EB").opacity(0.09))
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            TodoMiniCalendarPicker(
                selectedDate: $date,
                referenceDate: referenceDate
            )

            // 底部时间与提醒设置卡（开关固定右对齐，展开时平滑显示时间选择）
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: hasSpecificTime ? "bell.badge.fill" : "clock")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(hasSpecificTime ? Color(hex: "#2563EB") : .secondary)
                    Text("指定时间并提醒")
                        .font(.system(size: 11.5, weight: .medium))
                    Spacer()
                    Toggle("", isOn: $hasSpecificTime.animation(.spring(response: 0.24, dampingFraction: 0.85)))
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.small)
                }

                if hasSpecificTime {
                    Divider()
                        .overlay(Color.primary.opacity(0.07))
                    HStack {
                        Text("提醒时间")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                        Spacer()
                        DatePicker("", selection: $timeValue, displayedComponents: .hourAndMinute)
                            .labelsHidden()
                            .controlSize(.small)
                    }
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.primary.opacity(0.04))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.07), lineWidth: 0.8)
            )
        }
        .padding(14)
        .frame(width: 288)
    }

    private func quickChip(_ title: String, target: Date) -> some View {
        let isSelected = Calendar.current.isDate(date, inSameDayAs: target)
        return Button(action: {
            withAnimation(.spring(response: 0.22, dampingFraction: 0.85)) {
                date = target
            }
        }) {
            Text(title)
                .font(.system(size: 10.5, weight: isSelected ? .bold : .medium))
                .foregroundStyle(isSelected ? .white : Color(hex: "#2563EB"))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 5)
                .background(
                    Capsule().fill(isSelected ? Color(hex: "#2563EB") : Color(hex: "#2563EB").opacity(0.11))
                )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 统一美观的 7 列迷你日历组件（铺满弹窗宽度，支持任意年月快速跳转）
private struct TodoMiniCalendarPicker: View {
    @Binding var selectedDate: Date
    let referenceDate: Date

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

    init(selectedDate: Binding<Date>, referenceDate: Date) {
        self._selectedDate = selectedDate
        self.referenceDate = referenceDate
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
        let weekday = cal.component(.weekday, from: monthStart) // Sun=1, Mon=2..Sat=7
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
        VStack(spacing: 8) {
            // 年月导航头部（支持上/下月翻页，及点击年份/月份直接下拉跳转）
            HStack(spacing: 4) {
                Button(action: { shiftMonth(by: -1) }) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 24, height: 24)
                        .background(Circle().fill(Color.primary.opacity(0.05)))
                }
                .buttonStyle(.plain)
                .help("上个月")

                Spacer(minLength: 4)

                HStack(spacing: 2) {
                    Menu {
                        ForEach(yearOptions, id: \.self) { yr in
                            Button("\(String(yr))年") {
                                jumpTo(year: yr, month: displayedMonthNumber)
                            }
                        }
                    } label: {
                        HStack(spacing: 2) {
                            Text("\(String(displayedYear))年")
                                .font(.system(size: 12.5, weight: .bold, design: .rounded))
                            Image(systemName: "chevron.down")
                                .font(.system(size: 8, weight: .bold))
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Color.primary.opacity(0.045)))
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()

                    Menu {
                        ForEach(1...12, id: \.self) { m in
                            Button("\(m)月") {
                                jumpTo(year: displayedYear, month: m)
                            }
                        }
                    } label: {
                        HStack(spacing: 2) {
                            Text("\(displayedMonthNumber)月")
                                .font(.system(size: 12.5, weight: .bold, design: .rounded))
                            Image(systemName: "chevron.down")
                                .font(.system(size: 8, weight: .bold))
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Color.primary.opacity(0.045)))
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                }

                Spacer(minLength: 4)

                if !isViewingCurrentMonth {
                    Button(action: {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                            let comps = gregorianMondayFirst.dateComponents([.year, .month], from: referenceDate)
                            displayedMonth = gregorianMondayFirst.date(from: comps) ?? referenceDate
                        }
                    }) {
                        Text("今")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(Color(hex: "#2563EB"))
                            .frame(width: 22, height: 22)
                            .background(Circle().fill(Color(hex: "#2563EB").opacity(0.12)))
                    }
                    .buttonStyle(.plain)
                    .help("回到本月")
                }

                Button(action: { shiftMonth(by: 1) }) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 24, height: 24)
                        .background(Circle().fill(Color.primary.opacity(0.05)))
                }
                .buttonStyle(.plain)
                .help("下个月")
            }

            // 星期表头
            LazyVGrid(columns: columns, spacing: 2) {
                ForEach(weekdayLabels, id: \.self) { label in
                    Text(label)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(label == "六" || label == "日" ? Color.secondary.opacity(0.75) : Color.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.bottom, 2)
                }
            }

            // 6x7 日期网格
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
                            .font(.system(size: 11.5, weight: isSelected || isToday ? .bold : .medium, design: .rounded))
                            .foregroundStyle(
                                isSelected
                                    ? Color.white
                                    : (isToday
                                        ? Color(hex: "#2563EB")
                                        : (item.isCurrentMonth ? Color.primary : Color.secondary.opacity(0.38)))
                            )
                            .frame(maxWidth: .infinity)
                            .frame(height: 28)
                            .background(
                                Circle()
                                    .fill(
                                        isSelected
                                            ? Color(hex: "#2563EB")
                                            : (isToday
                                                ? Color(hex: "#2563EB").opacity(0.12)
                                                : (isHoveredCell ? Color.primary.opacity(0.07) : Color.clear))
                                    )
                                    .frame(width: 28, height: 28)
                            )
                            .overlay(
                                Circle()
                                    .strokeBorder(
                                        isToday && !isSelected ? Color(hex: "#2563EB").opacity(0.45) : Color.clear,
                                        lineWidth: 1
                                    )
                                    .frame(width: 28, height: 28)
                            )
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .onHover { hovering in
                        hoveredDay = hovering ? item.date : nil
                    }
                }
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.primary.opacity(0.035))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.07), lineWidth: 0.8)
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

