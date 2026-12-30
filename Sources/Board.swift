import Foundation

// 报表用的货品榜（照安卓 Store.itemBoard：{条码, 名称, 件数, 销售额, 毛利额}）
struct BoardRow: Identifiable, Hashable {
    var id: String { code }
    var code: String
    var name: String
    var qty: Int
    var money: Double
    var gain: Double
    var unitGain: Double { qty > 0 ? gain / Double(qty) : 0 }
}

extension Store {
    /// kind：0 按销售额、1 按销量、2 按毛利额
    func itemBoard(from: Date, to: Date, kind: Int = 0) -> [BoardRow] {
        var map: [String: BoardRow] = [:]
        var order: [String] = []
        for o in orders where o.at >= from && o.at <= to {
            for it in o.items {
                let money = it.p * Double(it.q)
                let c = cost[it.c] ?? 0
                let gain = c > 0 ? (it.p - c) * Double(it.q) : 0
                if var cur = map[it.c] {
                    cur.qty += it.q
                    cur.money += money
                    cur.gain += gain
                    map[it.c] = cur
                } else {
                    map[it.c] = BoardRow(code: it.c, name: it.n, qty: it.q, money: money, gain: gain)
                    order.append(it.c)
                }
            }
        }
        var all = order.compactMap { map[$0] }
        for i in all.indices {
            all[i].money = Money.round2(all[i].money)
            all[i].gain = Money.round2(all[i].gain)
        }
        switch kind {
        case 1: all.sort { $0.qty > $1.qty }
        case 2: all.sort { $0.gain > $1.gain }
        default: all.sort { $0.money > $1.money }
        }
        return all
    }

    /// 往前数几个月（0 = 这个月，1 = 上个月）
    func monthRange(_ ago: Int) -> (from: Date, to: Date) {
        let cal = Calendar.current
        let now = Date()
        var start = cal.dateInterval(of: .month, for: now)?.start ?? now
        for _ in 0..<max(0, ago) {
            start = cal.date(byAdding: .month, value: -1, to: start) ?? start
        }
        let end = cal.date(byAdding: .month, value: 1, to: start) ?? now
        let to = min(now, end.addingTimeInterval(-1))
        return (start, ago == 0 ? now : to)
    }

    /// 某件货最后一次卖出是什么时候
    func lastSoldAt(_ code: String) -> Date? {
        var last: Date? = nil
        for o in orders {
            for it in o.items where it.c == code {
                if last == nil || o.at > last! { last = o.at }
            }
        }
        return last
    }

    /// 截屏补录（收钱吧）那一批：总额、单数
    func extRange(from: Date, to: Date) -> (money: Double, orders: Int) {
        var m = 0.0, n = 0
        for o in orders where o.at >= from && o.at <= to && o.ext && !o.refunded {
            m += o.total
            n += 1
        }
        return (Money.round2(m), n)
    }

    /// 缺货算不算一条：默认按预警线
    func dynThreshold(_ code: String) -> Int { lowThreshold }
}
