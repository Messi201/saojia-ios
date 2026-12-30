import SwiftUI

/// 渠道比价：同一件货各家批发多少钱，折算到单个、还能撑几天
struct ChannelScreen: View {
    @EnvironmentObject var store: Store
    @State private var query = ""
    @State private var editing: Prod? = nil

    private var list: [Prod] {
        let q = query.trimmingCharacters(in: .whitespaces)
        let base = q.isEmpty ? store.products
            : store.products.filter { $0.name.localizedCaseInsensitiveContains(q) }
        // 录过渠道价的排前面，其次按名字
        return base.sorted { a, b in
            let ca = store.chansOf(a.code).isEmpty ? 1 : 0
            let cb = store.chansOf(b.code).isEmpty ? 1 : 0
            if ca != cb { return ca < cb }
            return a.name < b.name
        }
    }

    private func chanLine(_ best: Chan?, _ n: Int) -> String {
        let name: String = best?.name ?? ""
        let unit: Double = best?.unitPrice ?? 0
        return "最便宜 " + name + " · 单个 " + Money.yuan(unit) + " · " + String(n) + " 家"
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(C.sub)
                    TextField("搜商品，录它各家的进货价", text: $query)
                        .textInputAutocapitalization(.never)
                }
                .padding(12).background(C.card)
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(C.line))
                .padding(.horizontal, 16)

                HStack {
                    Text("整件价 ÷ 件内数量 = 单个成本")
                        .font(.system(size: 12)).foregroundStyle(C.sub)
                    Spacer()
                    Text("录了 \(store.products.filter { !store.chansOf($0.code).isEmpty }.count) 种")
                        .font(.system(size: 12)).foregroundStyle(C.green)
                }
                .padding(.horizontal, 16)

                List {
                    ForEach(list) { p in
                        Button { editing = p } label: {
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(p.name).font(.system(size: 16, weight: .semibold)).foregroundStyle(C.ink)
                                        .lineLimit(1)
                                    let cs = store.chansOf(p.code)
                                    if cs.isEmpty {
                                        Text("还没录渠道价").font(.system(size: 12)).foregroundStyle(C.orange)
                                    } else {
                                        let best = cs.min { $0.unitPrice < $1.unitPrice }
                                        Text(chanLine(best, cs.count))
                                            .font(.system(size: 12)).foregroundStyle(C.sub)
                                    }
                                }
                                Spacer()
                                Text(Money.yuan(store.priceOfProduct(p)))
                                    .font(.system(size: 15, weight: .bold, design: .rounded)).foregroundStyle(C.ink)
                                Image(systemName: "chevron.right").font(.system(size: 12)).foregroundStyle(C.line)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(C.card)
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .background(C.bg)
            }
            .background(C.bg)
            .navigationTitle("渠道比价")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(item: $editing) { p in
                ChannelSheet(product: p).environmentObject(store).presentationDetents([.large])
            }
        }
    }
}

struct ChannelSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let product: Prod

    @State private var rows: [Chan] = []
    @State private var useDays = 7
    @State private var loaded = false

    private var headLine: String {
        let price: String = Money.yuan(store.priceOfProduct(product))
        let q: String = String(format: "%.1f", store.dailyQty(product.code))
        return "卖 " + price + " · 日均卖 " + q + " 件"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(product.name).font(.system(size: 18, weight: .bold)).foregroundStyle(C.ink)
                        Text(headLine)
                            .font(.system(size: 13)).foregroundStyle(C.sub)
                    }
                    .cardStyle(14)

                    if rows.isEmpty {
                        Text("还没录，点下面加一家")
                            .font(.system(size: 14)).foregroundStyle(C.sub)
                            .frame(maxWidth: .infinity).cardStyle(14)
                    }

                    ForEach(Array(rows.enumerated()), id: \.offset) { i, ch in
                        VStack(spacing: 10) {
                            HStack {
                                TextField("批发商名字", text: Binding(
                                    get: { rows[i].name },
                                    set: { rows[i].name = $0 }))
                                    .font(.system(size: 16, weight: .semibold))
                                Spacer()
                                Button {
                                    rows.remove(at: i)
                                } label: { Image(systemName: "trash").foregroundStyle(C.red) }
                                    .buttonStyle(.plain)
                            }
                            HStack(spacing: 8) {
                                numField("整件价", value: Binding(
                                    get: { rows[i].packPrice },
                                    set: { rows[i].packPrice = $0 }))
                                numField("一件几\(rows[i].unit)", value: Binding(
                                    get: { Double(rows[i].qty) },
                                    set: { rows[i].qty = max(1, Int($0)) }))
                            }
                            HStack(spacing: 8) {
                                numField("一件够用几天", value: Binding(
                                    get: { Double(rows[i].days) },
                                    set: { rows[i].days = max(0, Int($0)) }))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("单个 " + Money.yuan(rows[i].unitPrice))
                                        .font(.system(size: 14, weight: .bold)).foregroundStyle(C.green)
                                    Text(rows[i].days > 0
                                         ? "每天摊 " + Money.yuan(rows[i].perDayCost)
                                         : "一天卖 " + String(format: "%.1f", store.dailyQty(product.code)) + " 件")
                                        .font(.system(size: 11)).foregroundStyle(C.sub)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(8).background(C.greenSoft)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                        }
                        .cardStyle(14)
                    }

                    Button {
                        rows.append(Chan(name: "", packPrice: 0, qty: 1, unit: "件", days: useDays))
                    } label: {
                        Label("加一家批发商", systemImage: "plus.circle.fill")
                            .font(.system(size: 15, weight: .semibold)).foregroundStyle(C.green)
                            .frame(maxWidth: .infinity).frame(height: 46)
                            .background(C.greenSoft).clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)

                    Text("提示：录了「一件几包 × 整件价」，算出来的单个成本才能跟卖价比")
                        .font(.system(size: 12)).foregroundStyle(C.sub)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(16)
            }
            .background(C.bg)
            .navigationTitle("渠道价")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("存") {
                        let clean = rows.filter { !$0.name.trimmingCharacters(in: .whitespaces).isEmpty }
                        store.setChans(product.code, clean, use: useDays)
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarLeading) { Button("取消") { dismiss() } }
            }
            .onAppear {
                guard !loaded else { return }
                loaded = true
                rows = store.chansOf(product.code)
                if rows.isEmpty {
                    rows = [Chan(name: "", packPrice: 0, qty: 1, unit: "件", days: 7)]
                }
            }
        }
    }

    private func numField(_ title: String, value: Binding<Double>) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.system(size: 11)).foregroundStyle(C.sub)
            TextField("0", value: value, format: .number)
                .keyboardType(.decimalPad)
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .padding(8).background(C.bg)
                .clipShape(RoundedRectangle(cornerRadius: 8))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
