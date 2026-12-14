import SwiftUI
import AppKit

// Yalnız Command Line Tools kurulumunda SwiftUIMacros bulunmaz.
// Tür takma adı, macOS 13 uyumlu SwiftUI State özellik sarmalayıcısını seçer.
typealias LocalState<Value> = SwiftUI.State<Value>

private func hex(_ rgb: UInt32) -> Color {
    Color(.sRGB, red: Double((rgb >> 16) & 255) / 255, green: Double((rgb >> 8) & 255) / 255, blue: Double(rgb & 255) / 255, opacity: 1)
}

enum Theme {
    static let base = hex(0x1c1c1e), chrome = hex(0x242425), panel = hex(0x2c2c2e), line = hex(0x3a3a3c)
    static let text = hex(0xf4f4f5), muted = hex(0xa9a9ae), blue = hex(0x0a84ff), link = hex(0x72b6ff)
    static let result = hex(0x232325), metric = hex(0x262628), zebra = hex(0x222224), tableHead = hex(0x29292b)
    static let populated = hex(0x252527), empty = hex(0x202022), dash = hex(0x64646a), icon = hex(0x333336)

    static func risk(_ score: Double) -> Color {
        switch score {
        case 50...: return hex(0xff453a)
        case 25..<50: return hex(0xff9f0a)
        case 10..<25: return hex(0xffd60a)
        default: return hex(0x30d158)
        }
    }
}

extension View {
    func card(_ background: Color = Theme.result, radius: CGFloat = 11) -> some View {
        self.background(background, in: RoundedRectangle(cornerRadius: radius))
            .clipShape(RoundedRectangle(cornerRadius: radius))
            .overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(Theme.line, lineWidth: 1).allowsHitTesting(false))
    }
}

struct PageHeading: View {
    let title: String
    let subtitle: String
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.system(size: 28, weight: .bold)).tracking(-0.62)
            Text(subtitle).font(.system(size: 13)).foregroundStyle(Theme.muted)
        }
        .accessibilityAddTraits(.isHeader)
    }
}

struct PrimaryButton: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size: 13, weight: .bold))
            .foregroundStyle(.white).padding(.horizontal, 17).frame(minWidth: 146, minHeight: 38)
            .background(Theme.blue.opacity(enabled ? (configuration.isPressed ? 0.75 : 1) : 0.32), in: RoundedRectangle(cornerRadius: 10))
            .opacity(enabled ? 1 : 0.65)
    }
}

struct Notice: View {
    let text: String
    var icon = "info.circle"
    var body: some View {
        Label(text, systemImage: icon).foregroundStyle(Theme.muted).font(.system(size: 12))
    }
}

struct ScoreBadge: View {
    let score: Double
    var body: some View {
        Text("%\(trScore(score))").font(.system(size: 12, weight: .semibold)).monospacedDigit()
            .foregroundStyle(score >= 70 ? Theme.risk(score) : Theme.text)
            .padding(.horizontal, 7).padding(.vertical, 3)
            .background(Theme.risk(score).opacity(0.13), in: RoundedRectangle(cornerRadius: 6))
    }
}
