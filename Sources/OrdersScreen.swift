import SwiftUI

struct OrdersScreen: View {
    @EnvironmentObject var store: Store
    @State private var query = ""
    @State private var detail: Order? = nil
    @State private var manual = false

    private var groups: [DayGroup] {
        let q: String = query.trimmingCharacters(in: .whitespaces)
        if q.isEmpty { return store.groupedOrders }
        return store.groupedOrders.filter { g in
            g.orders.contains { o in
                o.items.contains { $0.n.localizedCaseInsensitiveContains(q) || $0.c.contains(q) }
            }
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 10) {
                searchBar
                content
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
                OrderDetailSheet(order: o)
                    .environmentObject(store)
                    .presentationDetents([.medium, .large])
            }
            .sheet(isPresented: $manual) {
                ManualOrderSheet()
                    .environmentObject(store)
                    .presentationDetents([.large])
            }
        }
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(C.sub)
            TextField("搜商品名或条码", text: $query)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
        }
        .padding(12)
        .background(C.card)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(C.line))
        .padding(.horizontal, 16)
    }

    @ViewBuilder private var content: some View {
        if groups.isEmpty {
            Spacer()
            Text("没有单").foregroundStyle(C.sub)
            Spacer()
        } else {
            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(groups) { g in
                        DayHeader(group: g)
                        ForEach(g.orders) { o in
                            Button { detail = o } label: { OrderRow(order: o) }
                                .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
        }
    }
}

struct DayHeader: View {
    let group: DayGroup
    private var line: String {
        let n: String = String(group.orders.count)
        let money: String = Money.yuan(group.total)
        return n + " 单 · " + money
    }
    var body: some View {
        HStack {
            Text(Fmt.dayLabel(group.day))
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(C.ink)
            Spacer()
            Text(line)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(C.green)
        }
        .padding(.top, 6)
    }
}

struct OrderRow: View {
    let order: Order

    private var payColor: Color { order.displayPay == .cash ? C.orange : C.green }
    private var itemsLine: String {
        order.items.map { $0.n + "×" + String($0.q) }.joined(separator: "、")
    }
    private var countLine: String { String(order.count) + " 件" }

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                headLine
                Text(itemsLine)
                    .font(.system(size: 13))
                    .foregroundStyle(C.sub)
                    .lineLimit(1)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(Money.yuan(order.total))
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(C.ink)
                Text(countLine)
                    .font(.system(size: 11))
                    .foregroundStyle(C.sub)
            }
        }
        .cardStyle(14)
    }

    private var headLine: some View {
        HStack(spacing: 6) {
            Text(Fmt.hm.string(from: order.at))
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(C.ink)
            Text(order.displayPay.label)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(payColor)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(payColor.opacity(0.12))
                .clipShape(Capsule())
            if order.manual { tag("手工") }
            if order.ext { tag("认单") }
            if order.refunded { tag("退过") }
        }
    }

    private func tag(_ t: String) -> some View {
        Text(t)
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(C.sub)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(C.bg)
            .clipShape(Capsule())
    }
}

// MARK: - 单详情：退单和删记录分开两个动作

struct OrderDetailSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let order: Order

    @State private var askPwd = false
    @State private var pwd = ""
    @State private var pendingAction = ""
    @State private var noPwdAlert = false
    @State private var badPwdAlert = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    headCard
                    itemsCard
                    if let w = order.why { whyCard(w) }
                    if order.refunded { refundedCard }
                    actionCard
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
            .alert("还没设密码", isPresented: $noPwdAlert) {
                Button("知道了") {}
            } message: {
                Text("先去「我的 → 管理密码」设一个")
            }
            .alert("密码不对", isPresented: $badPwdAlert) {
                Button("重来") {}
            }
        }
    }

    private var subLine: String {
        let t: String = Fmt.mdhm.string(from: order.at)
        let p: String = order.displayPay.label
        return t + " · " + p
    }

    private var noLine: String { "单号 " + order.noText }

    private var headCard: some View {
        VStack(spacing: 6) {
            Text(Money.yuan(order.total))
                .font(.system(size: 38, weight: .heavy, design: .rounded))
                .foregroundStyle(C.green)
            Text(subLine)
                .font(.system(size: 13))
                .foregroundStyle(C.sub)
            Text(noLine)
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(C.sub)
        }
        .frame(maxWidth: .infinity)
        .cardStyle(18)
    }

    private var itemsCard: some View {
        VStack(spacing: 8) {
            ForEach(order.items, id: \.c) { it in
                OrderItemRow(item: it)
            }
        }
    }

    private func whyCard(_ w: String) -> some View {
        HStack {
            Text("少收原因").font(.system(size: 13)).foregroundStyle(C.sub)
            Spacer()
            Text(w).font(.system(size: 14, weight: .semibold)).foregroundStyle(C.orange)
        }
        .cardStyle(12)
    }

    private var refundedCard: some View {
        Text("这单已经退过了")
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(C.red)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardStyle(12)
    }

    private var actionCard: some View {
        VStack(spacing: 10) {
            Button("退掉这单（货退回库存）") { ask("refund") }
                .buttonStyle(GhostButtonStyle())
                .disabled(order.refunded)
            Button("只删记录（不动库存）") { ask("delete") }
                .foregroundStyle(C.red)
                .buttonStyle(GhostButtonStyle())
        }
        .padding(.top, 4)
    }

    private func ask(_ action: String) {
        if !store.hasAdminPwd {
            noPwdAlert = true
            return
        }
        pendingAction = action
        askPwd = true
    }

    private func run(_ p: String) {
        guard store.checkAdminPwd(p) else {
            badPwdAlert = true
            return
        }
        if pendingAction == "refund" {
            store.refund(order)
        } else {
            store.deleteRecord(order)
        }
        dismiss()
    }
}

struct OrderItemRow: View {
    let item: OrderItem

    private var unitLine: String {
        let p: String = Money.yuan(item.p)
        let q: String = String(item.q)
        return p + " × " + q
    }
    private var amount: Double { item.p * Double(item.q) }

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.n).font(.system(size: 15, weight: .medium)).foregroundStyle(C.ink)
                Text(unitLine).font(.system(size: 12)).foregroundStyle(C.sub)
            }
            Spacer()
            Text(Money.yuan(amount))
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(C.ink)
        }
        .cardStyle(12)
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
        let q: String = query.trimmingCharacters(in: .whitespaces)
        if q.isEmpty { return Array(store.products.prefix(12)) }
        let hit = store.products.filter {
            $0.name.localizedCaseInsensitiveContains(q) || $0.code.contains(q)
        }
        return Array(hit.prefix(12))
    }

    private var total: Double { picked.reduce(0) { $0 + $1.amount } }
    private var totalLine: String { "合计 " + Money.yuan(total) }

    var body: some View {
        NavigationStack {
            VStack(spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(C.sub)
                    TextField("搜商品加进来", text: $query)
                }
                .padding(10)
                .background(C.card)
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
                                Text("×" + String(l.qty)).foregroundStyle(C.sub)
                                Text(Money.yuan(l.amount)).foregroundStyle(C.ink)
                            }
                            .listRowBackground(C.card)
                        }
                        .onDelete { idx in
                            picked.remove(atOffsets: idx)
                        }
                    }
                    Section("点一下加") {
                        ForEach(results) { p in
                            Button { addLine(p) } label: {
                                HStack {
                                    Text(p.name).foregroundStyle(C.ink)
                                    Spacer()
                                    Text(Money.yuan(store.priceOfProduct(p))).foregroundStyle(C.sub)
                                }
                            }
                            .listRowBackground(C.card)
                        }
                    }
                    Section("设定") {
                        Toggle("记上就扣库存", isOn: $cutStock)
                            .listRowBackground(C.card)
                        HStack(spacing: 10) {
                            ForEach(Pay.allCases) { p in
                                Button { pay = p } label: {
                                    PayChip(title: p.label, selected: pay == p)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .listRowBackground(C.card)
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)

                HStack {
                    Text(totalLine)
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(C.ink)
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
        let price: Double = store.priceOfProduct(p)
        if let i = picked.firstIndex(where: { $0.code == p.code }) {
            picked[i].qty += 1
        } else {
            picked.append(Line(code: p.code, name: p.name, price: price, qty: 1))
        }
    }
}
