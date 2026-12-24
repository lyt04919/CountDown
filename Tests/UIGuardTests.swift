import AppKit
import Foundation
import SwiftUI

func fail(_ message: String, file: String = #file, line: Int = #line) -> Never {
    fputs("❌ FAIL (\(file):\(line)): \(message)\n", stderr)
    exit(1)
}

func assertTrue(_ condition: Bool, _ message: String, file: String = #file, line: Int = #line) {
    if !condition { fail(message, file: file, line: line) }
}

struct RGBA {
    let r: Double
    let g: Double
    let b: Double
    let a: Double
}

func toRGBA(_ color: Color) -> RGBA {
    guard let ns = NSColor(color).usingColorSpace(.sRGB) else {
        return RGBA(r: 0, g: 0, b: 0, a: 1)
    }
    var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
    ns.getRed(&r, green: &g, blue: &b, alpha: &a)
    return RGBA(r: Double(r), g: Double(g), b: Double(b), a: Double(a))
}

func composite(_ fg: RGBA, over bg: RGBA) -> RGBA {
    let a = fg.a
    return RGBA(
        r: fg.r * a + bg.r * (1.0 - a),
        g: fg.g * a + bg.g * (1.0 - a),
        b: fg.b * a + bg.b * (1.0 - a),
        a: 1.0
    )
}

func relativeLuminance(_ c: RGBA) -> Double {
    func linearize(_ v: Double) -> Double {
        v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
    }
    return 0.2126 * linearize(c.r) + 0.7152 * linearize(c.g) + 0.0722 * linearize(c.b)
}

func contrastRatio(_ c1: RGBA, _ c2: RGBA) -> Double {
    let l1 = relativeLuminance(c1)
    let l2 = relativeLuminance(c2)
    return (max(l1, l2) + 0.05) / (min(l1, l2) + 0.05)
}

func collectSwiftFiles(in dirURL: URL) -> [URL] {
    let fm = FileManager.default
    guard let enumerator = fm.enumerator(
        at: dirURL,
        includingPropertiesForKeys: [.isRegularFileKey],
        options: [.skipsHiddenFiles]
    ) else {
        return []
    }
    var results: [URL] = []
    for case let url as URL in enumerator {
        if url.pathExtension == "swift" {
            results.append(url)
        }
    }
    return results.sorted { $0.path < $1.path }
}

@main
struct UIGuardTestsMain {
    static func main() {
        let repoRootPath = CommandLine.arguments.count > 1
            ? CommandLine.arguments[1]
            : FileManager.default.currentDirectoryPath
        let repoRoot = URL(fileURLWithPath: repoRootPath)

        testThemeContrastMatrix()
        testModalGeometryClamping()
        testStaticSourceGuards(repoRoot: repoRoot)
        testPerformanceGuards(repoRoot: repoRoot)
        print("✅ All UIGuardTests passed!")
    }

    static func testThemeContrastMatrix() {
        for style in AppDesignStyle.allCases {
            for isDark in [false, true] {
                let theme = AppThemeTokens(style: style, isDark: isDark)
                let label = "\(style.rawValue)/\(isDark ? "dark" : "light")"

                let canvas = toRGBA(theme.canvas)
                let surface = composite(toRGBA(theme.surface()), over: canvas)
                let ink = toRGBA(theme.inkPrimary)

                let inkCanvas = contrastRatio(ink, canvas)
                assertTrue(inkCanvas >= 7.0, "\(label): inkPrimary vs canvas contrast \(String(format: "%.2f", inkCanvas)) < 7.0")

                let inkSurface = contrastRatio(ink, surface)
                assertTrue(inkSurface >= 4.5, "\(label): inkPrimary vs surface contrast \(String(format: "%.2f", inkSurface)) < 4.5")

                let accentRatio = contrastRatio(toRGBA(theme.onAccent), toRGBA(theme.accent))
                assertTrue(accentRatio >= 3.0, "\(label): onAccent vs accent contrast \(String(format: "%.2f", accentRatio)) < 3.0")

                let primaryBtnRatio = contrastRatio(toRGBA(theme.onPrimaryButton), toRGBA(theme.primaryButtonFill))
                assertTrue(primaryBtnRatio >= 3.0, "\(label): onPrimaryButton vs primaryButtonFill contrast \(String(format: "%.2f", primaryBtnRatio)) < 3.0")

                let positiveRatio = contrastRatio(toRGBA(theme.onPositive), toRGBA(theme.positive))
                assertTrue(positiveRatio >= 3.0, "\(label): onPositive vs positive contrast \(String(format: "%.2f", positiveRatio)) < 3.0")

                let destructiveRatio = contrastRatio(toRGBA(theme.onDestructive), toRGBA(theme.destructive))
                assertTrue(destructiveRatio >= 3.0, "\(label): onDestructive vs destructive contrast \(String(format: "%.2f", destructiveRatio)) < 3.0")

                if style == .basaltPeriod {
                    let white = RGBA(r: 1, g: 1, b: 1, a: 1)
                    for (idx, stop) in theme.heroSlabGradient.enumerated() {
                        let ratio = contrastRatio(white, toRGBA(stop))
                        assertTrue(ratio >= 7.0, "\(label): white vs heroSlabGradient[\(idx)] contrast \(String(format: "%.2f", ratio)) < 7.0")
                    }
                }
            }
        }
    }

    static func testModalGeometryClamping() {
        let containers: [(String, CGSize, Bool)] = [
            ("compact-720x485", ModalLayoutSpec.compactWindowSize, true),
            ("desktop-min-960x620", ModalLayoutSpec.desktopMinWindowSize, false),
            ("desktop-ideal-1040x650", ModalLayoutSpec.desktopIdealWindowSize, false),
            ("stress-640x420", CGSize(width: 640, height: 420), true)
        ]

        for (name, size, isCompact) in containers {
            let inset = ModalLayoutSpec.safeInset(isCompact: isCompact)
            for kind in ModalLayoutSpec.Kind.allCases {
                let bounds = ModalLayoutSpec.clampedFrame(for: kind, in: size, isCompact: isCompact)
                let effectiveH = bounds.height ?? bounds.maxHeight
                assertTrue(bounds.width <= size.width - inset * 2 + 0.001, "\(name) \(kind): width \(bounds.width) exceeds available \(size.width - inset * 2)")
                assertTrue(effectiveH <= size.height - inset * 2 + 0.001, "\(name) \(kind): height \(effectiveH) exceeds available \(size.height - inset * 2)")
                assertTrue(bounds.width >= 240, "\(name) \(kind): width \(bounds.width) < 240")
                assertTrue(bounds.maxHeight >= 240, "\(name) \(kind): maxHeight \(bounds.maxHeight) < 240")
            }
        }
    }

    static func testStaticSourceGuards(repoRoot: URL) {
        let sourcesDir = repoRoot.appendingPathComponent("Sources/CountDown")
        let files = collectSwiftFiles(in: sourcesDir)
        assertTrue(!files.isEmpty, "No Swift files found under \(sourcesDir.path)")

        let modalFileNames: Set<String> = [
            "SettingsSheetView.swift",
            "TodoEditSheetView.swift",
            "ScheduleEditSheetView.swift",
            "AddOrEditCountdownView.swift",
            "PosterAndMenuBarViews.swift"
        ]
        let whiteExemptFiles: Set<String> = [
            "ZenModeOverlayView.swift",
            "FlipClockComponents.swift"
        ]

        let hardcodedFrameRegex = try! NSRegularExpression(pattern: #"\.frame\(\s*width:\s*[0-9]+(?:\.[0-9]+)?\s*,\s*height:\s*([0-9]+(?:\.[0-9]+)?)\s*\)"#)
        let whiteForegroundRegex = try! NSRegularExpression(pattern: #"\.foreground(Style|Color)\(\s*\.white\s*\)"#)

        var violations: [String] = []

        for file in files {
            let name = file.lastPathComponent
            let relPath = file.path.replacingOccurrences(of: repoRoot.path + "/", with: "")
            guard let content = try? String(contentsOf: file, encoding: .utf8) else { continue }
            let lines = content.components(separatedBy: .newlines)

            // 1. Disallow Capsule().strokeBorder / Capsule(style: .continuous).strokeBorder
            for (idx, line) in lines.enumerated() {
                if line.contains("Capsule().strokeBorder")
                    || line.contains("Capsule(style: .continuous).strokeBorder")
                    || (line.contains("Capsule(") && idx + 1 < lines.count && lines[idx + 1].trimmingCharacters(in: .whitespaces).hasPrefix(".strokeBorder")) {
                    violations.append("\(relPath):\(idx + 1): use .capsuleBorder(...) instead of Capsule().strokeBorder(...)")
                }
            }

            // 2. Every .popover( must propagate .environment(\.appTheme, ...) within 40 lines
            for (idx, line) in lines.enumerated() where line.contains(".popover(") {
                let end = min(lines.count, idx + 41)
                let window = lines[idx..<end].joined(separator: "\n")
                if !window.contains(".environment(\\.appTheme") {
                    violations.append("\(relPath):\(idx + 1): .popover(...) missing .environment(\\.appTheme, theme) within next 40 lines")
                }
            }

            // 3. Modal view guards
            if modalFileNames.contains(name) {
                if !content.contains(".keyboardShortcut(.cancelAction)") {
                    violations.append("\(relPath): modal view is missing .keyboardShortcut(.cancelAction) (Esc dismiss)")
                }
                for (idx, line) in lines.enumerated() {
                    let nsRange = NSRange(line.startIndex..<line.endIndex, in: line)
                    if let match = hardcodedFrameRegex.firstMatch(in: line, range: nsRange),
                       let hRange = Range(match.range(at: 1), in: line),
                       let h = Double(line[hRange]),
                       h > 450 {
                        violations.append("\(relPath):\(idx + 1): hardcoded modal .frame(width: ..., height: \(Int(h))) > 450; let ModalLayoutSpec clamp it")
                    }
                }
            }

            // 4. Hardcoded .foregroundStyle(.white) / .foregroundColor(.white) guard
            if !whiteExemptFiles.contains(name) {
                for (idx, line) in lines.enumerated() {
                    let nsRange = NSRange(line.startIndex..<line.endIndex, in: line)
                    if whiteForegroundRegex.firstMatch(in: line, range: nsRange) != nil
                        && !line.contains("fixed-dark-surface") {
                        violations.append("\(relPath):\(idx + 1): hardcoded .white foreground; use theme.onAccent/onPrimaryButton/onPositive/onDestructive or add // fixed-dark-surface")
                    }
                }
            }
        }

        if !violations.isEmpty {
            fail("Static UI guard violations (\(violations.count)):\n  - " + violations.joined(separator: "\n  - "))
        }
    }

    static func testPerformanceGuards(repoRoot: URL) {
        let themeURL = repoRoot.appendingPathComponent("Sources/CountDown/Models/AppDesignTheme.swift")
        guard let themeSource = try? String(contentsOf: themeURL, encoding: .utf8) else {
            fail("Unable to read \(themeURL.path)")
        }

        if let start = themeSource.range(of: "struct ThemedCardModifier: ViewModifier"),
           let end = themeSource.range(of: "extension View {\n    func themedCard", range: start.upperBound..<themeSource.endIndex) {
            let block = String(themeSource[start.lowerBound..<end.lowerBound])
            for forbidden in [".regularMaterial", ".ultraThinMaterial", ".thinMaterial", ".thickMaterial"] {
                assertTrue(!block.contains(forbidden), "ThemedCardModifier must not use live \(forbidden) (causes CABackdropLayer hover lag in Native)")
            }
        } else {
            fail("Could not locate ThemedCardModifier block in AppDesignTheme.swift")
        }

        if let start = themeSource.range(of: "struct NowMarkerDot: View"),
           let end = themeSource.range(of: "struct BasaltSlabEmblem: View", range: start.upperBound..<themeSource.endIndex) {
            let block = String(themeSource[start.lowerBound..<end.lowerBound])
            assertTrue(!block.contains(".blur("), "NowMarkerDot must use RadialGradient halo instead of live .blur(")
        } else {
            fail("Could not locate NowMarkerDot block in AppDesignTheme.swift")
        }

        let tactileURL = repoRoot.appendingPathComponent("Sources/CountDown/Views/Components/TactileInteractions.swift")
        guard let tactileSource = try? String(contentsOf: tactileURL, encoding: .utf8) else {
            fail("Unable to read \(tactileURL.path)")
        }
        if let start = tactileSource.range(of: "struct HoverSpotlightModifier: ViewModifier"),
           let end = tactileSource.range(of: "extension View {\n    func editorialSpotlight", range: start.upperBound..<tactileSource.endIndex) {
            let block = String(tactileSource[start.lowerBound..<end.lowerBound])
            assertTrue(block.contains("theme.usesGlassPanels"), "HoverSpotlightModifier must skip onContinuousHover when theme.usesGlassPanels is true")
        } else {
            fail("Could not locate HoverSpotlightModifier block in TactileInteractions.swift")
        }
    }
}
