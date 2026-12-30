import SwiftUI

/// 我的：高频入口全摆最上面，一条一条长卡，不用翻二级
struct MineScreen: View {
    @EnvironmentObject var store: Store

    @State private var go: Route? = nil
    @State private var pwdSheet = false
    @State private var thresholdSheet = false
    @State private var backupURL: URL? = nil

    enum Route: String, Identifiable {
        case orders = "订单管理", stock = "仓库管理", price = "价格调节",
             channel = "渠道比价", replen = "补货单", recon = "日终对账", daily = "日报"
        var id: String { rawValue }
    }

    private let entries: [(String, String, Route)] = [
        ("订单管理", "list.bullet.rectangle", .orders),
        ("仓库管理", "shippingbox.fill", .stock),
        ("价格调节", "tag.fill", .price),
        ("渠道比价", "arrow.left.arrow.right", .channel),
        ("补货单", "cart.badge.plus", .replen),
        ("日终对账", "checkmark.seal.fill", .recon),
        ("日报", "chart.bar.doc.horizontal", .daily)
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    head
                    ForEach(entries.indices, id: \.self) { i in
                        let e = entries[i]
                        Button { go = e.2 } label: {
                            HStack(spacing: 14) {
                                Image(systemName: e.1)
                                    .font(.system(size: 19, weight: .semibold))
                                    .foregroundStyle(C.green)
                                    .frame(width: 34)
                                Text(e.0).font(.system(size: 17, weight: .semibold)).foregroundStyle(C.ink)
                                Spacer()
                                Text(badge(e.2)).font(.system(size: 12)).foregroundStyle(C.sub)
                                Image(systemName: "chevron.right").font(.system(size: 12)).foregroundStyle(C.line)
                            }
                            .padding(.horizontal, 16).frame(height: 58)
                            .background(C.card)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 16).stroke(C.line))
                        }
                        .buttonStyle(.plain)
                    }

                    Text("设置").font(.system(size: 14, weight: .bold)).foregroundStyle(C.sub)
                        .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 6)

                    settingRow("管理密码", store.hasAdminPwd ? "已设" : "没设") { pwdSheet = true }
                    settingRow("缺货门槛 / 大额门槛",
                               "≤\(store.lowThreshold) 件 · ≥" + Money.yuan(store.bigThreshold)) { thresholdSheet = true }

                    if let u = backupURL {
                        ShareLink(item: u) {
                            Label("分享账本备份", systemImage: "square.and.arrow.up")
                                .font(.system(size: 16, weight: .semibold)).foregroundStyle(C.green)
                                .frame(maxWidth: .infinity).frame(height: 50)
                                .background(C.greenSoft).clipShape(RoundedRectangle(cornerRadius: 14))
                        }
                    } else {
                        settingRow("备份账本", "存成 json 发自己") {
                            backupURL = store.dumpFileURL()
                        }
                    }

                    VStack(spacing: 4) {
                        Text("扫价 iOS · 5.0").font(.system(size: 12)).foregroundStyle(C.sub)
                        Text("\(store.productCount) 种货 · \(store.orderCount) 单在账上")
                            .font(.system(size: 11)).foregroundStyle(C.sub)
                    }
                    .padding(.top, 10)
                }
                .padding(16)
            }
            .background(C.bg)
            .navigationTitle("我的")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(item: $go) { r in
                switch r {
                case .orders: OrdersScreen()
                case .stock: StockScreen()
                case .price: PriceScreen()
                case .channel: ChannelScreen()
                case .replen: ReplenScreen()
                case .recon: ReconScreen()
                case .daily: DailyScreen()
                }
            }
            .sheet(isPresented: $pwdSheet) {
                AdminPwdSheet().environmentObject(store).presentationDetents([.height(320)])
            }
            .sheet(isPresented: $thresholdSheet) {
                ThresholdSheet().environmentObject(store).presentationDetents([.height(360)])
            }
        }
    }

    private var head: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().fill(C.greenSoft).frame(width: 56, height: 56)
                Image(systemName: "storefront.fill").font(.system(size: 24)).foregroundStyle(C.green)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text("悦庭 · 小卖部").font(.system(size: 19, weight: .bold)).foregroundStyle(C.ink)
                Text("手机上就能记账，不用连电脑")
                    .font(.system(size: 12)).foregroundStyle(C.sub)
            }
            Spacer()
        }
        .cardStyle(14)
    }

    private func badge(_ r: Route) -> String {
        switch r {
        case .orders: return "\(store.orderCount) 单"
        case .stock: return "\(store.productCount) 种"
        case .price: return "改过 \(store.products.filter { store.hasPriceOverride($0.code) }.count)"
        case .channel: return "录了 \(store.products.filter { !store.chansOf($0.code).isEmpty }.count)"
        case .replen: return "待 \(store.awaiting.count)"
        case .recon: return store.recon.first.map { $0.settled ? "上次对上了" : "上次差 " + Money.yuan($0.diff) } ?? "还没对"
        case .daily: return "今天 " + Money.yuan(store.todayStats.sum)
        }
    }

    private func settingRow(_ title: String, _ value: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title).font(.system(size: 16, weight: .medium)).foregroundStyle(C.ink)
                Spacer()
                Text(value).font(.system(size: 13)).foregroundStyle(C.sub)
                Image(systemName: "chevron.right").font(.system(size: 12)).foregroundStyle(C.line)
            }
            .padding(.horizontal, 16).frame(height: 54)
            .background(C.card)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(C.line))
        }
        .buttonStyle(.plain)
    }
}

struct AdminPwdSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var old = ""
    @State private var p1 = ""
    @State private var p2 = ""
    @State private var hint = ""

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                if store.hasAdminPwd {
                    SecureField("现在的密码", text: $old)
                        .padding().background(C.bg).clipShape(RoundedRectangle(cornerRadius: 10))
                }
                SecureField("新密码（4 位以上）", text: $p1)
                    .padding().background(C.bg).clipShape(RoundedRectangle(cornerRadius: 10))
                SecureField("再输一遍", text: $p2)
                    .padding().background(C.bg).clipShape(RoundedRectangle(cornerRadius: 10))
                if !hint.isEmpty {
                    Text(hint).font(.system(size: 13)).foregroundStyle(C.red)
                }
                Button("存密码") {
                    if store.hasAdminPwd && !store.checkAdminPwd(old) { hint = "现在的密码不对"; return }
                    if p1.count < 4 { hint = "太短了，至少 4 位"; return }
                    if p1 != p2 { hint = "两次输的不一样"; return }
                    store.setAdminPwd(p1)
                    dismiss()
                }
                .buttonStyle(MainButtonStyle())
                Text("退单、删单、清账本都要这个密码")
                    .font(.system(size: 12)).foregroundStyle(C.sub)
                Spacer()
            }
            .padding(16)
            .background(C.bg)
            .navigationTitle("管理密码")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

struct ThresholdSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("缺货门槛（剩几件算该补）") {
                    Picker("", selection: Binding(get: { store.lowThreshold },
                                                 set: { store.lowThreshold = $0 })) {
                        Text("3 件").tag(3)
                        Text("5 件").tag(5)
                        Text("10 件").tag(10)
                        Text("20 件").tag(20)
                    }
                    .pickerStyle(.segmented)
                }
                Section("大额单门槛（超过就算大单）") {
                    TextField("金额", value: Binding(get: { store.bigThreshold },
                                                 set: { store.bigThreshold = $0 }), format: .number)
                        .keyboardType(.decimalPad)
                }
            }
            .navigationTitle("门槛")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("好了") { dismiss() } }
            }
        }
    }
}
