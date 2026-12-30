import SwiftUI

struct HomeView: View {
    @EnvironmentObject var store: Store
    @State private var goScan = false
    @State private var route: Route? = nil

    enum Route: String, Identifiable {
        case recon = "对账", daily = "日报", stock = "库存", orders = "订单",
             channel = "渠道比价", replen = "补货单", price = "调价"
        var id: String { rawValue }
    }

    private var today: (sum: Double, orders: Int, pieces: Int) { store.todayStats }
    private var reconMeta: (text: String, diff: Double, done: Bool) { store.reconTodayMeta }
    private var stock: (value: Double, missing: Int) { store.stockValue }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    header
                    moneyCard
                    HStack(spacing: 12) {
                        miniCard(title: "对账", value: reconMeta.text,
                                 tint: reconMeta.done && abs(reconMeta.diff) < 0.005 ? C.green : C.orange) {
                            route = .recon
                        }
                        miniCard(title: "库存压着", value: Money.yuan(stock.value),
                                 note: stock.missing > 0 ? "\(stock.missing) 件没填进价" : nil,
                                 tint: C.ink) {
                            route = .stock
                        }
                    }
                    HStack(spacing: 12) {
                        miniCard(title: "今天单数", value: "\(today.orders) 单", tint: C.ink) { route = .orders }
                        miniCard(title: "今天件数", value: "\(today.pieces) 件", tint: C.ink) { route = .orders }
                    }
                    scanButton
                    grid
                    recentList
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .background(C.bg)
            .navigationTitle("扫价")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(isPresented: $goScan) { ScanScreen() }
            .navigationDestination(item: $route) { r in
                switch r {
                case .recon: ReconScreen()
                case .daily: DailyScreen()
                case .stock: StockScreen()
                case .orders: OrdersScreen()
                case .channel: ChannelScreen()
                case .replen: ReplenScreen()
                case .price: PriceScreen()
                }
            }
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(Fmt.short.string(from: Date()))
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(C.ink)
                Text("小卖部 · 今天生意")
                    .font(.system(size: 14))
                    .foregroundStyle(C.sub)
            }
            Spacer()
            Image(systemName: "storefront")
                .font(.system(size: 22))
                .foregroundStyle(C.green)
                .padding(10)
                .background(C.greenSoft)
                .clipShape(Circle())
        }
        .padding(.top, 8)
    }

    private var moneyCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("今天卖了")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(C.sub)
            Text(Money.yuan(today.sum))
                .font(.system(size: 40, weight: .heavy, design: .rounded))
                .foregroundStyle(C.green)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
            Text("\(today.orders) 单 · \(today.pieces) 件 · 出院即扣库存")
                .font(.system(size: 13))
                .foregroundStyle(C.sub)
        }
        .cardStyle(18)
    }

    private func miniCard(title: String, value: String, note: String? = nil,
                          tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(.system(size: 13)).foregroundStyle(C.sub)
                Text(value)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(tint)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                Text(note ?? " ")
                    .font(.system(size: 11))
                    .foregroundStyle(C.orange)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardStyle(14)
        }
        .buttonStyle(.plain)
    }

    private var scanButton: some View {
        Button { goScan = true } label: {
            VStack(spacing: 10) {
                ZStack {
                    Circle().fill(C.green).frame(width: 132, height: 132)
                        .shadow(color: C.green.opacity(0.35), radius: 18, y: 8)
                    Image(systemName: "barcode.viewfinder")
                        .font(.system(size: 54, weight: .semibold))
                        .foregroundStyle(.white)
                }
                Text("点一下扫码开单")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(C.ink)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
        }
        .buttonStyle(.plain)
    }

    private var grid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 4), spacing: 12) {
            entry("对账单", "checkmark.seal", .recon)
            entry("日报", "chart.bar.doc.horizontal", .daily)
            entry("库存", "shippingbox", .stock)
            entry("订单", "list.bullet.rectangle", .orders)
            entry("渠道价", "arrow.left.arrow.right", .channel)
            entry("补货", "cart.badge.plus", .replen)
            entry("调价", "tag", .price)
            entry("全部商品", "square.grid.2x2", .stock)
        }
    }

    private func entry(_ title: String, _ icon: String, _ r: Route) -> some View {
        Button { route = r } label: {
            VStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: 20)).foregroundStyle(C.green)
                Text(title).font(.system(size: 12)).foregroundStyle(C.ink).lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(C.card)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(C.line))
        }
        .buttonStyle(.plain)
    }

    private func timeLine(_ o: Order) -> String {
        let t: String = Fmt.hm.string(from: o.at)
        let p: String = o.displayPay.label
        return t + " · " + p
    }

    private var recentList: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("今天的单").font(.system(size: 16, weight: .bold)).foregroundStyle(C.ink)
                Spacer()
                Button("全部") { route = .orders }
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(C.green)
            }
            let list = Array(store.ordersOfDay(Date()).sorted { $0.at > $1.at }.prefix(3))
            if list.isEmpty {
                Text("今天还没开张").font(.system(size: 14)).foregroundStyle(C.sub)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .cardStyle(14)
            } else {
                ForEach(list) { o in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(timeLine(o))
                                .font(.system(size: 13)).foregroundStyle(C.sub)
                            Text(o.items.map { $0.n }.joined(separator: "、"))
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(C.ink)
                                .lineLimit(1)
                        }
                        Spacer()
                        Text(Money.yuan(o.total))
                            .font(.system(size: 17, weight: .bold, design: .rounded))
                            .foregroundStyle(C.ink)
                    }
                    .cardStyle(12)
                }
            }
        }
        .padding(.top, 4)
    }
}
