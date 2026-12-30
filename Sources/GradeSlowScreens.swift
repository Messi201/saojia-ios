import SwiftUI

// 商品分级（对应安卓 GradeActivity）：挣钱款 / 引流款 / 占地方款
struct GradeScreen: View {
    @EnvironmentObject var store: Store

    private enum Kind: Int { case earn = 0, pull = 1, sit = 2 }
    @State private var kind: Kind = .earn

    private struct Row: Identifiable {
        var id: String { code }
        var code: String
        var name: String
        var qty: Int
        var money: Double
        var gain: Double
        var stock: Int
        var unitGain: Double
    }

    private var month: (from: Date, to: Date) { store.monthRange(0) }

    private var buckets: (earn: [Row], pull: [Row], sit: [Row], sitMoney: Double) {
        let sold = store.itemBoard(from: month.from, to: Date(), kind: 2)
        var soldMap: [String: BoardRow] = [:]
        for r in sold { soldMap[r.code] = r }

        var earn: [Row] = [], pull: [Row] = [], sit: [Row] = []
        var sitMoney = 0.0
        for p in store.products {
            let stock = store.stockOf(p.code)
            let c = store.cost[p.code] ?? 0
            let price = store.priceOf(p.code)
            let o = soldMap[p.code]
            let qty = o?.qty ?? 0
            let money = o?.money ?? 0
            let gain = o?.gain ?? 0
            let unitGain = qty > 0 ? gain / Double(qty) : (c > 0 ? price - c : 0)
            let row = Row(code: p.code, name: p.name, qty: qty, money: money,
                          gain: gain, stock: stock, unitGain: unitGain)
            if stock >= 5 && qty <= 1 {
                sit.append(row)
                if c > 0 { sitMoney += c * Double(stock) }
                continue
            }
            if c <= 0 { continue }
            if gain >= 5 && unitGain >= 0.3 { earn.append(row); continue }
            if qty >= 5 && unitGain > 0 && unitGain < 0.3 { pull.append(row) }
        }
        earn.sort { $0.gain > $1.gain }
        pull.sort { $0.qty > $1.qty }
        sit.sort { $0.stock > $1.stock }
        return (earn, pull, sit, Money.round2(sitMoney))
    }

    private var subLine: String {
        let b = buckets
        var s = "挣钱 " + String(b.earn.count) + " 种 · 引流 " + String(b.pull.count)
            + " 种 · 占地方 " + String(b.sit.count) + " 种"
        if b.sitMoney > 0 { s += "（压着 " + Money.yuan(b.sitMoney) + "）" }
        return s
    }

    private var rows: [Row] {
        switch kind {
        case .earn: return buckets.earn
        case .pull: return buckets.pull
        case .sit:  return buckets.sit
        }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 12) {
                Text(subLine)
                    .font(.system(size: 12.5, design: .monospaced))
                    .foregroundStyle(C.sub)

                HStack(spacing: 8) {
                    chip("挣钱款 " + String(buckets.earn.count), .earn)
                    chip("引流款 " + String(buckets.pull.count), .pull)
                    chip("占地方款 " + String(buckets.sit.count), .sit)
                }

                if rows.isEmpty {
                    Text(emptyText)
                        .font(.system(size: 13))
                        .foregroundStyle(C.sub)
                        .cardStyle()
                } else {
                    ForEach(rows) { r in card(r) }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
        .background(C.bg)
        .navigationTitle("商品分级")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var emptyText: String {
        switch kind {
        case .earn: return "还没有哪件货算得上挣钱款 —— 先把进价录进去，毛利才算得出来"
        case .pull: return "没有卖得多又不挣钱的货，挺好"
        case .sit:  return "货都在动，没有占地方的"
        }
    }

    private func chip(_ t: String, _ k: Kind) -> some View {
        let on = kind == k
        return Button {
            kind = k
            Feedback.hit()
        } label: {
            Text(t)
                .font(.system(size: 12.5, weight: on ? .semibold : .regular))
                .foregroundStyle(on ? .white : C.ink)
                .padding(.horizontal, 11)
                .frame(height: 32)
                .background(on ? C.orange : C.card)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(on ? C.orange : C.line))
        }
        .buttonStyle(.plain)
    }

    private func card(_ r: Row) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(r.name)
                    .font(.system(size: 15.5, weight: .bold))
                    .foregroundStyle(C.ink)
                    .lineLimit(2)
                Spacer()
                Text(bigText(r))
                    .font(.system(size: 15, weight: .bold, design: .monospaced))
                    .foregroundStyle(bigColor(r))
            }
            Text(footText(r))
                .font(.system(size: 12.5))
                .foregroundStyle(C.sub)
                .padding(.top, 6)
        }
        .cardStyle(15)
    }

    private func bigText(_ r: Row) -> String {
        switch kind {
        case .earn: return "+" + Money.yuan(r.gain)
        case .pull: return String(r.qty) + " 件"
        case .sit:  return String(r.stock) + " 件"
        }
    }

    private func bigColor(_ r: Row) -> Color {
        switch kind {
        case .earn: return C.green
        case .pull: return C.ink
        case .sit:  return C.orange
        }
    }

    private func footText(_ r: Row) -> String {
        let c = store.cost[r.code] ?? 0
        switch kind {
        case .earn:
            var s = "本月卖 " + String(r.qty) + " 件 · 每件赚 " + Money.yuan(r.unitGain)
            if r.qty > 0 && r.money > 0 {
                s += " · 毛利率 " + String(format: "%.0f", max(0, r.gain) / r.money * 100) + "%"
            }
            return s + " · 库存 " + String(r.stock)
        case .pull:
            var s = "每件只赚 " + Money.yuan(r.unitGain) + " · 卖得多但挣得薄"
            if r.gain > 0 { s += " · 这个月总共赚 " + Money.yuan(r.gain) }
            return s + " —— 靠它带人进店，别断货"
        case .sit:
            var s = "这个月才卖 " + String(r.qty) + " 件"
            if c > 0 { s += " · 压着 " + Money.yuan(c * Double(r.stock)) }
            return s + " · 考虑打折清掉"
        }
    }
}

// 滞销货（对应安卓 SlowActivity）：30 天一件没卖、货架上还堆着的
struct SlowScreen: View {
    @EnvironmentObject var store: Store
    private let days = 30

    private struct Row: Identifiable {
        var id: String { code }
        var code: String
        var name: String
        var stock: Int
        var lock: Double
        var last: Date?
    }

    private var rows: [Row] {
        let to = Date()
        let from = Calendar.current.date(byAdding: .day, value: -days, to: to) ?? to
        let sold = Set(store.itemBoard(from: from, to: to, kind: 1).map { $0.code })
        var out: [Row] = []
        for p in store.products {
            let s = store.stockOf(p.code)
            if s <= 0 { continue }
            if sold.contains(p.code) { continue }
            let c = store.cost[p.code] ?? 0
            out.append(Row(code: p.code, name: p.name, stock: s,
                           lock: c > 0 ? c * Double(s) : 0,
                           last: store.lastSoldAt(p.code)))
        }
        out.sort { $0.stock > $1.stock }
        return out
    }

    var body: some View {
        let list = rows
        let lock = list.reduce(0.0) { $0 + $1.lock }
        return ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 12) {
                Text(list.isEmpty
                     ? "这 " + String(days) + " 天每样货都在动，挺好"
                     : String(list.count) + " 种货 " + String(days) + " 天没卖动 · 压着 " + Money.yuan(lock))
                    .font(.system(size: 12.5, design: .monospaced))
                    .foregroundStyle(C.sub)

                if list.isEmpty {
                    Text("没有滞销的。库存转得动，钱就没压在货上。")
                        .font(.system(size: 13))
                        .foregroundStyle(C.sub)
                        .cardStyle()
                } else {
                    ForEach(list) { r in
                        VStack(alignment: .leading, spacing: 0) {
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text(r.name)
                                    .font(.system(size: 15.5, weight: .bold))
                                    .foregroundStyle(C.ink)
                                    .lineLimit(2)
                                Spacer()
                                Text(String(r.stock) + " 件")
                                    .font(.system(size: 13, design: .monospaced))
                                    .foregroundStyle(C.orange)
                            }
                            Text(foot(r))
                                .font(.system(size: 12.5))
                                .foregroundStyle(C.sub)
                                .padding(.top, 6)
                        }
                        .cardStyle(15)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
        .background(C.bg)
        .navigationTitle("滞销货")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func foot(_ r: Row) -> String {
        var s: String
        if let last = r.last {
            s = "上次卖出 " + Fmt.mdhm.string(from: last)
        } else {
            s = "一次都没卖出去过"
        }
        if r.lock > 0 { s += " · 压着 " + Money.yuan(r.lock) }
        return s
    }
}
