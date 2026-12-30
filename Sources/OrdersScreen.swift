import SwiftUI

struct OrdersScreen: View {
    @EnvironmentObject var store: Store
    @State private var query = ""
    @State private var detail: Order? = nil
    @State private var manual = false

    private var groups: [DayGroup] {
        let q = query.trimmingCharacters(in: .whitespaces)
        return store.groupedOrders.filter { g in
            q.isEmpty || g.orders.contains { o in
                o.items.contains { $0.n.localizedCaseInsensitiveContains(q) } || o.noText.contains(q)
            }
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(C.sub)
                    TextField("搜商品名或单号", text: $query)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
                .padding(12)
                .background(C.card)
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(C.line))
                .padding(.horizontal, 16)

                if groups.isEmpty {
                    Spacer()
                    Text("没有单").foregroundStyle(C.sub)
                    Spacer()
                } else {
                    ScrollView {
                        LazyVStack(spacing: 12, pinnedViews: []) {
                            ForEach(groups) { g in
                                dayHeader(g)
                                ForEach(g.orders.sorted { $0.at > $1.at }) { o in
                                    orderRow(o)
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 20)
                    }
                }
            }
            .background(C.bg)
            .navigationTitle("订单管理")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { manual = true } label: { Image(systemName: "square.and.pencil") }
                }
            }
            .sheet(item: $detail) { o in
                OrderDetailSheet(order: o).environmentObject(store).presentationDetents([.medium, .large])
            }
            .sheet(isPresented: $manual) {
                ManualOrderSheet().environmentObject(store).presentationDetents([.large])
            }
        }
    }

    private func dayHeader(_ g: DayGroup) -> some View {
        HStack {
            Text(Fmt.dayLabel(g.day))
                .font(.system(size: 15, weight: .bold)).foregroundStyle(C.ink)
            Spacer()
            Text("\(g.count) 单 · " + Money.yuan(g.total))
                .font(.system(size: 13, weight: .semibold)).foregroundStyle(C.green)
        }
        .padding(.top, 6)
    }

    private func orderRow(_ o: Order) -> some View {
        Button { detail = o } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(Fmt.hm.string(from: o.at))
                            .font(.system(size: 14, weight: .bold)).foregroundStyle(C.ink)
                        Text(o.displayPay.label)
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(o.displayPay == .cash ? C.orange : C.green)
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background((o.displayPay == .cash ? C.orange : C.green).opacity(0.12))
                            .clipShape(Capsule())
                        if o.noText.hasPrefix("W") {
                            Text("手工").font(.system(size: 10, weight: .bold)).foregroundStyle(C.sub)
                        }
                        if o.ext {
                            Text("认单").font(.system(size: 10, weight: .bold)).foregroundStyle(C.sub)
                        }
                    }
                    Text(o.items.map { $0.n + "×\($0.q)" }.joined(separator: "、"))
                        .font(.system(size: 13)).foregroundStyle(C.sub).lineLimit(1)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(Money.yuan(o.total))
                        .font(.system(size: 18, weight: .bold, design: .rounded)).foregroundStyle(C.ink)
                    Text("\(o.count) 件").font(.system(size: 11)).foregroundStyle(C.sub)
                }
            }
            .cardStyle(14)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 单详情（退单 / 删单 两件事分开）

struct OrderDetailSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let order: Order

    @State private var askPwd = false
    @State private var pwd = ""
    @State private var pendingAction: String? = nil
    @State private var resultText: String? = nil

    private var subLine: String {
        let t: String = Fmt.mdhm.string(from: order.at)
        let p: String = order.displayPay.label
        return t + " · " + p
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    VStack(spacing: 6) {
                        Text(Money.yuan(order.total))
                            .font(.system(size: 38, weight: .heavy, design: .rounded)).foregroundStyle(C.green)
                        Text(subLine)
                            .font(.system(size: 13)).foregroundStyle(C.sub)
                        Text("单号 " + order.noText).font(.system(size: 12, design: .monospaced)).foregroundStyle(C.sub)
                    }
                    .frame(maxWidth: .infinity)
                    .cardStyle(18)

                    ForEach(order.items) { it in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(it.n).font(.system(size: 15, weight: .medium)).foregroundStyle(C.ink)
                                Text("\(Money.yuan(it.p)) × \(it.q)").font(.system(size: 12)).foregroundStyle(C.sub)
                            }
                            Spacer()
                            Text(Money.yuan(it.p * Double(it.q)))
                                .font(.system(size: 15, weight: .bold)).foregroundStyle(C.ink)
                        }
                        .cardStyle(12)
                    }

                    if let w = order.why {
                        HStack {
                            Text("少收原因").font(.system(size: 13)).foregroundStyle(C.sub)
                            Spacer()
                            Text(w).font(.system(size: 14, weight: .semibold)).foregroundStyle(C.orange)
                        }
                        .cardStyle(12)
                    }

                    if order.refunded {
                        Label("这单已退掉", systemImage: "arrow.uturn.backward")
                            .foregroundStyle(C.red).cardStyle(12)
                    }

                    VStack(spacing: 10) {
                        Button("退掉这单（货退回库存）") {
                            ask("refund")
                        }
                        .buttonStyle(GhostButtonStyle())
                        .disabled(order.refunded)

                        Button("只删记录（不动库存）") {
                            ask("delete")
                        }
                        .foregroundStyle(C.red)
                        .buttonStyle(GhostButtonStyle())
                    }
                    .padding(.top, 4)
                }
                .padding(16)
            }
            .background(C.bg)
            .navigationTitle("单详情")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("关了") { dismiss() } }
            }
            .alert("要密码", isPresented: $askPwd) {
                SecureField("密码", text: $pwd)
                Button("取消", role: .cancel) { pwd = "" }
                Button("确认") {
                    run(pwd)
                    pwd = ""
                }
            } message: {
                Text(pendingAction == "refund" ? "退单会把货加回库存，要密码确认" : "删记录不退货、不加库存，要密码确认")
            }
            .alert("没密码", isPresented: Binding(get: { resultText == "nopwd" }, set: { if !$0 { resultText = nil } })) {
                Button("知道了") { resultText = nil }
            } message: {
                Text("还没设过管理密码，先去「我的 → 管理密码」设一个")
            }
            .alert("密码不对", isPresented: Binding(get: { resultText == "bad" }, set: { if !$0 { resultText = nil } })) {
                Button("重来") { resultText = nil }
            }
        }
    }

    private func ask(_ action: String) {
        if !store.hasAdminPwd {
            resultText = "nopwd"
            return
        }
        pendingAction = action
        askPwd = true
    }

    private func run(_ p: String) {
        guard store.checkAdminPwd(p) else { resultText = "bad"; return }
        if pendingAction == "refund" {
            store.refund(order)
        } else {
            store.deleteRecord(order)
        }
        dismiss()
    }
}

// MARK: - 手工补录

struct ManualOrderSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var picked: [Line] = []
    @State private var pay: Pay = .sqb
    @State private var cutStock = true

    private var results: [Prod] {
        let q = query.trimmingCharacters(in: .whitespaces)
        if q.isEmpty { return Array(store.products.prefix(12)) }
        return store.products.filter { $0.name.localizedCaseInsensitiveContains(q) || $0.code.contains(q) }.prefix(12).map { $0 }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(C.sub)
                    TextField("搜商品加进来", text: $query)
                }
                .padding(10).background(C.card)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .padding(.horizontal, 16)

                List {
                    Section("加了这些") {
                        if picked.isEmpty {
                            Text("还没加").foregroundStyle(C.sub).listRowBackground(C.card)
                        }
                        ForEach(picked) { l in
                            HStack {
                                Text(l.name).foregroundStyle(C.ink)
                                Spacer()
                                Text(Money.yuan(l.amount)).foregroundStyle(C.ink)
                                Text("×\(l.qty)").foregroundStyle(C.sub)
                            }
                            .listRowBackground(C.card)
                        }
                        .onDelete { idx in
                            for i in idx { picked.remove(at: i) }
                        }
                    }
                    Section("点一下加") {
                        ForEach(results) { p in
                            Button {
                                addLine(p)
                            } label: {
                                HStack {
                                    Text(p.name).foregroundStyle(C.ink)
                                    Spacer()
                                    Text(Money.yuan(store.priceOfProduct(p))).foregroundStyle(C.sub)
                                }
                            }
                            .listRowBackground(C.card)
                        }
                    }
                    Section("要不要一起扣库存") {
                        Toggle("记上就扣库存", isOn: $cutStock)
                            .listRowBackground(C.card)
                    }
                    Section("付款方式") {
                        HStack(spacing: 10) {
                            ForEach(Pay.allCases) { p in
                                Button { pay = p } label: { PayChip(title: p.label, selected: pay == p) }
                                    .buttonStyle(.plain)
                            }
                        }
                        .listRowBackground(C.card)
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)

                HStack {
                    Text("合计 " + Money.yuan(picked.reduce(0) { $0 + $1.amount }))
                        .font(.system(size: 17, weight: .bold)).foregroundStyle(C.ink)
                    Spacer()
                    Button("记上这单") {
                        store.checkoutManual(lines: picked, at: Date(), cutStock: cutStock,
                                             pay: pay, received: 0, why: nil)
                        dismiss()
                    }
                    .buttonStyle(MainButtonStyle())
                    .frame(width: 140)
                    .disabled(picked.isEmpty)
                }
                .padding(16)
                .background(C.card)
            }
            .background(C.bg)
            .navigationTitle("手工补录")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("取消") { dismiss() } }
            }
        }
    }

    private func addLine(_ p: Prod) {
        let price = store.priceOfProduct(p)
        if let i = picked.firstIndex(where: { $0.code == p.code }) {
            picked[i].qty += 1
        } else {
            picked.append(Line(code: p.code, name: p.name, price: price, qty: 1))
        }
    }
}
