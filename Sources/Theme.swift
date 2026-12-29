import SwiftUI

// 全局配色：米白底 + 深松绿主色，全部亮色，不用近黑背景
enum C {
    static let bg = Color(red: 0.965, green: 0.957, blue: 0.933)
    static let card = Color.white
    static let ink = Color(red: 0.129, green: 0.149, blue: 0.141)
    static let sub = Color(red: 0.44, green: 0.46, blue: 0.45)
    static let green = Color(red: 0.106, green: 0.435, blue: 0.361)
    static let greenSoft = Color(red: 0.882, green: 0.945, blue: 0.918)
    static let orange = Color(red: 0.949, green: 0.502, blue: 0.239)
    static let red = Color(red: 0.851, green: 0.302, blue: 0.239)
    static let line = Color(red: 0.898, green: 0.886, blue: 0.855)
}

extension View {
    func cardStyle(_ padding: CGFloat = 16) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(C.card)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(C.line, lineWidth: 1)
            )
    }
}

struct MainButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 19, weight: .bold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .background(C.green.opacity(configuration.isPressed ? 0.82 : 1))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

struct GhostButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(C.green)
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .background(C.greenSoft.opacity(configuration.isPressed ? 0.6 : 1))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

struct Toast: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 18)
            .padding(.vertical, 11)
            .background(C.ink.opacity(0.92))
            .clipShape(Capsule())
            .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
            .padding(.bottom, 24)
    }
}

struct PayChip: View {
    let title: String
    let selected: Bool

    var body: some View {
        Text(title)
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(selected ? Color.white : C.ink)
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .background(selected ? C.green : C.card)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(selected ? C.green : C.line, lineWidth: 1))
    }
}
