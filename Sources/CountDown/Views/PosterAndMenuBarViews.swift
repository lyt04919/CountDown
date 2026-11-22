import SwiftUI
import AppKit

// MARK: - 视觉分享海报生成工坊（以海报为绝对主角的居中画廊展示）
struct PosterStudioSheet: View {
    let event: CountdownEvent
    let referenceDate: Date
    let onClose: () -> Void

    enum PosterTemplate: String, CaseIterable, Identifiable {
        case auroraGlass = "极光毛玻璃"
        case swissGrid = "瑞士网格"
        case darkMinimal = "暗夜极客"
        case tearOffCalendar = "日历撕页"
        case polaroid = "拍立得"

        var id: String { rawValue }

        var indicatorColor: Color {
            switch self {
            case .auroraGlass: return Color(hex: "#38BDF8")
            case .swissGrid: return Color(hex: "#EF4444")
            case .darkMinimal: return Color(hex: "#818CF8")
            case .tearOffCalendar: return Color(hex: "#DC2626")
            case .polaroid: return Color(hex: "#F59E0B")
            }
        }
    }

    @State private var selectedTemplate: PosterTemplate = .auroraGlass
    @State private var customQuote: String = "每一个值得期待的日子，都让当下的努力更有意义。"
    @State private var copiedToast: Bool = false

    var body: some View {
        VStack(spacing: 9) {
            // 1. 顶部标题栏（轻量无干扰）
            HStack(alignment: .center) {
                HStack(spacing: 6) {
                    Image(systemName: "photo.artframe")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Color(hex: "#2563EB"))
                    Text("分享海报")
                        .font(.system(size: 13, weight: .bold))
                    Text("·")
                        .foregroundStyle(.secondary)
                    Text(event.title)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer()

                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 22, height: 22)
                        .background(
                            Circle().fill(Color.primary.opacity(0.06))
                        )
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.cancelAction)
            }

            // 2. 风格切换胶囊栏（统一横排居中，全名展示无截断）
            HStack(spacing: 4) {
                ForEach(PosterTemplate.allCases) { tpl in
                    Button(action: {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                            selectedTemplate = tpl
                        }
                    }) {
                        HStack(spacing: 4) {
                            Circle()
                                .fill(tpl.indicatorColor)
                                .frame(width: 6, height: 6)
                            Text(tpl.rawValue)
                                .font(.system(size: 11, weight: selectedTemplate == tpl ? .bold : .medium))
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4.5)
                        .background(
                            selectedTemplate == tpl
                                ? Capsule().fill(Color(hex: "#2563EB"))
                                : Capsule().fill(Color.primary.opacity(0.04))
                        )
                        .foregroundStyle(selectedTemplate == tpl ? Color.white : Color.primary.opacity(0.75))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(3)
            .background(
                Capsule().fill(Color.primary.opacity(0.03))
            )
            .overlay(
                Capsule().strokeBorder(Color.primary.opacity(0.06), lineWidth: 0.8)
            )

            // 3. 视觉绝对主角：海报居中展示画布
            posterCanvasView
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .shadow(color: .black.opacity(0.12), radius: 14, x: 0, y: 6)
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                )

            // 4. 底部微型控制台（寄语修改 + 复制 / 导出操作）
            HStack(spacing: 8) {
                HStack(spacing: 4) {
                    Image(systemName: "quote.opening")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                    TextField("输入海报金句寄语...", text: $customQuote)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11))
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 5.5)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(Color.primary.opacity(0.04))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.8)
                )

                // 导出 PNG
                Button(action: savePosterAsPNG) {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.down.to.line")
                            .font(.system(size: 10.5))
                        Text("导出 PNG")
                            .font(.system(size: 11, weight: .medium))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5.5)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(Color.primary.opacity(0.06))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.8)
                    )
                    .foregroundStyle(.primary)
                }
                .buttonStyle(.plain)

                // 复制高清海报 (⌘C)
                Button(action: copyPosterToPasteboard) {
                    HStack(spacing: 4) {
                        Image(systemName: copiedToast ? "checkmark" : "doc.on.doc.fill")
                            .font(.system(size: 10.5))
                        Text(copiedToast ? "已复制!" : "复制海报 (⌘C)")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5.5)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(copiedToast ? Color(hex: "#10B981") : Color(hex: "#2563EB"))
                    )
                    .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
                .keyboardShortcut("c", modifiers: [.command])
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .frame(width: 440, height: 405)
    }

    // MARK: - 海报渲染视图（支持 5 款多元模板设计）
    private var posterCanvasView: some View {
        let isAnniv = event.isElapsedAnniversary(from: referenceDate)
        let diff = isAnniv ? event.elapsedAnniversaryDays(from: referenceDate) : abs(event.daysDifference(from: referenceDate))
        let workdays = abs(event.workingDaysDifference(from: referenceDate))
        let themeColor = event.swiftUIColor

        return ZStack {
            // 背景层
            switch selectedTemplate {
            case .auroraGlass:
                LinearGradient(
                    colors: [Color(hex: "#DCE8FF"), Color(hex: "#F5F8FF"), Color(hex: "#FCE5D8")],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            case .swissGrid:
                Color.white
            case .darkMinimal:
                LinearGradient(
                    colors: [Color(hex: "#0F172A"), Color(hex: "#1E1B4B")],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            case .tearOffCalendar:
                Color(hex: "#FAF9F5")
            case .polaroid:
                Color(hex: "#F5F2EB")
            }

            // 内容层
            switch selectedTemplate {
            case .tearOffCalendar:
                tearOffCalendarContent(diff: diff, workdays: workdays, isPast: isAnniv, themeColor: themeColor)
            case .polaroid:
                polaroidContent(diff: diff, workdays: workdays, isPast: isAnniv, themeColor: themeColor)
            case .swissGrid:
                swissGridContent(diff: diff, workdays: workdays, isPast: isAnniv, themeColor: themeColor)
            default:
                defaultPosterContent(diff: diff, workdays: workdays, isPast: isAnniv, themeColor: themeColor)
            }
        }
        .frame(width: 260, height: 280)
    }

    private var posterPrefixLabel: String {
        if event.isElapsedAnniversary(from: referenceDate) {
            return event.includesToday ? "第" : "已"
        }
        return "还有"
    }

    private var posterSubtitleLine: String {
        if event.isElapsedAnniversary(from: referenceDate) {
            let base = event.displaySubtitle(from: referenceDate)
            if let badge = event.milestoneBadgeText(from: referenceDate) {
                return "\(base)  ·  \(badge)"
            }
            return base
        }
        let workdays = abs(event.workingDaysDifference(from: referenceDate))
        return "\(event.subtitle)  ·  有效工作日 \(workdays) 天"
    }

    // 默认（极光 / 暗夜）模版布局
    private func defaultPosterContent(diff: Int, workdays: Int, isPast: Bool, themeColor: Color) -> some View {
        VStack(spacing: 8) {
            HStack {
                Text("COUNTDOWN · 时间印记")
                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                    .tracking(1.0)
                    .foregroundStyle(selectedTemplate == .darkMinimal ? .white.opacity(0.6) : .secondary)
                Spacer()
                Image(systemName: event.icon)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(themeColor)
            }

            Divider()
                .overlay(selectedTemplate == .darkMinimal ? Color.white.opacity(0.15) : Color.black.opacity(0.08))

            Spacer(minLength: 2)

            Text(event.title)
                .font(.system(size: 18, weight: .heavy, design: .rounded))
                .foregroundStyle(selectedTemplate == .darkMinimal ? .white : Color(hex: "#1E2430"))
                .lineLimit(1)

            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(posterPrefixLabel)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(selectedTemplate == .darkMinimal ? .white.opacity(0.7) : .secondary)

                Text("\(abs(diff))")
                    .font(.system(size: 52, weight: .heavy, design: .rounded))
                    .foregroundStyle(themeColor)

                Text("天")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(selectedTemplate == .darkMinimal ? .white.opacity(0.8) : .secondary)
            }

            Text(posterSubtitleLine)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(selectedTemplate == .darkMinimal ? .white.opacity(0.65) : .secondary)
                .lineLimit(1)

            Spacer(minLength: 4)

            Text("“\(customQuote)”")
                .font(.system(size: 10, weight: .regular))
                .italic()
                .multilineTextAlignment(.center)
                .foregroundStyle(selectedTemplate == .darkMinimal ? .white.opacity(0.6) : .secondary)
                .lineLimit(2)
        }
        .padding(18)
    }

    // 瑞士国际主义网格风格模版
    private func swissGridContent(diff: Int, workdays: Int, isPast: Bool, themeColor: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("HELVETICA GRID / COUNTDOWN")
                    .font(.system(size: 8, weight: .heavy, design: .monospaced))
                    .tracking(1.0)
                    .foregroundStyle(.secondary)
                Spacer()
                Text("NO. \(abs(diff))")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundStyle(themeColor)
            }

            Rectangle()
                .fill(Color.primary.opacity(0.12))
                .frame(height: 1.5)

            Spacer(minLength: 2)

            Text(event.title.uppercased())
                .font(.system(size: 18, weight: .heavy, design: .default))
                .foregroundStyle(Color(hex: "#0F172A"))
                .lineLimit(2)

            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text("\(abs(diff))")
                    .font(.system(size: 50, weight: .heavy, design: .default))
                    .foregroundStyle(themeColor)
                VStack(alignment: .leading, spacing: 2) {
                    Text(isPast ? "DAYS ELAPSED" : "DAYS LEFT")
                        .font(.system(size: 9.5, weight: .heavy))
                        .foregroundStyle(.secondary)
                    if isPast, let badge = event.milestoneBadgeText(from: referenceDate) {
                        Text(badge)
                            .font(.system(size: 8.5, weight: .bold))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    } else {
                        Text("WORKDAYS: \(workdays)")
                            .font(.system(size: 8.5, weight: .bold))
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Spacer(minLength: 2)

            Rectangle()
                .fill(Color.primary.opacity(0.12))
                .frame(height: 1.5)

            HStack {
                Text("“\(customQuote)”")
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                Spacer()
                Image(systemName: event.icon)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(themeColor)
            }
        }
        .padding(18)
    }

    // 复古撕页日历风格模版
    private func tearOffCalendarContent(diff: Int, workdays: Int, isPast: Bool, themeColor: Color) -> some View {
        VStack(spacing: 0) {
            // 顶部红色撕页夹头与虚线穿孔
            VStack(spacing: 3) {
                HStack {
                    Text("COUNTDOWN · 撕页日历")
                        .font(.system(size: 9.5, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                    Spacer()
                    Text(LunarCalendarHelper.monthDayWeekdayFormatter.string(from: referenceDate))
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundStyle(.white.opacity(0.9))
                }
                .padding(.horizontal, 14)
                .padding(.top, 9)
                .padding(.bottom, 3)

                // 虚线撕页齿
                HStack(spacing: 5) {
                    ForEach(0..<15) { _ in
                        Circle()
                            .fill(Color(hex: "#FAF9F5"))
                            .frame(width: 5, height: 5)
                    }
                }
                .offset(y: 2.5)
            }
            .background(Color(hex: "#DC2626"))

            // 白底日历内容页
            VStack(spacing: 6) {
                Spacer(minLength: 2)

                Text(event.title)
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(Color(hex: "#1F2937"))
                    .lineLimit(1)

                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(isPast ? posterPrefixLabel : "还剩")
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundStyle(.secondary)

                    Text("\(abs(diff))")
                        .font(.system(size: 46, weight: .heavy, design: .rounded))
                        .foregroundStyle(Color(hex: "#DC2626"))

                    Text("天")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.secondary)
                }

                Text(posterSubtitleLine)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)

                Divider()
                    .padding(.horizontal, 16)

                HStack(spacing: 8) {
                    Text("【宜】 专注当下")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(Color(hex: "#DC2626"))
                    Text("【忌】 拖延踟蹰")
                        .font(.system(size: 9.5))
                        .foregroundStyle(.secondary)
                }

                Text("“\(customQuote)”")
                    .font(.system(size: 9, weight: .regular))
                    .italic()
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 12)
                    .lineLimit(2)

                Spacer(minLength: 2)
            }
            .padding(.vertical, 5)
        }
    }

    // 拍立得相纸卡片风格模版
    private func polaroidContent(diff: Int, workdays: Int, isPast: Bool, themeColor: Color) -> some View {
        VStack(spacing: 6) {
            // 拍立得相框中心方块
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [themeColor.opacity(0.18), themeColor.opacity(0.06)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )

                VStack(spacing: 4) {
                    Image(systemName: event.icon)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(themeColor)

                    HStack(alignment: .firstTextBaseline, spacing: 3) {
                        Text(isPast ? posterPrefixLabel : "距今")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(.secondary)
                        Text("\(abs(diff))")
                            .font(.system(size: 38, weight: .heavy, design: .rounded))
                            .foregroundStyle(themeColor)
                        Text("天")
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundStyle(.secondary)
                    }

                    Text(event.title)
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundStyle(Color(hex: "#1E293B"))
                        .lineLimit(1)
                }
            }
            .frame(height: 145)
            .padding(.horizontal, 12)
            .padding(.top, 12)

            Spacer(minLength: 2)

            // 拍立得手写签名底留白
            VStack(spacing: 2) {
                Text(posterSubtitleLine)
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)

                Text("“\(customQuote)”")
                    .font(.system(size: 9.5, weight: .medium, design: .serif))
                    .italic()
                    .foregroundStyle(Color(hex: "#334155"))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .padding(.horizontal, 12)
            }
            .padding(.bottom, 8)
        }
    }

    @MainActor
    private func renderNSImage() -> NSImage? {
        let renderer = ImageRenderer(content: posterCanvasView)
        renderer.scale = 4.0 // 4x 超清输出，导出尺寸为 980 x 1260
        return renderer.nsImage
    }

    @MainActor
    private func copyPosterToPasteboard() {
        guard let image = renderNSImage() else { return }
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.writeObjects([image])
        withAnimation {
            copiedToast = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            withAnimation {
                copiedToast = false
            }
        }
    }

    @MainActor
    private func savePosterAsPNG() {
        guard let image = renderNSImage(),
              let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff),
              let pngData = rep.representation(using: .png, properties: [:]) else { return }

        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = "CountDown-\(event.title).png"
        if panel.runModal() == .OK, let url = panel.url {
            try? pngData.write(to: url)
        }
    }
}

// MARK: - 菜单栏常驻浮窗专属：紧凑型微型月历卡片
struct MenuBarMiniCalendarView: View {
    @ObservedObject var store: WorkbenchStore
    private let weekdays = ["一", "二", "三", "四", "五", "六", "日"]

    var body: some View {
        VStack(spacing: 6) {
            // 月份切换栏：< 2026年11月 > + [今天]
            HStack {
                HStack(spacing: 3) {
                    Button(action: { store.changeMonth(by: -1) }) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundStyle(.secondary)
                            .frame(width: 18, height: 18)
                    }
                    .buttonStyle(.plain)
                    .help("上个月")

                    Text(monthYearTitle(for: store.displayedMonthDate))
                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                        .foregroundStyle(.primary)

                    Button(action: { store.changeMonth(by: 1) }) {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundStyle(.secondary)
                            .frame(width: 18, height: 18)
                    }
                    .buttonStyle(.plain)
                    .help("下个月")
                }

                Spacer()

                Button("今天") {
                    store.jumpToToday()
                }
                .buttonStyle(.plain)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(Color(hex: "#2563EB"))
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Capsule().fill(Color(hex: "#2563EB").opacity(0.12)))
            }

            // 星期表头
            HStack(spacing: 0) {
                ForEach(0..<7, id: \.self) { idx in
                    Text(weekdays[idx])
                        .font(.system(size: 9.5, weight: .medium))
                        .foregroundStyle(idx >= 5 ? Color(hex: "#2563EB").opacity(0.85) : .secondary)
                        .frame(maxWidth: .infinity)
                }
            }

            // 紧凑日历网格
            VStack(spacing: 2) {
                ForEach(store.cachedMonthRows) { week in
                    HStack(spacing: 0) {
                        ForEach(week.days) { day in
                            miniDayCell(day: day)
                        }
                    }
                }
            }
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.primary.opacity(store.isDarkMode ? 0.08 : 0.035))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.06), lineWidth: 0.8)
        )
    }

    private func miniDayCell(day: CalendarDayItem) -> some View {
        let isSelected = Calendar.current.isDate(day.date, inSameDayAs: store.selectedDate)
        return Button(action: {
            store.selectedDate = day.date
        }) {
            VStack(spacing: 1) {
                Text("\(day.dayNumber)")
                    .font(.system(size: 10.5, weight: day.isToday || isSelected ? .bold : .medium, design: .rounded))
                    .foregroundStyle(
                        isSelected ? Color.white :
                        day.isToday ? Color(hex: "#2563EB") :
                        day.isCurrentMonth ? (day.isWeekend ? Color(hex: "#2563EB").opacity(0.9) : .primary) :
                        .secondary.opacity(0.35)
                    )

                if !day.eventColors.isEmpty {
                    Circle()
                        .fill(isSelected ? Color.white : Color(hex: day.eventColors.first ?? "#2563EB"))
                        .frame(width: 3, height: 3)
                } else if day.solarTerm != nil || day.festival != nil {
                    Circle()
                        .fill(isSelected ? Color.white : Color(hex: "#2563EB").opacity(0.65))
                        .frame(width: 2.5, height: 2.5)
                } else {
                    Spacer().frame(height: 3)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 22)
            .background(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(isSelected ? Color(hex: "#2563EB") : (day.isToday ? Color(hex: "#2563EB").opacity(0.12) : Color.clear))
            )
        }
        .buttonStyle(.plain)
    }

    private func monthYearTitle(for date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy年M月"
        return f.string(from: date)
    }
}

// MARK: - 电脑屏幕顶部菜单栏常驻快捷浮窗 (MenuBarExtra Popover - 增强交互版)
struct MenuBarPopoverView: View {
    @ObservedObject var store: WorkbenchStore
    @Environment(\.openWindow) private var openWindow

    @State private var quickTodoInput: String = ""

    var body: some View {
        VStack(spacing: 0) {
            // 顶部统一快捷操作条：[🗓️ 倒数日历 | ⏱️ 专注计时] + [🖥️ 打开主日历]
            popoverHeader

            Divider()
                .overlay(Color.primary.opacity(0.08))

            // 浮窗主视区切换
            Group {
                if store.menuBarTab == .focus {
                    menuBarFocusTimerView
                } else {
                    menuBarOverviewView
                }
            }
        }
        .frame(width: 320, height: 440)
        .preferredColorScheme(store.isDarkMode ? .dark : .light)
        .onAppear {
            if store.isFocusRunning {
                store.menuBarTab = .focus
            }
        }
    }

    private var popoverHeader: some View {
        HStack(spacing: 8) {
            // 模式切换胶囊
            HStack(spacing: 3) {
                tabButton(
                    title: "倒数日历",
                    systemImage: "calendar",
                    isSelected: store.menuBarTab == .overview
                ) {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                        store.menuBarTab = .overview
                    }
                }

                tabButton(
                    title: "专注计时",
                    systemImage: "timer",
                    isSelected: store.menuBarTab == .focus
                ) {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                        store.menuBarTab = .focus
                    }
                }
            }
            .padding(3)
            .background(Capsule().fill(Color.primary.opacity(store.isDarkMode ? 0.08 : 0.05)))
            .overlay(Capsule().strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.8))

            Spacer()

            // 唤醒主日历双栏工作台大窗口
            Button(action: {
                openWindow(id: "main-window")
                NSApp.activate(ignoringOtherApps: true)
                for window in NSApp.windows where window.canBecomeMain {
                    window.makeKeyAndOrderFront(nil)
                }
            }) {
                HStack(spacing: 3.5) {
                    Image(systemName: "macwindow")
                        .font(.system(size: 10, weight: .bold))
                    Text("打开主日历")
                        .font(.system(size: 10.5, weight: .semibold))
                }
                .foregroundStyle(Color(hex: "#2563EB"))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Capsule().fill(Color(hex: "#2563EB").opacity(0.12)))
                .overlay(Capsule().strokeBorder(Color(hex: "#2563EB").opacity(0.25), lineWidth: 0.8))
            }
            .buttonStyle(.plain)
            .help("在屏幕中央唤出完整双栏日历工作台")
        }
        .padding(.horizontal, 12)
        .padding(.top, 10)
        .padding(.bottom, 8)
    }

    private func tabButton(title: String, systemImage: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 3.5) {
                Image(systemName: systemImage)
                    .font(.system(size: 9.5, weight: .bold))
                Text(title)
                    .font(.system(size: 11, weight: isSelected ? .bold : .medium))
            }
            .foregroundStyle(isSelected ? (store.isDarkMode ? Color.white : Color(hex: "#1E293B")) : .secondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                Capsule()
                    .fill(isSelected
                          ? (store.isDarkMode ? Color.white.opacity(0.18) : Color.white)
                          : Color.clear
                    )
                    .shadow(color: isSelected ? Color.black.opacity(store.isDarkMode ? 0.25 : 0.08) : Color.clear, radius: 2.5, x: 0, y: 1)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - 菜单栏小组件专用：专注番茄钟完整面板 (完全呈现第二页面核心视图)
    private var menuBarFocusTimerView: some View {
        FocusTimerPanelView(
            store: store,
            showZenModeButton: true,
            showOverviewSwitch: false
        )
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    // MARK: - 倒数日与待办总览页面（含紧凑微型日历）
    private var menuBarOverviewView: some View {
        VStack(spacing: 0) {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 10) {
                    // 1. 顶部公农历今天提示
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(LunarCalendarHelper.fullLunarMonthDay(for: store.nowDate))
                                .font(.system(size: 13, weight: .bold))
                            Text(formattedToday(store.nowDate))
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }

                    // 2. 紧凑型微型月历网格 (在菜单栏直观浏览日历并点选日期)
                    MenuBarMiniCalendarView(store: store)

                    // 2. 焦点首选倒数日高亮卡片 (含进度与自由切换首选)
                    if let primary = store.primaryMenuBarEvent {
                        let diff = primary.daysDifference(from: store.nowDate)
                        let isElapsed = primary.isElapsedAnniversary(from: store.nowDate)
                        let elapsedDays = primary.elapsedAnniversaryDays(from: store.nowDate)
                        VStack(spacing: 8) {
                            HStack(spacing: 8) {
                                Image(systemName: primary.icon)
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(primary.swiftUIColor)
                                    .frame(width: 24, height: 24)
                                    .background(
                                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                                            .fill(primary.swiftUIColor.opacity(0.14))
                                    )

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(primary.title)
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                    Text(isElapsed ? (primary.milestoneBadgeText(from: store.nowDate) ?? primary.displaySubtitle(from: store.nowDate)) : primary.displaySubtitle(from: store.nowDate))
                                        .font(.system(size: 10.5))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }

                                Spacer()

                                VStack(alignment: .trailing, spacing: 2) {
                                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                                        if isElapsed {
                                            Text(primary.includesToday ? "第" : "已")
                                                .font(.system(size: 10.5, weight: .bold))
                                                .foregroundStyle(.secondary)
                                            Text("\(elapsedDays)")
                                                .font(.system(size: 20, weight: .heavy, design: .rounded))
                                                .foregroundStyle(primary.swiftUIColor)
                                            Text("天")
                                                .font(.system(size: 10.5, weight: .bold))
                                                .foregroundStyle(.secondary)
                                        } else {
                                            Text("\(abs(diff))")
                                                .font(.system(size: 20, weight: .heavy, design: .rounded))
                                                .foregroundStyle(primary.swiftUIColor)
                                            Text(diff >= 0 ? "天后" : "天前")
                                                .font(.system(size: 10.5, weight: .bold))
                                                .foregroundStyle(.secondary)
                                        }
                                    }

                                    // 切换常驻菜单栏首选倒数日
                                    Menu {
                                        ForEach(store.countdowns) { evt in
                                            Button(action: {
                                                store.setPrimaryMenuBarEvent(evt)
                                            }) {
                                                HStack {
                                                    Label(evt.title, systemImage: evt.icon)
                                                    if store.primaryMenuBarEvent?.id == evt.id {
                                                        Image(systemName: "checkmark")
                                                    }
                                                }
                                            }
                                        }
                                    } label: {
                                        HStack(spacing: 2) {
                                            Text("切换")
                                                .font(.system(size: 9.5, weight: .semibold))
                                            Image(systemName: "chevron.up.chevron.down")
                                                .font(.system(size: 7, weight: .bold))
                                        }
                                        .foregroundStyle(.secondary)
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 2)
                                        .background(Capsule().fill(Color.primary.opacity(0.06)))
                                    }
                                    .menuStyle(.borderlessButton)
                                    .fixedSize()
                                }
                            }

                            // 进度条微视图
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule()
                                        .fill(Color.primary.opacity(0.08))
                                        .frame(height: 4)
                                    Capsule()
                                        .fill(primary.swiftUIColor)
                                        .frame(width: max(geo.size.width * primary.progress(at: store.nowDate), 6), height: 4)
                                }
                            }
                            .frame(height: 4)
                        }
                        .padding(10)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(Color.primary.opacity(0.04))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                        )
                    }

                    Divider()

                    // 3. 今日待办快捷速查与即时勾选
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("今日待办")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(.secondary)
                            Spacer()
                            let todayTodos = store.todos.filter { Calendar.current.isDateInToday($0.scheduledDate) }
                            let completedCount = todayTodos.filter { $0.isCompleted }.count
                            if !todayTodos.isEmpty {
                                Text("\(completedCount)/\(todayTodos.count)")
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .foregroundStyle(.secondary)
                            }
                        }

                        let todayList = store.todos.filter { Calendar.current.isDateInToday($0.scheduledDate) }
                        if todayList.isEmpty {
                            Text("今天没有未结待办，轻装前行")
                                .font(.system(size: 11))
                                .foregroundStyle(.tertiary)
                                .padding(.vertical, 2)
                        } else {
                            ForEach(todayList.prefix(3)) { todo in
                                HStack(spacing: 8) {
                                    Button(action: {
                                        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                                            store.toggleTodo(todo)
                                        }
                                    }) {
                                        Image(systemName: todo.isCompleted ? "checkmark.circle.fill" : "circle")
                                            .font(.system(size: 13))
                                            .foregroundStyle(todo.isCompleted ? Color(hex: "#10B981") : .secondary)
                                    }
                                    .buttonStyle(.plain)

                                    Text(todo.title)
                                        .font(.system(size: 12))
                                        .strikethrough(todo.isCompleted)
                                        .foregroundStyle(todo.isCompleted ? .secondary : .primary)
                                        .lineLimit(1)

                                    Spacer()
                                }
                                .padding(.vertical, 2)
                            }
                        }

                        // 极简快速录入输入框
                        HStack(spacing: 6) {
                            Image(systemName: "plus.circle")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)

                            TextField("回车快速添加待办...", text: $quickTodoInput)
                                .textFieldStyle(.plain)
                                .font(.system(size: 11.5))
                                .onSubmit {
                                    let text = quickTodoInput.trimmingCharacters(in: .whitespacesAndNewlines)
                                    if !text.isEmpty {
                                        store.addTodo(title: text, priority: .normal)
                                        quickTodoInput = ""
                                    }
                                }
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4.5)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(Color.primary.opacity(0.04))
                        )
                    }

                    Divider()

                    // 4. 近期倒数日快捷列表
                    Text("近期倒数日")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.secondary)

                    ForEach(store.filteredCountdowns.prefix(3)) { item in
                        let diff = item.daysDifference(from: store.nowDate)
                        Button(action: {
                            openWindow(id: "main-window")
                            NSApp.activate(ignoringOtherApps: true)
                            store.focusAndPulse(on: item)
                            withAnimation(.spring(response: 0.32, dampingFraction: 0.85)) {
                                store.selectedDetailEventId = item.id
                            }
                        }) {
                            HStack(spacing: 10) {
                                Image(systemName: item.icon)
                                    .foregroundStyle(item.swiftUIColor)
                                    .frame(width: 18)

                                VStack(alignment: .leading, spacing: 1) {
                                    Text(item.title)
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(.primary)
                                    Text(item.isElapsedAnniversary(from: store.nowDate) ? (item.milestoneBadgeText(from: store.nowDate) ?? item.displaySubtitle(from: store.nowDate)) : item.displaySubtitle(from: store.nowDate))
                                        .font(.system(size: 10))
                                        .foregroundStyle(.secondary)
                                }

                                Spacer()

                                if item.isElapsedAnniversary(from: store.nowDate) {
                                    Text("\(item.includesToday ? "第" : "已") \(item.elapsedAnniversaryDays(from: store.nowDate)) 天")
                                        .font(.system(size: 12, weight: .bold, design: .rounded))
                                        .foregroundStyle(item.swiftUIColor)
                                } else {
                                    Text(diff >= 0 ? "\(diff) 天后" : "\(abs(diff)) 天前")
                                        .font(.system(size: 12, weight: .bold, design: .rounded))
                                        .foregroundStyle(item.swiftUIColor)
                                }
                            }
                            .padding(.vertical, 3)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(16)
            }

            Divider()

            // 5. 底部固定操作区：一键激活/唤醒主窗口 + 退出
            HStack {
                Button("打开主日历窗口") {
                    MainWindowManager.shared.show(store: store)
                }
                .buttonStyle(.plain)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Color(hex: "#2563EB"))

                Spacer()

                Button("退出") {
                    NSApplication.shared.terminate(nil)
                }
                .buttonStyle(.plain)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
    }

    private func formattedToday(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy年M月d日 EEEE"
        return f.string(from: date)
    }
}
