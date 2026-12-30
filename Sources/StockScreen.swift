import SwiftUI

enum StockFilter: String, CaseIterable, Identifiable {
    case all = "全部", low = "缺货", noCost = "没填进价", awaiting = "还没到货"
    var id: String { rawValue }
}

struct StockScreen: View {
    @EnvironmentObject var store: Store
    @State private var query = ""
    @State private var filter: StockFilter = .all
    @State private var editing: Prod? = nil
    @State private var adding = false
    @State private var goPrice = false
    @State private var goChannel = false

    private var list: [Prod] {
        var arr = store.products
        let q = query.trimmingCharacters(in: .whitespaces)
        if !q.isEmpty {
            arr = arr.filter { $0.name.localizedCaseInsensitiveContains(q) || $0.code.contains(q) }
        }
        switch filter {
        case .all: break
        case .low: arr = arr.filter { store.stockOf($0.code) <= store.lowThreshold }
        case .noCost: arr = arr.filter { store.costOf($0.code) == nil }
        case .awaiting: arr = arr.filter { store.isAwaiting($0.code) }
        }
        return arr
    }

    var body: some View {
        Group {
            VStack(spacing: 10) {
                searchBar
                HStack(spacing: 8) {
                    NavigationLink {
                        GradeScreen()
                    } label: {
                        Label("商品分级", systemImage: "square.grid.2x2")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(C.green)
                            .padding(.horizontal, 12)
                            .frame(height: 32)
                            .background(C.greenSoft)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)

                    NavigationLink {
                        SlowScreen()
                    } label: {
                        Label("滞销货", systemImage: "hourglass")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(C.orange)
                            .padding(.horizontal, 12)
                            .frame(height: 32)
                            .background(C.orange.opacity(0.10))
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)

                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 16)
                chips
                summary
                if list.isEmpty {
                    Spacer()
                    Text("这个筛选下没货了").foregroundStyle(C.sub)
                    Spacer()
                } else {
                    List {
                        ForEach(list) { p in
                            row(p)
                                .listRowBackground(C.card)
                                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                    Button(role: .destructive) {
                                        store.deleteProduct(p.code)
                                    } label: { Label("删档案", systemImage: "trash") }
                                    Button {
                                        editing = p
                                    } label: { Label("改", systemImage: "pencil") }
                                    .tint(C.green)
                                }
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                    .background(C.bg)
                }
            }
            .background(C.bg)
            .navigationTitle("商品与库存")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Button("调价（批量改卖价）") { goPrice = true }
                        Button("渠道比价") { goChannel = true }
                        Button("门槛：缺货 ≤ \(store.lowThreshold) 件") {
                            store.lowThreshold = store.lowThreshold == 5 ? 3 : (store.lowThreshold == 3 ? 10 : 5)
                        }
                    } label: { Image(systemName: "ellipsis.circle") }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { adding = true } label: { Image(systemName: "plus") }
                }
            }
            .sheet(item: $editing) { p in
                EditProductSheet(product: p).environmentObject(store)
                    .presentationDetents([.medium])
            }
            .sheet(isPresented: $adding) {
                AddProductSheet().environmentObject(store).presentationDetents([.medium])
            }
            .navigationDestination(isPresented: $goPrice) { PriceScreen() }
            .navigationDestination(isPresented: $goChannel) { ChannelScreen() }
        }
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(C.sub)
            TextField("搜品名或条码", text: $query)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            if !query.isEmpty {
                Button { query = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(C.sub) }
            }
        }
        .padding(12)
        .background(C.card)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(C.line))
        .padding(.horizontal, 16)
    }

    private var chips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(StockFilter.allCases) { f in
                    Button { filter = f } label: {
                        Text(f.rawValue + countSuffix(f))
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(filter == f ? .white : C.ink)
                            .padding(.horizontal, 14).padding(.vertical, 8)
                            .background(filter == f ? C.green : C.card)
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(filter == f ? C.green : C.line))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
        }
    }

    private func countSuffix(_ f: StockFilter) -> String {
        switch f {
        case .all: return " \(store.products.count)"
        case .low: return " \(store.lowStockProducts.count)"
        case .noCost: return " \(store.products.filter { store.costOf($0.code) == nil }.count)"
        case .awaiting: return " \(store.awaiting.count)"
        }
    }

    private var summary: some View {
        let v = store.stockValue
        return HStack {
            Text("压货 " + Money.yuan(v.value))
                .font(.system(size: 14, weight: .semibold)).foregroundStyle(C.ink)
            if v.missing > 0 {
                Text("· \(v.missing) 件没填进价（不算进去）")
                    .font(.system(size: 12)).foregroundStyle(C.orange)
            }
            Spacer()
            Text("共 \(store.products.count) 种")
                .font(.system(size: 12)).foregroundStyle(C.sub)
        }
        .padding(.horizontal, 16)
    }

    private func row(_ p: Prod) -> some View {
        let stock = store.stockOf(p.code)
        let price = store.priceOfProduct(p)
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(p.name).font(.system(size: 16, weight: .semibold)).foregroundStyle(C.ink)
                    .lineLimit(1)
                HStack(spacing: 6) {
                    Text(p.code).font(.system(size: 11, design: .monospaced)).foregroundStyle(C.sub)
                    if store.hasPriceOverride(p.code) {
                        Text("改过价").font(.system(size: 10, weight: .bold)).foregroundStyle(C.orange)
                    }
                    if store.isAwaiting(p.code) {
                        Text("没到货").font(.system(size: 10, weight: .bold)).foregroundStyle(C.sub)
                    }
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(Money.yuan(price))
                    .font(.system(size: 16, weight: .bold, design: .rounded)).foregroundStyle(C.ink)
                Text("进 " + (store.costOf(p.code).map { Money.yuan($0) } ?? "—"))
                    .font(.system(size: 11)).foregroundStyle(C.sub)
            }
            Text("\(stock)")
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(stock <= store.lowThreshold ? C.red : C.green)
                .frame(width: 44)
                .padding(.vertical, 6)
                .background(stock <= store.lowThreshold ? C.red.opacity(0.1) : C.greenSoft)
                .clipShape(RoundedRectangle(cornerRadius: 8))
        }
        .contentShape(Rectangle())
        .onTapGesture { editing = p }
    }
}

// MARK: - 改这件货

struct EditProductSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let product: Prod

    @State private var name = ""
    @State private var price = ""
    @State private var cost = ""
    @State private var stock = ""
    @State private var loaded = false

    var body: some View {
        NavigationStack {
            Form {
                Section("品名") { TextField("品名", text: $name) }
                Section("卖价") {
                    TextField("卖价", text: $price).keyboardType(.decimalPad)
                    if store.hasPriceOverride(product.code) {
                        Button("恢复价签价 \(Money.yuan(product.price))") {
                            store.setPrice(product.code, 0)
                            price = Money.str(product.price)
                        }
                        .foregroundStyle(C.orange)
                    }
                }
                Section("进价（空着就不算库存金额）") {
                    TextField("进价", text: $cost).keyboardType(.decimalPad)
                }
                Section("库存件数") {
                    TextField("件数", text: $stock).keyboardType(.numberPad)
                    if store.isAwaiting(product.code) {
                        Text("这件还挂着“没到货”，填了数就是到货了").font(.system(size: 12)).foregroundStyle(C.sub)
                    }
                }
            }
            .navigationTitle("改货")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("保存") {
                        if !name.isEmpty { store.rename(product.code, to: name) }
                        let pv = Money.parse(price)
                        if pv > 0 { store.setPrice(product.code, pv) }
                        store.setCost(product.code, Money.parse(cost))
                        if let n = Int(stock) { store.setStock(product.code, n) }
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarLeading) { Button("取消") { dismiss() } }
            }
            .onAppear {
                guard !loaded else { return }
                loaded = true
                name = product.name
                price = Money.str(store.priceOfProduct(product))
                cost = store.costOf(product.code).map { Money.str($0) } ?? ""
                stock = store.hasStock(product.code) ? String(store.stockOf(product.code)) : ""
            }
        }
    }
}

// MARK: - 新建

struct AddProductSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var code = ""
    @State private var name = ""
    @State private var price = ""
    @State private var cost = ""
    @State private var stock = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("条码") { TextField("扫码或手输", text: $code).keyboardType(.numberPad) }
                Section("品名") { TextField("比如 冰红茶 500ml", text: $name) }
                Section("卖价") { TextField("卖价", text: $price).keyboardType(.decimalPad) }
                Section("进价") { TextField("进价", text: $cost).keyboardType(.decimalPad) }
                Section("库存") { TextField("件数", text: $stock).keyboardType(.numberPad) }
            }
            .navigationTitle("新货建档")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("存") {
                        let c = Store.norm(code)
                        let p = Prod(code: c, name: name.isEmpty ? "未命名" : name, price: Money.parse(price))
                        store.upsert(p)
                        store.setCost(c, Money.parse(cost))
                        if let n = Int(stock) { store.setStock(c, n) }
                        dismiss()
                    }
                    .disabled(name.isEmpty || Store.norm(code).isEmpty)
                }
                ToolbarItem(placement: .topBarLeading) { Button("取消") { dismiss() } }
            }
        }
    }
}
