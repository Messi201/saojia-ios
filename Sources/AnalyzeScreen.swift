import SwiftUI

// 商品结构分析（对应安卓 AnalyzeActivity）：上半二八，下半四象限
struct AnalyzeScreen: View {
    @EnvironmentObject var store: Store

    /// 0 这个月 / 1 上个月 / 2 近 30 天
    @State private var mode = 0
    @State private var tailOpen = false

    private var range: (from: Date, to: Date) {
        if mode == 1 { return store.monthRange(1) }
        if mode == 2 {
            let to = Date()
            let from = Calendar.current.date(byAdding: .day, value: -30, to: to) ?? to
            return (from, to)
        }
        let m = store.monthRange(0)
        return (m.from, Date())
    }

    private var all: [BoardRow] { store.itemBoard(from: range.from, to: range.to, kind: 0) }
    private var total: Double { all.reduce(0.0) { $0 + $1.money } }
    private var pieces: Int { all.reduce(0) { $0 + $1.qty } }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 12) {
                header
                chips

                if all.isEmpty {
                    emptyCard
                } else {
                    paretoCard
                    quadrantCard
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
        .background(C.bg)
        .navigationTitle("商品结构")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("商品结构分析")
                .font(.system(size: 21, weight: .bold))
                .foregroundStyle(C.ink)
            Text("二八 · 四象限，看哪些货该保、哪些该砍")
                .font(.system(size: 12.5))
                .foregroundStyle(C.sub)
        }
    }

    private var chips: some View {
        HStack(spacing: 8) {
            chip("这个月", 0)
            chip("上个月", 1)
            chip("近 30 天", 2)
        }
    }

    private func chip(_ t: String, _ i: Int) -> some View {
        let on = mode == i
        return Button {
            mode = i
            tailOpen = false
            Feedback.hit()
        } label: {
            Text(t)
                .font(.system(size: 13, weight: on ? .semibold : .regular))
                .foregroundStyle(on ? .white : C.ink)
                .padding(.horizontal, 13)
                .frame(height: 32)
                .background(on ? C.orange : C.card)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(on ? C.orange : C.line))
        }
        .buttonStyle(.plain)
    }

    private var emptyCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("这段时间还没有销售记录")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(C.ink)
            Text("先扫几件卖出货，结构就出来了。")
                .font(.system(size: 12.5))
                .foregroundStyle(C.sub)
        }
        .cardStyle()
    }

    // MARK: 二八

    private var keyCount: Int {
        guard total > 0 else { return 0 }
        var acc = 0.0
        var n = 0
        for r in all {
            acc += r.money
            n += 1
            if acc >= total * 0.8 { break }
        }
        return n
    }

    private var keyShare: Double {
        guard total > 0, keyCount > 0 else { return 0 }
        let acc = all.prefix(keyCount).reduce(0.0) { $0 + $1.money }
        return acc / total
    }

    private var paretoMeta: String {
        "这段时间共卖 " + Money.yuan(total) + " · " + String(pieces) + " 件 · " + String(all.count) + " 种货"
    }
    private var paretoBig: String {
        String(keyCount) + " 件货撑起 " + String(Int((keyShare * 100).rounded())) + "% 的销售额"
    }
    private var paretoRest: String {
        "剩下 " + String(all.count - keyCount) + " 件合计只占 "
            + String(100 - Int((keyShare * 100).rounded())) + "%"
    }
    private var paretoHeadName: String { "扛销售的那 " + String(keyCount) + " 件" }
    private var tailLabel: String {
        tailOpen ? "长尾 ▾（点一下收起来）" : "看长尾 " + String(all.count - keyCount) + " 件 ▸"
    }

    private var paretoCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("二八：谁在扛销售")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(C.ink)
            Text(paretoMeta)
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(C.sub)
                .padding(.top, 5)
            Text(paretoBig)
                .font(.system(size: 19, weight: .heavy))
                .foregroundStyle(C.ink)
                .padding(.top, 12)
            bar(keyShare)
                .padding(.top, 12)
            Text(paretoRest)
                .font(.system(size: 12))
                .foregroundStyle(C.sub)
                .padding(.top, 8)
            Text(paretoHeadName)
                .font(.system(size: 12.5, weight: .bold))
                .foregroundStyle(C.green)
                .padding(.top, 14)
            keyRows
            tailSection
        }
        .cardStyle()
    }

    @ViewBuilder private var keyRows: some View {
        let head = Array(all.prefix(min(keyCount, 12)))
        ForEach(Array(head.enumerated()), id: \.offset) { i, r in
            row(i + 1, r, strong: true)
        }
        if keyCount > 12 {
            Text("还有 " + String(keyCount - 12) + " 件")
                .font(.system(size: 12))
                .foregroundStyle(C.sub)
                .padding(.top, 8)
        }
    }

    @ViewBuilder private var tailSection: some View {
        if all.count > keyCount {
            Button {
                tailOpen.toggle()
                Feedback.hit()
            } label: {
                Text(tailLabel)
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundStyle(C.orange)
            }
            .buttonStyle(.plain)
            .padding(.top, 14)

            if tailOpen {
                Text("这些货一共才卖出这几件，占地方又不赚钱，考虑清掉")
                    .font(.system(size: 12))
                    .foregroundStyle(C.sub)
                    .padding(.top, 6)
                let rest = Array(all.suffix(from: keyCount))
                ForEach(Array(rest.enumerated()), id: \.offset) { i, r in
                    row(keyCount + i + 1, r, strong: false)
                }
            }
        }
    }

    private func bar(_ share: Double) -> some View {
        let w1 = max(0.02, share)
        let w2 = max(0.01, 1 - share)
        return GeometryReader { geo in
            HStack(spacing: 0) {
                Rectangle().fill(C.orange)
                    .frame(width: geo.size.width * w1)
                Rectangle().fill(C.line)
                    .frame(width: geo.size.width * w2)
            }
            .clipShape(Capsule())
        }
        .frame(height: 10)
    }

    private func row(_ no: Int, _ r: BoardRow, strong: Bool) -> some View {
        let pctv = total > 0 ? r.money / total * 100 : 0
        return HStack(spacing: 6) {
            Text(String(no) + ". " + r.name)
                .font(.system(size: 13.5))
                .foregroundStyle(strong ? C.ink : C.sub)
                .lineLimit(1)
            Spacer()
            Text(String(r.qty) + " 件")
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(C.sub)
            Text(Money.yuan(r.money) + " · " + String(format: "%.0f%%", pctv))
                .font(.system(size: 12.5, design: .monospaced))
                .foregroundStyle(strong ? C.ink : C.sub)
        }
        .padding(.top, 8)
    }

    // MARK: 四象限

    private var costed: [BoardRow] { all.filter { $0.gain > 0 || (store.cost[$0.code] ?? 0) > 0 } }
    private var unknown: [BoardRow] { all.filter { (store.cost[$0.code] ?? 0) <= 0 } }

    private var medQ: Double { median(costed.map { Double($0.qty) }) }
    private var medG: Double { median(costed.map { $0.unitGain }) }

    private var quad: (main: [BoardRow], pull: [BoardRow], profit: [BoardRow], cut: [BoardRow]) {
        var a: [BoardRow] = [], b: [BoardRow] = [], c: [BoardRow] = [], d: [BoardRow] = []
        for r in costed {
            let high = Double(r.qty) >= medQ
            let rich = r.unitGain >= medG
            if high && rich { a.append(r) }
            else if high && !rich { b.append(r) }
            else if !high && rich { c.append(r) }
            else { d.append(r) }
        }
        return (a, b, c, d)
    }

    private func median(_ v: [Double]) -> Double {
        if v.isEmpty { return 0 }
        let s = v.sorted()
        let n = s.count
        return n % 2 == 1 ? s[n / 2] : (s[n / 2 - 1] + s[n / 2]) / 2
    }

    private var quadHead: String {
        "中间线：销量中位数 " + String(Int(medQ.rounded())) + " 件 · 每件赚中位数 " + Money.yuan(medG)
    }

    private var unknownLine: String? {
        if unknown.isEmpty { return nil }
        var names = unknown.prefix(6).map { $0.name }.joined(separator: "、")
        if unknown.count > 6 { names += " 等" }
        return String(unknown.count) + " 件没录进价，判断不了：" + names + "（去「仓库管理」补进价）"
    }

    private var quadrantCard: some View {
        let q = quad
        return VStack(alignment: .leading, spacing: 0) {
            Text("四象限：卖得多不多 × 每件赚得厚不厚")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(C.ink)
            Text(quadHead)
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(C.sub)
                .padding(.top, 5)
            HStack(alignment: .top, spacing: 8) {
                cell("主力款", "卖得多又赚钱，别断货", q.main, C.green)
                cell("引流款", "走量但每件赚得薄", q.pull, C.ink)
            }
            .padding(.top, 12)
            HStack(alignment: .top, spacing: 8) {
                cell("利润款", "卖得少但每件赚得多", q.profit, C.orange)
                cell("该砍的", "又不好卖又不赚钱", q.cut, C.sub)
            }
            .padding(.top, 8)
            if let line = unknownLine {
                Text(line)
                    .font(.system(size: 12))
                    .foregroundStyle(C.orange)
                    .padding(.top, 12)
            }
        }
        .cardStyle()
    }

    private func cell(_ title: String, _ note: String, _ list: [BoardRow], _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title + " " + String(list.count))
                .font(.system(size: 13.5, weight: .bold))
                .foregroundStyle(color)
            Text(note)
                .font(.system(size: 11.5))
                .foregroundStyle(C.sub)
                .padding(.top, 3)

            if list.isEmpty {
                Text("没有")
                    .font(.system(size: 12.5))
                    .foregroundStyle(C.sub)
                    .padding(.top, 8)
            } else {
                ForEach(Array(list.prefix(4).enumerated()), id: \.offset) { _, r in
                    Text(r.name)
                        .font(.system(size: 12.5))
                        .foregroundStyle(C.ink)
                        .lineLimit(1)
                        .padding(.top, 7)
                    Text(String(r.qty) + " 件 · 每件赚 " + Money.yuan(r.unitGain))
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundStyle(C.sub)
                }
                if list.count > 4 {
                    Text("等 " + String(list.count) + " 件")
                        .font(.system(size: 11.5))
                        .foregroundStyle(C.sub)
                        .padding(.top, 7)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(C.bg)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}
