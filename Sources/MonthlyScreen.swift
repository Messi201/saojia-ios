import SwiftUI

// 月总结（对应安卓 MonthlyActivity）：一个月卖多少、赚多少、哪几件最能挣、跟上个月比
struct MonthlyScreen: View {
    @EnvironmentObject var store: Store

    /// 0 这个月 / 1 上个月 / 2 上上个月
    @State private var ago = 1

    private var range: (from: Date, to: Date) { store.monthRange(ago) }
    private var prevRange: (from: Date, to: Date) { store.monthRange(ago + 1) }

    private var label: String {
        let f = DateFormatter()
        f.dateFormat = "M月"
        return f.string(from: range.from)
    }

    private var st: (sum: Double, orders: Int, pieces: Int) { store.stats(from: range.from, to: range.to) }
    private var pf: (revenue: Double, gain: Double, costPieces: Int, noCostPieces: Int) {
        store.profit(from: range.from, to: range.to)
    }
    private var oldSt: (sum: Double, orders: Int, pieces: Int) { store.stats(from: prevRange.from, to: prevRange.to) }

    private var byQty: [BoardRow] { store.itemBoard(from: range.from, to: range.to, kind: 1) }
    private var byGain: [BoardRow] { store.itemBoard(from: range.from, to: range.to, kind: 2) }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 12) {
                chips

                if st.orders == 0 {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(label + " 还没卖出东西")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(C.ink)
                        Text(ago == 0 ? "开张了就有账了。" : "那一个月没记过销售单 —— 点上面「这个月」看看。")
                            .font(.system(size: 12.5))
                            .foregroundStyle(C.sub)
                    }
                    .cardStyle()
                } else {
                    saleCard
                    gainCard
                    if !byQty.isEmpty { board("卖得最多", byQty, 0) }
                    if !byGain.isEmpty { board("最赚钱", byGain, 1) }
                    tipCard
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
        .background(C.bg)
        .navigationTitle(label + "总结")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var chips: some View {
        HStack(spacing: 8) {
            chip("这个月", 0)
            chip("上个月", 1)
            chip("上上个月", 2)
        }
    }

    private func chip(_ t: String, _ i: Int) -> some View {
        let on = ago == i
        return Button {
            ago = i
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

    private var saleCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("销售额")
                .font(.system(size: 12.5))
                .foregroundStyle(C.sub)
            Text(Money.yuan(st.sum))
                .font(.system(size: 32, weight: .heavy, design: .monospaced))
                .foregroundStyle(C.ink)
                .padding(.top, 4)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
            Text(String(st.orders) + " 单 · " + String(st.pieces) + " 件")
                .font(.system(size: 13))
                .foregroundStyle(C.sub)
            compareLine.padding(.top, 10)
        }
        .cardStyle()
    }

    @ViewBuilder private var compareLine: some View {
        let old = oldSt.sum
        let d = st.sum - old
        let pctv = old > 0 ? d / old * 100 : 0
        if oldSt.orders == 0 {
            Text("上个月没记销售，比不了")
                .font(.system(size: 12.5))
                .foregroundStyle(C.sub.opacity(0.7))
        } else if abs(d) < 0.5 {
            Text("跟上个月基本一样")
                .font(.system(size: 12.5))
                .foregroundStyle(C.sub)
        } else if d > 0 {
            Text("比上个月多 " + Money.yuan(d) + "（涨 " + String(format: "%.0f", pctv) + "%）")
                .font(.system(size: 12.5))
                .foregroundStyle(C.green)
        } else {
            Text("比上个月少 " + Money.yuan(-d) + "（跌 " + String(format: "%.0f", -pctv) + "%）")
                .font(.system(size: 12.5))
                .foregroundStyle(C.orange)
        }
    }

    private var gainCard: some View {
        let margin = pf.revenue > 0 ? pf.gain / pf.revenue * 100 : 0
        var meta = ""
        if pf.revenue > 0 {
            meta = "毛利率 " + String(format: "%.1f", margin) + "%"
        }
        meta += " · 赚到的算在 " + String(pf.costPieces) + " 件上"
        if pf.noCostPieces > 0 {
            meta += "，另 " + String(pf.noCostPieces) + " 件没录进价算不进"
        }
        return VStack(alignment: .leading, spacing: 0) {
            Text("毛利（只算录过进价的）")
                .font(.system(size: 12.5))
                .foregroundStyle(C.sub)
            Text(Money.yuan(pf.gain))
                .font(.system(size: 26, weight: .heavy, design: .monospaced))
                .foregroundStyle(pf.gain >= 0 ? C.green : C.orange)
                .padding(.top, 4)
            Text(meta)
                .font(.system(size: 12.5, design: .monospaced))
                .foregroundStyle(C.sub)
                .padding(.top, 8)
        }
        .cardStyle()
    }

    private func board(_ head: String, _ rows: [BoardRow], _ kind: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(head)
                .font(.system(size: 13.5, weight: .bold))
                .foregroundStyle(C.ink)
            ForEach(Array(rows.prefix(3).enumerated()), id: \.offset) { i, r in
                HStack(spacing: 8) {
                    Text(String(i + 1) + ". " + r.name)
                        .font(.system(size: 14))
                        .foregroundStyle(C.ink)
                        .lineLimit(1)
                    Spacer()
                    if kind == 0 {
                        Text(String(r.qty) + " 件")
                            .font(.system(size: 13.5, design: .monospaced))
                            .foregroundStyle(C.ink)
                    } else {
                        Text(r.gain > 0 ? Money.yuan(r.gain) : (r.money > 0 ? "没录进价" : Money.yuan(0)))
                            .font(.system(size: 13.5, design: .monospaced))
                            .foregroundStyle(r.gain > 0 ? C.green : C.sub)
                    }
                }
                .padding(.top, 9)
            }
        }
        .cardStyle()
    }

    // MARK: 这个月该注意

    private var tips: [(text: String, color: Color)] {
        var out: [(String, Color)] = []
        let old = oldSt.sum
        if oldSt.orders > 0 && old > 0 && st.sum < old * 0.7 {
            out.append(("比上个月少了 " + String(format: "%.0f", (1 - st.sum / old) * 100)
                        + "%，先看看是不是有单没录（收钱吧截屏漏了？）", C.orange))
        }
        if pf.noCostPieces > 0 {
            out.append((String(pf.noCostPieces) + " 件没录进价，毛利是算不全的 —— 去「仓库管理」补一下进价", C.orange))
        }
        let soldSet = Set(byQty.map { $0.code })
        var slow = 0
        var slowMoney = 0.0
        for p in store.products {
            let s = store.stockOf(p.code)
            if s <= 0 { continue }
            if soldSet.contains(p.code) { continue }
            slow += 1
            let c = store.cost[p.code] ?? 0
            if c > 0 { slowMoney += c * Double(s) }
        }
        if slow > 0 {
            out.append((String(slow) + " 种货整月没动"
                        + (slowMoney > 0 ? "，压着 " + Money.yuan(slowMoney) : "")
                        + " —— 打折清一清，钱别死在货上", C.ink))
        }
        let low = store.lowCount()
        if low > 0 {
            out.append((String(low) + " 种货快没了，按这个月的卖法，下个月开头就该补", C.ink))
        }
        if let top = byQty.first {
            out.append(("「" + top.name + "」是这个月的主力，别断货", C.sub))
        }
        return out
    }

    private var tipCard: some View {
        let items = tips
        return VStack(alignment: .leading, spacing: 0) {
            Text("这个月该注意")
                .font(.system(size: 13.5, weight: .bold))
                .foregroundStyle(C.ink)
            if items.isEmpty {
                Text("这个月卖得稳、货也转得动，没什么要盯的。")
                    .font(.system(size: 13))
                    .foregroundStyle(C.green)
                    .padding(.top, 10)
            } else {
                ForEach(Array(items.prefix(4).enumerated()), id: \.offset) { _, t in
                    Text("· " + t.text)
                        .font(.system(size: 12.5))
                        .foregroundStyle(t.color)
                        .padding(.top, 9)
                }
            }
        }
        .cardStyle()
    }
}
