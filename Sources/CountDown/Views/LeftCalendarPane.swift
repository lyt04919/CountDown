import SwiftUI

// MARK: - 左栏：极简毛玻璃全景日历视图（带年月速选 Popover、稳定网格与沙盒闭环）
struct LeftCalendarPane: View {
    @ObservedObject var store: WorkbenchStore
    @ObservedObject private var systemEvents = SystemEventService.shared
    var isCompact: Bool = false

    @Environment(\.appTheme) private var theme
    @State private var isMonthPickerPresented: Bool = false
    private let weekdays = ["一", "二", "三", "四", "五", "六", "日"]

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                // 1. 顶部栏：风格眉标 + 年月胶囊 + 今天按钮 + 实时时钟与公农历
                headerBar
                    .padding(.bottom, isCompact ? AppThemeTokens.Spacing.sm : AppThemeTokens.Spacing.md)

                // 2. 日历主体容器（Butter Hatch 平面 Sheet / Native 磨砂玻璃面板 / Editorial & Basalt 平铺）
                calendarBodyContainer
                    .frame(maxHeight: .infinity)
            }
            .padding(.horizontal, isCompact ? AppThemeTokens.Spacing.md : AppThemeTokens.Spacing.xl)
            .padding(.top, isCompact ? AppThemeTokens.Spacing.md : AppThemeTokens.Spacing.xl)
            .padding(.bottom, theme.usesFlatCalendarSheet || theme.usesGlassPanels ? (isCompact ? 8 : 12) : 0)

            // 3. 底部栏（Butter Hatch 顶边手绘波浪线 / Native 玻璃浮底 / 其余细线）
            VStack(spacing: 0) {
                if theme.usesSquiggleIndicator {
                    SquiggleLine(amplitude: 1.5, wavelength: 14)
                        .stroke(theme.inkPrimary.opacity(0.65), style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
                        .frame(height: 5)
                } else {
                    Rectangle()
                        .fill(theme.hairline.opacity(theme.usesGlassPanels ? 0.5 : 1.0))
                        .frame(height: 1)
                }

                footerBar
                    .padding(.horizontal, isCompact ? AppThemeTokens.Spacing.md : AppThemeTokens.Spacing.xl)
                    .padding(.vertical, isCompact ? AppThemeTokens.Spacing.sm : AppThemeTokens.Spacing.md)
            }
            .background(
                theme.usesSquiggleIndicator
                    ? theme.canvas
                    : (theme.usesGlassPanels ? theme.surface(isHovered: false).opacity(0.55) : theme.surface())
            )
        }
        .onAppear {
            if systemEvents.isCalendarAuthorized {
                systemEvents.fetchSchedules(around: store.displayedMonthDate)
            }
            if systemEvents.isCalendarSyncEnabled {
                Task {
                    await systemEvents.fetchEventsForCurrentMonth(referenceDate: store.displayedMonthDate)
                }
            }
        }
        .onChange(of: store.displayedMonthDate) { _, newDate in
            if systemEvents.isCalendarAuthorized {
                systemEvents.fetchSchedules(around: newDate)
            }
            if systemEvents.isCalendarSyncEnabled {
                Task {
                    await systemEvents.fetchEventsForCurrentMonth(referenceDate: newDate)
                }
            }
        }
        .onChange(of: systemEvents.isCalendarAuthorized) { _, authorized in
            if authorized {
                systemEvents.fetchSchedules(around: store.displayedMonthDate)
            }
        }
    }

    @ViewBuilder
    private var calendarBodyContainer: some View {
        let inner = VStack(spacing: 0) {
            weekdayHeader
                .padding(.bottom, isCompact ? AppThemeTokens.Spacing.xs : AppThemeTokens.Spacing.sm)

            Rectangle()
                .fill(theme.divider.opacity(theme.style == .basaltPeriod ? 0.9 : 1.0))
                .frame(height: 1)

            calendarGridSection
                .padding(.top, isCompact ? AppThemeTokens.Spacing.xs : AppThemeTokens.Spacing.sm)
                .frame(maxHeight: .infinity)
        }

        if theme.usesFlatCalendarSheet {
            // Butter Hatch：平面 Sheet（#F7F5EC, 20pt 圆角, 1pt #D9D2BD 描边, 无阴影）
            inner
                .padding(.horizontal, isCompact ? 10 : 14)
                .padding(.vertical, isCompact ? 8 : 12)
                .background(
                    RoundedRectangle(cornerRadius: isCompact ? 16 : 20, style: .continuous)
                        .fill(theme.sheetSurface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: isCompact ? 16 : 20, style: .continuous)
                        .strokeBorder(theme.hairline, lineWidth: 1)
                )
        } else if theme.usesGlassPanels {
            // Native：通透磨砂玻璃大圆角面板（26pt + 白色顶亮 rim + 宽柔阴影）
            inner
                .padding(.horizontal, isCompact ? 10 : 14)
                .padding(.vertical, isCompact ? 8 : 12)
                .themedCard(cornerRadius: isCompact ? 20 : 26)
        } else {
            inner
        }
    }

    // MARK: - 顶部导航与实时时钟栏
    private var headerBar: some View {
        VStack(alignment: .leading, spacing: isCompact ? 0 : 6) {
            if !isCompact {
                theme.eyebrowView(left: "COUNTDOWN", right: "ONE", size: 9)
            }

            HStack(spacing: 0) {
                // 左侧组合：年月选择器 + 「今天」胶囊
                HStack(spacing: isCompact ? 6 : 8) {
                    HStack(spacing: 0) {
                        Button(action: { store.changeMonth(by: -1) }) {
                            Image(systemName: "chevron.left")
                                .font(.system(size: isCompact ? 10 : 11, weight: .semibold))
                                .foregroundStyle(theme.inkSecondary)
                                .frame(width: isCompact ? 18 : 22, height: isCompact ? 24 : 28)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.tactile)
                        .help("上个月")

                        Button(action: { isMonthPickerPresented.toggle() }) {
                            HStack(spacing: AppThemeTokens.Spacing.xs) {
                                Text(monthYearTitle(for: store.displayedMonthDate))
                                    .font(theme.titleFont(size: isCompact ? 15.5 : 18.5, weight: .bold))
                                    .tracking(theme.titleTracking(for: isCompact ? 15.5 : 18.5))
                                    .foregroundStyle(theme.inkPrimary)
                                    .contentTransition(.numericText())
                                    .animation(.snappy(duration: 0.25), value: store.displayedMonthDate)
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)

                                Image(systemName: "chevron.down")
                                    .font(.system(size: isCompact ? 7.5 : 8.5, weight: .bold))
                                    .foregroundStyle(theme.inkSecondary)
                            }
                            .padding(.horizontal, isCompact ? AppThemeTokens.Spacing.xs : AppThemeTokens.Spacing.sm)
                        }
                        .buttonStyle(.tactile)
                        .help("点击快速选择年份与月份")
                        .popover(isPresented: $isMonthPickerPresented, arrowEdge: .bottom) {
                            MonthYearQuickPicker(
                                currentDate: store.displayedMonthDate,
                                isDarkMode: store.isDarkMode,
                                onSelect: { y, m in
                                    store.setYearMonth(year: y, month: m)
                                    isMonthPickerPresented = false
                                }
                            )
                            .environment(\.appTheme, theme)
                        }

                        Button(action: { store.changeMonth(by: 1) }) {
                            Image(systemName: "chevron.right")
                                .font(.system(size: isCompact ? 10 : 11, weight: .semibold))
                                .foregroundStyle(theme.inkSecondary)
                                .frame(width: isCompact ? 18 : 22, height: isCompact ? 24 : 28)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.tactile)
                        .help("下个月")
                    }
                    .padding(.horizontal, 6)
                    .frame(height: isCompact ? 26 : 30)
                    .background(Capsule(style: .circular).fill(theme.surface()))
                    .overlay(
                        Capsule(style: .circular)
                            .inset(by: 0.75)
                            .stroke(
                                theme.style == .butterHatch ? theme.outline : theme.hairline,
                                lineWidth: theme.style == .butterHatch ? 1.25 : (theme.usesGlassPanels ? 0.65 : 1)
                            )
                    )
                    .padding(1.5)
                    .shadow(color: theme.usesFlatCalendarSheet ? .clear : theme.shadowColor(), radius: 4, x: 0, y: 1.5)

                    // 「今天」快捷胶囊按钮
                    Button(action: { store.jumpToToday() }) {
                        HStack(spacing: AppThemeTokens.Spacing.xs) {
                            Image(systemName: "calendar")
                                .font(.system(size: isCompact ? 10.5 : 11.5, weight: .semibold))
                                .foregroundStyle(theme.accent)
                            Text("今天")
                                .font(.system(size: isCompact ? 12 : 12.5, weight: .medium))
                                .lineLimit(1)
                        }
                        .foregroundStyle(theme.inkPrimary)
                        .padding(.horizontal, isCompact ? AppThemeTokens.Spacing.sm : AppThemeTokens.Spacing.md)
                        .frame(height: isCompact ? 26 : 30)
                        .background(Capsule().fill(theme.style == .basaltPeriod ? theme.surface() : theme.pillInactive))
                            .capsuleBorder(theme.style == .basaltPeriod ? theme.outline : .clear, lineWidth: 1)
                    }
                    .buttonStyle(.tactile)
                    .help("回到今天")
                }
                .fixedSize(horizontal: true, vertical: false)

                Spacer(minLength: 12)

                // 右侧实时秒表 + 公历月日星期 (+ 农历月日)
                HStack(spacing: isCompact ? 4 : 6) {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(theme.style == .butterHatch ? theme.positive : theme.accent)
                            .frame(width: 4.5, height: 4.5)

                        Text(LunarCalendarHelper.timeFormatter.string(from: store.nowDate))
                            .font(theme.monoFont(size: isCompact ? 11.5 : 12, weight: .semibold))
                            .foregroundStyle(theme.inkPrimary)
                            .lineLimit(1)
                    }

                    Text("·")
                        .foregroundStyle(theme.inkMuted)
                        .lineLimit(1)

                    Text(LunarCalendarHelper.monthDayWeekdayFormatter.string(from: store.nowDate))
                        .font(.system(size: isCompact ? 11.5 : 12, weight: .medium))
                        .foregroundStyle(theme.inkPrimary)
                        .lineLimit(1)

                    if !isCompact {
                        Text("·")
                            .foregroundStyle(theme.inkMuted)
                            .lineLimit(1)

                        Text(LunarCalendarHelper.fullLunarMonthDay(for: store.nowDate))
                            .font(.system(size: 11.5, weight: .regular))
                            .foregroundStyle(theme.inkSecondary)
                            .lineLimit(1)
                    }
                }
                .padding(.horizontal, isCompact ? 10 : 13)
                .frame(height: isCompact ? 26 : 30)
                .background(Capsule(style: .circular).fill(theme.surface()))
                .overlay(
                    Capsule(style: .circular)
                        .inset(by: 0.75)
                        .stroke(
                            theme.style == .butterHatch ? theme.outline : theme.hairline,
                            lineWidth: theme.style == .butterHatch ? 1.15 : (theme.usesGlassPanels ? 0.65 : 1)
                        )
                )
                .padding(1.5)
                .fixedSize(horizontal: true, vertical: false)
                .padding(.trailing, isCompact ? 4 : 6)
            }
        }
    }

    // MARK: - 星期表头行
    private var weekdayHeader: some View {
        HStack(spacing: 0) {
            if store.showWeekNumbers {
                Button(action: {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                        store.showWeekNumbers.toggle()
                    }
                }) {
                    Text("周")
                        .font(.system(size: isCompact ? 11 : 11.5, weight: .semibold))
                        .foregroundStyle(theme.inkMuted)
                        .frame(width: isCompact ? 20 : 30)
                }
                .buttonStyle(.plain)
                .help("点击隐藏周数索引")
            }

            ForEach(weekdays.indices, id: \.self) { idx in
                let symbol = weekdays[idx]
                let isWeekend = idx >= 5
                Text(symbol)
                    .font(.system(size: isCompact ? 12 : 13, weight: .semibold))
                    .foregroundStyle(isWeekend ? (theme.style == .editorialPaper ? theme.accent : (theme.style == .butterHatch ? theme.inkPrimary : theme.inkSecondary)) : theme.inkSecondary)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    // MARK: - 日历主体 6 周网格
    private var calendarGridSection: some View {
        let weekRows = store.cachedMonthRows
        let leadWidth: CGFloat = store.showWeekNumbers ? (isCompact ? 20 : 30) : 0

        return GeometryReader { geo in
            let availableWidth = max(geo.size.width - leadWidth, 100)
            let colWidth = availableWidth / 7.0

            ZStack(alignment: .topLeading) {
                HStack(spacing: 0) {
                    Spacer()
                        .frame(width: leadWidth + colWidth * 5)

                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(theme.weekendBand)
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
                                    .font(theme.numberFont(size: isCompact ? 11 : 11.5, weight: .regular))
                                    .foregroundStyle(theme.inkMuted)
                                    .frame(width: leadWidth)
                            }

                            ForEach(row.days) { day in
                                let matchingEvents = store.countdowns.filter {
                                    Calendar.current.isDate($0.nextOccurrenceDate(from: store.nowDate), inSameDayAs: day.date)
                                }
                                let matchingTodos = store.todos.filter {
                                    $0.dueDate.map { Calendar.current.isDate($0, inSameDayAs: day.date) } ?? false
                                }
                                let matchingSchedules = systemEvents.isCalendarAuthorized
                                    ? systemEvents.schedules(on: day.date)
                                    : []
                                CalendarDayCellView(
                                    day: day,
                                    isCompact: isCompact,
                                    isSelected: Calendar.current.isDate(day.date, inSameDayAs: store.selectedDate),
                                    isPulsed: store.pulsedDate.map { Calendar.current.isDate(day.date, inSameDayAs: $0) } ?? false,
                                    isDarkMode: store.isDarkMode,
                                    matchingEvents: matchingEvents,
                                    matchingTodos: matchingTodos,
                                    matchingSchedules: matchingSchedules,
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
                                    onAddSchedule: {
                                        store.prepareAddSchedule(for: day.date)
                                    },
                                    onSelectSchedule: { item in
                                        store.editingScheduleDraft = CalendarScheduleDraft.fromItem(item)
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

    // MARK: - 底部状态栏
    private var footerBar: some View {
        HStack(spacing: isCompact ? 5 : 10) {
            // 深浅色切换按钮
            Button(action: {
                withAnimation(.easeInOut(duration: 0.25)) {
                    store.isDarkMode.toggle()
                }
            }) {
                Image(systemName: store.isDarkMode ? "sun.max.fill" : "moon.fill")
                    .font(.system(size: isCompact ? 10.5 : 12.5, weight: .semibold))
                    .foregroundStyle(theme.style == .butterHatch ? theme.inkPrimary : theme.inkSecondary)
                    .frame(width: isCompact ? 22 : 28, height: isCompact ? 22 : 28)
                    .background(
                        Circle().fill(theme.style == .butterHatch ? theme.surface() : theme.pillInactive)
                    )
                    .overlay(
                        Circle().strokeBorder(
                            theme.style == .butterHatch ? theme.outline : (theme.style == .basaltPeriod ? theme.outline : .clear),
                            lineWidth: theme.style == .butterHatch ? 1.3 : 0.8
                        )
                    )
            }
            .buttonStyle(.tactile)
            .help("切换浅色 / 深色外观（当前风格：\(store.appDesignStyle.displayName)）")

            // 选中日期的即时沙盒测算与快捷动作
            sandboxDistanceArea

            Spacer(minLength: 4)

            // 年度宏观进度状态胶囊
            HStack(spacing: isCompact ? AppThemeTokens.Spacing.xs : AppThemeTokens.Spacing.sm) {
                let year = Calendar.current.component(.year, from: store.nowDate)
                let pct = store.yearProgressRatio * 100

                Text(isCompact ? String(format: "已过%.0f%%", pct) : String(format: "%d年已过 %.1f%%", year, pct))
                    .font(.system(size: isCompact ? 9.5 : 11, weight: .medium))
                    .foregroundStyle(theme.inkSecondary)
                    .contentTransition(.numericText())
                    .lineLimit(1)

                let barW: CGFloat = isCompact ? 28 : 46
                let barH: CGFloat = isCompact ? 3.5 : 4.5
                let fillW = max(barW * store.yearProgressRatio, 3)

                ZStack(alignment: .leading) {
                    Capsule(style: .circular)
                        .fill(theme.pillInactive)
                        .frame(width: barW, height: barH)

                    Capsule(style: .circular)
                        .fill(theme.accent)
                        .frame(width: fillW, height: barH)

                    if theme.usesNowMarker {
                        NowMarkerDot(color: theme.accent, glowColor: theme.spotColor, size: isCompact ? 4.5 : 5)
                            .offset(x: min(max(fillW - 5, 0), barW - 8))
                    }
                }
                .padding(.trailing, theme.usesNowMarker ? 8 : 0)
            }
            .padding(.horizontal, isCompact ? 8 : 12)
            .padding(.vertical, isCompact ? 3.5 : 5)
            .background(Capsule(style: .circular).fill(theme.style == .butterHatch ? theme.sheetSurface : theme.canvas))
            .overlay(Capsule(style: .circular).inset(by: 0.5).stroke(theme.hairline, lineWidth: 0.8))
            .padding(1)
            .fixedSize(horizontal: true, vertical: false)
            .help(String(format: "%d年已过去 %.1f%%", Calendar.current.component(.year, from: store.nowDate), store.yearProgressRatio * 100))
        }
    }

    // MARK: - 沙盒测算与闭环动作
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
            HStack(spacing: isCompact ? 2.5 : 4) {
                Text(dateStr)
                    .font(.system(size: isCompact ? 10.5 : 12, weight: .semibold))
                    .foregroundStyle(theme.inkPrimary)

                Text("·")
                    .foregroundStyle(theme.inkMuted)

                Text(diffText)
                    .font(.system(size: isCompact ? 10.5 : 12, weight: .bold))
                    .foregroundStyle(theme.style == .butterHatch ? theme.positive : theme.accent)
                    .contentTransition(.numericText())
                    .animation(.snappy(duration: 0.2), value: diffText)

                if !isCompact {
                    Text(workdays == 0 && diff == 0 ? (Calendar.current.isDateInWeekend(target) ? "· 休息日" : "") : "(\(workdays)工作日)")
                        .font(.system(size: 11.5))
                        .foregroundStyle(theme.inkSecondary)
                }
            }
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)

            HStack(spacing: isCompact ? AppThemeTokens.Spacing.xs : AppThemeTokens.Spacing.sm) {
                let isPrimaryEditorial = theme.style == .editorialPaper
                Button(action: {
                    store.prepareAddCountdown(for: store.selectedDate)
                }) {
                    HStack(spacing: AppThemeTokens.Spacing.xs) {
                        Image(systemName: "plus")
                            .font(.system(size: isCompact ? 8 : 9.5, weight: .bold))
                        Text("倒数日")
                            .font(.system(size: isCompact ? 10 : 11.5, weight: .semibold))
                    }
                    .foregroundStyle(isPrimaryEditorial ? theme.onPrimaryButton : theme.inkPrimary)
                    .padding(.horizontal, isCompact ? AppThemeTokens.Spacing.sm : AppThemeTokens.Spacing.md)
                    .padding(.vertical, isCompact ? 4 : 5)
                    .background(Capsule().fill(isPrimaryEditorial ? theme.primaryButtonFill : (theme.usesGlassPanels ? theme.surface() : theme.surface())))
                    .capsuleBorder(
                        isPrimaryEditorial ? .clear : (theme.style == .butterHatch || theme.style == .basaltPeriod ? theme.outline : theme.hairline),
                        lineWidth: theme.style == .butterHatch ? 1.2 : 0.9
                    )
                    .padding(1)
                }
                .buttonStyle(.tactile)
                .help("将当前选中日期设为倒数日")

                Button(action: {
                    store.prepareAddTodo(for: store.selectedDate)
                }) {
                    HStack(spacing: AppThemeTokens.Spacing.xs) {
                        Image(systemName: "plus")
                            .font(.system(size: isCompact ? 8 : 9.5, weight: .bold))
                        Text("待办")
                            .font(.system(size: isCompact ? 10 : 11.5, weight: .medium))
                    }
                    .foregroundStyle(theme.inkPrimary)
                    .padding(.horizontal, isCompact ? AppThemeTokens.Spacing.sm : AppThemeTokens.Spacing.md)
                    .padding(.vertical, isCompact ? 4 : 5)
                    .background(Capsule().fill(theme.style == .butterHatch || theme.style == .basaltPeriod ? theme.surface() : theme.pillInactive))
                    .capsuleBorder(
                        theme.style == .butterHatch || theme.style == .basaltPeriod ? theme.outline : .clear,
                        lineWidth: theme.style == .butterHatch ? 1.2 : 0.9
                    )
                    .padding(1)
                }
                .buttonStyle(.tactile)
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
    var isDarkMode: Bool = false
    let onSelect: (Int, Int) -> Void

    @Environment(\.appTheme) private var theme
    @State private var selectedYear: Int
    @State private var selectedMonth: Int

    private let years = Array(2024...2030)
    private let months = Array(1...12)

    init(currentDate: Date, isDarkMode: Bool = false, onSelect: @escaping (Int, Int) -> Void) {
        self.currentDate = currentDate
        self.isDarkMode = isDarkMode
        self.onSelect = onSelect
        let cal = Calendar.current
        _selectedYear = State(initialValue: cal.component(.year, from: currentDate))
        _selectedMonth = State(initialValue: cal.component(.month, from: currentDate))
    }

    var body: some View {
        let accent = theme.accent
        VStack(spacing: 12) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(years, id: \.self) { y in
                        let isSel = selectedYear == y
                        Button(action: { selectedYear = y }) {
                            Text("\(y)年")
                                .font(.system(size: 12, weight: isSel ? .semibold : .medium))
                                .foregroundStyle(isSel ? theme.onAccent : theme.inkSecondary)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4.5)
                                .background(
                                    Capsule().fill(isSel ? accent : theme.pillInactive)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 2)
            }

            Rectangle()
                .fill(theme.hairline)
                .frame(height: 1)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                ForEach(months, id: \.self) { m in
                    let isSel = selectedMonth == m
                    Button(action: {
                        selectedMonth = m
                        onSelect(selectedYear, selectedMonth)
                    }) {
                        Text("\(m)月")
                            .font(theme.titleFont(size: 13, weight: isSel ? .bold : .medium))
                            .foregroundStyle(isSel ? theme.onAccent : theme.inkPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(isSel ? accent : theme.surface())
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(isSel ? accent : theme.hairline, lineWidth: 0.8)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(14)
        .frame(width: 256)
        .background(theme.canvas)
    }
}

// MARK: - 单个日历日期格子组件
struct CalendarDayCellView: View {
    let day: CalendarDayItem
    var isCompact: Bool = false
    let isSelected: Bool
    let isPulsed: Bool
    let isDarkMode: Bool
    let matchingEvents: [CountdownEvent]
    let matchingTodos: [TodoItem]
    let matchingSchedules: [CalendarScheduleItem]
    let onTap: () -> Void
    let onFocusEvent: (CountdownEvent) -> Void
    let onToggleTodo: (TodoItem) -> Void
    let onAddCountdown: () -> Void
    let onAddTodo: () -> Void
    let onAddSchedule: () -> Void
    let onSelectSchedule: (CalendarScheduleItem) -> Void
    let onQuickAddTodo: (String) -> Void

    @Environment(\.appTheme) private var theme
    @State private var isHovered: Bool = false
    @State private var isEventPreviewPresented: Bool = false

    private var accent: Color { theme.accent }
    private var successGreen: Color { theme.positive }

    var body: some View {
        let cellRadius = isCompact ? max(theme.dayCellRadius - 3, 6) : theme.dayCellRadius
        ZStack(alignment: .topTrailing) {
            // 数字与农历严格居中且不含第 3 行圆点，确保同行所有日期水平齐平
            VStack(spacing: isCompact ? 2 : 3) {
                Text("\(day.dayNumber)")
                    .font(theme.numberFont(size: isCompact ? 18 : 20, weight: (day.isToday || day.isCurrentMonth) ? .bold : .medium))
                    .foregroundStyle(numberForegroundColor)

                Group {
                    if let fest = day.festival {
                        let festBg: Color = {
                            if theme.style == .native { return theme.pillInactive }
                            if theme.style == .butterHatch {
                                return day.isToday ? Color(hex: "#222322").opacity(0.10) : theme.pillInactive
                            }
                            if theme.style == .basaltPeriod {
                                return theme.pillInactive
                            }
                            return day.isToday ? theme.holidayColor : theme.holidaySoft
                        }()
                        let festFg: Color = {
                            if theme.style == .native || theme.style == .basaltPeriod { return theme.inkPrimary }
                            if theme.style == .butterHatch { return day.isToday ? Color(hex: "#222322") : theme.inkPrimary }
                            return day.isToday ? theme.onAccent : theme.holidayColor
                        }()
                        Text(fest)
                            .font(.system(size: isCompact ? 9.5 : 10, weight: .semibold))
                            .foregroundStyle(festFg)
                            .padding(.horizontal, isCompact ? 4 : 5)
                            .padding(.vertical, 0.5)
                            .background(Capsule(style: .circular).fill(festBg))
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    } else if let solar = day.solarTerm {
                        let solarBg: Color = {
                            if theme.style == .butterHatch { return Color(hex: "#F8E098").opacity(isDarkMode ? 0.25 : 0.60) }
                            if theme.style == .native || theme.style == .basaltPeriod { return theme.pillInactive }
                            return day.isToday ? accent : theme.accentSoft
                        }()
                        let solarFg: Color = {
                            if theme.style == .butterHatch { return theme.inkPrimary }
                            if theme.style == .native || theme.style == .basaltPeriod { return theme.inkSecondary }
                            return day.isToday ? theme.onAccent : accent
                        }()
                        Text(solar)
                            .font(.system(size: isCompact ? 9.5 : 10, weight: .semibold))
                            .foregroundStyle(solarFg)
                            .padding(.horizontal, isCompact ? 4 : 5)
                            .padding(.vertical, 0.5)
                            .background(Capsule(style: .circular).fill(solarBg))
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    } else {
                        Text(day.lunarText)
                            .font(.system(size: isCompact ? 10 : 11, weight: day.isToday ? .semibold : .regular))
                            .foregroundStyle(lunarForegroundColor)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                }
                .frame(height: isCompact ? 14 : 15)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            .padding(.bottom, isCompact ? 6 : 8)

            // 底部事件/待办指示点改为 overlay 贴底悬浮，绝不顶高日期行基线
            let scheduleColors = SystemEventService.shared.isCalendarAuthorized
                ? SystemEventService.shared.scheduleDotColors(on: day.date)
                : []
            let hasSysFallback = scheduleColors.isEmpty && SystemEventService.shared.isCalendarSyncEnabled && SystemEventService.shared.hasEvents(on: day.date)
            if !day.eventColors.isEmpty || day.hasUnfinishedTodo || day.allTodosCompleted || !scheduleColors.isEmpty || hasSysFallback {
                HStack(spacing: 3) {
                    let dotSize: CGFloat = isCompact ? 4 : 4.5
                    ForEach(day.eventColors.prefix(2).indices, id: \.self) { idx in
                        Circle()
                            .fill(theme.eventDisplayColor(rawColor: Color(hex: day.eventColors[idx]), index: idx))
                            .frame(width: dotSize, height: dotSize)
                    }
                    ForEach(scheduleColors.indices, id: \.self) { idx in
                        Circle()
                            .fill(theme.usesMonochromeIcons ? theme.accent : Color(hex: scheduleColors[idx]))
                            .frame(width: dotSize, height: dotSize)
                    }
                    if hasSysFallback {
                        Circle()
                            .fill(theme.mutedPlum)
                            .frame(width: dotSize, height: dotSize)
                    }
                    if day.allTodosCompleted {
                        Circle()
                            .fill(successGreen)
                            .frame(width: dotSize, height: dotSize)
                    } else if day.hasUnfinishedTodo {
                        Circle()
                            .fill(theme.style == .butterHatch ? (day.isToday ? Color(hex: "#222322").opacity(0.65) : theme.inkPrimary.opacity(0.55)) : accent.opacity(0.68))
                            .frame(width: dotSize, height: dotSize)
                    }
                }
                .padding(.bottom, isCompact ? 4 : 6)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .contentShape(Rectangle())
                .onTapGesture {
                    isEventPreviewPresented = true
                }
            }

            // 4. 法定节假日「休 / 班」角标
            if let badge = day.holidayBadge {
                Text(badge.text)
                    .font(.system(size: isCompact ? 7 : 8, weight: .bold))
                    .foregroundStyle(badge.isRest ? theme.holidayColor : theme.inkSecondary)
                    .frame(width: isCompact ? 12 : 14, height: isCompact ? 11 : 13)
                    .background(
                        RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                            .fill(badge.isRest ? theme.holidaySoft : theme.pillInactive)
                    )
                    .padding([.top, .trailing], isCompact ? 4 : 6)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: cellRadius, style: .continuous)
                .fill(cellFillColor)
                .shadow(
                    color: (isSelected && !day.isToday && !theme.isFlatNoShadowCards) ? theme.shadowColor() : .clear,
                    radius: 4,
                    x: 0,
                    y: 1.5
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: cellRadius, style: .continuous)
                .strokeBorder(cellBorderColor, lineWidth: cellBorderWidth)
        )
        .scaleEffect(isPulsed ? 1.12 : (isHovered ? 1.03 : 1.0))
        .animation(.spring(response: 0.28, dampingFraction: 0.72), value: isPulsed)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture {
            if isSelected && (!matchingEvents.isEmpty || !matchingTodos.isEmpty || !matchingSchedules.isEmpty) {
                isEventPreviewPresented = true
            } else {
                onTap()
            }
        }
        .popover(isPresented: $isEventPreviewPresented, arrowEdge: .bottom) {
            DayEventQuickPreviewPopover(
                date: day.date,
                isDarkMode: isDarkMode,
                events: matchingEvents,
                todos: matchingTodos,
                schedules: matchingSchedules,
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
                onAddSchedule: {
                    isEventPreviewPresented = false
                    onAddSchedule()
                },
                onSelectSchedule: { item in
                    isEventPreviewPresented = false
                    onSelectSchedule(item)
                },
                onQuickAddTodo: onQuickAddTodo
            )
            .environment(\.appTheme, theme)
        }
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.15)) {
                isHovered = hovering
            }
        }
        .contextMenu {
            let hasSys = !matchingSchedules.isEmpty || (SystemEventService.shared.isCalendarSyncEnabled && SystemEventService.shared.hasEvents(on: day.date))
            if !matchingEvents.isEmpty || !matchingTodos.isEmpty || hasSys {
                Button("速览当日安排...") { isEventPreviewPresented = true }
                Divider()
            }
            Button("在此日期添加日程...") { onAddSchedule() }
            Button("在此日期添加倒数日...") { onAddCountdown() }
            Button("在此日期添加待办...") { onAddTodo() }
        }
    }

    private var cellBorderWidth: CGFloat {
        if day.isToday && theme.usesOutlineTodayBox { return 1.5 }
        if day.isToday || isSelected || isPulsed { return 1.2 }
        if isHovered { return 0.9 }
        return 0
    }

    private var cellFillColor: Color {
        if day.isToday {
            switch theme.style {
            case .butterHatch: return Color(hex: "#F8E098").opacity(isDarkMode ? 0.92 : 0.78)
            case .basaltPeriod: return .clear
            default: return theme.accentSoft
            }
        }
        if isPulsed {
            return accent.opacity(0.22)
        }
        if isSelected {
            return theme.surface()
        }
        if isHovered {
            return theme.surface(isHovered: true).opacity(0.85)
        }
        return .clear
    }

    private var cellBorderColor: Color {
        if day.isToday {
            switch theme.style {
            case .butterHatch: return isDarkMode ? Color(hex: "#F8E098") : theme.outline
            case .basaltPeriod: return theme.inkPrimary
            default: return accent
            }
        }
        if isPulsed {
            return accent
        }
        if isSelected {
            return theme.style == .basaltPeriod ? theme.inkPrimary : accent.opacity(0.70)
        }
        if isHovered {
            return theme.hairline
        }
        return .clear
    }

    private var numberForegroundColor: Color {
        if day.isToday {
            switch theme.style {
            case .butterHatch: return Color(hex: "#222322")
            case .basaltPeriod: return theme.inkPrimary
            default: return accent
            }
        }
        if !day.isCurrentMonth {
            return isDarkMode ? theme.inkSecondary.opacity(0.68) : theme.inkSecondary.opacity(0.56)
        }
        if day.isWeekend {
            return theme.inkPrimary.opacity(0.88)
        }
        return theme.inkPrimary
    }

    private var lunarForegroundColor: Color {
        if day.isToday {
            switch theme.style {
            case .butterHatch: return Color(hex: "#38332C")
            case .basaltPeriod: return theme.inkPrimary.opacity(0.80)
            default: return accent
            }
        }
        if !day.isCurrentMonth {
            return isDarkMode ? theme.inkSecondary.opacity(0.58) : theme.inkSecondary.opacity(0.48)
        }
        return theme.inkSecondary
    }
}

// MARK: - 点击日历圆点或日期时的当日事件速览气泡
struct DayEventQuickPreviewPopover: View {
    let date: Date
    var isDarkMode: Bool = false
    let events: [CountdownEvent]
    let todos: [TodoItem]
    let schedules: [CalendarScheduleItem]
    let onFocusEvent: (CountdownEvent) -> Void
    let onToggleTodo: (TodoItem) -> Void
    let onAddCountdown: () -> Void
    let onAddTodo: () -> Void
    let onAddSchedule: () -> Void
    let onSelectSchedule: (CalendarScheduleItem) -> Void
    let onQuickAddTodo: (String) -> Void

    @Environment(\.appTheme) private var theme
    @State private var quickTodoText: String = ""

    private var sysEvents: [String] {
        SystemEventService.shared.isCalendarSyncEnabled ? SystemEventService.shared.events(on: date) : []
    }

    var body: some View {
        let accent = theme.accent
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(LunarCalendarHelper.monthDayWeekdayFormatter.string(from: date))
                    .font(theme.titleFont(size: 14, weight: .semibold))
                    .foregroundStyle(theme.inkPrimary)
                Text(LunarCalendarHelper.fullLunarMonthDay(for: date))
                    .font(.system(size: 11))
                    .foregroundStyle(theme.inkSecondary)
                Spacer()
            }

            Rectangle()
                .fill(theme.hairline)
                .frame(height: 1)

            if events.isEmpty && todos.isEmpty && schedules.isEmpty && sysEvents.isEmpty {
                VStack(spacing: 8) {
                    Text("当天暂无日程、倒数日或待办")
                        .font(.system(size: 11.5))
                        .foregroundStyle(theme.inkSecondary)

                    HStack(spacing: 6) {
                        Button(action: onAddSchedule) {
                            HStack(spacing: 2.5) {
                                Image(systemName: "plus")
                                Text("日程")
                            }
                            .font(.system(size: 10.5, weight: .semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4.5)
                            .background(Capsule().fill(theme.style == .editorialPaper ? AppThemeTokens.Palette.slateOcean : theme.pillInactive))
                            .foregroundStyle(theme.style == .editorialPaper ? Color.white : theme.inkPrimary)
                        }
                        .buttonStyle(.plain)

                        Button(action: onAddCountdown) {
                            HStack(spacing: 2.5) {
                                Image(systemName: "plus")
                                Text("倒数日")
                            }
                            .font(.system(size: 10.5, weight: .semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4.5)
                            .background(Capsule().fill(theme.primaryButtonFill))
                            .foregroundStyle(theme.onPrimaryButton)
                        }
                        .buttonStyle(.plain)

                        Button(action: onAddTodo) {
                            HStack(spacing: 2.5) {
                                Image(systemName: "plus")
                                Text("待办")
                            }
                            .font(.system(size: 10.5, weight: .medium))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4.5)
                            .background(Capsule().fill(theme.pillInactive))
                            .foregroundStyle(theme.inkPrimary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
            } else {
                if !events.isEmpty {
                    Text("倒数日 · 纪念日")
                        .font(theme.eyebrowFont(size: 9.5, weight: .semibold))
                        .tracking(theme.style == .native ? 0 : 1.2)
                        .foregroundStyle(theme.inkSecondary)

                    ForEach(events) { evt in
                        HStack(spacing: 8) {
                            Image(systemName: evt.icon)
                                .font(.system(size: 12))
                                .foregroundStyle(theme.usesMonochromeIcons ? theme.accent : evt.swiftUIColor)
                                .frame(width: 16)

                            VStack(alignment: .leading, spacing: 1) {
                                Text(evt.title)
                                    .font(theme.titleFont(size: 12.5, weight: .medium))
                                    .foregroundStyle(theme.inkPrimary)
                                    .lineLimit(1)
                                Text(evt.subtitle)
                                    .font(.system(size: 10))
                                    .foregroundStyle(theme.inkSecondary)
                                    .lineLimit(1)
                            }

                            Spacer()

                            Button("聚焦") {
                                onFocusEvent(evt)
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(accent)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2.5)
                            .background(Capsule().fill(theme.accentSoft))
                        }
                        .padding(.vertical, 2)
                    }
                }

                if !todos.isEmpty {
                    if !events.isEmpty {
                        Rectangle().fill(theme.hairline).frame(height: 1)
                    }

                    HStack {
                        Text("待办清单")
                            .font(theme.eyebrowFont(size: 9.5, weight: .semibold))
                            .tracking(theme.style == .native ? 0 : 1.2)
                            .foregroundStyle(theme.inkSecondary)
                        Spacer()
                        let doneCount = todos.filter { $0.isCompleted }.count
                        Text("\(doneCount)/\(todos.count)")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(theme.inkSecondary)
                    }

                    ForEach(todos) { todo in
                        let isOverdue = todo.isOverdue()
                        HStack(spacing: AppThemeTokens.Spacing.sm) {
                            Button(action: { onToggleTodo(todo) }) {
                                EditorialAnimatedCheckmark(
                                    isChecked: todo.isCompleted,
                                    size: 14,
                                    isDark: isDarkMode,
                                    uncheckedColor: isOverdue ? theme.destructive : Color(hex: todo.priorityColorHex)
                                )
                            }
                            .buttonStyle(.tactile(scale: 0.9))

                            VStack(alignment: .leading, spacing: 1) {
                                Text(todo.title)
                                    .font(.system(size: 11.5, weight: .medium))
                                    .strikethrough(todo.isCompleted)
                                    .foregroundStyle(todo.isCompleted ? theme.inkSecondary : theme.inkPrimary)
                                    .lineLimit(1)

                                if todo.hasSpecificTime || isOverdue || todo.completedPomodoros > 0 {
                                    HStack(spacing: AppThemeTokens.Spacing.xs) {
                                        if todo.hasSpecificTime {
                                            Text(todo.formattedTimeString)
                                                .font(.system(size: 9.5, weight: .medium))
                                                .foregroundStyle(accent)
                                        }
                                        if isOverdue {
                                            Text("已逾期")
                                                .font(.system(size: 9.5, weight: .semibold))
                                                .foregroundStyle(theme.destructive)
                                        }
                                        if todo.completedPomodoros > 0 {
                                            HStack(spacing: 2) {
                                                Image(systemName: "timer")
                                                    .font(.system(size: 8.5, weight: .semibold))
                                                Text("×\(todo.completedPomodoros)")
                                            }
                                            .font(.system(size: 9.5, weight: .semibold))
                                            .foregroundStyle(accent)
                                        }
                                    }
                                }
                            }

                            Spacer()
                        }
                        .padding(.vertical, 2)
                    }
                }

                if !schedules.isEmpty {
                    if !events.isEmpty || !todos.isEmpty {
                        Rectangle().fill(theme.hairline).frame(height: 1)
                    }

                    HStack(spacing: 4) {
                        Image(systemName: "calendar")
                            .font(.system(size: 10))
                            .foregroundStyle(theme.inkSecondary)
                        Text("日程 (\(schedules.count))")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(theme.inkSecondary)
                        Spacer()
                        Button("+ 新建") {
                            onAddSchedule()
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(accent)
                    }

                    ForEach(schedules.prefix(4)) { item in
                        Button(action: { onSelectSchedule(item) }) {
                            HStack(spacing: 6) {
                                RoundedRectangle(cornerRadius: 1.5)
                                    .fill(theme.usesMonochromeIcons ? theme.accent : Color(hex: item.calendarColorHex))
                                    .frame(width: 3, height: 22)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(item.title)
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundStyle(theme.inkPrimary)
                                        .lineLimit(1)
                                    Text(item.subtitleLine(on: date))
                                        .font(.system(size: 9.5))
                                        .foregroundStyle(theme.inkSecondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                            }
                            .padding(.vertical, 1.5)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                } else if !sysEvents.isEmpty {
                    if !events.isEmpty || !todos.isEmpty {
                        Rectangle().fill(theme.hairline).frame(height: 1)
                    }

                    HStack(spacing: 4) {
                        Image(systemName: "calendar")
                            .font(.system(size: 10))
                            .foregroundStyle(theme.mutedPlum)
                        Text("系统日历日程 (\(sysEvents.count))")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(theme.mutedPlum)
                    }

                    ForEach(sysEvents.prefix(4), id: \.self) { title in
                        HStack(spacing: 6) {
                            Circle()
                                .fill(theme.mutedPlum)
                                .frame(width: 4.5, height: 4.5)
                            Text(title)
                                .font(.system(size: 11))
                                .foregroundStyle(theme.inkPrimary)
                                .lineLimit(1)
                            Spacer()
                        }
                        .padding(.vertical, 1.5)
                    }
                }
            }

            Rectangle()
                .fill(theme.hairline)
                .frame(height: 1)

            // 内联快速新增当日待办
            HStack(spacing: 6) {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(accent)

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
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(theme.surface())
            )
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(theme.hairline, lineWidth: 0.8)
            )
        }
        .padding(AppThemeTokens.Spacing.lg)
        .frame(width: 266)
        .background(theme.canvas)
    }
}
