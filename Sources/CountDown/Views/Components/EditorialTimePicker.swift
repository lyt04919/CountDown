import SwiftUI

// MARK: - 暖纸书卷风自定义时间选择器（替换系统原生蓝底 DatePicker）
struct EditorialTimePicker: View {
    @Binding var timeValue: Date
    let isDarkMode: Bool
    var label: String? = "提醒时间"
    var showsPresets: Bool = true

    @Environment(\.appTheme) private var theme

    private let presets: [(title: String, hour: Int, minute: Int)] = [
        ("09:00", 9, 0),
        ("12:00", 12, 0),
        ("14:00", 14, 0),
        ("18:00", 18, 0),
        ("20:00", 20, 0)
    ]

    private var currentHour: Int {
        Calendar.current.component(.hour, from: timeValue)
    }

    private var currentMinute: Int {
        Calendar.current.component(.minute, from: timeValue)
    }

    var body: some View {
        let accent = theme.accent

        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                if let label {
                    Text(label)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(theme.inkSecondary)
                    Spacer()
                }

                HStack(spacing: 4) {
                    // 小时选择
                    Menu {
                        ForEach(0..<24, id: \.self) { hour in
                            Button(String(format: "%02d 时", hour)) {
                                updateTime(hour: hour, minute: currentMinute)
                            }
                        }
                    } label: {
                        timeSegmentPill(text: String(format: "%02d", currentHour))
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .frame(width: 48, height: 24)

                    Text(":")
                        .font(theme.numberFont(size: 13, weight: .bold))
                        .foregroundStyle(theme.inkSecondary)

                    // 分钟选择
                    Menu {
                        ForEach(0..<60, id: \.self) { minute in
                            Button(String(format: "%02d 分", minute)) {
                                updateTime(hour: currentHour, minute: minute)
                            }
                        }
                    } label: {
                        timeSegmentPill(text: String(format: "%02d", currentMinute))
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .frame(width: 48, height: 24)
                }
            }

            if showsPresets {
                HStack(spacing: 4) {
                    ForEach(presets, id: \.title) { preset in
                        let isSelected = currentHour == preset.hour && currentMinute == preset.minute
                        Button(action: {
                            withAnimation(.spring(response: 0.22, dampingFraction: 0.85)) {
                                updateTime(hour: preset.hour, minute: preset.minute)
                            }
                        }) {
                            Text(preset.title)
                                .font(theme.numberFont(size: 10, weight: isSelected ? .semibold : .medium))
                                .foregroundStyle(isSelected ? theme.onAccent : theme.inkSecondary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 4)
                                .background(
                                    Capsule()
                                        .fill(isSelected ? accent : theme.pillInactive)
                                )
                        }
                        .buttonStyle(.tactile)
                    }
                }
            }
        }
    }

    private func timeSegmentPill(text: String) -> some View {
        HStack(spacing: 3) {
            Text(text)
                .font(theme.numberFont(size: 12.5, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(theme.inkPrimary)
            Image(systemName: "chevron.down")
                .font(.system(size: 7.5, weight: .bold))
                .foregroundStyle(theme.inkSecondary)
        }
        .frame(width: 48, height: 24)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(theme.pillInactive)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .strokeBorder(theme.hairline, lineWidth: 0.8)
        )
    }

    private func updateTime(hour: Int, minute: Int) {
        var comps = Calendar.current.dateComponents([.year, .month, .day], from: timeValue)
        comps.hour = hour
        comps.minute = minute
        comps.second = 0
        if let updated = Calendar.current.date(from: comps) {
            timeValue = updated
        }
    }
}
