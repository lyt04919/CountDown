import SwiftUI

// MARK: - 左栏：极简毛玻璃全景日历视图（带年月速选 Popover、稳定网格与沙盒闭环）
struct LeftCalendarPane: View {
    @ObservedObject var store: WorkbenchStore
    @ObservedObject private var systemEvents = SystemEventService.shared
    var isCompact: Bool = false

    @State private var isMonthPickerPresented: Bool = false
    private let weekdays = ["一", "二", "三", "四", "五", "六", "日"]

    var body: some View {
        VStack(spacing: 0) {
            // 1. 顶部栏：年月切换胶囊 (点击速选) + 今天按钮 + 实时时钟与公农历
            headerBar
                .padding(.bottom, isCompact ? 8 : 16)

            // 2. 星期表头行（周数开关 + 周一至周日）
            weekdayHeader
                .padding(.bottom, isCompact ? 6 : 10)

            Divider()
                .overlay(Color.primary.opacity(0.06))

            // 3. 日历 6 周网格（周末纵向色带 + 稳定高性能缓存网格）
            calendarGridSection
                .padding(.top, isCompact ? 4 : 8)
                .frame(maxHeight: .infinity)

            Divider()
                .overlay(Color.primary.opacity(0.06))
                .padding(.bottom, isCompact ? 6 : 10)

            // 4. 底部栏：深浅色切换 + 日期沙盒测算与 [＋设为倒数日] 快捷闭环 + 年度进度条
            footerBar
        }
        .padding(.horizontal, isCompact ? 10 : 24)
        .padding(.top, isCompact ? 12 : 26)
        .padding(.bottom, isCompact ? 8 : 16)
        .onAppear {
            if systemEvents.isCalendarSyncEnabled {
                Task {
                    await systemEvents.fetchEventsForCurrentMonth(referenceDate: store.displayedMonthDate)
                }
            }
        }
        .onChange(of: store.displayedMonthDate) { _, newDate in
            if systemEvents.isCalendarSyncEnabled {
                Task {
                    await systemEvents.fetchEventsForCurrentMonth(referenceDate: newDate)
                }
            }
        }
    }

    // MARK: - 顶部导航与实时时钟栏
    private var headerBar: some View {
        HStack(spacing: 0) {
            // 左侧组合：年月选择器 + 今天按钮（统一精致 Capsule 胶囊语言与半透微磨砂质感，杜绝粗生硬白描边）
            HStack(spacing: isCompact ? 6 : 8) {
                // < 2026年11月 ˅ > 胶囊
                HStack(spacing: 0) {
                    Button(action: { store.changeMonth(by: -1) }) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: isCompact ? 10 : 11.5, weight: .bold))
                            .foregroundStyle(.secondary)
                            .frame(width: isCompact ? 18 : 22, height: isCompact ? 24 : 26)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("上个月")

                    Button(action: { isMonthPickerPresented.toggle() }) {
                        HStack(spacing: 2.5) {
                            Text(monthYearTitle(for: store.displayedMonthDate))
                                .font(.system(size: isCompact ? 12.5 : 15, weight: .bold, design: .rounded))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)

                            Image(systemName: "chevron.down")
                                .font(.system(size: isCompact ? 7.5 : 8.5, weight: .bold))
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, isCompact ? 4 : 6)
                    }
                    .buttonStyle(.plain)
                    .help("点击快速选择年份与月份")
                    .popover(isPresented: $isMonthPickerPresented, arrowEdge: .bottom) {
                        MonthYearQuickPicker(
                            currentDate: store.displayedMonthDate,
                            onSelect: { y, m in
                                store.setYearMonth(year: y, month: m)
                                isMonthPickerPresented = false
                            }
                        )
                    }

                    Button(action: { store.changeMonth(by: 1) }) {
                        Image(systemName: "chevron.right")
                            .font(.system(size: isCompact ? 10 : 11.5, weight: .bold))
                            .foregroundStyle(.secondary)
                            .frame(width: isCompact ? 18 : 22, height: isCompact ? 24 : 26)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("下个月")
                }
                .padding(.horizontal, 4)
                .frame(height: isCompact ? 26 : 28)
                .background(
                    Capsule()
                        .fill(Color.primary.opacity(store.isDarkMode ? 0.08 : 0.045))
                )
                .overlay(
                    Capsule()
                        .strokeBorder(Color.primary.opacity(store.isDarkMode ? 0.12 : 0.07), lineWidth: 0.8)
                )

                // 「今天」快捷胶囊按钮（统一 Capsule 语言，同高对齐）
                Button(action: { store.jumpToToday() }) {
                    HStack(spacing: 3.5) {
                        Image(systemName: "calendar")
                            .font(.system(size: isCompact ? 9.5 : 11, weight: .semibold))
                        Text("今天")
                            .font(.system(size: isCompact ? 11 : 12, weight: .medium))
                            .lineLimit(1)
                    }
                    .foregroundStyle(.primary)
                    .padding(.horizontal, isCompact ? 8 : 10)
                    .frame(height: isCompact ? 26 : 28)
                    .background(
                        Capsule()
                            .fill(Color.primary.opacity(store.isDarkMode ? 0.08 : 0.045))
                    )
                    .overlay(
                        Capsule()
                            .strokeBorder(Color.primary.opacity(store.isDarkMode ? 0.12 : 0.07), lineWidth: 0.8)
                    )
                }
                .buttonStyle(.plain)
                .help("回到今天")
            }
            .fixedSize(horizontal: true, vertical: false)

            Spacer(minLength: 12)

            // 右侧实时秒表 + 公历月日星期 (+ 农历月日)（保证与中部分割线留足安全边距，绝不撞线切角）
            HStack(spacing: isCompact ? 4 : 6) {
                // 实时秒表与呼吸指示灯
                HStack(spacing: 3.5) {
                    Circle()
                        .fill(Color(hex: "#10B981"))
                        .frame(width: 4.5, height: 4.5)

                    Text(LunarCalendarHelper.timeFormatter.string(from: store.nowDate))
                        .font(.system(size: isCompact ? 11 : 12, weight: .bold, design: .monospaced))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                }

                Text("·")
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)

                // 公历月日星期
                Text(LunarCalendarHelper.monthDayWeekdayFormatter.string(from: store.nowDate))
                    .font(.system(size: isCompact ? 10.5 : 11.5, weight: .medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                if !isCompact {
                    Text("·")
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)

                    // 农历月日
                    Text(LunarCalendarHelper.fullLunarMonthDay(for: store.nowDate))
                        .font(.system(size: 11.5, weight: .regular))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, isCompact ? 8 : 10)
            .frame(height: isCompact ? 26 : 28)
            .background(
                Capsule()
                    .fill(Color.primary.opacity(store.isDarkMode ? 0.08 : 0.045))
            )
            .overlay(
                Capsule()
                    .strokeBorder(Color.primary.opacity(store.isDarkMode ? 0.12 : 0.07), lineWidth: 0.8)
            )
            .fixedSize(horizontal: true, vertical: false)
            .padding(.trailing, isCompact ? 8 : 12)
        }
    }

    // MARK: - 星期表头行（周数清晰标注 + 周末温和强调）
    private var weekdayHeader: some View {
        HStack(spacing: 0) {
            if store.showWeekNumbers {
                Button(action: {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                        store.showWeekNumbers.toggle()
                    }
                }) {
                    Text("周")
                        .font(.system(size: isCompact ? 10 : 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(.tertiary)
                        .frame(width: isCompact ? 20 : 30)
                }
                .buttonStyle(.plain)
                .help("点击隐藏周数索引")
            }

            ForEach(weekdays.indices, id: \.self) { idx in
                let symbol = weekdays[idx]
                let isWeekend = idx >= 5
                Text(symbol)
                    .font(.system(size: isCompact ? 11 : 12.5, weight: .semibold))
                    .foregroundStyle(isWeekend ? Color(hex: "#2563EB").opacity(0.85) : .secondary)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    // MARK: - 日历主体 6 周网格（周末柔和底衬 + 对齐基线日期矩阵）
    private var calendarGridSection: some View {
        let weekRows = store.cachedMonthRows
        let leadWidth: CGFloat = store.showWeekNumbers ? (isCompact ? 20 : 30) : 0

        return GeometryReader { geo in
            let availableWidth = max(geo.size.width - leadWidth, 100)
            let colWidth = availableWidth / 7.0

            ZStack(alignment: .topLeading) {
                // 周六与周日两列整体轻柔背景（单片无缝柔光，绝不产生突兀黑条）
                HStack(spacing: 0) {
                    Spacer()
                        .frame(width: leadWidth + colWidth * 5)

                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.primary.opacity(store.isDarkMode ? 0.025 : 0.016))
                        .frame(width: max(colWidth * 2 - 4, 30))
                        .padding(.horizontal, 2)
                }
                .frame(maxHeight: .infinity)

                // 6 行日期矩阵
                VStack(spacing: 0) {
                    ForEach(weekRows) { row in
                        HStack(spacing: 0) {
                            if store.showWeekNumbers {
                                Text("\(row.weekOfYear)")
                                    .font(.system(size: isCompact ? 9.5 : 11, weight: .medium, design: .rounded))
                                    .foregroundStyle(.tertiary)
                                    .frame(width: leadWidth)
                            }

                            ForEach(row.days) { day in
                                let matchingEvents = store.countdowns.filter {
                                    Calendar.current.isDate($0.nextOccurrenceDate(from: store.nowDate), inSameDayAs: day.date)
                                }
                                let matchingTodos = store.todos.filter {
                                    Calendar.current.isDate($0.scheduledDate, inSameDayAs: day.date)
                                }
                                CalendarDayCellView(
                                    day: day,
                                    isCompact: isCompact,
                                    isSelected: Calendar.current.isDate(day.date, inSameDayAs: store.selectedDate),
                                    isPulsed: store.pulsedDate.map { Calendar.current.isDate(day.date, inSameDayAs: $0) } ?? false,
                                    isDarkMode: store.isDarkMode,
                                    matchingEvents: matchingEvents,
                                    matchingTodos: matchingTodos,
                                    onTap: {
                                        withAnimation(.spring(response: 0.18, dampingFraction: 0.85)) {
                                            store.selectedDate = day.date
                                            if !day.isCurrentMonth {
                                                store.displayedMonthDate = day.date
                                            }
                                        }
                                    },
                                    onFocusEvent: { evt in
                                        store.focusAndPulse(on: evt)
                                    },
                                    onToggleTodo: { todo in
                                        store.toggleTodo(todo)
                                    },
                                    onAddCountdown: {
                                        store.prepareAddCountdown(for: day.date)
                                    },
                                    onAddTodo: {
                                        store.prepareAddTodo(for: day.date)
                                    },
                                    onQuickAddTodo: { rawInput in
                                        let parsed = store.parseTodoNaturalLanguageInput(
                                            rawInput,
                                            defaultDate: day.date,
                                            defaultPriority: .normal
                                        )
                                        store.addTodo(
                                            title: parsed.title,
                                            priority: parsed.priority,
                                            scheduledDate: parsed.date,
                                            hasSpecificTime: parsed.hasSpecificTime,
                                            reminderTimeHour: parsed.hour,
                                            reminderTimeMinute: parsed.minute,
                                            reminderEnabled: parsed.hasSpecificTime
                                        )
                                    }
                                )
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                            }
                        }
                        .frame(maxHeight: .infinity)
                    }
                }
            }
        }
    }

    // MARK: - 底部状态栏（深浅色切换 + 沙盒测算与快捷添加 + 年度进度条）
    private var footerBar: some View {
        HStack(spacing: isCompact ? 5 : 10) {
            // 深浅色切换按钮
            Button(action: {
                withAnimation(.easeInOut(duration: 0.25)) {
                    store.isDarkMode.toggle()
                }
            }) {
                Image(systemName: store.isDarkMode ? "sun.max.fill" : "moon.fill")
                    .font(.system(size: isCompact ? 10.5 : 13, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: isCompact ? 22 : 28, height: isCompact ? 22 : 28)
                    .background(
                        Circle().fill(Color.primary.opacity(store.isDarkMode ? 0.08 : 0.045))
                    )
            }
            .buttonStyle(.plain)
            .help("切换浅色 / 深色极简毛玻璃主题")

            // 选中日期的即时沙盒测算与快捷动作
            sandboxDistanceArea

            Spacer(minLength: 4)

            // 年度宏观进度状态胶囊（紧凑模式下简洁排布，杜绝溢出与边缘裁切）
            HStack(spacing: isCompact ? 4 : 6) {
                let year = Calendar.current.component(.year, from: store.nowDate)
                let pct = store.yearProgressRatio * 100

                Text(isCompact ? String(format: "已过%.0f%%", pct) : String(format: "%d年已过 %.1f%%", year, pct))
                    .font(.system(size: isCompact ? 9.5 : 11.5, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.primary.opacity(store.isDarkMode ? 0.12 : 0.07))
                        .frame(width: isCompact ? 30 : 52, height: isCompact ? 3.5 : 4.5)

                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: "#2563EB"), Color(hex: "#60A5FA")],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: max((isCompact ? 30 : 52) * store.yearProgressRatio, 3), height: isCompact ? 3.5 : 4.5)
                }
            }
            .padding(.horizontal, isCompact ? 6 : 10)
            .padding(.vertical, isCompact ? 3.5 : 5)
            .background(
                Capsule()
                    .fill(Color.primary.opacity(store.isDarkMode ? 0.08 : 0.045))
            )
            .overlay(
                Capsule()
                    .strokeBorder(Color.white.opacity(store.isDarkMode ? 0.12 : 0.65), lineWidth: 0.8)
            )
            .fixedSize(horizontal: true, vertical: false)
            .help(String(format: "%d年已过去 %.1f%%", Calendar.current.component(.year, from: store.nowDate), store.yearProgressRatio * 100))
        }
    }

    // MARK: - 沙盒测算与闭环动作（100% 规范统一排版，杜绝任何突兀不一致）
    @ViewBuilder
    private var sandboxDistanceArea: some View {
        let cal = Calendar.current
        let start = cal.startOfDay(for: store.nowDate)
        let target = cal.startOfDay(for: store.selectedDate)
        let diff = cal.dateComponents([.day], from: start, to: target).day ?? 0
        let workdays = countWorkdays(from: start, to: target)
        let dateStr = LunarCalendarHelper.shortMonthDayFormatter.string(from: target)

        let diffText: String = {
            if diff > 0 {
                return "\(diff)天后"
            } else if diff < 0 {
                return "\(abs(diff))天前"
            } else {
                return "今天"
            }
        }()

        HStack(spacing: isCompact ? 4 : 8) {
            // 统一样式：[月日] · [天数状态] (工作日)
            HStack(spacing: isCompact ? 2.5 : 4) {
                Text(dateStr)
                    .font(.system(size: isCompact ? 10.5 : 12, weight: .semibold))
                    .foregroundStyle(.primary)

                Text("·")
                    .foregroundStyle(.tertiary)

                Text(diffText)
                    .font(.system(size: isCompact ? 10.5 : 12, weight: .bold))
                    .foregroundStyle(Color(hex: "#2563EB"))

                if !isCompact {
                    Text("(\(workdays)工作日)")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                }
            }
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)

            // 快捷操作按钮对：主按钮[+倒数日]与次按钮[+待办]，精致胶囊微投影
            HStack(spacing: isCompact ? 3 : 5) {
                Button(action: {
                    store.prepareAddCountdown(for: store.selectedDate)
                }) {
                    HStack(spacing: 2) {
                        Image(systemName: "plus")
                            .font(.system(size: isCompact ? 8 : 9.5, weight: .bold))
                        Text("倒数日")
                            .font(.system(size: isCompact ? 10 : 11.5, weight: .bold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, isCompact ? 6 : 9)
                    .padding(.vertical, isCompact ? 3.5 : 4.5)
                    .background(
                        Capsule().fill(Color(hex: "#2563EB"))
                    )
                    .shadow(color: Color(hex: "#2563EB").opacity(0.28), radius: 3, x: 0, y: 1.5)
                }
                .buttonStyle(.plain)
                .help("将当前选中日期设为倒数日")

                Button(action: {
                    store.prepareAddTodo(for: store.selectedDate)
                }) {
                    HStack(spacing: 2) {
                        Image(systemName: "plus")
                            .font(.system(size: isCompact ? 8 : 9.5, weight: .bold))
                        Text("待办")
                            .font(.system(size: isCompact ? 10 : 11.5, weight: .semibold))
                    }
                    .foregroundStyle(.primary)
                    .padding(.horizontal, isCompact ? 6 : 9)
                    .padding(.vertical, isCompact ? 3.5 : 4.5)
                    .background(
                        Capsule().fill(Color.primary.opacity(store.isDarkMode ? 0.12 : 0.065))
                    )
                    .overlay(
                        Capsule().strokeBorder(Color.white.opacity(store.isDarkMode ? 0.15 : 0.75), lineWidth: 0.8)
                    )
                }
                .buttonStyle(.plain)
                .help("将当前选中日期设为待办事项")
            }
            .fixedSize(horizontal: true, vertical: false)
        }
    }

    private func countWorkdays(from date1: Date, to date2: Date) -> Int {
        let cal = Calendar.current
        let d1 = min(date1, date2)
        let d2 = max(date1, date2)
        var cur = d1
        var count = 0
        while cur < d2 {
            if !cal.isDateInWeekend(cur) { count += 1 }
            guard let next = cal.date(byAdding: .day, value: 1, to: cur) else { break }
            cur = next
        }
        return count
    }

    private func monthYearTitle(for date: Date) -> String {
        LunarCalendarHelper.monthYearFormatter.string(from: date)
    }
}

// MARK: - 年月速选 Popover 组件 (快速跳转 2024~2030 年及 1~12 月)
struct MonthYearQuickPicker: View {
    let currentDate: Date
    let onSelect: (Int, Int) -> Void

    @State private var selectedYear: Int
    @State private var selectedMonth: Int

    private let years = Array(2024...2030)
    private let months = Array(1...12)

    init(currentDate: Date, onSelect: @escaping (Int, Int) -> Void) {
        self.currentDate = currentDate
        self.onSelect = onSelect
        let cal = Calendar.current
        _selectedYear = State(initialValue: cal.component(.year, from: currentDate))
        _selectedMonth = State(initialValue: cal.component(.month, from: currentDate))
    }

    var body: some View {
        VStack(spacing: 12) {
            // 年份横向胶囊选择
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(years, id: \.self) { y in
                        Button(action: { selectedYear = y }) {
                            Text("\(y)年")
                                .font(.system(size: 12, weight: selectedYear == y ? .bold : .medium))
                                .foregroundStyle(selectedYear == y ? Color(hex: "#2563EB") : .secondary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(
                                    Capsule().fill(selectedYear == y ? Color(hex: "#2563EB").opacity(0.15) : Color.primary.opacity(0.05))
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 2)
            }

            Divider()

            // 月份 4行 × 3列 九宫格
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                ForEach(months, id: \.self) { m in
                    Button(action: {
                        selectedMonth = m
                        onSelect(selectedYear, selectedMonth)
                    }) {
                        Text("\(m)月")
                            .font(.system(size: 13, weight: selectedMonth == m ? .bold : .medium))
                            .foregroundStyle(selectedMonth == m ? Color.white : .primary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(selectedMonth == m ? Color(hex: "#2563EB") : Color.primary.opacity(0.05))
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(14)
        .frame(width: 250)
    }
}

// MARK: - 单个日历日期格子组件（标准 Squircle 容器、等高基线排版、杜绝错位碰撞）
struct CalendarDayCellView: View {
    let day: CalendarDayItem
    var isCompact: Bool = false
    let isSelected: Bool
    let isPulsed: Bool
    let isDarkMode: Bool
    let matchingEvents: [CountdownEvent]
    let matchingTodos: [TodoItem]
    let onTap: () -> Void
    let onFocusEvent: (CountdownEvent) -> Void
    let onToggleTodo: (TodoItem) -> Void
    let onAddCountdown: () -> Void
    let onAddTodo: () -> Void
    let onQuickAddTodo: (String) -> Void

    @State private var isHovered: Bool = false
    @State private var isEventPreviewPresented: Bool = false
    private let accentBlue = Color(hex: "#2563EB")
    private let successGreen = Color(hex: "#10B981")

    var body: some View {
        ZStack(alignment: .topTrailing) {
            VStack(spacing: isCompact ? 1 : 2) {
                // 1. 公历日期大数字（今日高亮加粗，当月清晰，非当月半透明）
                Text("\(day.dayNumber)")
                    .font(.system(size: isCompact ? 14 : 17, weight: day.isToday ? .heavy : (day.isCurrentMonth ? .bold : .medium), design: .rounded))
                    .foregroundStyle(numberForegroundColor)

                // 2. 传统节日（红底高亮两字）/ 节气蓝底胶囊 / 农历文本
                if let fest = day.festival {
                    Text(fest)
                        .font(.system(size: isCompact ? 8.5 : 9.5, weight: .bold))
                        .foregroundStyle(day.isToday ? .white : Color(hex: "#DC2626"))
                        .padding(.horizontal, isCompact ? 3 : 4)
                        .padding(.vertical, 0.5)
                        .background(
                            Capsule().fill(day.isToday ? Color(hex: "#DC2626") : Color(hex: "#FEE2E2"))
                        )
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                } else if let solar = day.solarTerm {
                    Text(solar)
                        .font(.system(size: isCompact ? 8.5 : 9.5, weight: .bold))
                        .foregroundStyle(day.isToday ? .white : accentBlue)
                        .padding(.horizontal, isCompact ? 3 : 4)
                        .padding(.vertical, 0.5)
                        .background(
                            Capsule().fill(day.isToday ? accentBlue : accentBlue.opacity(0.12))
                        )
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                } else {
                    Text(day.lunarText)
                        .font(.system(size: isCompact ? 8.5 : 10.5, weight: day.isToday ? .bold : .regular))
                        .foregroundStyle(lunarForegroundColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }

                // 3. 底部事件彩色小圆点 + 待办状态反馈 + 系统日历小紫点
                HStack(spacing: 2.5) {
                    let hasSys = SystemEventService.shared.isCalendarSyncEnabled && SystemEventService.shared.hasEvents(on: day.date)
                    if !day.eventColors.isEmpty || day.hasUnfinishedTodo || day.allTodosCompleted || hasSys {
                        let dotSize: CGFloat = isCompact ? 3.5 : 4.5
                        ForEach(day.eventColors.prefix(2).indices, id: \.self) { idx in
                            Circle()
                                .fill(Color(hex: day.eventColors[idx]))
                                .frame(width: dotSize, height: dotSize)
                        }
                        if hasSys {
                            Circle()
                                .fill(Color(hex: "#8B5CF6"))
                                .frame(width: dotSize, height: dotSize)
                        }
                        if day.allTodosCompleted {
                            Circle()
                                .fill(successGreen)
                                .frame(width: dotSize, height: dotSize)
                        } else if day.hasUnfinishedTodo {
                            Circle()
                                .strokeBorder(accentBlue, lineWidth: 1.0)
                                .frame(width: dotSize, height: dotSize)
                        }
                    } else {
                        Circle()
                            .fill(Color.clear)
                            .frame(width: isCompact ? 3.5 : 4.5, height: isCompact ? 3.5 : 4.5)
                    }
                }
                .frame(height: isCompact ? 4.5 : 6)
                .contentShape(Rectangle())
                .onTapGesture {
                    let hasSys = SystemEventService.shared.isCalendarSyncEnabled && SystemEventService.shared.hasEvents(on: day.date)
                    if !matchingEvents.isEmpty || !matchingTodos.isEmpty || hasSys {
                        isEventPreviewPresented = true
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.vertical, isCompact ? 1.5 : 3)

            // 4. 法定节假日「休 / 班」角标
            if let badge = day.holidayBadge {
                Text(badge.text)
                    .font(.system(size: isCompact ? 7 : 8, weight: .heavy))
                    .foregroundStyle(badge.isRest ? Color(hex: "#DC2626") : Color(hex: "#475569"))
                    .frame(width: isCompact ? 12 : 14, height: isCompact ? 11 : 13)
                    .background(
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(badge.isRest ? Color(hex: "#FEE2E2") : Color(hex: "#F1F5F9"))
                    )
                    .padding([.top, .trailing], isCompact ? 2 : 4)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: isCompact ? 10 : 13, style: .continuous)
                .fill(cellFillColor)
        )
        .overlay(
            RoundedRectangle(cornerRadius: isCompact ? 10 : 13, style: .continuous)
                .strokeBorder(cellBorderColor, lineWidth: (day.isToday || isSelected || isPulsed) ? 1.2 : (isHovered ? 1 : 0))
        )
        .scaleEffect(isPulsed ? 1.12 : (isHovered ? 1.03 : 1.0))
        .animation(.spring(response: 0.28, dampingFraction: 0.72), value: isPulsed)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture {
            if isSelected && (!matchingEvents.isEmpty || !matchingTodos.isEmpty) {
                isEventPreviewPresented = true
            } else {
                onTap()
            }
        }
        .popover(isPresented: $isEventPreviewPresented, arrowEdge: .bottom) {
            DayEventQuickPreviewPopover(
                date: day.date,
                events: matchingEvents,
                todos: matchingTodos,
                onFocusEvent: { evt in
                    isEventPreviewPresented = false
                    onFocusEvent(evt)
                },
                onToggleTodo: { todo in
                    onToggleTodo(todo)
                },
                onAddCountdown: {
                    isEventPreviewPresented = false
                    onAddCountdown()
                },
                onAddTodo: {
                    isEventPreviewPresented = false
                    onAddTodo()
                },
                onQuickAddTodo: onQuickAddTodo
            )
        }
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.15)) {
                isHovered = hovering
            }
        }
        .contextMenu {
            let hasSys = SystemEventService.shared.isCalendarSyncEnabled && SystemEventService.shared.hasEvents(on: day.date)
            if !matchingEvents.isEmpty || !matchingTodos.isEmpty || hasSys {
                Button("速览当日安排...") { isEventPreviewPresented = true }
                Divider()
            }
            Button("在此日期添加倒数日...") { onAddCountdown() }
            Button("在此日期添加待办...") { onAddTodo() }
        }
    }

    private var cellFillColor: Color {
        if day.isToday {
            return accentBlue.opacity(isDarkMode ? 0.20 : 0.09)
        }
        if isPulsed {
            return Color(hex: "#F9572A").opacity(0.18)
        }
        if isSelected {
            return Color(hex: "#2563EB").opacity(isDarkMode ? 0.12 : 0.06)
        }
        if isHovered {
            return accentBlue.opacity(0.05)
        }
        return .clear
    }

    private var cellBorderColor: Color {
        if day.isToday {
            return accentBlue.opacity(0.85)
        }
        if isPulsed {
            return Color(hex: "#F9572A")
        }
        if isSelected {
            return Color(hex: "#2563EB").opacity(isDarkMode ? 0.55 : 0.4)
        }
        if isHovered {
            return accentBlue.opacity(0.3)
        }
        return .clear
    }

    private var numberForegroundColor: Color {
        if day.isToday {
            return accentBlue
        }
        if !day.isCurrentMonth {
            return Color.secondary.opacity(0.35)
        }
        if day.isWeekend {
            return Color(hex: "#1E293B").opacity(isDarkMode ? 0.9 : 0.8)
        }
        return .primary
    }

    private var lunarForegroundColor: Color {
        if day.isToday {
            return accentBlue
        }
        if !day.isCurrentMonth {
            return Color.secondary.opacity(0.28)
        }
        return .secondary
    }
}

// MARK: - 点击日历圆点或日期时的当日事件速览气泡
struct DayEventQuickPreviewPopover: View {
    let date: Date
    let events: [CountdownEvent]
    let todos: [TodoItem]
    let onFocusEvent: (CountdownEvent) -> Void
    let onToggleTodo: (TodoItem) -> Void
    let onAddCountdown: () -> Void
    let onAddTodo: () -> Void
    let onQuickAddTodo: (String) -> Void

    @State private var quickTodoText: String = ""

    private var sysEvents: [String] {
        SystemEventService.shared.isCalendarSyncEnabled ? SystemEventService.shared.events(on: date) : []
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // 头部日期标题
            HStack {
                Text(LunarCalendarHelper.monthDayWeekdayFormatter.string(from: date))
                    .font(.system(size: 13, weight: .bold))
                Text(LunarCalendarHelper.fullLunarMonthDay(for: date))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                Spacer()
            }

            Divider()

            if events.isEmpty && todos.isEmpty && sysEvents.isEmpty {
                VStack(spacing: 8) {
                    Text("当天暂无倒数日或待办")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)

                    HStack(spacing: 8) {
                        Button(action: onAddCountdown) {
                            HStack(spacing: 3) {
                                Image(systemName: "plus")
                                Text("倒数日")
                            }
                            .font(.system(size: 11, weight: .semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(Color(hex: "#2563EB").opacity(0.12)))
                            .foregroundStyle(Color(hex: "#2563EB"))
                        }
                        .buttonStyle(.plain)

                        Button(action: onAddTodo) {
                            HStack(spacing: 3) {
                                Image(systemName: "plus")
                                Text("待办列表")
                            }
                            .font(.system(size: 11, weight: .medium))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(Color.primary.opacity(0.06)))
                            .foregroundStyle(.primary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
            } else {
                if !events.isEmpty {
                    Text("倒数日 · 纪念日")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.secondary)

                    ForEach(events) { evt in
                        HStack(spacing: 8) {
                            Image(systemName: evt.icon)
                                .font(.system(size: 12))
                                .foregroundStyle(evt.swiftUIColor)
                                .frame(width: 16)

                            VStack(alignment: .leading, spacing: 1) {
                                Text(evt.title)
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                Text(evt.subtitle)
                                    .font(.system(size: 10))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }

                            Spacer()

                            Button("聚焦") {
                                onFocusEvent(evt)
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Color(hex: "#2563EB"))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(Color(hex: "#2563EB").opacity(0.1)))
                        }
                        .padding(.vertical, 2)
                    }
                }

                if !todos.isEmpty {
                    if !events.isEmpty { Divider() }

                    HStack {
                        Text("待办清单")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.secondary)
                        Spacer()
                        let doneCount = todos.filter { $0.isCompleted }.count
                        Text("\(doneCount)/\(todos.count)")
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .foregroundStyle(.secondary)
                    }

                    ForEach(todos) { todo in
                        let isOverdue = todo.isOverdue()
                        HStack(spacing: 7) {
                            Button(action: { onToggleTodo(todo) }) {
                                Image(systemName: todo.isCompleted ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundStyle(
                                        todo.isCompleted
                                            ? Color(hex: "#10B981")
                                            : (isOverdue ? Color(hex: "#EF4444") : Color(hex: todo.priorityColorHex))
                                    )
                            }
                            .buttonStyle(.plain)

                            VStack(alignment: .leading, spacing: 1) {
                                Text(todo.title)
                                    .font(.system(size: 11.5, weight: .medium))
                                    .strikethrough(todo.isCompleted)
                                    .foregroundStyle(todo.isCompleted ? .secondary : .primary)
                                    .lineLimit(1)

                                if todo.hasSpecificTime || isOverdue || todo.completedPomodoros > 0 {
                                    HStack(spacing: 4) {
                                        if todo.hasSpecificTime {
                                            Text(todo.formattedTimeString)
                                                .font(.system(size: 9.5, weight: .medium))
                                                .foregroundStyle(Color(hex: "#2563EB"))
                                        }
                                        if isOverdue {
                                            Text("已逾期")
                                                .font(.system(size: 9.5, weight: .semibold))
                                                .foregroundStyle(Color(hex: "#EF4444"))
                                        }
                                        if todo.completedPomodoros > 0 {
                                            Text("🍅×\(todo.completedPomodoros)")
                                                .font(.system(size: 9.5, weight: .semibold))
                                                .foregroundStyle(Color(hex: "#F9572A"))
                                        }
                                    }
                                }
                            }

                            Spacer()
                        }
                        .padding(.vertical, 2)
                    }
                }

                if !sysEvents.isEmpty {
                    if !events.isEmpty || !todos.isEmpty { Divider() }

                    HStack(spacing: 4) {
                        Image(systemName: "calendar")
                            .font(.system(size: 10))
                            .foregroundStyle(Color(hex: "#8B5CF6"))
                        Text("系统日历日程 (\(sysEvents.count))")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(Color(hex: "#8B5CF6"))
                    }

                    ForEach(sysEvents.prefix(4), id: \.self) { title in
                        HStack(spacing: 6) {
                            Circle()
                                .fill(Color(hex: "#8B5CF6"))
                                .frame(width: 4.5, height: 4.5)
                            Text(title)
                                .font(.system(size: 11))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                            Spacer()
                        }
                        .padding(.vertical, 1.5)
                    }
                }
            }

            Divider()

            // 内联快速新增当日待办
            HStack(spacing: 6) {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(Color(hex: "#2563EB"))

                TextField("在此日快速添加待办...", text: $quickTodoText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 11.5))
                    .onSubmit {
                        let trimmed = quickTodoText.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { return }
                        onQuickAddTodo(trimmed)
                        quickTodoText = ""
                    }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5.5)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.primary.opacity(0.05))
            )
        }
        .padding(14)
        .frame(width: 262)
    }
}
