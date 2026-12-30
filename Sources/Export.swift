import Foundation

// 导出本月对账单 CSV（跟安卓 Export 一个口径：只统计本月，Excel 能直接开）
enum Export {
    static func writeMonthCsv(store: Store) -> URL? {
        let cal = Calendar.current
        guard let start = cal.dateInterval(of: .month, for: Date())?.start else { return nil }
        let now = Date()
        let list = store.orders.filter { $0.at >= start && $0.at <= now }
        guard !list.isEmpty else { return nil }

        var rows: [String] = ["日期,时间,单号,品名,件数,单价,成本,金额,收款方式"]
        let dayF = Fmt.dayKey
        let hmF = Fmt.hm
        for o in list.sorted(by: { $0.at < $1.at }) {
            for it in o.items {
                let cost = store.cost[it.c].map { Money.str($0) } ?? ""
                rows.append([
                    dayF.string(from: o.at),
                    hmF.string(from: o.at),
                    o.noText.replacingOccurrences(of: ",", with: " "),
                    it.n.replacingOccurrences(of: ",", with: " "),
                    String(it.q),
                    Money.str(it.p),
                    cost,
                    Money.str(it.p * Double(it.q)),
                    o.displayPay.label
                ].joined(separator: ","))
            }
        }
        let total = list.reduce(0.0) { $0 + $1.total }
        rows.append("")
        rows.append("合计,,,,,,," + Money.str(total) + ", " + String(list.count) + " 单")

        let text = rows.joined(separator: "\n")
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM"
        let name = "扫价对账-" + fmt.string(from: Date()) + ".csv"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        // 带 BOM，Excel 打开不乱码
        let bom = "\u{FEFF}"
        try? (bom + text).write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    /// 导出本月进销存：进了多少、卖了多少、还剩多少（跟安卓 writeMonthFlowCsv 一个口径）
    static func writeMonthFlowCsv(store: Store) -> URL? {
        let cal = Calendar.current
        guard let start = cal.dateInterval(of: .month, for: Date())?.start else { return nil }
        let now = Date()

        struct Flow { var soldQty = 0; var soldMoney = 0.0; var gain = 0.0 }
        var map: [String: Flow] = [:]
        var names: [String: String] = [:]
        var order: [String] = []
        for o in store.orders where o.at >= start && o.at <= now {
            for it in o.items {
                var f = map[it.c] ?? Flow()
                f.soldQty += it.q
                f.soldMoney += it.p * Double(it.q)
                let c = store.cost[it.c] ?? 0
                if c > 0 { f.gain += (it.p - c) * Double(it.q) }
                map[it.c] = f
                names[it.c] = it.n
                if !order.contains(it.c) { order.append(it.c) }
            }
        }
        // 商品库里有库存、这个月没卖过的也要列出来（剩多少全靠它）
        for p in store.products where !map.keys.contains(p.code) {
            map[p.code] = Flow()
            names[p.code] = p.name
            order.append(p.code)
        }
        guard !order.isEmpty else { return nil }

        var rows: [String] = ["条码,品名,本月卖出件数,本月销售额,本月毛利,现有库存,进价,按进价压着"]
        var totalSold = 0.0, totalGain = 0.0, totalStock = 0.0
        for code in order {
            let f = map[code] ?? Flow()
            let stock = store.stockOf(code)
            let cost = store.cost[code] ?? 0
            totalSold += f.soldMoney
            totalGain += f.gain
            totalStock += cost * Double(stock)
            rows.append([
                code,
                (names[code] ?? "").replacingOccurrences(of: ",", with: " "),
                String(f.soldQty),
                Money.str(Money.round2(f.soldMoney)),
                Money.str(Money.round2(f.gain)),
                String(stock),
                cost > 0 ? Money.str(cost) : "",
                cost > 0 ? Money.str(Money.round2(cost * Double(stock))) : ""
            ].joined(separator: ","))
        }
        rows.append("")
        rows.append("合计,,,"
                    + Money.str(Money.round2(totalSold)) + ","
                    + Money.str(Money.round2(totalGain)) + ",,,"
                    + Money.str(Money.round2(totalStock)))

        let text = rows.joined(separator: "\n")
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM"
        let name = "扫价进销存-" + fmt.string(from: Date()) + ".csv"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        try? ("\u{FEFF}" + text).write(to: url, atomically: true, encoding: .utf8)
        return url
    }
}
