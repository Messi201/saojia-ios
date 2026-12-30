import Foundation

// MARK: - 商品（跟安卓一样：条码当主键，库存/改价/进价三张表分开存）

struct Prod: Identifiable, Codable, Hashable {
    var code: String          // 条码
    var name: String          // 品名
    var price: Double         // 价签价
    var unit: String = "件"
    /// true = 用户自己录的货（同步时进 custom）；false = 价签库里的货；nil = 老数据，装载时补判
    var userAdded: Bool? = nil
    var id: String { code }
}

// 购物车/订单里的一行
struct Line: Identifiable, Codable, Hashable {
    var code: String
    var name: String
    var price: Double
    var qty: Int
    var id: String { code }
    var amount: Double { price * Double(qty) }
}

// 订单里的一件
struct OrderItem: Codable, Hashable {
    var c: String   // 条码
    var n: String   // 品名
    var q: Int      // 件数
    var p: Double   // 单价
}

enum Pay: String, Codable, CaseIterable, Identifiable {
    case sqb = "sqb"
    case cash = "cash"
    var id: String { rawValue }
    var label: String { self == .cash ? "现金" : "收钱吧" }
}

// 一单
struct Order: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var at: Date
    var count: Int
    var total: Double
    var items: [OrderItem]
    var ext: Bool = false        // 平台截屏补录
    var no: String? = nil        // 平台单号
    var room: String? = nil      // 房间号
    var manual: Bool = false     // 手工补录
    var cutStock: Bool = true    // 这单扣没扣库存
    var pay: Pay? = nil
    var paid: Double = 0
    var why: String? = nil       // 实收≠应收的原因

    var displayPay: Pay { pay ?? .sqb }
    var isRealCash: Bool { pay == .cash }
    var noText: String { no ?? "—" }
    var refunded: Bool { why == "已退单" }
}

// 渠道价：哪个批发商、整件多少钱、一件几包、一件用几天
struct Chan: Codable, Hashable, Identifiable {
    var id: String { name + "_" + String(packPrice) }
    var name: String
    var packPrice: Double
    var qty: Int
    var unit: String
    var days: Int
    /// 安卓 chan2 里每行还带一个 lo（散买 1/整件 0）。苹果这边不参与计算，
    /// 但必须原样存回去，否则苹果改一次渠道价，安卓的散买标记就被抹掉了。
    var loose: Bool? = nil
    var unitPrice: Double { qty > 0 ? packPrice / Double(qty) : packPrice }
    var perDayCost: Double { days > 0 ? packPrice / Double(days) : 0 }
}

// 日终对账，一天一条
struct Recon: Identifiable, Codable, Hashable {
    var id: String { day }
    var day: String          // yyyy-MM-dd
    var at: Date
    var shouldSqb: Double
    var shouldCash: Double
    var realSqb: Double
    var realCash: Double
    var reason: String? = nil
    var diff: Double { (realSqb - shouldSqb) + (realCash - shouldCash) }
    var settled: Bool { abs(diff) < 0.005 }
}

// 按天分组的订单
struct DayGroup: Identifiable {
    var day: Date
    var orders: [Order]
    var id: Date { day }
    var total: Double { orders.reduce(0) { $0 + $1.total } }
    var count: Int { orders.reduce(0) { $0 + $1.count } }
}

// MARK: - 格式化

enum Fmt {
    static let hm: DateFormatter = { let f = DateFormatter(); f.dateFormat = "HH:mm"; return f }()
    static let mdhm: DateFormatter = { let f = DateFormatter(); f.dateFormat = "M月d日 HH:mm"; return f }()
    static let day: DateFormatter = { let f = DateFormatter(); f.dateFormat = "yyyy年M月d日"; return f }()
    static let short: DateFormatter = {
        let f = DateFormatter(); f.dateFormat = "M月d日 EEEE"
        f.locale = Locale(identifier: "zh_CN"); return f
    }()
    static let dayKey: DateFormatter = { let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; return f }()
    static let yymmdd: DateFormatter = { let f = DateFormatter(); f.dateFormat = "yyMMdd"; return f }()

    /// 今天 / 昨天 / 12月28日 周一
    static func dayLabel(_ d: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(d) { return "今天" }
        if cal.isDateInYesterday(d) { return "昨天" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M月d日 EEEE"
        return f.string(from: d)
    }
}

enum Money {
    static func str(_ v: Double) -> String { String(format: "%.2f", v) }
    static func yuan(_ v: Double) -> String { "¥" + str(v) }
    static func parse(_ t: String) -> Double {
        Double(t.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)) ?? 0
    }
    static func round2(_ v: Double) -> Double { (v * 100).rounded() / 100 }
}


// 商品排行的一行
struct RankRow: Identifiable, Hashable {
    var id: String { name }
    var name: String
    var qty: Int
    var money: Double
}
