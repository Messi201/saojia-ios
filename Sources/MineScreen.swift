import SwiftUI
import UniformTypeIdentifiers

// 「我的」整页照安卓 view_mine：标题 + 短横线 + 副标，下面一条一条长卡，
// 顺序也一样：订单 → 对账 → 日报 → 仓库 → 价格 → 数据 → 查货 → 渠道 → 补货 → 截屏认单 → 盘点 → 密码。
enum MineRoute: String, Identifiable, Hashable {
    case orders, recon, daily, stock, price, data, item, channel, replen, ext, count, pwd, ledger
    var id: String { rawValue }
}

struct MineScreen: View {
    @EnvironmentObject var store: Store
    @ObservedObject var led: Ledger = .shared
    var onOpen: (MineRoute) -> Void

    @State private var sfxOn = true
    @State private var importer = false
    @State private var importMsg: String? = nil
    @State private var thresholdSheet = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                Text("我的")
                    .font(.system(size: 21, weight: .bold))
                    .tracking(3.8)
                    .foregroundStyle(C.ink)
                Rectangle()
                    .fill(C.orange)
                    .frame(width: 26, height: 1)
                    .padding(.top, 11)
                Text("小卖部 · 数据与设置")
                    .font(.system(size: 12.5))
                    .tracking(3.2)
                    .foregroundStyle(C.sub)
                    .padding(.top, 10)

                VStack(spacing: 12) {
                    OrderTile { onOpen(.orders) }
                    ReconTile { onOpen(.recon) }
                    DailyTile { onOpen(.daily) }
                    StockTile { onOpen(.stock) }
                    PriceTile { onOpen(.price) }
                    DataTile { onOpen(.data) }
                    plainTile(.item, "哪天卖过 · 卖在哪几单",
                              icon: "magnifyingglass", tint: C.green, title: "查一件货")
                    ChannelTile { onOpen(.channel) }
                    ReplenTile { onOpen(.replen) }
                    plainTile(.ext, "截屏认字 · 自动扣库存",
                              icon: "doc.viewfinder", tint: C.green)
                    plainTile(.count, "对着货架扫一遍，账就对上了",
                              icon: "checklist", tint: C.orange)
                    PwdTile { onOpen(.pwd) }
                }
                .padding(.top, 22)

                Text("设置")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(C.sub)
                    .padding(.top, 24)
                    .padding(.bottom, 8)

                VStack(spacing: 10) {
                    settingRow("共享账本", on: led.enabled
                               ? (led.online ? "已连上" : "开着·暂离线")
                               : "没开 · 跟安卓同步") {
                        onOpen(.ledger)
                    }
                    settingRow("音效", on: sfxOn ? "开" : "关") {
                        sfxOn.toggle()
                        Feedback.hit()
                    }
                    settingRow("缺货预警线", on: "≤" + String(store.lowThreshold) + " 件") {
                        thresholdSheet = true
                    }
                    settingRow("从安卓导数据", on: "选安卓账本 json") {
                        importer = true
                    }
                    if let url = store.dumpFileURL() {
                        ShareLink(item: url) {
                            settingRowBody("备份这本账", on: "存文件 / 发微信")
                        }
                    }
                }

                Text("导数据：先把安卓那台手机上的账本导出成 json，再从这儿选进来，导完这页的数字整本换成安卓的。")
                    .font(.system(size: 12))
                    .foregroundStyle(C.sub)
                    .padding(.top, 10)
                    .fixedSize(horizontal: false, vertical: true)

                Text("v5.3.2 · 共享账本：跟安卓共用一份")
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(C.sub.opacity(0.8))
                    .frame(maxWidth: .infinity)
                    .padding(.top, 22)
                    .padding(.bottom, 96)
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
        }
        .background(C.bg)
        .fileImporter(isPresented: $importer,
                      allowedContentTypes: [.json, .plainText, .data],
                      allowsMultipleSelection: false) { result in
            handleImport(result)
        }
        .alert("导入", isPresented: Binding(get: { importMsg != nil },
                                          set: { if !$0 { importMsg = nil } })) {
            Button("知道了") { importMsg = nil }
        } message: {
            Text(importMsg ?? "")
        }
        .sheet(isPresented: $thresholdSheet) {
            ThresholdSheet()
                .presentationDetents([.height(280)])
        }
    }

    // MARK: 卡片

    private func plainTile(_ r: MineRoute, _ meta: String,
                           icon: String, tint: Color, title: String? = nil) -> some View {
        Button { onOpen(r) } label: {
            LongTile(title: title ?? titleOf(r), meta: meta, icon: icon, tint: tint)
        }
        .buttonStyle(.plain)
    }

    private func titleOf(_ r: MineRoute) -> String {
        switch r {
        case .orders: return "订单管理"
        case .recon: return "日终对账"
        case .daily: return "日报"
        case .stock: return "仓库管理"
        case .price: return "价格调节"
        case .data: return "数据报表"
        case .item: return "查一件货"
        case .channel: return "渠道比价"
        case .replen: return "补货单"
        case .ext: return "截屏认单"
        case .count: return "扫码盘点"
        case .pwd: return "管理密码"
        case .ledger: return "共享账本"
        }
    }

    private func settingRow(_ title: String, on: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            settingRowBody(title, on: on)
        }
        .buttonStyle(.plain)
    }

    private func settingRowBody(_ title: String, on: String) -> some View {
        HStack(spacing: 12) {
            Text(title)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(C.ink)
            Spacer()
            Text(on)
                .font(.system(size: 12.5, design: .monospaced))
                .foregroundStyle(C.sub)
                .lineLimit(1)
            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(C.sub.opacity(0.5))
        }
        .padding(.horizontal, 14)
        .frame(height: 50)
        .background(C.card)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(C.line))
    }

    // MARK: 导入

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            guard let data = try? Data(contentsOf: url) else {
                importMsg = "这个文件读不出来"
                return
            }
            let r = store.importAndroid(data)
            importMsg = r.ok ? "已导入：" + r.msg : r.msg
        case .failure:
            importMsg = "没选成文件，再试一次"
        }
    }
}

// MARK: - 一条长卡的样子（48dp 图标块 + 标题 + 灰 meta + 箭头）

struct LongTile: View {
    var title: String
    var meta: String
    var icon: String
    var tint: Color
    var metaWarn: Bool = false

    var body: some View {
        HStack(spacing: 14) {
            TileIcon(icon: icon, tint: tint)
            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(C.ink)
                Text(meta)
                    .font(.system(size: 13, design: .monospaced))
                    .foregroundStyle(metaWarn ? C.orange : C.sub)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 6)
            Chev()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
        .background(C.card)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(C.line))
    }
}

// MARK: - 各张卡的 meta（口径跟安卓一致）

struct OrderTile: View {
    @EnvironmentObject var store: Store
    var action: () -> Void

    private var meta: String {
        let t = store.todayStats
        if t.orders > 0 {
            return "今天 " + String(t.orders) + " 单 · " + Money.yuan(t.sum)
        }
        return "今天还没开张 · 点开看往天的"
    }

    var body: some View {
        Button(action: action) {
            LongTile(title: "订单管理", meta: meta, icon: "list.bullet.rectangle", tint: C.green)
        }
        .buttonStyle(.plain)
    }
}

struct ReconTile: View {
    @EnvironmentObject var store: Store
    var action: () -> Void

    private var m: (text: String, diff: Double, done: Bool) { store.reconTodayMeta }

    var body: some View {
        Button(action: action) {
            LongTile(title: "日终对账", meta: m.text, icon: "checkmark.seal.fill",
                     tint: m.done ? C.green : C.orange, metaWarn: !m.done)
        }
        .buttonStyle(.plain)
    }
}

struct DailyTile: View {
    @EnvironmentObject var store: Store
    var action: () -> Void

    private var meta: String {
        let t = store.todayStats
        if t.orders == 0 { return "今天还没开张" }
        return "今天 " + Money.yuan(t.sum) + " · " + String(t.orders) + " 单"
    }

    var body: some View {
        Button(action: action) {
            LongTile(title: "日报", meta: meta, icon: "chart.bar.doc.horizontal", tint: C.green)
        }
        .buttonStyle(.plain)
    }
}

struct StockTile: View {
    @EnvironmentObject var store: Store
    var action: () -> Void

    private var low: Int { store.lowCount() }
    private var meta: String {
        let all = store.products.count
        if low > 0 { return String(all) + " 种 · 缺货 " + String(low) }
        return String(all) + " 种商品"
    }

    var body: some View {
        Button(action: action) {
            LongTile(title: "仓库管理", meta: meta, icon: "shippingbox.fill",
                     tint: low > 0 ? C.orange : C.green, metaWarn: low > 0)
        }
        .buttonStyle(.plain)
    }
}

struct PriceTile: View {
    @EnvironmentObject var store: Store
    var action: () -> Void

    private var meta: String {
        let n = store.products.count
        let c = store.priceOverride.count
        return String(n) + " 种 · 改过 " + String(c)
    }

    var body: some View {
        Button(action: action) {
            LongTile(title: "价格调节", meta: meta, icon: "tag.fill", tint: C.orange)
        }
        .buttonStyle(.plain)
    }
}

struct DataTile: View {
    @EnvironmentObject var store: Store
    var action: () -> Void

    private var meta: String {
        let t = store.todayStats
        return "今日 " + Money.yuan(t.sum) + " · " + String(t.orders) + " 单"
    }

    var body: some View {
        Button(action: action) {
            LongTile(title: "数据报表", meta: meta, icon: "chart.line.uptrend.xyaxis", tint: C.green)
        }
        .buttonStyle(.plain)
    }
}

struct ChannelTile: View {
    @EnvironmentObject var store: Store
    var action: () -> Void

    private var worth: Int {
        var n = 0
        for (code, list) in store.chans {
            guard let best = list.map({ $0.unitPrice }).min() else { continue }
            let base = store.cost[code] ?? store.priceOf(code)
            if best < base { n += 1 }
        }
        return n
    }

    private var meta: String {
        let n = store.chans.count
        if n == 0 { return "本地批发 vs 拼多多" }
        return "比了 " + String(n) + " 种 · 值得囤 " + String(worth) + " 种"
    }

    var body: some View {
        Button(action: action) {
            LongTile(title: "渠道比价", meta: meta, icon: "arrow.left.arrow.right", tint: C.green)
        }
        .buttonStyle(.plain)
    }
}

struct ReplenTile: View {
    @EnvironmentObject var store: Store
    var action: () -> Void

    private var meta: String {
        let w = store.products.filter { store.isAwaiting($0.code) }
        if w.isEmpty { return "还没生成" }
        var money = 0.0
        var noMoney = 0
        for p in w {
            if let c = store.cost[p.code] { money += c } else { noMoney += 1 }
        }
        if noMoney == w.count { return String(w.count) + " 种 · 金额待填" }
        return String(w.count) + " 种 · " + Money.yuan(money)
    }

    var body: some View {
        Button(action: action) {
            LongTile(title: "补货单", meta: meta, icon: "cart.badge.plus", tint: C.orange)
        }
        .buttonStyle(.plain)
    }
}

struct PwdTile: View {
    @EnvironmentObject var store: Store
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            LongTile(title: "管理密码",
                     meta: store.hasAdminPwd ? "已设 · 改账退单前要输" : "还没设 · 改账退单前先设一个",
                     icon: "lock.fill", tint: C.green)
        }
        .buttonStyle(.plain)
    }
}
