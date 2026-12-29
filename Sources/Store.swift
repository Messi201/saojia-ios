import Foundation
import SwiftUI

// 全部数据存在手机本地的一个 JSON 文件里，App 关掉再开还在
final class Store: ObservableObject {
    @Published var products: [Product] = []
    @Published var cart: [CartLine] = []
    @Published var orders: [Order] = []

    private var seq: Int = 1
    private let fileURL: URL

    private struct DB: Codable {
        var products: [Product]
        var cart: [CartLine]
        var orders: [Order]
        var seq: Int
    }

    init() {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        let url = dir.appendingPathComponent("saojia-db.json")
        self.fileURL = url

        if let data = try? Data(contentsOf: url),
           let db = try? JSONDecoder().decode(DB.self, from: data) {
            self.products = db.products
            self.cart = db.cart
            self.orders = db.orders
            self.seq = db.seq
        }
    }

    // MARK: - 存盘

    private func save() {
        let db = DB(products: products, cart: cart, orders: orders, seq: seq)
        guard let data = try? JSONEncoder().encode(db) else { return }
        try? data.write(to: fileURL, options: [.atomic])
    }

    // MARK: - 汇总

    var cartCount: Int {
        cart.reduce(0) { $0 + $1.count }
    }

    var cartTotal: Double {
        cart.reduce(0) { $0 + $1.amount }
    }

    var todayOrders: [Order] {
        orders.filter { Calendar.current.isDateInToday($0.date) }
    }

    var todayTotal: Double {
        todayOrders.reduce(0) { $0 + $1.total }
    }

    var todayItemCount: Int {
        todayOrders.reduce(0) { $0 + $1.count }
    }

    var groupedOrders: [DayGroup] {
        let cal = Calendar.current
        let groups = Dictionary(grouping: orders) { cal.startOfDay(for: $0.date) }
        return groups.keys.sorted(by: >).map { day in
            DayGroup(day: day, orders: (groups[day] ?? []).sorted { $0.date > $1.date })
        }
    }

    // MARK: - 商品

    func product(barcode: String) -> Product? {
        let code = barcode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !code.isEmpty else { return nil }
        if let p = products.first(where: { $0.barcode == code }) { return p }
        // 有些包装上的 13 位条码，扫出来会丢掉最前面的 0
        if code.count == 12, let p = products.first(where: { $0.barcode == "0" + code }) { return p }
        if code.count == 13, code.hasPrefix("0"), let p = products.first(where: { $0.barcode == String(code.dropFirst()) }) { return p }
        return nil
    }

    @discardableResult
    func upsert(_ p: Product) -> Product {
        var saved = p
        if let i = products.firstIndex(where: { $0.id == p.id }) {
            saved.id = products[i].id
            products[i] = saved
        } else if !p.barcode.isEmpty, let i = products.firstIndex(where: { $0.barcode == p.barcode }) {
            saved.id = products[i].id
            products[i] = saved
        } else {
            products.append(saved)
        }
        save()
        return saved
    }

    func deleteProduct(_ id: UUID) {
        products.removeAll { $0.id == id }
        save()
    }

    // MARK: - 购物车

    @discardableResult
    func addToCart(_ p: Product) -> CartLine {
        if let i = cart.firstIndex(where: { $0.productID == p.id }) {
            cart[i].count += 1
            save()
            return cart[i]
        }
        let line = CartLine(productID: p.id, barcode: p.barcode, name: p.name, price: p.sellPrice, count: 1)
        cart.append(line)
        save()
        return line
    }

    func bump(_ lineID: UUID, by delta: Int) {
        guard let i = cart.firstIndex(where: { $0.id == lineID }) else { return }
        cart[i].count += delta
        if cart[i].count <= 0 {
            cart.remove(at: i)
        }
        save()
    }

    func removeLine(_ lineID: UUID) {
        cart.removeAll { $0.id == lineID }
        save()
    }

    func clearCart() {
        cart = []
        save()
    }

    // MARK: - 收款

    @discardableResult
    func checkout(pay: PayMethod, received: Double) -> Order {
        let total = cartTotal
        let order = Order(no: nextNo(),
                          date: Date(),
                          lines: cart,
                          total: total,
                          payMethod: pay,
                          received: received,
                          change: max(0, received - total))

        // 出货就扣库存，扣到 0 为止
        for line in cart {
            if let i = products.firstIndex(where: { $0.id == line.productID }) {
                products[i].stock = max(0, products[i].stock - line.count)
            }
        }

        orders.append(order)
        cart = []
        seq += 1
        save()
        return order
    }

    // 只删记录，不动库存（跟安卓版口径一致）
    func deleteOrder(_ id: UUID) {
        orders.removeAll { $0.id == id }
        save()
    }

    private func nextNo() -> String {
        let f = DateFormatter()
        f.dateFormat = "yyMMdd"
        return f.string(from: Date()) + String(format: "%03d", seq)
    }
}
