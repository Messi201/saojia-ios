import SwiftUI

/// 调价：卖价跟价签价分开，改过的一眼就能看出来
struct PriceScreen: View {
    @EnvironmentObject var store: Store
    @State private var query = ""
    @State private var editing: Prod? = nil
    @State private var percent = ""
    @State private var showBulk = false
    @State private var bulkUp = true

    private var list: [Prod] {
        let q = query.trimmingCharacters(in: .whitespaces)
        let base = q.isEmpty ? store.products
            : store.products.filter { $0.name.localizedCaseInsensitiveContains(q) || $0.code.contains(q) }
        return base.sorted { a, b in
            let ca = store.hasPriceOverride(a.code) ? 0 : 1
            let cb = store.hasPriceOverride(b.code) ? 0 : 1
            if ca != cb { return ca > cb }
            return a.name < b.name
        }
    }

    private var changed: Int { store.products.filter { store.hasPriceOverride($0.code) }.count }

    var body: some View {
        Group {
            VStack(spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(C.sub)
                    TextField("搜商品", text: $query)
                }
                .padding(12).background(C.card)
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(C.line))
                .padding(.horizontal, 16)

                HStack {
                    Text("改过价的 \(changed) 种").font(.system(size: 13, weight: .semibold)).foregroundStyle(C.orange)
                    Spacer()
                    NavigationLink {
                        BarcodeScreen()
                    } label: {
                        Text("散装条码")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(C.orange)
                    }
                    .buttonStyle(.plain)
                    Button("整体调") { showBulk = true }
                        .font(.system(size: 13, weight: .semibold)).foregroundStyle(C.green)
                }
                .padding(.horizontal, 16)

                List {
                    ForEach(list) { p in
                        let price = store.priceOfProduct(p)
                        let cost = store.costOf(p.code)
                        Button { editing = p } label: {
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(p.name).font(.system(size: 16, weight: .semibold)).foregroundStyle(C.ink)
                                        .lineLimit(1)
                                    HStack(spacing: 6) {
                                        Text("价签 " + Money.yuan(p.price))
                                        if let c = cost {
                                            Text("· 进 " + Money.yuan(c))
                                            Text("· 毛利 " + Money.yuan(price - c))
                                                .foregroundStyle(price - c > 0 ? C.green : C.red)
                                        }
                                        if store.hasPriceOverride(p.code) {
                                            Text("· 改过").foregroundStyle(C.orange)
                                        }
                                    }
                                    .font(.system(size: 11)).foregroundStyle(C.sub)
                                }
                                Spacer()
                                Text(Money.yuan(price))
                                    .font(.system(size: 18, weight: .heavy, design: .rounded))
                                    .foregroundStyle(store.hasPriceOverride(p.code) ? C.orange : C.ink)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(C.card)
                        .swipeActions(edge: .trailing) {
                            Button {
                                store.setPrice(p.code, 0)
                            } label: { Label("恢复价签", systemImage: "arrow.uturn.backward") }
                            .tint(C.sub)
                        }
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .background(C.bg)
            }
            .background(C.bg)
            .navigationTitle("调价")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(item: $editing) { p in
                QuickPriceSheet(product: p).environmentObject(store).presentationDetents([.height(300)])
            }
            .sheet(isPresented: $showBulk) { bulkSheet.presentationDetents([.height(340)]) }
        }
    }

    private var bulkSheet: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Picker("", selection: $bulkUp) {
                    Text("往上调").tag(true)
                    Text("往下调").tag(false)
                }
                .pickerStyle(.segmented)

                HStack {
                    TextField("百分之几", text: $percent).keyboardType(.decimalPad)
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .multilineTextAlignment(.center)
                        .padding().background(C.bg).clipShape(RoundedRectangle(cornerRadius: 12))
                    Text("%").font(.system(size: 24, weight: .bold)).foregroundStyle(C.sub)
                }
                .padding(.horizontal, 16)

                Text("会把现在所有商品的卖价按这个比例改一遍，价签价不动")
                    .font(.system(size: 12)).foregroundStyle(C.sub)

                HStack(spacing: 12) {
                    Button("全恢复价签") {
                        for p in store.products { store.setPrice(p.code, 0) }
                        showBulk = false
                    }
                    .buttonStyle(GhostButtonStyle())
                    Button("改") { applyBulk() }
                        .buttonStyle(MainButtonStyle())
                        .disabled(Money.parse(percent) <= 0)
                }
                .padding(.horizontal, 16)
                Spacer()
            }
            .padding(.top, 12)
            .background(C.bg)
            .navigationTitle("整体调价")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func applyBulk() {
        let k = Money.parse(percent) / 100
        for p in store.products {
            let cur = store.priceOfProduct(p)
            let next = bulkUp ? cur * (1 + k) : cur * (1 - k)
            store.setPrice(p.code, Money.round2(max(0.01, next)))
        }
        percent = ""
        showBulk = false
    }
}

struct QuickPriceSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let product: Prod
    @State private var text = ""

    private let fast: [Double] = [0.5, 1, 2, 5, 10]

    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                Text(product.name).font(.system(size: 17, weight: .bold)).foregroundStyle(C.ink)
                Text("价签价 " + Money.yuan(product.price)).font(.system(size: 12)).foregroundStyle(C.sub)
                TextField("新卖价", text: $text)
                    .keyboardType(.decimalPad)
                    .font(.system(size: 34, weight: .heavy, design: .rounded))
                    .multilineTextAlignment(.center)
                    .padding().background(C.bg).clipShape(RoundedRectangle(cornerRadius: 12))
                HStack(spacing: 8) {
                    ForEach(fast, id: \.self) { d in
                        Button("+\(Money.str(d))") {
                            text = Money.str(Money.parse(text.isEmpty ? Money.str(store.priceOfProduct(product)) : text) + d)
                        }
                        .font(.system(size: 14, weight: .semibold)).foregroundStyle(C.green)
                        .padding(.horizontal, 10).padding(.vertical, 7)
                        .background(C.greenSoft).clipShape(Capsule())
                    }
                }
                HStack(spacing: 12) {
                    Button("恢复价签") {
                        store.setPrice(product.code, 0)
                        dismiss()
                    }
                    .buttonStyle(GhostButtonStyle())
                    Button("改") {
                        store.setPrice(product.code, Money.parse(text))
                        dismiss()
                    }
                    .buttonStyle(MainButtonStyle())
                    .disabled(Money.parse(text) <= 0)
                }
            }
            .padding(16)
            .background(C.bg)
            .navigationTitle("改卖价")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear { text = Money.str(store.priceOfProduct(product)) }
        }
    }
}
