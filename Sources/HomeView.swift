import SwiftUI

// 首页：跟安卓 view_home 一个样 —— 上面店名+日期，中间一颗大圆扫码键，
// 底下就两张长卡：今日生意 → 订单管理，压着的货 → 仓库管理。
struct HomeView: View {
    @EnvironmentObject var store: Store
    @Binding var goScan: Bool
    var onToday: () -> Void
    var onWorth: () -> Void

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                HomeHeader()
                    .padding(.horizontal, 22)
                    .padding(.top, 12)

                ScanDial { goScan = true }
                    .padding(.top, 26)

                VStack(spacing: 12) {
                    TodayCard(action: onToday)
                    WorthCard(action: onWorth)
                }
                .padding(.horizontal, 22)
                .padding(.top, 26)
                .padding(.bottom, 28)
            }
        }
        .background(C.bg)
    }
}

// MARK: - 顶部：扫价 / 小卖部 · 扫码收银 / 日期

struct HomeHeader: View {
    private var todayText: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M月d日 E"
        return f.string(from: Date())
    }

    var body: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 6) {
                    Text("扫价")
                        .font(.system(size: 21, weight: .bold))
                        .tracking(3.8)
                        .foregroundStyle(C.ink)
                    Circle()
                        .fill(C.orange)
                        .frame(width: 6, height: 6)
                        .offset(y: 3)
                }
                Rectangle()
                    .fill(C.orange)
                    .frame(width: 22, height: 1.5)
                    .padding(.top, 8)
                Text("小卖部 · 扫码收银")
                    .font(.system(size: 12.5))
                    .tracking(3.2)
                    .foregroundStyle(C.sub)
                    .padding(.top, 9)
            }
            Spacer()
            Text(todayText)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(C.ink)
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(Color(red: 0.94, green: 0.93, blue: 0.90))
                .clipShape(Capsule())
        }
    }
}

// MARK: - 中间那颗大圆（外面一圈刻度拨盘）

struct ScanDial: View {
    var action: () -> Void
    @State private var breathe = false

    var body: some View {
        ZStack {
            Circle()
                .fill(C.orange.opacity(0.10))
                .frame(width: 286, height: 286)
                .blur(radius: 26)

            DialRing()
                .frame(width: 300, height: 300)

            Button(action: action) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(colors: [Color(red: 1.0, green: 0.56, blue: 0.28),
                                                    Color(red: 0.96, green: 0.36, blue: 0.14)],
                                           startPoint: .topLeading, endPoint: .bottomTrailing)
                        )
                        .frame(width: 196, height: 196)
                        .shadow(color: C.orange.opacity(breathe ? 0.42 : 0.26),
                                radius: breathe ? 26 : 16, y: 10)
                    VStack(spacing: 6) {
                        Image(systemName: "barcode.viewfinder")
                            .font(.system(size: 46, weight: .semibold))
                            .foregroundStyle(.white)
                        Text("扫一下")
                            .font(.system(size: 18, weight: .bold))
                            .tracking(2)
                            .foregroundStyle(.white)
                        Text("对准条码 · 按一下")
                            .font(.system(size: 12.5, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.9))
                    }
                }
            }
            .buttonStyle(.plain)
        }
        .frame(height: 310)
        .onAppear {
            withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) {
                breathe = true
            }
        }
    }
}

// 一圈细刻度，隔一根加长，慢悠悠转着（对应安卓 DialView）
struct DialRing: View {
    @State private var spin = false

    var body: some View {
        ZStack {
            Circle()
                .stroke(C.line, lineWidth: 1)
            Canvas { ctx, size in
                let c = CGPoint(x: size.width / 2, y: size.height / 2)
                let r = min(size.width, size.height) / 2
                for i in 0..<72 {
                    let long = i % 6 == 0
                    let a = Double(i) / 72.0 * 2 * Double.pi
                    let len: CGFloat = long ? 9 : 5
                    var p = Path()
                    p.move(to: CGPoint(x: c.x + cos(a) * (r - 2),
                                       y: c.y + sin(a) * (r - 2)))
                    p.addLine(to: CGPoint(x: c.x + cos(a) * (r - 2 - len),
                                          y: c.y + sin(a) * (r - 2 - len)))
                    ctx.stroke(p, with: .color(long ? C.orange.opacity(0.55) : C.line),
                               lineWidth: long ? 1.6 : 1)
                }
            }
        }
        .rotationEffect(.degrees(spin ? 360 : 0))
        .opacity(0.9)
        .onAppear {
            withAnimation(.linear(duration: 90).repeatForever(autoreverses: false)) {
                spin = true
            }
        }
    }
}

// MARK: - 今日生意

struct TodayCard: View {
    @EnvironmentObject var store: Store
    var action: () -> Void

    private var t: (sum: Double, orders: Int, pieces: Int) { store.todayStats }
    private var low: Int { store.lowCount() }

    private var lead: String {
        let sum = Money.yuan(t.sum)
        return t.orders > 0 ? "今日 ¥" + sum : "今日还没开张"
    }

    private var gainLine: String? {
        guard t.orders > 0 else { return nil }
        let p = store.profit(from: Calendar.current.startOfDay(for: Date()), to: Date())
        if p.costPieces == 0 && p.noCostPieces > 0 { return "毛利：入库时填上进价就算得出来" }
        if p.costPieces > 0 {
            let money = Money.yuan(p.gain)
            if p.noCostPieces > 0 { return "毛利 ¥" + money + " · " + String(p.noCostPieces) + " 件没进价没算" }
            return "毛利 ¥" + money
        }
        return nil
    }

    private var meta: String {
        if t.orders > 0 {
            return low > 0 ? String(t.orders) + " 单 · 缺 " + String(low) + " 种"
                : String(t.orders) + " 单 · 库存齐"
        }
        return low > 0 ? "扫一件就记上了 · 缺 " + String(low) + " 种" : "扫一件就记上了"
    }

    var body: some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: 14) {
                TileIcon(icon: "yensign.circle.fill", tint: C.green)
                VStack(alignment: .leading, spacing: 5) {
                    Text("今日生意")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(C.ink)
                    Text(lead)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(C.green)
                    if let g = gainLine {
                        Text(g)
                            .font(.system(size: 12.5))
                            .foregroundStyle(C.sub)
                    }
                    Text(meta)
                        .font(.system(size: 13, design: .monospaced))
                        .foregroundStyle(C.sub)
                }
                Spacer(minLength: 6)
                Chev()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 16)
            .background(C.card)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(C.line))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 压着的货

struct WorthCard: View {
    @EnvironmentObject var store: Store
    var action: () -> Void

    private var w: (kinds: Int, pieces: Int, atPrice: Double, missingKinds: Int) { store.stockWorth }
    private var costTotal: Double {
        store.products.reduce(0.0) { acc, p in
            let n = store.stockOf(p.code)
            guard n > 0, let c = store.cost[p.code] else { return acc }
            return acc + c * Double(n)
        }
    }

    private var lead: String {
        if w.kinds == 0 {
            return store.products.isEmpty ? "仓里没货了" : "进价还没填"
        }
        if costTotal <= 0 { return "进价还没填" }
        return "现在压着 ¥" + Money.yuan(costTotal) + " 的货"
    }

    private var meta: String {
        if w.kinds == 0 {
            return store.products.isEmpty ? "去仓库管理补录货和进价"
                : String(store.products.count) + " 种货没填进价 · 点进去补"
        }
        let base = String(w.kinds) + " 种 · " + String(w.pieces) + " 件 · 按售价能卖 ¥" + Money.yuan(w.atPrice)
        if w.missingKinds > 0 {
            return base + " · 还有 " + String(w.missingKinds) + " 种没填进价没算"
        }
        return base
    }

    var body: some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: 14) {
                TileIcon(icon: "shippingbox.fill", tint: C.orange)
                VStack(alignment: .leading, spacing: 5) {
                    Text("压着的货")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(C.ink)
                    Text(lead)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(C.ink)
                    Text(meta)
                        .font(.system(size: 13, design: .monospaced))
                        .foregroundStyle(C.sub)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 6)
                Chev()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 16)
            .background(C.card)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(C.line))
        }
        .buttonStyle(.plain)
    }
}

// 我的页 / 首页共用的两个小零件
struct TileIcon: View {
    var icon: String
    var tint: Color

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(tint.opacity(0.12))
                .frame(width: 48, height: 48)
            Image(systemName: icon)
                .font(.system(size: 21, weight: .semibold))
                .foregroundStyle(tint)
        }
    }
}

struct Chev: View {
    var body: some View {
        Image(systemName: "chevron.right")
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(C.sub.opacity(0.55))
    }
}
