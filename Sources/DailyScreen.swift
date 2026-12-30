import SwiftUI

/// 日报：一天的生意，能存图发出去
struct DailyScreen: View {
    @EnvironmentObject var store: Store
    @State private var day = Date()
    @State private var shareURL: URL? = nil

    private var orders: [Order] { store.ordersOfDay(day) }
    private var sum: Double { orders.reduce(0) { $0 + $1.total } }
    private var pieces: Int { orders.reduce(0) { $0 + $1.count } }
    private var byPay: (sqb: Double, cash: Double) { store.shouldByPay(day) }

    private var topGoods: [(name: String, qty: Int, amount: Double)] {
        var m: [String: (Int, Double)] = [:]
        for o in orders {
            for it in o.items {
                var cur = m[it.n] ?? (0, 0)
                cur.0 += it.q
                cur.1 += it.p * Double(it.q)
                m[it.n] = cur
            }
        }
        return m.map { (name: $0.key, qty: $0.value.0, amount: Money.round2($0.value.1)) }
            .sorted { $0.amount > $1.amount }
            .prefix(5).map { $0 }
    }

    /// 库存金额：今天看实时；历史那天按之后卖掉的件数倒推
    private var stockCard: (value: Double, missing: Int, note: String) {
        if Calendar.current.isDateInToday(day) {
            let v = store.stockValue
            return (v.value, v.missing, "实时（现在货架上的）")
        }
        let back = store.soldAfter(Calendar.current.date(byAdding: .day, value: 1, to: day) ?? day)
        var total = 0.0
        var missing = 0
        for p in store.products {
            let n = store.stockOf(p.code) + (back[p.code] ?? 0)
            guard n > 0 else { continue }
            if let c = store.costOf(p.code) { total += c * Double(n) } else { missing += 1 }
        }
        return (Money.round2(total), missing, "倒推（按之后卖掉的件数加回去）")
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    HStack {
                        Button { shift(-1) } label: { Image(systemName: "chevron.left") }
                        Spacer()
                        Text(Fmt.dayLabel(day)).font(.system(size: 16, weight: .bold)).foregroundStyle(C.ink)
                        Spacer()
                        Button { shift(1) } label: { Image(systemName: "chevron.right") }
                            .disabled(Calendar.current.isDateInToday(day))
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("这天卖了").font(.system(size: 14)).foregroundStyle(C.sub)
                        Text(Money.yuan(sum))
                            .font(.system(size: 42, weight: .heavy, design: .rounded)).foregroundStyle(C.green)
                        HStack(spacing: 14) {
                            stat("单数", "\(orders.count)")
                            stat("件数", "\(pieces)")
                            stat("每单", Money.yuan(orders.isEmpty ? 0 : sum / Double(orders.count)))
                        }
                    }
                    .cardStyle(18)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("钱怎么收的").font(.system(size: 15, weight: .bold)).foregroundStyle(C.ink)
                        payRow("收钱吧", byPay.sqb, sum > 0 ? byPay.sqb / sum : 0, C.green)
                        payRow("现金", byPay.cash, sum > 0 ? byPay.cash / sum : 0, C.orange)
                    }
                    .cardStyle(16)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("卖得最好的").font(.system(size: 15, weight: .bold)).foregroundStyle(C.ink)
                        if topGoods.isEmpty {
                            Text("这天没单").font(.system(size: 13)).foregroundStyle(C.sub)
                        }
                        ForEach(Array(topGoods.enumerated()), id: \.offset) { i, g in
                            HStack {
                                Text("\(i + 1)").font(.system(size: 13, weight: .bold)).foregroundStyle(C.sub).frame(width: 18)
                                Text(g.name).font(.system(size: 15)).foregroundStyle(C.ink).lineLimit(1)
                                Spacer()
                                Text("\(g.qty) 件").font(.system(size: 13)).foregroundStyle(C.sub)
                                Text(Money.yuan(g.amount)).font(.system(size: 15, weight: .bold)).foregroundStyle(C.ink)
                                    .frame(width: 78, alignment: .trailing)
                            }
                        }
                    }
                    .cardStyle(16)

                    VStack(alignment: .leading, spacing: 6) {
                        Text("库存压着").font(.system(size: 15, weight: .bold)).foregroundStyle(C.ink)
                        Text(Money.yuan(stockCard.value))
                            .font(.system(size: 26, weight: .heavy, design: .rounded)).foregroundStyle(C.ink)
                        Text(stockCard.note).font(.system(size: 12)).foregroundStyle(C.sub)
                        if stockCard.missing > 0 {
                            Text("\(stockCard.missing) 种没填进价，这部分没算进去")
                                .font(.system(size: 12)).foregroundStyle(C.orange)
                        }
                    }
                    .cardStyle(16)

                    Button("存成图，发出去") { makeImage() }
                        .buttonStyle(MainButtonStyle())

                    if let u = shareURL {
                        ShareLink(item: u) {
                            Label("分享这张日报", systemImage: "square.and.arrow.up")
                                .font(.system(size: 16, weight: .semibold)).foregroundStyle(C.green)
                                .frame(maxWidth: .infinity).frame(height: 48)
                                .background(C.greenSoft)
                                .clipShape(RoundedRectangle(cornerRadius: 14))
                        }
                    }
                }
                .padding(16)
            }
            .background(C.bg)
            .navigationTitle("日报")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func stat(_ t: String, _ v: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(t).font(.system(size: 12)).foregroundStyle(C.sub)
            Text(v).font(.system(size: 17, weight: .bold)).foregroundStyle(C.ink)
        }
    }

    private func payRow(_ name: String, _ v: Double, _ ratio: Double, _ color: Color) -> some View {
        VStack(spacing: 5) {
            HStack {
                Text(name).font(.system(size: 15, weight: .medium)).foregroundStyle(C.ink)
                Spacer()
                Text(Money.yuan(v)).font(.system(size: 16, weight: .bold, design: .rounded)).foregroundStyle(color)
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(C.bg)
                    Capsule().fill(color).frame(width: max(0, min(1, ratio)) * g.size.width)
                }
            }
            .frame(height: 8)
        }
    }

    private func shift(_ d: Int) {
        if let n = Calendar.current.date(byAdding: .day, value: d, to: day), n <= Date() { day = n }
    }

    @MainActor
    private func makeImage() {
        let card = DailyShareCard(day: day, sum: sum, orders: orders.count, pieces: pieces,
                                  sqb: byPay.sqb, cash: byPay.cash,
                                  top: Array(topGoods), stock: stockCard.value)
        let renderer = ImageRenderer(content: card)
        renderer.scale = 3
        guard let img = renderer.uiImage, let data = img.pngData() else { return }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("扫价日报-" + Fmt.dayKey.string(from: day) + ".png")
        try? data.write(to: url)
        shareURL = url
        Feedback.ok()
    }
}

/// 存图用的那一版排版
struct DailyShareCard: View {
    let day: Date
    let sum: Double
    let orders: Int
    let pieces: Int
    let sqb: Double
    let cash: Double
    let top: [(name: String, qty: Int, amount: Double)]
    let stock: Double

    private var subLine: String {
        let n: String = String(orders)
        let p: String = String(pieces)
        return n + " 单 · " + p + " 件 · 收钱吧 " + Money.yuan(sqb) + " / 现金 " + Money.yuan(cash)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("扫价 · 日报").font(.system(size: 14, weight: .bold)).foregroundStyle(C.green)
                Text(Fmt.day.string(from: day)).font(.system(size: 24, weight: .heavy)).foregroundStyle(C.ink)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(Money.yuan(sum)).font(.system(size: 52, weight: .heavy, design: .rounded)).foregroundStyle(C.green)
                Text(subLine)
                    .font(.system(size: 14)).foregroundStyle(C.sub)
            }
            Divider()
            VStack(alignment: .leading, spacing: 6) {
                Text("卖得最好的").font(.system(size: 14, weight: .bold)).foregroundStyle(C.ink)
                ForEach(Array(top.enumerated()), id: \.offset) { i, g in
                    HStack {
                        Text("\(i + 1). " + g.name).font(.system(size: 15)).foregroundStyle(C.ink)
                        Spacer()
                        Text("\(g.qty) 件").font(.system(size: 13)).foregroundStyle(C.sub)
                        Text(Money.yuan(g.amount)).font(.system(size: 15, weight: .bold)).foregroundStyle(C.ink)
                    }
                }
            }
            Divider()
            HStack {
                Text("库存压着").font(.system(size: 13)).foregroundStyle(C.sub)
                Text(Money.yuan(stock)).font(.system(size: 16, weight: .bold)).foregroundStyle(C.ink)
                Spacer()
                Text("悦庭 · 小卖部").font(.system(size: 11)).foregroundStyle(C.sub)
            }
        }
        .padding(24)
        .frame(width: 390)
        .background(C.bg)
    }
}
