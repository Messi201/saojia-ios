import SwiftUI

/// 补货单：缺的货先挂「还没到货」，点了「到货了 → 入库」才写库存和进价
struct ReplenScreen: View {
    @EnvironmentObject var store: Store
    @State private var tab: Int = 0
    @State private var arriving: Prod? = nil

    private var waiting: [Prod] { store.products.filter { store.isAwaiting($0.code) } }

    private var suggest: [Prod] {
        store.products
            .filter { !store.isAwaiting($0.code) && store.stockOf($0.code) <= store.lowThreshold }
            .sorted { store.stockOf($0.code) < store.stockOf($1.code) }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 10) {
                Picker("", selection: $tab) {
                    Text("还没到货 \(waiting.count)").tag(0)
                    Text("该补了 \(suggest.count)").tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)

                if tab == 0 {
                    if waiting.isEmpty {
                        Spacer()
                        VStack(spacing: 8) {
                            Image(systemName: "shippingbox").font(.system(size: 40)).foregroundStyle(C.line)
                            Text("没挂着的货").foregroundStyle(C.sub)
                            Text("去「该补了」里点加进补货单").font(.system(size: 13)).foregroundStyle(C.sub)
                        }
                        Spacer()
                    } else {
                        ScrollView {
                            VStack(spacing: 10) {
                                ForEach(waiting) { p in
                                    HStack(spacing: 12) {
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(p.name).font(.system(size: 16, weight: .semibold)).foregroundStyle(C.ink)
                                            HStack(spacing: 6) {
                                                Text("现在 \(store.stockOf(p.code)) 件")
                                                Text("· 日均 " + String(format: "%.1f", store.dailyQty(p.code)))
                                                if let c = store.costOf(p.code) {
                                                    Text("· 上次进价 " + Money.yuan(c))
                                                } else {
                                                    Text("· 进价没填").foregroundStyle(C.orange)
                                                }
                                            }
                                            .font(.system(size: 12)).foregroundStyle(C.sub)
                                        }
                                        Spacer()
                                        Button("到货了") { arriving = p }
                                            .font(.system(size: 14, weight: .bold)).foregroundStyle(.white)
                                            .padding(.horizontal, 14).padding(.vertical, 9)
                                            .background(C.green).clipShape(Capsule())
                                            .buttonStyle(.plain)
                                    }
                                    .cardStyle(14)
                                }
                                Text("没到货不算库存金额、不算可卖天数")
                                    .font(.system(size: 12)).foregroundStyle(C.sub)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .padding(16)
                        }
                    }
                } else {
                    ScrollView {
                        VStack(spacing: 10) {
                            if suggest.isEmpty {
                                Text("没有低于 \(store.lowThreshold) 件的货")
                                    .font(.system(size: 14)).foregroundStyle(C.sub).padding(.top, 40)
                            }
                            ForEach(suggest) { p in
                                HStack(spacing: 12) {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(p.name).font(.system(size: 16, weight: .semibold)).foregroundStyle(C.ink)
                                        Text("剩 \(store.stockOf(p.code)) 件 · 建议补 \(suggestQty(p)) 件")
                                            .font(.system(size: 12)).foregroundStyle(C.sub)
                                    }
                                    Spacer()
                                    Button("加进补货") { store.setAwaiting(p.code, true) }
                                        .font(.system(size: 13, weight: .bold)).foregroundStyle(C.green)
                                        .padding(.horizontal, 12).padding(.vertical, 8)
                                        .background(C.greenSoft).clipShape(Capsule())
                                        .buttonStyle(.plain)
                                }
                                .cardStyle(14)
                            }
                        }
                        .padding(16)
                    }
                }
            }
            .background(C.bg)
            .navigationTitle("补货单")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Button("门槛：剩 ≤ \(store.lowThreshold) 件算该补") {
                            store.lowThreshold = store.lowThreshold == 5 ? 3 : (store.lowThreshold == 3 ? 10 : 5)
                        }
                    } label: { Image(systemName: "slider.horizontal.3") }
                }
            }
            .sheet(item: $arriving) { p in
                ArriveSheet(product: p).environmentObject(store).presentationDetents([.medium])
            }
        }
    }

    /// 建议量：够卖 7 天，减掉手上剩的
    private func suggestQty(_ p: Prod) -> Int {
        let need = store.dailyQty(p.code) * 7 - Double(store.stockOf(p.code))
        return max(1, Int(need.rounded(.up)))
    }
}

struct ArriveSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let product: Prod

    @State private var qty = ""
    @State private var cost = ""
    @State private var addMode = true

    var body: some View {
        NavigationStack {
            Form {
                Section(product.name) {
                    Text("上次进价 " + (store.costOf(product.code).map { Money.yuan($0) } ?? "没填"))
                        .font(.system(size: 13)).foregroundStyle(C.sub)
                }
                Section("到货多少件") {
                    TextField("件数", text: $qty).keyboardType(.numberPad)
                }
                Section("进价（单个多少钱，填了才算库存金额）") {
                    TextField("进价", text: $cost).keyboardType(.decimalPad)
                }
                Section {
                    Toggle("加进现有库存", isOn: $addMode)
                }
            }
            .navigationTitle("到货入库")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("入库") {
                        let n = Int(qty) ?? 0
                        let base = addMode ? store.stockOf(product.code) : 0
                        store.setStock(product.code, base + n)
                        if Money.parse(cost) > 0 { store.setCost(product.code, Money.parse(cost)) }
                        store.setAwaiting(product.code, false)
                        dismiss()
                    }
                    .disabled(Int(qty) == nil)
                }
                ToolbarItem(placement: .topBarLeading) { Button("取消") { dismiss() } }
            }
        }
    }
}
