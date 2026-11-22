import SwiftUI

// MARK: - 1:1 还原设计图的「添加/编辑倒数日」全景视图
struct AddOrEditCountdownView: View {
    @ObservedObject var store: WorkbenchStore
    var initialEvent: CountdownEvent? = nil
    var initialDate: Date? = nil
    var isCompact: Bool = false
    var onSave: () -> Void
    var onCancel: () -> Void

    // 核心状态
    @State private var title: String = ""
    @State private var selectedCategory: EventCategory = .custom
    @State private var selectedIcon: String = "heart.fill"
    @State private var selectedColorHex: String = "#F9572A"

    // 日期与公农历选择
    @State private var isLunar: Bool = false
    @State private var selectedYear: Int = 2026
    @State private var selectedMonth: Int = 11
    @State private var selectedDay: Int = 13

    // 农历独立选择
    @State private var selectedLunarMonth: Int = 10
    @State private var selectedLunarDay: Int = 5

    @State private var includesToday: Bool = false
    @State private var isPinned: Bool = false

    // 自定义系统提醒配置
    @State private var reminderEnabled: Bool = false
    @State private var advanceReminderDays: [Int] = [0, 1]
    @State private var milestoneReminderEnabled: Bool = true
    @State private var milestoneAdvanceReminderDays: [Int] = [3]
    @State private var reminderTimeHour: Int = 9

    // 自定义颜色吸管选择
    @State private var customColor: Color = Color(hex: "#F9572A")
    @State private var isCustomColorActive: Bool = false

    // 28 个精致图标矩阵 (4行 × 7列，严格对齐参考图)
    private let iconMatrix: [[String]] = [
        ["heart.fill", "star.fill", "gift.fill", "birthday.cake.fill", "airplane", "graduationcap.fill", "briefcase.fill"],
        ["house.fill", "book.fill", "gamecontroller.fill", "cup.and.saucer.fill", "moon.stars.fill", "sun.max.fill", "flag.fill"],
        ["bell.fill", "sparkles", "leaf.fill", "snowflake", "flame.fill", "music.note", "camera.fill"],
        ["cart.fill", "pawprint.fill", "figure.run", "calendar", "clock.fill", "hourglass", "trophy.fill"]
    ]

    // 预设 8 色调色板
    private let presetColors: [String] = [
        "#F9572A", // 橙红 (默认选中)
        "#8B5CF6", // 紫
        "#2563EB", // 蓝
        "#10B981", // 翠绿
        "#E11D48", // 玫瑰红
        "#D97706", // 琥珀黄
        "#0891B2", // 湖蓝
        "#64748B"  // 高级灰
    ]

    init(
        store: WorkbenchStore,
        initialEvent: CountdownEvent? = nil,
        initialDate: Date? = nil,
        isCompact: Bool = false,
        onSave: @escaping () -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.store = store
        self.initialEvent = initialEvent
        self.initialDate = initialDate
        self.isCompact = isCompact
        self.onSave = onSave
        self.onCancel = onCancel

        let targetDate = initialEvent?.targetDate ?? initialDate ?? Date()
        let cal = Calendar.current
        let y = cal.component(.year, from: targetDate)
        let m = cal.component(.month, from: targetDate)
        let d = cal.component(.day, from: targetDate)

        let lunarComps = LunarCalendarHelper.lunarComponents(from: targetDate)

        _title = State(initialValue: initialEvent?.title ?? "")
        _selectedCategory = State(initialValue: initialEvent?.category ?? .custom)
        _selectedIcon = State(initialValue: initialEvent?.icon ?? "heart.fill")
        _selectedColorHex = State(initialValue: initialEvent?.colorHex ?? "#F9572A")
        _includesToday = State(initialValue: initialEvent?.includesToday ?? false)
        _isPinned = State(initialValue: initialEvent?.isPinned ?? false)
        _isLunar = State(initialValue: initialEvent?.isLunar ?? false)

        _selectedYear = State(initialValue: y)
        _selectedMonth = State(initialValue: m)
        _selectedDay = State(initialValue: d)

        _selectedLunarMonth = State(initialValue: lunarComps.month)
        _selectedLunarDay = State(initialValue: lunarComps.day)

        _reminderEnabled = State(initialValue: initialEvent?.reminderEnabled ?? false)
        _advanceReminderDays = State(initialValue: initialEvent?.advanceReminderDays ?? [0, 1])
        _milestoneReminderEnabled = State(initialValue: initialEvent?.milestoneReminderEnabled ?? true)
        _milestoneAdvanceReminderDays = State(initialValue: initialEvent?.milestoneAdvanceReminderDays ?? [3])
        _reminderTimeHour = State(initialValue: initialEvent?.reminderTimeHour ?? 9)
    }

    var body: some View {
        VStack(spacing: 0) {
            // 1. 顶部固定标题栏 (< 添加倒数日 + 置顶开关)
            topHeaderBar
                .padding(.horizontal, isCompact ? 12 : 16)
                .padding(.top, isCompact ? 10 : 16)
                .padding(.bottom, isCompact ? 8 : 12)

            Divider()
                .overlay(Color.primary.opacity(0.06))

            // 2. 表单核心滚动内容
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: isCompact ? 12 : 16) {
                    // 事件标题输入框
                    titleInputField

                    // 图标选择区 (4行 × 7列)
                    iconSelectionSection

                    // 日期选择区 ([公历 | 农历] + [年↕][月↕][日↕] + [重复] + 提示 + 包含当天)
                    dateSelectionSection

                    // 提醒设置区 (提前提醒 / 里程碑提醒)
                    reminderSelectionSection

                    // 颜色选择区 (8色带双层同心圆环 + 彩虹吸管)
                    colorSelectionSection
                }
                .padding(.horizontal, isCompact ? 12 : 16)
                .padding(.vertical, isCompact ? 10 : 14)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Divider()
                .overlay(Color.primary.opacity(0.06))

            // 3. 底部固定操作栏 ([取消] [保存])
            bottomActionsBar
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

    // MARK: - 1. 顶部标题栏 (< 添加倒数日)
    private var topHeaderBar: some View {
        HStack(spacing: 8) {
            Button(action: onCancel) {
                HStack(spacing: isCompact ? 5 : 6) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: isCompact ? 13 : 14, weight: .bold))
                        .foregroundStyle(.primary)

                    Text(initialEvent == nil ? "添加倒数日" : "编辑倒数日")
                        .font(.system(size: isCompact ? 15 : 17, weight: .bold))
                        .foregroundStyle(.primary)
                }
            }
            .buttonStyle(.plain)

            Spacer()

            // 附带轻量置顶快捷开关
            Button(action: { isPinned.toggle() }) {
                Image(systemName: isPinned ? "pin.fill" : "pin")
                    .font(.system(size: isCompact ? 12 : 13, weight: .medium))
                    .foregroundStyle(isPinned ? Color(hex: "#F59E0B") : .secondary)
                    .frame(width: isCompact ? 26 : 28, height: isCompact ? 26 : 28)
                    .background(
                        Circle().fill(isPinned ? Color(hex: "#F59E0B").opacity(0.15) : Color.primary.opacity(0.05))
                    )
            }
            .buttonStyle(.plain)
            .help("置顶此倒数日")
        }
    }

    // MARK: - 2. 标题输入框
    private var titleInputField: some View {
        VStack(alignment: .leading, spacing: isCompact ? 5 : 6) {
            HStack(spacing: 8) {
                TextField("输入倒数日名称（如：考研、结婚纪念日）...", text: $title)
                    .textFieldStyle(.plain)
                    .font(.system(size: isCompact ? 12.5 : 13.5, weight: .medium))

                if !title.isEmpty {
                    Button(action: { title = "" }) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: isCompact ? 11 : 12))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, isCompact ? 10 : 12)
            .padding(.vertical, isCompact ? 7 : 9)
            .background(
                RoundedRectangle(cornerRadius: isCompact ? 9 : 12, style: .continuous)
                    .fill(Color.primary.opacity(store.isDarkMode ? 0.08 : 0.045))
            )
            .overlay(
                RoundedRectangle(cornerRadius: isCompact ? 9 : 12, style: .continuous)
                    .strokeBorder(Color.white.opacity(store.isDarkMode ? 0.1 : 0.65), lineWidth: 1)
            )

            // 分类快捷标签胶囊
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: isCompact ? 5 : 6) {
                    ForEach(EventCategory.allCases.filter { $0 != .all && $0 != .pinned }) { cat in
                        let isSel = selectedCategory == cat
                        Button(action: {
                            selectedCategory = cat
                            if cat == .anniversary {
                                includesToday = true
                            }
                        }) {
                            Text(cat.rawValue)
                                .font(.system(size: isCompact ? 10.5 : 11, weight: isSel ? .semibold : .regular))
                                .foregroundStyle(isSel ? Color(hex: "#2563EB") : .secondary)
                                .padding(.horizontal, isCompact ? 7 : 8)
                                .padding(.vertical, isCompact ? 2.5 : 3)
                                .background(
                                    Capsule().fill(isSel ? Color(hex: "#2563EB").opacity(0.12) : Color.primary.opacity(0.04))
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    // MARK: - 3. 图标选择区 (4行 × 7列 = 28 个)
    private var iconSelectionSection: some View {
        VStack(alignment: .leading, spacing: isCompact ? 6 : 10) {
            Text("图标")
                .font(.system(size: isCompact ? 12 : 13, weight: .semibold))
                .foregroundStyle(.secondary)

            VStack(spacing: isCompact ? 5 : 8) {
                ForEach(0..<iconMatrix.count, id: \.self) { rowIdx in
                    HStack(spacing: isCompact ? 5 : 8) {
                        ForEach(iconMatrix[rowIdx], id: \.self) { iconName in
                            let isSelected = selectedIcon == iconName
                            let themeColor = Color(hex: selectedColorHex)

                            Button(action: {
                                selectedIcon = iconName
                            }) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: isCompact ? 8 : 10, style: .continuous)
                                        .fill(isSelected
                                              ? themeColor.opacity(store.isDarkMode ? 0.22 : 0.12)
                                              : Color.primary.opacity(store.isDarkMode ? 0.08 : 0.045)
                                        )
                                        .frame(height: isCompact ? 30 : 38)
                                        .frame(maxWidth: .infinity)

                                    Image(systemName: iconName)
                                        .font(.system(size: isCompact ? 13 : 15, weight: .medium))
                                        .foregroundStyle(isSelected ? themeColor : Color.primary.opacity(0.65))
                                }
                                .overlay(
                                    RoundedRectangle(cornerRadius: isCompact ? 8 : 10, style: .continuous)
                                        .strokeBorder(isSelected ? themeColor.opacity(0.85) : Color.clear, lineWidth: 1.5)
                                )
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    // MARK: - 4. 日期选择区
    private var dateSelectionSection: some View {
        VStack(alignment: .leading, spacing: isCompact ? 8 : 12) {
            Text("日期")
                .font(.system(size: isCompact ? 12 : 13, weight: .semibold))
                .foregroundStyle(.secondary)

            // 公历 / 农历 胶囊分段控制器
            HStack(spacing: 0) {
                Button(action: {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                        let gDate = LunarCalendarHelper.gregorianDateFromLunar(
                            lunarYear: selectedYear,
                            lunarMonth: selectedLunarMonth,
                            lunarDay: selectedLunarDay
                        )
                        let cal = Calendar.current
                        selectedYear = cal.component(.year, from: gDate)
                        selectedMonth = cal.component(.month, from: gDate)
                        selectedDay = cal.component(.day, from: gDate)
                        isLunar = false
                    }
                }) {
                    Text("公历")
                        .font(.system(size: isCompact ? 12 : 13, weight: !isLunar ? .bold : .medium))
                        .foregroundStyle(!isLunar ? Color(hex: "#2563EB") : .secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, isCompact ? 5 : 7)
                        .background(
                            RoundedRectangle(cornerRadius: isCompact ? 7 : 9, style: .continuous)
                                .fill(!isLunar ? Color(hex: "#2563EB").opacity(store.isDarkMode ? 0.25 : 0.16) : Color.clear)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Button(action: {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                        let cur = makeCurrentDate()
                        let lComps = LunarCalendarHelper.lunarComponents(from: cur)
                        selectedYear = lComps.year
                        selectedLunarMonth = lComps.month
                        selectedLunarDay = lComps.day
                        isLunar = true
                    }
                }) {
                    Text("农历")
                        .font(.system(size: isCompact ? 12 : 13, weight: isLunar ? .bold : .medium))
                        .foregroundStyle(isLunar ? Color(hex: "#2563EB") : .secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, isCompact ? 5 : 7)
                        .background(
                            RoundedRectangle(cornerRadius: isCompact ? 7 : 9, style: .continuous)
                                .fill(isLunar ? Color(hex: "#2563EB").opacity(store.isDarkMode ? 0.25 : 0.16) : Color.clear)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(isCompact ? 2.5 : 3)
            .background(
                RoundedRectangle(cornerRadius: isCompact ? 9 : 11, style: .continuous)
                    .fill(Color.primary.opacity(store.isDarkMode ? 0.08 : 0.05))
            )

            // 内嵌日历盘与农历选择器（彻底告别系统弹出长菜单与数字逗号）
            if !isLunar {
                gregorianMiniCalendarView
            } else {
                lunarPickerView
            }

            // 实时效果预览条（直观展示“第 N 天 · 距 100 天还有 X 天”或“距离目标日还有 X 天”）
            dynamicPreviewBanner

            // 「包含当天 / 起始日计为第 1 天」圆角复选框
            Button(action: { includesToday.toggle() }) {
                HStack(spacing: isCompact ? 6 : 8) {
                    ZStack {
                        RoundedRectangle(cornerRadius: isCompact ? 4.5 : 5, style: .continuous)
                            .fill(includesToday ? Color(hex: "#2563EB") : Color.primary.opacity(0.12))
                            .frame(width: isCompact ? 15 : 17, height: isCompact ? 15 : 17)

                        if includesToday {
                            Image(systemName: "checkmark")
                                .font(.system(size: isCompact ? 9 : 10, weight: .bold))
                                .foregroundStyle(.white)
                        }
                    }

                    Text(isCurrentSelectionPastOrAnniversary ? "起始日计为第 1 天（显示为“第 N 天”）" : "包含当天（目标日多计 1 天）")
                        .font(.system(size: isCompact ? 11.5 : 12.5, weight: .medium))
                        .foregroundStyle(.primary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.top, 1)
        }
    }

    // 构建当前表单状态的临时预览模型
    private var currentPreviewEvent: CountdownEvent {
        let targetDate: Date = !isLunar
            ? makeCurrentDate()
            : LunarCalendarHelper.gregorianDateFromLunar(
                lunarYear: selectedYear,
                lunarMonth: selectedLunarMonth,
                lunarDay: selectedLunarDay
            )
        return CountdownEvent(
            title: title,
            subtitle: "",
            targetDate: targetDate,
            startDate: targetDate,
            category: selectedCategory,
            repeatRule: .none,
            icon: selectedIcon,
            colorHex: selectedColorHex,
            isPinned: isPinned,
            includesToday: includesToday,
            isLunar: isLunar
        )
    }

    private var isCurrentSelectionPastOrAnniversary: Bool {
        let ev = currentPreviewEvent
        return ev.isElapsedAnniversary(from: store.nowDate) || selectedCategory == .anniversary
    }

    private var dynamicPreviewBanner: some View {
        let ev = currentPreviewEvent
        let isAnniv = ev.isElapsedAnniversary(from: store.nowDate)
        let themeColor = Color(hex: selectedColorHex)

        return HStack(spacing: 6) {
            Image(systemName: isAnniv ? "sparkles" : "hourglass")
                .font(.system(size: 10.5, weight: .bold))
                .foregroundStyle(themeColor)

            if isAnniv {
                let elapsed = ev.elapsedAnniversaryDays(from: store.nowDate)
                let prefix = includesToday ? "第" : "已"
                let milestoneStr = ev.milestoneBadgeText(from: store.nowDate)
                Text(milestoneStr != nil ? "当前累计：\(prefix) \(elapsed) 天 · \(milestoneStr!)" : "当前累计：\(prefix) \(elapsed) 天")
                    .font(.system(size: isCompact ? 10.5 : 11.5, weight: .semibold))
                    .foregroundStyle(.primary.opacity(0.85))
                    .lineLimit(1)
            } else {
                let diff = ev.daysDifference(from: store.nowDate)
                Text(diff == 0 ? "目标日就是今天" : "距离目标日还有 \(diff) 天")
                    .font(.system(size: isCompact ? 10.5 : 11.5, weight: .semibold))
                    .foregroundStyle(.primary.opacity(0.85))
                    .lineLimit(1)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, isCompact ? 5.5 : 6.5)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(themeColor.opacity(store.isDarkMode ? 0.14 : 0.08))
        )
    }

    // MARK: - 公历内嵌迷你月历盘 (Apple 风格直观点击即选)
    private struct MiniCalendarDay: Identifiable {
        let id: String
        let day: Int
        let isCurrentMonth: Bool
        let isToday: Bool
        let isSelected: Bool
        let date: Date
    }

    private var gregorianMiniCalendarView: some View {
        VStack(spacing: isCompact ? 6 : 8) {
            // 顶部导航：[«] [<] 2026年 11月 [>] [»] [今天]
            HStack(spacing: 3) {
                // 上一年
                Button(action: { changeYear(by: -1) }) {
                    Image(systemName: "chevron.left.2")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 20, height: 20)
                        .background(Circle().fill(Color.primary.opacity(0.04)))
                }
                .buttonStyle(.plain)
                .help("上一年")

                // 上一月
                Button(action: { changeMonth(by: -1) }) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 20, height: 20)
                        .background(Circle().fill(Color.primary.opacity(0.04)))
                }
                .buttonStyle(.plain)
                .help("上一月")

                Spacer()

                // 当前年月标题（标准中文排版，绝无千分位逗号）
                Text("\(String(selectedYear))年 \(selectedMonth)月")
                    .font(.system(size: isCompact ? 12.5 : 13.5, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)

                Spacer()

                // 下一月
                Button(action: { changeMonth(by: 1) }) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 20, height: 20)
                        .background(Circle().fill(Color.primary.opacity(0.04)))
                }
                .buttonStyle(.plain)
                .help("下一月")

                // 下一年
                Button(action: { changeYear(by: 1) }) {
                    Image(systemName: "chevron.right.2")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 20, height: 20)
                        .background(Circle().fill(Color.primary.opacity(0.04)))
                }
                .buttonStyle(.plain)
                .help("下一年")

                // 今天快捷跳转
                Button(action: jumpToToday) {
                    Text("今天")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(Color(hex: "#2563EB"))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2.5)
                        .background(
                            Capsule().fill(Color(hex: "#2563EB").opacity(0.12))
                        )
                }
                .buttonStyle(.plain)
                .padding(.leading, 2)
            }
            .padding(.horizontal, 2)

            // 星期表头 (一 二 三 四 五 六 日)
            let weekdays = ["一", "二", "三", "四", "五", "六", "日"]
            HStack(spacing: 0) {
                ForEach(0..<weekdays.count, id: \.self) { idx in
                    Text(weekdays[idx])
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(idx >= 5 ? Color(hex: "#2563EB").opacity(0.8) : .secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.vertical, 1)

            // 日期数字网格 (7列)
            let days = generateMiniMonthDays()
            let themeColor = Color(hex: selectedColorHex)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: 7), spacing: 3) {
                ForEach(days) { item in
                    miniDayGridCell(item: item, themeColor: themeColor)
                }
            }

            // 底部农历对照指示
            HStack(spacing: 5) {
                Image(systemName: "moon.stars.fill")
                    .font(.system(size: 9.5))
                    .foregroundStyle(Color(hex: "#2563EB"))

                let currentGregorianDate = makeCurrentDate()
                let lunarText = LunarCalendarHelper.fullLunarMonthDay(for: currentGregorianDate)
                let weekdayText = LunarCalendarHelper.monthDayWeekdayFormatter.string(from: currentGregorianDate)
                Text("农历 \(lunarText) · \(weekdayText)")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(.secondary)

                Spacer()
            }
            .padding(.horizontal, 2)
            .padding(.top, 1)
        }
        .padding(isCompact ? 8 : 10)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(Color.primary.opacity(store.isDarkMode ? 0.06 : 0.035))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(Color.white.opacity(store.isDarkMode ? 0.08 : 0.55), lineWidth: 0.8)
        )
    }

    private func generateMiniMonthDays() -> [MiniCalendarDay] {
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 2 // 周一为首列

        var comps = DateComponents()
        comps.year = selectedYear
        comps.month = selectedMonth
        comps.day = 1
        guard let firstOfMonth = cal.date(from: comps) else { return [] }

        let weekday = cal.component(.weekday, from: firstOfMonth)
        let offsetFromMonday = (weekday + 5) % 7

        guard let gridStartDate = cal.date(byAdding: .day, value: -offsetFromMonday, to: firstOfMonth) else {
            return []
        }

        let today = Date()
        var days: [MiniCalendarDay] = []
        let totalCells = 42

        for i in 0..<totalCells {
            guard let d = cal.date(byAdding: .day, value: i, to: gridStartDate) else { continue }
            let dayNum = cal.component(.day, from: d)
            let isCurrMonth = cal.isDate(d, equalTo: firstOfMonth, toGranularity: .month)
            let isToday = cal.isDate(d, inSameDayAs: today)
            let isSel = isCurrMonth && (dayNum == selectedDay)

            days.append(
                MiniCalendarDay(
                    id: "\(selectedYear)-\(selectedMonth)-\(i)-\(dayNum)",
                    day: dayNum,
                    isCurrentMonth: isCurrMonth,
                    isToday: isToday,
                    isSelected: isSel,
                    date: d
                )
            )
        }

        if days.count == 42 {
            let lastWeekDays = days[35..<42]
            if lastWeekDays.allSatisfy({ !$0.isCurrentMonth }) {
                return Array(days[0..<35])
            }
        }

        return days
    }

    // MARK: - 农历内嵌选择器 (年份步进 + 12月九宫格 + 30日网格)
    private var lunarPickerView: some View {
        VStack(alignment: .leading, spacing: isCompact ? 7 : 9) {
            // 年份步进器：[<] 2026年 (农历) [>] [今天]
            HStack(spacing: 5) {
                Button(action: { selectedYear -= 1 }) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 20, height: 20)
                        .background(Circle().fill(Color.primary.opacity(0.04)))
                }
                .buttonStyle(.plain)
                .help("上一年")

                Spacer()

                Text("\(String(selectedYear)) 年 (农历)")
                    .font(.system(size: isCompact ? 12.5 : 13.5, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)

                Spacer()

                Button(action: { selectedYear += 1 }) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 20, height: 20)
                        .background(Circle().fill(Color.primary.opacity(0.04)))
                }
                .buttonStyle(.plain)
                .help("下一年")

                Button(action: setLunarToToday) {
                    Text("今天")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(Color(hex: "#2563EB"))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2.5)
                        .background(
                            Capsule().fill(Color(hex: "#2563EB").opacity(0.12))
                        )
                }
                .buttonStyle(.plain)
                .padding(.leading, 2)
            }
            .padding(.horizontal, 2)

            // 月份标签与 12 个农历月份网格 (4列 × 3行)
            Text("农历月份")
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(.leading, 2)

            let themeColor = Color(hex: selectedColorHex)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 4), spacing: 4) {
                ForEach(1...12, id: \.self) { m in
                    lunarMonthButton(month: m, themeColor: themeColor)
                }
            }

            // 日期标签与 30 个农历日期网格 (6列 × 5行)
            Text("农历日期")
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(.leading, 2)
                .padding(.top, 1)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3.5), count: 6), spacing: 3.5) {
                ForEach(1...30, id: \.self) { d in
                    lunarDayButton(day: d, themeColor: themeColor)
                }
            }

            // 对应公历对照显示
            HStack(spacing: 5) {
                Image(systemName: "sun.max.fill")
                    .font(.system(size: 10))
                    .foregroundStyle(Color(hex: "#F59E0B"))

                Text("对应公历：\(lunarConvertedGregorianString)")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(.secondary)

                Spacer()
            }
            .padding(.horizontal, 2)
            .padding(.top, 1)
        }
        .padding(isCompact ? 8 : 10)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(Color.primary.opacity(store.isDarkMode ? 0.06 : 0.035))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(Color.white.opacity(store.isDarkMode ? 0.08 : 0.55), lineWidth: 0.8)
        )
    }

    private func miniDayGridCell(item: MiniCalendarDay, themeColor: Color) -> some View {
        Button(action: {
            if item.isCurrentMonth {
                selectedDay = item.day
            } else {
                let cal = Calendar.current
                selectedYear = cal.component(.year, from: item.date)
                selectedMonth = cal.component(.month, from: item.date)
                selectedDay = item.day
            }
        }) {
            ZStack {
                if item.isSelected {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(themeColor)
                        .shadow(color: themeColor.opacity(0.35), radius: 3, x: 0, y: 1)
                } else if item.isToday {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(Color(hex: "#2563EB"), lineWidth: 1.1)
                }

                Text("\(item.day)")
                    .font(.system(size: 11, weight: item.isSelected || item.isToday ? .bold : .medium, design: .rounded))
                    .foregroundStyle(
                        item.isSelected ? Color.white :
                        item.isCurrentMonth ? .primary :
                        .secondary.opacity(0.28)
                    )
            }
            .frame(height: isCompact ? 22 : 24)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func lunarMonthButton(month: Int, themeColor: Color) -> some View {
        let isSelected = selectedLunarMonth == month
        let name = LunarCalendarHelper.lunarMonths[month - 1]
        return Button(action: {
            selectedLunarMonth = month
        }) {
            Text(name)
                .font(.system(size: 11, weight: isSelected ? .bold : .medium))
                .foregroundStyle(isSelected ? Color.white : .primary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, isCompact ? 4.5 : 5.5)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(isSelected ? themeColor : Color.primary.opacity(store.isDarkMode ? 0.08 : 0.04))
                )
        }
        .buttonStyle(.plain)
    }

    private func lunarDayButton(day: Int, themeColor: Color) -> some View {
        let isSelected = selectedLunarDay == day
        let name = LunarCalendarHelper.lunarDays[day - 1]
        return Button(action: {
            selectedLunarDay = day
        }) {
            Text(name)
                .font(.system(size: 10, weight: isSelected ? .bold : .medium))
                .foregroundStyle(isSelected ? Color.white : .primary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, isCompact ? 4 : 5)
                .background(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(isSelected ? themeColor : Color.primary.opacity(store.isDarkMode ? 0.08 : 0.04))
                )
        }
        .buttonStyle(.plain)
    }

    private var lunarConvertedGregorianString: String {
        let targetGregDate = LunarCalendarHelper.gregorianDateFromLunar(
            lunarYear: selectedYear,
            lunarMonth: selectedLunarMonth,
            lunarDay: selectedLunarDay
        )
        let gregFormatter = DateFormatter()
        gregFormatter.locale = Locale(identifier: "zh_CN")
        gregFormatter.dateFormat = "yyyy年M月d日 EEEE"
        return gregFormatter.string(from: targetGregDate)
    }

    private func changeMonth(by delta: Int) {
        var m = selectedMonth + delta
        var y = selectedYear
        while m > 12 {
            m -= 12
            y += 1
        }
        while m < 1 {
            m += 12
            y -= 1
        }
        selectedYear = y
        selectedMonth = m
        let maxDays = daysCountFor(year: y, month: m)
        if selectedDay > maxDays {
            selectedDay = maxDays
        }
    }

    private func changeYear(by delta: Int) {
        selectedYear += delta
        let maxDays = daysCountFor(year: selectedYear, month: selectedMonth)
        if selectedDay > maxDays {
            selectedDay = maxDays
        }
    }

    private func jumpToToday() {
        let now = Date()
        let cal = Calendar.current
        selectedYear = cal.component(.year, from: now)
        selectedMonth = cal.component(.month, from: now)
        selectedDay = cal.component(.day, from: now)
    }

    private func setLunarToToday() {
        let now = Date()
        let comps = LunarCalendarHelper.lunarComponents(from: now)
        selectedYear = comps.year
        selectedLunarMonth = comps.month
        selectedLunarDay = comps.day
    }

    private func makeCurrentDate() -> Date {
        var comps = DateComponents()
        comps.year = selectedYear
        comps.month = selectedMonth
        comps.day = selectedDay
        return Calendar.current.date(from: comps) ?? Date()
    }

    // MARK: - 4. 提醒设置区 (提前提醒 / 里程碑提醒)
    private var reminderSelectionSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                HStack(spacing: 5) {
                    Image(systemName: "bell.fill")
                        .font(.system(size: isCompact ? 11 : 12))
                        .foregroundStyle(reminderEnabled ? Color(hex: selectedColorHex) : .secondary)

                    Text("事件提醒")
                        .font(.system(size: isCompact ? 12 : 13, weight: .semibold))
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Toggle("", isOn: $reminderEnabled)
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .scaleEffect(0.7)
            }

            if reminderEnabled {
                VStack(alignment: .leading, spacing: 8) {
                    if isCurrentSelectionPastOrAnniversary {
                        HStack {
                            Text("🎉 里程碑达成当天提醒 (满百天 / 周年)")
                                .font(.system(size: 11))
                                .foregroundStyle(.primary)
                            Spacer()
                            Toggle("", isOn: $milestoneReminderEnabled)
                                .toggleStyle(.switch)
                                .labelsHidden()
                                .scaleEffect(0.65)
                        }

                        VStack(alignment: .leading, spacing: 5) {
                            Text("🎁 里程碑前筹备提醒：")
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)

                            HStack(spacing: 5) {
                                ForEach([1, 3, 7, 15], id: \.self) { d in
                                    let isSel = milestoneAdvanceReminderDays.contains(d)
                                    Button(action: {
                                        if isSel { milestoneAdvanceReminderDays.removeAll { $0 == d } }
                                        else { milestoneAdvanceReminderDays.append(d); milestoneAdvanceReminderDays.sort() }
                                    }) {
                                        Text("提前\(d)天")
                                            .font(.system(size: 10, weight: isSel ? .bold : .medium))
                                            .foregroundStyle(isSel ? Color(hex: selectedColorHex) : .secondary)
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 4)
                                            .background(
                                                RoundedRectangle(cornerRadius: 6)
                                                    .fill(isSel ? Color(hex: selectedColorHex).opacity(0.14) : Color.primary.opacity(0.04))
                                            )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 5) {
                            Text("选择提前提醒的天数：")
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)

                            HStack(spacing: 5) {
                                ForEach([0, 1, 3, 7, 15], id: \.self) { d in
                                    let isSel = advanceReminderDays.contains(d)
                                    let title = d == 0 ? "当天" : "提前\(d)天"
                                    Button(action: {
                                        if isSel { advanceReminderDays.removeAll { $0 == d } }
                                        else { advanceReminderDays.append(d); advanceReminderDays.sort() }
                                    }) {
                                        Text(title)
                                            .font(.system(size: 10, weight: isSel ? .bold : .medium))
                                            .foregroundStyle(isSel ? Color(hex: selectedColorHex) : .secondary)
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 4)
                                            .background(
                                                RoundedRectangle(cornerRadius: 6)
                                                    .fill(isSel ? Color(hex: selectedColorHex).opacity(0.14) : Color.primary.opacity(0.04))
                                            )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.primary.opacity(store.isDarkMode ? 0.05 : 0.025))
                )
            }
        }
    }

    // MARK: - 5. 颜色选择区 (8色带同心圆双环光晕 + 彩虹吸管)
    private var colorSelectionSection: some View {
        VStack(alignment: .leading, spacing: isCompact ? 7 : 10) {
            Text("颜色")
                .font(.system(size: isCompact ? 12 : 13, weight: .semibold))
                .foregroundStyle(.secondary)

            let outerSize: CGFloat = isCompact ? 25 : 29
            let innerSize: CGFloat = isCompact ? 18 : 21

            HStack(spacing: isCompact ? 6 : 9) {
                ForEach(presetColors, id: \.self) { hex in
                    let isSelected = !isCustomColorActive && (selectedColorHex.uppercased() == hex.uppercased())
                    let color = Color(hex: hex)

                    Button(action: {
                        selectedColorHex = hex
                        isCustomColorActive = false
                    }) {
                        ZStack {
                            if isSelected {
                                Circle()
                                    .strokeBorder(color, lineWidth: 2)
                                    .frame(width: outerSize, height: outerSize)
                            }

                            Circle()
                                .fill(color)
                                .frame(width: innerSize, height: innerSize)
                        }
                        .frame(width: outerSize, height: outerSize)
                        .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                }

                // 彩虹自定义吸管圆环按钮（彻底去除原生控件的椭圆底座，视觉 100% 完美对称）
                let isCustomSelected = isCustomColorActive || !presetColors.contains(where: { $0.uppercased() == selectedColorHex.uppercased() })
                let activeCustomColor = Color(hex: selectedColorHex)

                Button(action: {
                    CustomColorPickerCoordinator.shared.openColorPanel(initialHex: selectedColorHex) { hex in
                        selectedColorHex = hex
                        isCustomColorActive = true
                    }
                }) {
                    ZStack {
                        if isCustomSelected {
                            Circle()
                                .strokeBorder(activeCustomColor, lineWidth: 2)
                                .frame(width: outerSize, height: outerSize)
                        }

                        // 彩虹渐变细圆环
                        Circle()
                            .strokeBorder(
                                AngularGradient(
                                    colors: [.red, .yellow, .green, .cyan, .blue, .purple, .red],
                                    center: .center
                                ),
                                lineWidth: isCompact ? 1.8 : 2.2
                            )
                            .background(
                                Circle().fill(isCustomSelected ? activeCustomColor.opacity(0.18) : Color.primary.opacity(0.04))
                            )
                            .frame(width: innerSize, height: innerSize)

                        Image(systemName: "eyedropper.halffull")
                            .font(.system(size: isCompact ? 9 : 10, weight: .bold))
                            .foregroundStyle(isCustomSelected ? activeCustomColor : .primary)
                    }
                    .frame(width: outerSize, height: outerSize)
                    .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .help("打开 macOS 系统调色盘 / 吸管拾色")
            }
        }
    }

    // MARK: - 6. 底部操作按钮 ([取消] [保存])
    private var bottomActionsBar: some View {
        HStack(spacing: isCompact ? 10 : 12) {
            Spacer()

            Button("取消") {
                onCancel()
            }
            .buttonStyle(.plain)
            .font(.system(size: isCompact ? 12 : 13, weight: .medium))
            .foregroundStyle(.secondary)
            .padding(.horizontal, isCompact ? 14 : 18)
            .padding(.vertical, isCompact ? 5.5 : 7)
            .background(
                RoundedRectangle(cornerRadius: isCompact ? 8 : 10, style: .continuous)
                    .fill(Color.primary.opacity(store.isDarkMode ? 0.10 : 0.06))
            )

            Button(action: saveAction) {
                Text("保存")
                    .font(.system(size: isCompact ? 12 : 13, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, isCompact ? 18 : 24)
                    .padding(.vertical, isCompact ? 5.5 : 7)
                    .background(
                        RoundedRectangle(cornerRadius: isCompact ? 8 : 10, style: .continuous)
                            .fill(Color(hex: "#007AFF"))
                    )
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.defaultAction)
        }
    }

    private func saveAction() {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalTitle = trimmedTitle.isEmpty ? (initialEvent?.title ?? "新倒数日") : trimmedTitle

        // 计算目标日期
        let targetDate: Date
        if !isLunar {
            var comps = DateComponents()
            comps.year = selectedYear
            comps.month = selectedMonth
            comps.day = selectedDay
            targetDate = Calendar.current.date(from: comps) ?? Date()
        } else {
            targetDate = LunarCalendarHelper.gregorianDateFromLunar(
                lunarYear: selectedYear,
                lunarMonth: selectedLunarMonth,
                lunarDay: selectedLunarDay
            )
        }

        if var existing = initialEvent {
            existing.title = finalTitle
            existing.targetDate = targetDate
            existing.category = selectedCategory
            existing.repeatRule = .none
            existing.icon = selectedIcon
            existing.colorHex = selectedColorHex
            existing.isPinned = isPinned
            existing.includesToday = includesToday
            existing.isLunar = isLunar
            existing.reminderEnabled = reminderEnabled
            existing.advanceReminderDays = advanceReminderDays
            existing.reminderTimeHour = reminderTimeHour
            existing.milestoneReminderEnabled = milestoneReminderEnabled
            existing.milestoneAdvanceReminderDays = milestoneAdvanceReminderDays

            let formatter = DateFormatter()
            formatter.dateFormat = "yyyy年M月d日"
            let baseSub = isLunar
                ? "农历 \(LunarCalendarHelper.fullLunarMonthDay(for: targetDate))"
                : formatter.string(from: targetDate)
            existing.subtitle = baseSub

            store.updateCountdown(existing)
        } else {
            store.addCountdown(
                title: finalTitle,
                targetDate: targetDate,
                category: selectedCategory,
                repeatRule: .none,
                icon: selectedIcon,
                colorHex: selectedColorHex,
                isPinned: isPinned,
                includesToday: includesToday,
                isLunar: isLunar,
                reminderEnabled: reminderEnabled,
                advanceReminderDays: advanceReminderDays,
                reminderTimeHour: reminderTimeHour,
                reminderTimeMinute: 0,
                milestoneReminderEnabled: milestoneReminderEnabled,
                milestoneAdvanceReminderDays: milestoneAdvanceReminderDays
            )
        }

        onSave()
    }

    private func daysCountFor(year: Int, month: Int) -> Int {
        var comps = DateComponents()
        comps.year = year
        comps.month = month
        guard let d = Calendar.current.date(from: comps),
              let range = Calendar.current.range(of: .day, in: .month, for: d) else {
            return 30
        }
        return range.count
    }
}

// MARK: - Color 转 Hex 扩展
extension Color {
    func toHex() -> String? {
        guard let components = NSColor(self).usingColorSpace(.sRGB) else { return nil }
        let r = Float(components.redComponent)
        let g = Float(components.greenComponent)
        let b = Float(components.blueComponent)
        return String(format: "#%02lX%02lX%02lX", lroundf(r * 255), lroundf(g * 255), lroundf(b * 255))
    }
}

// MARK: - 原生 macOS 纯净调色盘与吸管管理器 (告别系统 ColorPicker 畸变长条底座)
@MainActor
final class CustomColorPickerCoordinator: NSObject {
    static let shared = CustomColorPickerCoordinator()
    private var callback: ((String) -> Void)?

    func openColorPanel(initialHex: String, onColorSelected: @escaping (String) -> Void) {
        self.callback = onColorSelected
        let panel = NSColorPanel.shared
        panel.color = NSColor(Color(hex: initialHex))
        panel.isContinuous = true
        panel.setTarget(self)
        panel.setAction(#selector(colorDidChange(_:)))
        panel.orderFront(nil)
    }

    @objc private func colorDidChange(_ sender: NSColorPanel) {
        if let hex = Color(nsColor: sender.color).toHex() {
            callback?(hex)
        }
    }
}
