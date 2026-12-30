import Foundation
import SwiftUI

/// 本地账本：商品、库存、改价、进价、订单、对账、渠道价。
/// 口径跟安卓版 Store.java 保持一致：
///  - 没点过数的商品一律按 99 算（DEFAULT_STOCK），但不算进“填过数”的统计里
///  - 改过的价单独一张表，价签价不动
///  - 订单只留最近 500 单
///  - 删记录不动库存；退单才回库存
final class Store: ObservableObject {

    static let DEFAULT_STOCK = 99
    static let shared = Store()

    @Published private(set) var products: [Prod] = []
    @Published private(set) var stock: [String: Int] = [:]        // 点过数的
    @Published private(set) var priceOverride: [String: Double] = [:]
    @Published private(set) var cost: [String: Double] = [:]
    @Published private(set) var orders: [Order] = []
    @Published private(set) var recon: [Recon] = []
    @Published private(set) var chans: [String: [Chan]] = [:]
    @Published private(set) var chanUse: [String: Int] = [:]
    @Published private(set) var awaiting: Set<String> = []        // 还没到货
    @Published private(set) var cart: [Line] = []
    @Published private(set) var lastPay: Pay = .sqb
    @Published var lowThreshold: Int = 5
    @Published var bigThreshold: Double = 20
    @Published private(set) var seq: Int = 1
    @Published private(set) var adminPwd: String = ""      // 改账/退单前的管理密码

    private let fileURL: URL

    private struct DB: Codable {
        var products: [Prod] = []
        var stock: [String: Int] = [:]
        var priceOverride: [String: Double] = [:]
        var cost: [String: Double] = [:]
        var orders: [Order] = []
        var recon: [Recon] = []
        var chans: [String: [Chan]] = [:]
        var chanUse: [String: Int] = [:]
        var awaiting: [String] = []
        var cart: [Line] = []
        var lastPay: Pay = .sqb
        var lowThreshold: Int = 5
        var bigThreshold: Double = 20
        var seq: Int = 1
        var adminPwd: String = ""
    }

    private init() {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        fileURL = dir.appendingPathComponent("saojia-db.json")
        load()
        if products.isEmpty { seed() }
    }

    // MARK: - 存盘

    private func load() {
        guard let d = try? Data(contentsOf: fileURL),
              let db = try? JSONDecoder().decode(DB.self, from: d) else { return }
        products = db.products
        stock = db.stock
        priceOverride = db.priceOverride
        cost = db.cost
        orders = db.orders
        recon = db.recon
        chans = db.chans
        chanUse = db.chanUse
        awaiting = Set(db.awaiting)
        cart = db.cart
        lastPay = db.lastPay
        lowThreshold = db.lowThreshold
        bigThreshold = db.bigThreshold
        seq = db.seq
        adminPwd = db.adminPwd
    }

    private func save() {
        let db = DB(products: products, stock: stock, priceOverride: priceOverride,
                    cost: cost, orders: orders, recon: recon, chans: chans,
                    chanUse: chanUse, awaiting: Array(awaiting), cart: cart,
                    lastPay: lastPay, lowThreshold: lowThreshold,
                    bigThreshold: bigThreshold, seq: seq, adminPwd: adminPwd)
        guard let d = try? JSONEncoder().encode(db) else { return }
        try? d.write(to: fileURL, options: .atomic)
    }

    /// 演示用的几件货，第一次装在手机上也有东西可扫
    private func seed() {
        products = [
            Prod(code: "6901234567892", name: "康师傅红烧牛肉面", price: 5.0),
            Prod(code: "6901234567893", name: "农夫山泉 550ml", price: 2.0),
            Prod(code: "6901234567894", name: "可口可乐 500ml", price: 3.0)
        ]
        save()
    }

    // MARK: - 商品

    func product(code: String) -> Prod? {
        let c = Store.norm(code)
        guard !c.isEmpty else { return nil }
        if let p = products.first(where: { $0.code == c }) { return p }
        if c.count == 12, let p = products.first(where: { $0.code == "0" + c }) { return p }
        if c.count == 13, c.hasPrefix("0"), let p = products.first(where: { $0.code == String(c.dropFirst()) }) { return p }
        return nil
    }

    static func norm(_ code: String) -> String {
        code.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    @discardableResult
    func upsert(_ p: Prod) -> Prod {
        var saved = p
        saved.code = Store.norm(p.code)
        if let i = products.firstIndex(where: { $0.code == saved.code }) {
            products[i] = saved
        } else {
            products.append(saved)
        }
        products.sort { $0.name < $1.name }
        save()
        return saved
    }

    /// 商品页长按删除：只删档案，订单历史和库存数都不动
    func deleteProduct(_ code: String) {
        products.removeAll { $0.code == code }
        save()
    }

    func rename(_ code: String, to name: String) {
        guard let i = products.firstIndex(where: { $0.code == code }) else { return }
        products[i].name = name
        save()
    }

    // MARK: - 库存（没点过数的按 99）

    func stockOf(_ code: String) -> Int { stock[code] ?? Store.DEFAULT_STOCK }
    func hasStock(_ code: String) -> Bool { stock[code] != nil }

    func setStock(_ code: String, _ v: Int) {
        stock[code] = max(0, v)
        awaiting.remove(code)          // 点过数 = 到货了
        save()
    }

    /// 缺货（库存 <= 门槛）
    var lowStockProducts: [Prod] {
        products.filter { stockOf($0.code) <= lowThreshold }
    }

    // MARK: - 价（改过的优先）

    func priceOf(_ code: String, fallback: Double) -> Double {
        if let v = priceOverride[code], v > 0 { return v }
        return fallback
    }

    func hasPriceOverride(_ code: String) -> Bool { priceOverride[code] != nil }

    func setPrice(_ code: String, _ v: Double) {
        if v > 0 {
            priceOverride[code] = Money.round2(v)
        } else {
            priceOverride.removeValue(forKey: code)
        }
        save()
    }

    func priceOfProduct(_ p: Prod) -> Double { priceOf(p.code, fallback: p.price) }

    // MARK: - 进价（缺失就不算，不估算）

    func costOf(_ code: String) -> Double? { cost[code] }

    func setCost(_ code: String, _ v: Double?) {
        if let v = v, v > 0 { cost[code] = Money.round2(v) } else { cost.removeValue(forKey: code) }
        save()
    }

    /// 库存压着多少钱：只按真填过进价的算，返回 (金额, 缺进价的件数)
    var stockValue: (value: Double, missing: Int) {
        var sum = 0.0
        var missing = 0
        for p in products {
            let n = stockOf(p.code)
            if n <= 0 { continue }
            if let c = cost[p.code] {
                sum += c * Double(n)
            } else {
                missing += 1
            }
        }
        return (Money.round2(sum), missing)
    }

    // MARK: - 购物车

    var cartTotal: Double { cart.reduce(0) { $0 + $1.amount } }
    var cartCount: Int { cart.reduce(0) { $0 + $1.qty } }

    @discardableResult
    func addToCart(_ p: Prod) -> Line {
        let price = priceOfProduct(p)
        if let i = cart.firstIndex(where: { $0.code == p.code }) {
            cart[i].qty += 1
            cart[i].price = price
            save()
            return cart[i]
        }
        let line = Line(code: p.code, name: p.name, price: price, qty: 1)
        cart.append(line)
        save()
        return line
    }

    func bump(_ code: String, by delta: Int) {
        guard let i = cart.firstIndex(where: { $0.code == code }) else { return }
        cart[i].qty += delta
        if cart[i].qty <= 0 { cart.remove(at: i) }
        save()
    }

    func setQty(_ code: String, _ q: Int) {
        guard let i = cart.firstIndex(where: { $0.code == code }) else { return }
        if q <= 0 { cart.remove(at: i) } else { cart[i].qty = q }
        save()
    }

    func removeLine(_ code: String) { cart.removeAll { $0.code == code }; save() }
    func clearCart() { cart = []; save() }

    // MARK: - 出单

    func nextNo() -> String { Fmt.yymmdd.string(from: Date()) + String(format: "%03d", seq) }

    /// 正常结账：扣库存、记一单
    @discardableResult
    func checkout(pay: Pay, received: Double, why: String? = nil) -> Order? {
        guard !cart.isEmpty else { return nil }
        let order = makeOrder(lines: cart, at: Date(), cutStock: true, manual: false,
                             pay: pay, paid: received, why: why, ext: false, no: nil, room: nil)
        cart = []
        save()
        return order
    }

    /// 手工补录：时间自己定，可以选动不动库存
    @discardableResult
    func checkoutManual(lines: [Line], at: Date, cutStock: Bool,
                        pay: Pay, received: Double, why: String?) -> Order? {
        guard !lines.isEmpty else { return nil }
        let inner = lines.map { Line(code: $0.code, name: $0.name, price: $0.price, qty: $0.qty) }
        let o = makeOrder(lines: inner, at: at, cutStock: cutStock, manual: true,
                          pay: pay, paid: received, why: why, ext: false, no: nil, room: nil)
        save()
        return o
    }

    /// 平台截屏认单补录（ext 单）
    @discardableResult
    func checkoutExt(lines: [Line], at: Date, no: String?, room: String?) -> Order? {
        guard !lines.isEmpty else { return nil }
        let o = makeOrder(lines: lines, at: at, cutStock: true, manual: false,
                          pay: .sqb, paid: 0, why: nil, ext: true, no: no, room: room)
        save()
        return o
    }

    @discardableResult
    private func makeOrder(lines: [Line], at: Date, cutStock: Bool, manual: Bool,
                           pay: Pay?, paid: Double, why: String?,
                           ext: Bool, no: String?, room: String?) -> Order {
        var items: [OrderItem] = []
        var count = 0
        var total = 0.0
        for l in lines where l.qty > 0 {
            if cutStock {
                stock[l.code] = max(0, stockOf(l.code) - l.qty)
            }
            count += l.qty
            total += l.price * Double(l.qty)
            items.append(OrderItem(c: l.code, n: l.name, q: l.qty, p: l.price))
        }
        let order = Order(at: at, count: count, total: Money.round2(total), items: items,
                          ext: ext, no: no, room: room, manual: manual, cutStock: cutStock,
                          pay: pay, paid: paid > 0 ? paid : Money.round2(total), why: why)
        orders.append(order)
        if orders.count > 500 { orders = Array(orders.suffix(500)) }
        seq += 1
        if let p = pay { lastPay = p }
        save()
        return order
    }

    /// 退掉这单：库存加回去，单子留痕（安卓也是把退款做成单独动作）
    func refund(_ order: Order) {
        guard let i = orders.firstIndex(where: { $0.id == order.id }) else { return }
        if orders[i].cutStock {
            for it in orders[i].items {
                stock[it.c] = stockOf(it.c) + it.q
            }
        }
        orders[i].cutStock = false
        orders[i].why = "已退单"
        save()
    }

    /// 只删记录，不动库存
    func deleteRecord(_ order: Order) {
        orders.removeAll { $0.id == order.id }
        save()
    }

    // MARK: - 统计

    /// (销售额, 单数, 件数)
    func stats(from: Date = .distantPast, to: Date = .distantFuture) -> (sum: Double, orders: Int, pieces: Int) {
        var sum = 0.0, n = 0, pcs = 0
        for o in orders where o.at >= from && o.at <= to {
            sum += o.total; n += 1; pcs += o.count
        }
        return (Money.round2(sum), n, pcs)
    }

    var todayStats: (sum: Double, orders: Int, pieces: Int) {
        stats(from: Calendar.current.startOfDay(for: Date()))
    }

    func ordersOfDay(_ day: Date) -> [Order] {
        let cal = Calendar.current
        let s = cal.startOfDay(for: day)
        guard let e = cal.date(byAdding: .day, value: 1, to: s) else { return [] }
        return orders.filter { $0.at >= s && $0.at < e }
    }

    /// 按天分组，新的一天在上面、同一天新单也在上面
    var groupedOrders: [DayGroup] {
        let cal = Calendar.current
        let g = Dictionary(grouping: orders) { cal.startOfDay(for: $0.at) }
        return g.keys.sorted(by: >).map { d in
            DayGroup(day: d, orders: (g[d] ?? []).sorted { $0.at > $1.at })
        }
    }

    /// 某天之后卖掉、并且扣过库存的件数：用来把现在的库存倒推回那天收摊时的样子
    func soldAfter(_ date: Date) -> [String: Int] {
        var back: [String: Int] = [:]
        for o in orders where o.at > date && o.cutStock {
            for it in o.items { back[it.c, default: 0] += it.q }
        }
        return back
    }

    /// 按收款方式拆当天的应收（对账用）
    func shouldByPay(_ day: Date) -> (sqb: Double, cash: Double) {
        var s = 0.0, c = 0.0
        for o in ordersOfDay(day) {
            if o.isRealCash { c += o.paid > 0 ? o.paid : o.total }
            else { s += o.total }
        }
        return (Money.round2(s), Money.round2(c))
    }

    // MARK: - 对账记录

    func reconOf(_ day: String) -> Recon? { recon.first { $0.day == day } }

    func saveRecon(_ r: Recon) {
        if let i = recon.firstIndex(where: { $0.day == r.day }) { recon[i] = r } else { recon.append(r) }
        recon.sort { $0.day > $1.day }
        if recon.count > 90 { recon = Array(recon.prefix(90)) }
        save()
    }

    // MARK: - 渠道价

    func chansOf(_ code: String) -> [Chan] { chans[code] ?? [] }

    func setChans(_ code: String, _ list: [Chan], use: Int) {
        if list.isEmpty { chans.removeValue(forKey: code) } else { chans[code] = list }
        chanUse[code] = use
        save()
    }

    func chanName(_ code: String) -> String { chansOf(code).min { $0.unitPrice < $1.unitPrice }?.name ?? "" }

    /// 日均卖几件（最近 days 天）
    func dailyQty(_ code: String, days: Int = 7) -> Double {
        let from = Calendar.current.date(byAdding: .day, value: -days, to: Date()) ?? Date()
        var q = 0
        for o in orders where o.at >= from {
            for it in o.items where it.c == code { q += it.q }
        }
        return Double(q) / Double(max(1, days))
    }

    /// 备份：把账本 json 拿出来分享（换手机/留底用）
    func dumpFileURL() -> URL? {
        save()
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return nil }
        let out = FileManager.default.temporaryDirectory
            .appendingPathComponent("扫价账本-" + Fmt.dayKey.string(from: Date()) + ".json")
        try? FileManager.default.removeItem(at: out)
        try? FileManager.default.copyItem(at: fileURL, to: out)
        return out
    }

    var productCount: Int { products.count }
    var orderCount: Int { orders.count }

    // MARK: - 管理密码（退单/删单/清账本前要）

    var hasAdminPwd: Bool { !adminPwd.isEmpty }
    func checkAdminPwd(_ p: String) -> Bool { !adminPwd.isEmpty && p == adminPwd }
    func setAdminPwd(_ p: String) {
        adminPwd = p.trimmingCharacters(in: .whitespaces)
        save()
    }

    // MARK: - 还没到货

    func isAwaiting(_ code: String) -> Bool { awaiting.contains(code) }
    func setAwaiting(_ code: String, _ on: Bool) {
        if on { awaiting.insert(code) } else { awaiting.remove(code) }
        save()
    }

    // MARK: - 首页四张卡要的数

    var reconTodayMeta: (text: String, diff: Double, done: Bool) {
        let key = Fmt.dayKey.string(from: Date())
        let s = shouldByPay(Date())
        let r = reconOf(key)
        let should = s.sqb + s.cash
        guard let r = r else { return ("还没对", should, false) }
        let d = r.diff
        return (abs(d) < 0.005 ? "已对 · 差 ¥0.00" : "差 " + Money.yuan(d), d, true)
    }
}
