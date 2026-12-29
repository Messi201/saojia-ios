import Foundation

// 商品：条码 + 名字 + 卖价 + 进价（可空）+ 库存
struct Product: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var barcode: String
    var name: String
    var sellPrice: Double
    var buyPrice: Double?
    var stock: Int
    var unit: String = "件"
    var createdAt: Date = Date()
}

// 怎么付的
enum PayMethod: String, Codable, CaseIterable, Identifiable {
    case cash = "现金"
    case wechat = "微信"
    case alipay = "支付宝"
    case sqb = "收钱吧"

    var id: String { rawValue }
}

// 购物车里的一行
struct CartLine: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var productID: UUID
    var barcode: String
    var name: String
    var price: Double
    var count: Int

    var amount: Double { price * Double(count) }
}

// 一单生意
struct Order: Identifiable, Codable {
    var id: UUID = UUID()
    var no: String
    var date: Date
    var lines: [CartLine]
    var total: Double
    var payMethod: PayMethod
    var received: Double
    var change: Double

    var count: Int {
        lines.reduce(0) { $0 + $1.count }
    }
}

// 扫到商品库里没有的条码时，带着条码去建档
struct PendingCode: Identifiable {
    var id: UUID = UUID()
    var code: String
}

// 订单按天分组
struct DayGroup: Identifiable {
    var day: Date
    var orders: [Order]
    var id: Date { day }
}

// 日期/金额格式
enum Fmt {
    static let time: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f
    }()

    static let day: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy年M月d日"
        return f
    }()

    static let dayTime: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "M月d日 HH:mm"
        return f
    }()
}

enum Money {
    // 12.5 -> "12.50"
    static func str(_ v: Double) -> String {
        String(format: "%.2f", v)
    }

    // 12.5 -> "¥12.50"
    static func yuan(_ v: Double) -> String {
        "¥" + str(v)
    }

    // 文本输入转金额，逗号也当小数点
    static func parse(_ text: String) -> Double {
        Double(text.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)) ?? 0
    }
}
