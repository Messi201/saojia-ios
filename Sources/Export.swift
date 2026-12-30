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
}
