import SwiftUI

/// 统一的「站点封面」：按域名生成稳定的配色与字母标识，不依赖网络图片。
/// 用于网页卡片（统一封面模式、或没抓到预览图时）以及网页详情/抓取页的占位。
struct DomainCoverView: View {
    let domain: String

    var body: some View {
        let style = DomainStyle(domain: domain)
        ZStack {
            LinearGradient(colors: [style.top, style.bottom], startPoint: .topLeading, endPoint: .bottomTrailing)

            Circle()
                .fill(style.accent.opacity(0.42))
                .frame(width: 128, height: 128)
                .blur(radius: 34)
                .offset(x: 62, y: -34)

            Circle()
                .fill(Color.white.opacity(0.07))
                .frame(width: 108, height: 108)
                .blur(radius: 22)
                .offset(x: -62, y: 44)

            Text(style.monogram)
                .font(.system(size: 96, weight: .heavy, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.10))
                .offset(x: 44, y: 22)

            VStack(spacing: 7) {
                ZStack {
                    Circle()
                        .fill(Color.white.opacity(0.16))
                    Circle()
                        .strokeBorder(Color.white.opacity(0.26), lineWidth: 1)
                    Text(style.letter)
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                }
                .frame(width: 44, height: 44)

                Text(style.displayDomain)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.95))
                    .lineLimit(1)
                    .padding(.horizontal, 16)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
    }
}

/// 由域名推导出的稳定视觉参数（使用 FNV-1a，保证跨启动不变）。
struct DomainStyle {
    let hue: Double
    let letter: String
    let monogram: String
    let displayDomain: String

    init(domain: String) {
        let raw = domain.trimmed.lowercased()
        let clean = raw.hasPrefix("www.") ? String(raw.dropFirst(4)) : raw
        let label = clean.isEmpty ? "网页" : clean

        hue = Double(DomainStyle.stableHash(label) % 360)

        if label.hasPrefix("xn--") {
            letter = "网"
        } else if let first = label.first(where: { $0.isLetter || $0.isNumber }) {
            letter = String(first).uppercased()
        } else {
            letter = "网"
        }
        monogram = letter
        displayDomain = label.count > 22 ? String(label.prefix(21)) + "…" : label
    }

    var top: Color { Color(hue: hue / 360, saturation: 0.56, brightness: 0.50) }
    var bottom: Color { Color(hue: ((hue + 42).truncatingRemainder(dividingBy: 360)) / 360, saturation: 0.64, brightness: 0.21) }
    var accent: Color { Color(hue: ((hue + 150).truncatingRemainder(dividingBy: 360)) / 360, saturation: 0.62, brightness: 0.80) }

    private static func stableHash(_ text: String) -> UInt64 {
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in text.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100000001b3
        }
        return hash
    }
}
