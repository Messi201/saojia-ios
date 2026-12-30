import SwiftUI

// 渠道详情（对应安卓 ChannelDetailActivity）：一件货各家批发多少钱、折算到单个、够撑几天
struct ChannelDetailScreen: View {
    @EnvironmentObject var store: Store
    let product: Prod

    @State private var rows: [Chan] = []
    @State private var loaded = false

    private var myPrice: Double { store.priceOfProduct(product) }
    private var daily: Double { store.dailyQty(product.code) }

    private var headLine: String {
        "卖 " + Money.yuan(myPrice) + " · 日均卖 " + String(format: "%.1f", daily) + " 件"
            + " · 库存 " + String(store.stockOf(product.code))
    }

    private var best: Chan? { rows.min { $0.unitPrice < $1.unitPrice } }

    private var compareLine: String {
        guard let b = best, b.unitPrice > 0 else { return "还没录渠道价，先加一家" }
        let unitGain = myPrice - b.unitPrice
        var s = "最便宜 " + b.name + " · 单个 " + Money.yuan(b.unitPrice)
        s += unitGain > 0 ? " · 每件能赚 " + Money.yuan(unitGain) : " · 卖价还低于进价"
        if b.days > 0 { s += " · 一件够 " + String(b.days) + " 天" }
        return s
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(product.name)
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(C.ink)
                    Text(headLine)
                        .font(.system(size: 12.5, design: .monospaced))
                        .foregroundStyle(C.sub)
                    Text(compareLine)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(best == nil ? C.orange : C.green)
                        .padding(.top, 3)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .cardStyle(15)

                if rows.isEmpty {
                    Text("还没录，点下面加一家")
                        .font(.system(size: 14))
                        .foregroundStyle(C.sub)
                        .cardStyle(15)
                }

                ForEach(Array(rows.enumerated()), id: \.offset) { i, ch in
                    chanCard(i, ch)
                }

                Button {
                    rows.append(Chan(name: "", packPrice: 0, qty: 1, unit: "件", days: 7))
                    Feedback.hit()
                } label: {
                    Label("加一家批发商", systemImage: "plus.circle.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(C.green)
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .background(C.greenSoft)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)

                Text("录「一件几件 × 整件价」，算出来的单个成本才能跟卖价比。散买单个价填在整件价里、一件几件写 1 就行。")
                    .font(.system(size: 12))
                    .foregroundStyle(C.sub)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.bottom, 24)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
        }
        .background(C.bg)
        .navigationTitle("渠道详情")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("存") {
                    let clean = rows.filter { !$0.name.trimmingCharacters(in: .whitespaces).isEmpty }
                    store.setChans(product.code, clean, use: clean.first?.days ?? 7)
                    Feedback.ok()
                }
            }
        }
        .onAppear {
            if !loaded {
                rows = store.chansOf(product.code)
                loaded = true
            }
        }
    }

    private func chanCard(_ i: Int, _ ch: Chan) -> some View {
        let isBest = best != nil && ch.name == best!.name && ch.unitPrice == best!.unitPrice
        return VStack(spacing: 10) {
            HStack(spacing: 8) {
                TextField("批发商名字", text: Binding(
                    get: { rows[i].name },
                    set: { rows[i].name = $0 }))
                    .font(.system(size: 16, weight: .semibold))
                if isBest && !rows[i].name.isEmpty {
                    Text("最便宜")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(C.green)
                        .clipShape(Capsule())
                }
                Button {
                    rows.remove(at: i)
                    Feedback.hit()
                } label: {
                    Image(systemName: "trash").foregroundStyle(C.red)
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 8) {
                numField("整件价", value: Binding(
                    get: { rows[i].packPrice },
                    set: { rows[i].packPrice = $0 }))
                numField("一件几" + rows[i].unit, value: Binding(
                    get: { Double(rows[i].qty) },
                    set: { rows[i].qty = max(1, Int($0)) }))
            }

            HStack(spacing: 8) {
                numField("一件够用几天", value: Binding(
                    get: { Double(rows[i].days) },
                    set: { rows[i].days = max(0, Int($0)) }))
                VStack(alignment: .leading, spacing: 2) {
                    Text("单个 " + Money.yuan(rows[i].unitPrice))
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(C.green)
                    Text(rows[i].days > 0
                         ? "每天摊 " + Money.yuan(rows[i].perDayCost)
                         : "一天卖 " + String(format: "%.1f", daily) + " 件")
                        .font(.system(size: 11))
                        .foregroundStyle(C.sub)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(8)
                .background(C.greenSoft)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
        }
        .cardStyle(14)
    }

    private func numField(_ label: String, value: Binding<Double>) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(C.sub)
            TextField("0", value: value, format: .number)
                .keyboardType(.decimalPad)
                .font(.system(size: 15, design: .monospaced))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(9)
        .background(C.bg)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}
