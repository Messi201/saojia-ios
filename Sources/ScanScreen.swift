import SwiftUI

struct ScanScreen: View {
    @EnvironmentObject var store: Store
    @StateObject private var scanner = ScannerController()

    @State private var showCart = false
    @State private var newCode: String? = nil
    @State private var toast: String? = nil
    @State private var showManual = false
    @State private var manualCode = ""
    @State private var lastAdd: String = ""

    var body: some View {
        ZStack {
            ScannerPreview(session: scanner.session).ignoresSafeArea()

            VStack {
                topBar
                Spacer()
                if let t = toast {
                    Text(t)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 18).padding(.vertical, 12)
                        .background(C.green.opacity(0.95))
                        .clipShape(Capsule())
                        .padding(.bottom, 8)
                        .transition(.opacity)
                }
                bottomBar
            }
        }
        .onAppear {
            scanner.onCode = { code in handle(code) }
            scanner.start()
        }
        .onDisappear { scanner.stop() }
        .sheet(isPresented: $showCart) {
            CartSheet().environmentObject(store)
                .presentationDetents([.medium, .large])
        }
        .sheet(item: Binding(get: { newCode.map { CodeBox(code: $0) } },
                             set: { if $0 == nil { newCode = nil } })) { box in
            NewProductSheet(code: box.code, onDone: { name in
                newCode = nil
                flash("已建档：" + name)
            })
            .environmentObject(store)
            .presentationDetents([.medium])
        }
        .alert("手动输条码", isPresented: $showManual) {
            TextField("条码", text: $manualCode).keyboardType(.numberPad)
            Button("取消", role: .cancel) { manualCode = "" }
            Button("加进购物车") {
                let c = manualCode.trimmingCharacters(in: .whitespaces)
                manualCode = ""
                if !c.isEmpty { handle(c) }
            }
        }
    }

    private var topBar: some View {
        HStack(spacing: 10) {
            Button { scanner.toggleTorch() } label: {
                Image(systemName: scanner.torchOn ? "flashlight.on.fill" : "flashlight.off.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 46, height: 46)
                    .background(.black.opacity(0.45))
                    .clipShape(Circle())
            }
            Spacer()
            Text("对准条码，扫上就加一件")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.white)
                .padding(.horizontal, 12).padding(.vertical, 7)
                .background(.black.opacity(0.45))
                .clipShape(Capsule())
            Spacer()
            Button { showManual = true } label: {
                Image(systemName: "keyboard")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 46, height: 46)
                    .background(.black.opacity(0.45))
                    .clipShape(Circle())
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private var bottomBar: some View {
        VStack(spacing: 10) {
            if scanner.permissionDenied {
                Text("没给摄像头权限：去 设置 → 扫价 → 相机 打开")
                    .font(.system(size: 13)).foregroundStyle(C.red)
                    .padding(10).background(C.card).clipShape(Capsule())
            }
            if !lastAdd.isEmpty {
                Text("刚加：" + lastAdd)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(C.ink)
                    .padding(.horizontal, 12).padding(.vertical, 6)
                    .background(C.card.opacity(0.95))
                    .clipShape(Capsule())
            }
            Button { showCart = true } label: {
                HStack {
                    Image(systemName: "cart.fill")
                    Text("\(store.cartCount) 件")
                        .font(.system(size: 17, weight: .bold))
                    Spacer()
                    Text(Money.yuan(store.cartTotal))
                        .font(.system(size: 22, weight: .heavy, design: .rounded))
                    Image(systemName: "chevron.right").font(.system(size: 14, weight: .bold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 20)
                .frame(height: 62)
                .background(C.green)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .shadow(color: .black.opacity(0.25), radius: 12, y: 6)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
    }

    private func handle(_ raw: String) {
        let code = Store.norm(raw)
        guard !code.isEmpty else { return }
        if let p = store.product(code: code) {
            store.addToCart(p)
            let price = store.priceOfProduct(p)
            lastAdd = p.name + "  " + Money.yuan(price)
            flash("＋ " + p.name + "  " + Money.yuan(price))
        } else {
            newCode = code
            Feedback.warn()
        }
    }

    private func flash(_ t: String) {
        withAnimation { toast = t }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
            withAnimation { if toast == t { toast = nil } }
        }
    }
}

struct CodeBox: Identifiable {
    var code: String
    var id: String { code }
}

// MARK: - 购物车

struct CartSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var settling = false
    @State private var doneText: String? = nil

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if store.cart.isEmpty {
                    Spacer()
                    Text("购物车空的，去扫两件").foregroundStyle(C.sub)
                    Spacer()
                } else {
                    List {
                        ForEach(store.cart) { line in
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(line.name).font(.system(size: 16, weight: .semibold)).foregroundStyle(C.ink)
                                    Text("\(Money.yuan(line.price)) × \(line.qty)")
                                        .font(.system(size: 13)).foregroundStyle(C.sub)
                                }
                                Spacer()
                                HStack(spacing: 14) {
                                    Button { store.bump(line.code, by: -1) } label: {
                                        Image(systemName: "minus.circle.fill").font(.system(size: 24)).foregroundStyle(C.green)
                                    }.buttonStyle(.plain)
                                    Text("\(line.qty)").font(.system(size: 17, weight: .bold)).frame(minWidth: 24)
                                    Button { store.bump(line.code, by: 1) } label: {
                                        Image(systemName: "plus.circle.fill").font(.system(size: 24)).foregroundStyle(C.green)
                                    }.buttonStyle(.plain)
                                }
                                Text(Money.yuan(line.amount))
                                    .font(.system(size: 16, weight: .bold, design: .rounded))
                                    .frame(minWidth: 74, alignment: .trailing)
                            }
                            .listRowBackground(C.card)
                        }
                        .onDelete { idx in
                            for i in idx { store.removeLine(store.cart[i].code) }
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                    .background(C.bg)

                    VStack(spacing: 10) {
                        HStack {
                            Text("合计 \(store.cartCount) 件").foregroundStyle(C.sub)
                            Spacer()
                            Text(Money.yuan(store.cartTotal))
                                .font(.system(size: 30, weight: .heavy, design: .rounded))
                                .foregroundStyle(C.green)
                        }
                        HStack(spacing: 12) {
                            Button("清空") { store.clearCart() }
                                .buttonStyle(GhostButtonStyle())
                                .frame(width: 96)
                            Button("结算") { settling = true }
                                .buttonStyle(MainButtonStyle())
                        }
                    }
                    .padding(16)
                    .background(C.card)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .padding(12)
                }
            }
            .background(C.bg)
            .navigationTitle("购物车")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("关了") { dismiss() }
                }
            }
            .sheet(isPresented: $settling) {
                SettleSheet { text in
                    doneText = text
                    settling = false
                }
                .environmentObject(store)
                .presentationDetents([.medium, .large])
            }
            .overlay {
                if let t = doneText {
                    VStack {
                        Spacer()
                        Toast(text: t)
                    }
                }
            }
        }
    }
}

// MARK: - 结算

struct SettleSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var pay: Pay = .sqb
    @State private var cashText = ""
    @State private var why = ""
    var onDone: (String) -> Void

    private var total: Double { store.cartTotal }
    private var received: Double { pay == .cash ? (Money.parse(cashText) > 0 ? Money.parse(cashText) : total) : total }
    private var change: Double { max(0, received - total) }
    private var diff: Double { received - total }
    private var needsWhy: Bool { abs(diff) > 0.005 }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    VStack(spacing: 6) {
                        Text("应收").font(.system(size: 14)).foregroundStyle(C.sub)
                        Text(Money.yuan(total))
                            .font(.system(size: 44, weight: .heavy, design: .rounded))
                            .foregroundStyle(C.green)
                    }
                    .frame(maxWidth: .infinity)
                    .cardStyle(18)

                    HStack(spacing: 12) {
                        ForEach(Pay.allCases) { p in
                            Button { pay = p } label: { PayChip(title: p.label, selected: pay == p) }
                                .buttonStyle(.plain)
                        }
                    }

                    if pay == .cash {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("顾客给了多少").font(.system(size: 14, weight: .medium)).foregroundStyle(C.sub)
                            TextField("比如 20", text: $cashText)
                                .keyboardType(.decimalPad)
                                .font(.system(size: 26, weight: .bold, design: .rounded))
                                .padding(12)
                                .background(C.bg)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                            Text("找零 " + Money.yuan(change))
                                .font(.system(size: 17, weight: .bold))
                                .foregroundStyle(change > 0 ? C.orange : C.sub)
                        }
                        .cardStyle(14)
                    }

                    if needsWhy {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("实收和应收不一样，选个原因（一定得选）")
                                .font(.system(size: 13, weight: .medium)).foregroundStyle(C.orange)
                            ForEach(["抹零", "熟客少收", "送东西", "收错了", "平台扣点"], id: \.self) { r in
                                Button {
                                    why = r
                                } label: {
                                    HStack {
                                        Text(r).foregroundStyle(C.ink)
                                        Spacer()
                                        if why == r { Image(systemName: "checkmark.circle.fill").foregroundStyle(C.green) }
                                    }
                                    .padding(10)
                                    .background(why == r ? C.greenSoft : C.bg)
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .cardStyle(14)
                    }

                    Button("确认收款 " + Money.yuan(total)) {
                        let text = store.checkout(pay: pay, received: received, why: needsWhy ? why : nil)
                        if text != nil {
                            let t = "已出单 " + Money.yuan(total) + (change > 0 && pay == .cash ? "  找零 " + Money.yuan(change) : "")
                            onDone(t)
                            dismiss()
                        }
                    }
                    .buttonStyle(MainButtonStyle())
                    .disabled(needsWhy && why.isEmpty)

                    Text("出单就扣库存，扣到 0 为止")
                        .font(.system(size: 12)).foregroundStyle(C.sub)
                }
                .padding(16)
            }
            .background(C.bg)
            .navigationTitle("结算")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("返回") { dismiss() }
                }
            }
        }
    }
}

// MARK: - 无码建档

struct NewProductSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let code: String
    var onDone: (String) -> Void

    @State private var name = ""
    @State private var price = ""
    @State private var costText = ""
    @State private var stockText = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("条码") {
                    Text(code).font(.system(size: 17, weight: .semibold, design: .monospaced))
                }
                Section("这货是什么") {
                    TextField("品名，比如 康师傅红烧牛肉面", text: $name)
                }
                Section("卖多少钱") {
                    TextField("售价", text: $price).keyboardType(.decimalPad)
                }
                Section("进价（可空，填了才算库存金额）") {
                    TextField("进价", text: $costText).keyboardType(.decimalPad)
                }
                Section("现在有几件（可空，默认 99）") {
                    TextField("库存", text: $stockText).keyboardType(.numberPad)
                }
            }
            .navigationTitle("扫到新货")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("存了") {
                        let p = Prod(code: code, name: name.isEmpty ? "未命名" : name,
                                     price: Money.parse(price))
                        store.upsert(p)
                        if Money.parse(costText) > 0 { store.setCost(code, Money.parse(costText)) }
                        if let n = Int(stockText) { store.setStock(code, n) }
                        store.addToCart(p)
                        onDone(p.name)
                        dismiss()
                    }
                    .disabled(name.isEmpty)
                }
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                }
            }
        }
    }
}
