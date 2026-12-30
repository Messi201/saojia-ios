import SwiftUI

// 数据报表（对应安卓 activity_data）：今日/本周/本月/累计 + 商品排行 + 时段 + 二级入口 + 导出 + 清空
struct DataScreen: View {
    @EnvironmentObject var store: Store

    @State private var range = 0            // 0 今日 1 近7天 2 本月 3 累计
    @State private var metric = 0           // 0 销售额 1 销量
    @State private var showAll = false
    @State private var pickItem: String? = nil
    @State private var csvURL: URL? = nil
    @State private var askClear = false
    @State private var pwdOpen = false

    private var cal: Calendar { Calendar.current }
    private var dayStart: Date { cal.startOfDay(for: Date()) }

    private var weekStart: Date {
        cal.dateInterval(of: .weekOfYear, for: Date())?.start ?? dayStart
    }
    private var monthStart: Date {
        cal.dateInterval(of: .month, for: Date())?.start ?? dayStart
    }

    private var todayS: (sum: Double, orders: Int, pieces: Int) { store.todayStats }
    private var weekS: (sum: Double, orders: Int, pieces: Int) { store.stats(from: weekStart) }
    private var monthS: (sum: Double, orders: Int, pieces: Int) { store.stats(from: monthStart) }
    private var allS: (sum: Double, orders: Int, pieces: Int) { store.stats() }

    private var from: Date {
        switch range {
        case 0: return dayStart
        case 1: return cal.date(byAdding: .day, value: -7, to: Date()) ?? dayStart
        case 2: return monthStart
        default: return .distantPast
        }
    }

    private var profit: (revenue: Double, gain: Double, costPieces: Int, noCostPieces: Int) {
        store.profit(from: from, to: Date())
    }

    private var rows: [RankRow] { store.rank(from: from, to: Date()) }
    private var shown: [RankRow] { showAll ? rows : Array(rows.prefix(10)) }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 12) {
                header
                topBar
                entryCards
                statsGrid
                profitCard
                chipsRow
                rankCard
                hourCard
                dailyRepRow
                exportRow
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 30)
        }
        .background(C.bg)
        .navigationTitle("数据报表")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: Binding(get: { pickItem.map { ItemKey(name: $0) } },
                             set: { if $0 == nil { pickItem = nil } })) { k in
            ItemDetailSheet(name: k.name)
                .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $pwdOpen) {
            ClearMonthSheet()
                .environmentObject(store)
                .presentationDetents([.height(240)])
        }
        .alert("清空本月的销售记录？", isPresented: $askClear) {
            Button("算了", role: .cancel) {}
            Button("要清", role: .destructive) { pwdOpen = true }
        } message: {
            Text("清掉之后这个月的报表、排行都归零，库存不动。清之前建议先导出。")
        }
    }

    // MARK: 顶部

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("数据报表")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(C.ink)
            Text("小卖部 · 今日、本周、本月、卖得最好的一眼看完")
                .font(.system(size: 12))
                .tracking(1.6)
                .foregroundStyle(C.sub)
        }
    }

    private var topBar: some View {
        HStack(spacing: 8) {
            NavigationLink {
                MonthlyScreen()
            } label: {
                pill("月总结", "calendar")
            }
            .buttonStyle(.plain)

            Button {
                askClear = true
            } label: {
                pill("清空本月", "trash")
            }
            .buttonStyle(.plain)

            Spacer(minLength: 0)

            NavigationLink {
                AnalyzeScreen()
            } label: {
                pill("看结构", "chart.bar.doc.horizontal")
            }
            .buttonStyle(.plain)
        }
    }

    private func pill(_ t: String, _ icon: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon).font(.system(size: 11, weight: .semibold))
            Text(t).font(.system(size: 12.5, weight: .semibold))
        }
        .foregroundStyle(C.ink)
        .padding(.horizontal, 11)
        .frame(height: 32)
        .background(C.card)
        .clipShape(Capsule())
        .overlay(Capsule().stroke(C.line))
    }

    private var entryCards: some View {
        VStack(spacing: 8) {
            NavigationLink { AnalyzeScreen() } label: {
                entry("商品结构分析", "二八 · 四象限，看哪些货该保、哪些该砍", "chart.pie")
            }
            .buttonStyle(.plain)
            NavigationLink { MonthlyScreen() } label: {
                entry("月总结", "一个月卖多少、赚多少、跟上个月比", "calendar.badge.clock")
            }
            .buttonStyle(.plain)
        }
    }

    private func entry(_ title: String, _ sub: String, _ icon: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(C.orange)
                .frame(width: 40, height: 40)
                .background(C.orange.opacity(0.10))
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 15.5, weight: .semibold))
                    .foregroundStyle(C.ink)
                Text(sub)
                    .font(.system(size: 12))
                    .foregroundStyle(C.sub)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(C.line)
        }
        .cardStyle(14)
    }

    private var statsGrid: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                statBox("今日", todayS.sum, String(todayS.orders) + " 单")
                statBox("本周", weekS.sum, String(weekS.orders) + " 单")
            }
            HStack(spacing: 10) {
                statBox("本月", monthS.sum, String(monthS.orders) + " 单")
                statBox("累计", allS.sum, String(allS.orders) + " 单")
            }
        }
    }

    private var dailyRepRow: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text("日报")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(C.ink)
                Text(store.dailyReport ? "每天 21:40 提醒看账、存图发出去" : "关着，不提醒")
                    .font(.system(size: 12))
                    .foregroundStyle(C.sub)
            }
            Spacer(minLength: 0)
            Toggle("", isOn: Binding(get: { store.dailyReport }, set: { v in
                store.setDailyReport(v)
                Feedback.hit()
            }))
            .labelsHidden()
            .tint(C.green)
        }
        .cardStyle(14)
    }

    private var exportRow: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let url = csvURL {
                ShareLink(item: url) {
                    HStack {
                        Image(systemName: "square.and.arrow.up")
                        Text("把这个月的表发出去")
                        Spacer()
                    }
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(C.green)
                    .padding(.horizontal, 16)
                    .frame(height: 50)
                    .background(C.greenSoft)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            }
            Menu {
                Button {
                    csvURL = Export.writeMonthCsv(store: store)
                    if csvURL != nil { Feedback.ok() } else { Feedback.warn() }
                } label: {
                    Label("本月对账单 · 每单每件", systemImage: "list.bullet.rectangle")
                }
                Button {
                    csvURL = Export.writeMonthFlowCsv(store: store)
                    if csvURL != nil { Feedback.ok() } else { Feedback.warn() }
                } label: {
                    Label("本月进销存 · 卖了多少还剩多少", systemImage: "shippingbox")
                }
            } label: {
                HStack {
                    Image(systemName: "tablecells")
                    Text("导出本月")
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down").font(.system(size: 11))
                }
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(C.ink)
                .padding(.horizontal, 16)
                .frame(height: 50)
                .background(C.card)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(C.line))
            }

            Text("对账单：每单每件，对账用；进销存：每种货卖了多少、还剩多少、压着多少钱。Excel 能直接开。")
                .font(.system(size: 12))
                .foregroundStyle(C.sub)
        }
    }

    // MARK: 小件

    private func statBox(_ title: String, _ money: Double, _ sub: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 12.5))
                .foregroundStyle(C.sub)
            Text(Money.yuan(money))
                .font(.system(size: 22, weight: .heavy, design: .rounded))
                .foregroundStyle(C.ink)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
            Text(sub)
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(C.sub)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(C.card)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(C.line))
    }

    private var profitCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("毛利")
                .font(.system(size: 12.5))
                .foregroundStyle(C.sub)
            if profit.costPieces == 0 {
                Text("入库时顺手填上进价，就能看到这单赚了多少")
                    .font(.system(size: 13))
                    .foregroundStyle(C.orange)
            } else {
                Text(Money.yuan(profit.gain))
                    .font(.system(size: 22, weight: .heavy, design: .rounded))
                    .foregroundStyle(C.green)
                Text(profit.noCostPieces > 0
                     ? "还有 " + String(profit.noCostPieces) + " 件没录进价，没算进来"
                     : String(profit.costPieces) + " 件按进价算的")
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(C.sub)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(C.card)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(C.line))
    }

    private var chipsRow: some View {
        HStack(spacing: 8) {
            chip("今日", 0)
            chip("近 7 天", 1)
            chip("本月", 2)
            chip("累计", 3)
        }
    }

    private func chip(_ t: String, _ i: Int) -> some View {
        let on = range == i
        return Button {
            range = i
            Feedback.hit()
        } label: {
            Text(t)
                .font(.system(size: 13, weight: on ? .semibold : .regular))
                .foregroundStyle(on ? .white : C.ink)
                .padding(.horizontal, 13)
                .frame(height: 32)
                .background(on ? C.green : C.card)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(on ? C.green : C.line))
        }
        .buttonStyle(.plain)
    }

    private var rankCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("商品排行")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(C.ink)
                Spacer()
                Picker("", selection: $metric) {
                    Text("销售额").tag(0)
                    Text("销量").tag(1)
                }
                .pickerStyle(.segmented)
                .frame(width: 150)
            }

            if rows.isEmpty {
                Text("这段时间还没卖东西")
                    .font(.system(size: 13))
                    .foregroundStyle(C.sub)
            } else {
                ForEach(shown, id: \.name) { r in
                    Button {
                        pickItem = r.name
                    } label: {
                        rankRow(r)
                    }
                    .buttonStyle(.plain)
                }
                if rows.count > 10 {
                    Button(showAll ? "收起，只看前 10 种"
                           : "还有 " + String(rows.count - 10) + " 种没显示，点开看全部") {
                        showAll.toggle()
                    }
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(C.green)
                }
            }
        }
        .padding(14)
        .background(C.card)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(C.line))
    }

    private var moneySum: Double { rows.reduce(0.0) { $0 + $1.money } }
    private var qtySum: Int { rows.reduce(0) { $0 + $1.qty } }

    private func rankRow(_ r: RankRow) -> some View {
        let ratio = moneySum > 0 ? r.money / moneySum : 0
        let top = metric == 0 ? moneySum : Double(qtySum)
        let v = metric == 0 ? r.money : Double(r.qty)
        let pr = top > 0 ? v / top : 0
        let label = metric == 0 ? Money.yuan(r.money) : String(r.qty) + " 件"
        return VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(r.name)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(C.ink)
                    .lineLimit(1)
                Spacer()
                Text(label)
                    .font(.system(size: 13, design: .monospaced))
                    .foregroundStyle(C.sub)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(C.line.opacity(0.6))
                    Capsule().fill(metric == 0 ? C.green : C.orange)
                        .frame(width: max(3, geo.size.width * CGFloat(pr)))
                }
            }
            .frame(height: 5)
            Text(String(r.qty) + " 件 · " + Money.yuan(r.money) + " · 占 "
                 + String(format: "%.0f%%", ratio * 100))
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(C.sub.opacity(0.9))
        }
        .padding(.vertical, 4)
    }

    private var hourCard: some View {
        let bands = store.hourBands()
        let maxMoney = bands.map { $0.money }.max() ?? 0
        let peak = bands.max { $0.money < $1.money }
        var peakLabel = "近 7 天"
        if let p = peak, p.money > 0 {
            peakLabel = "近 7 天 · 最忙 " + p.label
        }
        return VStack(alignment: .leading, spacing: 10) {
            Text("什么时候卖得最多")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(C.ink)
            Text(peakLabel)
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(C.sub)
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(bands.indices, id: \.self) { i in
                    let b = bands[i]
                    let h = maxMoney > 0 ? b.money / maxMoney : 0
                    VStack(spacing: 5) {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(C.green.opacity(0.25 + 0.6 * h))
                            .frame(height: max(6, 70 * h))
                        Text(b.label)
                            .font(.system(size: 9))
                            .foregroundStyle(C.sub)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 96, alignment: .bottom)
        }
        .padding(14)
        .background(C.card)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(C.line))
    }
}

struct ItemKey: Identifiable {
    var name: String
    var id: String { name }
}

// 清空本月：先过密码
struct ClearMonthSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss

    @State private var pwd = ""
    @State private var msg = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("管理密码")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(C.ink)
            Text(store.hasAdminPwd ? "输入管理密码，确认清掉本月销售记录" : "还没设过管理密码，先去「我的 → 管理密码」设一个")
                .font(.system(size: 12.5))
                .foregroundStyle(C.sub)

            SecureField("密码", text: $pwd)
                .keyboardType(.numberPad)
                .fieldStyle()

            if !msg.isEmpty {
                Text(msg)
                    .font(.system(size: 12.5))
                    .foregroundStyle(C.orange)
            }

            Button {
                guard store.hasAdminPwd else { msg = "还没设管理密码"; return }
                guard store.checkAdminPwd(pwd) else {
                    msg = "密码不对"
                    Feedback.warn()
                    return
                }
                let cal = Calendar.current
                let start = cal.dateInterval(of: .month, for: Date())?.start ?? Date()
                let victims = store.orders.filter { $0.at >= start }
                for o in victims { store.deleteRecord(o) }
                Feedback.ok()
                dismiss()
            } label: {
                Text("清空本月")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(C.red)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .padding(18)
    }
}

// 点排行里的一行：这件是哪天卖过的、卖在哪几单
struct ItemDetailSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    var name: String

    private var code: String? {
        store.products.first { $0.name == name }?.code
    }

    private var list: [(at: Date, qty: Int, money: Double, no: String)] {
        guard let c = code else { return [] }
        return store.history(of: c)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    Text(name)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(C.ink)
                    if let c = code {
                        Text("条码 " + c + " · 价签 " + Money.yuan(store.priceOf(c))
                             + " · 库存 " + String(store.stockOf(c)))
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundStyle(C.sub)
                    }
                    if list.isEmpty {
                        Text("这段时间没有卖过这件")
                            .font(.system(size: 13))
                            .foregroundStyle(C.sub)
                    } else {
                        let pieces = list.reduce(0) { $0 + $1.qty }
                        let money = list.reduce(0.0) { $0 + $1.money }
                        Text("共 " + String(pieces) + " 件 · " + Money.yuan(money))
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(C.green)
                        ForEach(list.indices, id: \.self) { i in
                            let it = list[i]
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(Fmt.mdhm.string(from: it.at))
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundStyle(C.ink)
                                    Text(it.no)
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundStyle(C.sub)
                                }
                                Spacer()
                                Text("×" + String(it.qty) + " · " + Money.yuan(it.money))
                                    .font(.system(size: 13, design: .monospaced))
                                    .foregroundStyle(C.sub)
                            }
                            .padding(10)
                            .background(C.card)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                    }
                }
                .padding(16)
            }
            .background(C.bg)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("关") { dismiss() } }
            }
        }
    }
}
