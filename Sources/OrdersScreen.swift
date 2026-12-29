import SwiftUI

struct OrdersScreen: View {
    @EnvironmentObject var store: Store

    @State private var detail: Order?
    @State private var pendingDelete: Order?

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 16) {
                    summaryCard

                    if store.orders.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "list.bullet.rectangle")
                                .font(.system(size: 40))
                                .foregroundStyle(C.line)
                            Text("还没有单")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(C.sub)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 50)
                    } else {
                        ForEach(store.groupedOrders) { group in
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text(Fmt.day.string(from: group.day))
                                        .font(.system(size: 15, weight: .bold))
                                        .foregroundStyle(C.ink)
                                    Spacer()
                                    Text("\(group.orders.count) 单 · \(Money.yuan(group.orders.reduce(0) { $0 + $1.total }))")
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundStyle(C.sub)
                                }
                                ForEach(group.orders) { o in
                                    orderRow(o)
                                }
                            }
                        }
                    }
                }
                .padding(16)
            }
            .background(C.bg.ignoresSafeArea())
            .navigationTitle("订单")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(item: $detail) { o in
                OrderDetailView(order: o)
            }
            .confirmationDialog("删掉这条记录？", isPresented: deleteBinding) {
                Button("删记录（不动库存）", role: .destructive) {
                    if let o = pendingDelete {
                        store.deleteOrder(o.id)
                    }
                    pendingDelete = nil
                }
                Button("取消", role: .cancel) {
                    pendingDelete = nil
                }
            } message: {
                Text("只删这一单的记录，商品库存不变")
            }
        }
    }

    private var deleteBinding: Binding<Bool> {
        Binding(get: { pendingDelete != nil },
                set: { if !$0 { pendingDelete = nil } })
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("今天")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(C.sub)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("¥")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(C.green)
                Text(Money.str(store.todayTotal))
                    .font(.system(size: 34, weight: .heavy, design: .rounded))
                    .foregroundStyle(C.ink)
                Spacer()
                Text("\(store.todayOrders.count) 单 · \(store.todayItemCount) 件")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(C.sub)
            }
        }
        .cardStyle(18)
    }

    private func orderRow(_ o: Order) -> some View {
        Button {
            detail = o
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(Fmt.time.string(from: o.date)) · \(o.payMethod.rawValue)")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(C.ink)
                    Text("\(o.no) · \(o.count) 件")
                        .font(.system(size: 12))
                        .foregroundStyle(C.sub)
                }
                Spacer()
                Text(Money.yuan(o.total))
                    .font(.system(size: 19, weight: .heavy, design: .rounded))
                    .foregroundStyle(C.ink)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(C.line)
            }
            .cardStyle(14)
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(role: .destructive) {
                pendingDelete = o
            } label: {
                Label("删掉这条记录", systemImage: "trash")
            }
        }
    }
}

struct OrderDetailView: View {
    var order: Order
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("单号 \(order.no)")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(C.sub)
                        Text(Money.yuan(order.total))
                            .font(.system(size: 36, weight: .heavy, design: .rounded))
                            .foregroundStyle(C.ink)
                        Text("\(Fmt.dayTime.string(from: order.date)) · \(order.payMethod.rawValue) · 实收 \(Money.yuan(order.received))")
                            .font(.system(size: 13))
                            .foregroundStyle(C.sub)
                    }
                    .cardStyle(16)

                    VStack(spacing: 8) {
                        ForEach(order.lines) { line in
                            HStack(spacing: 8) {
                                Text(line.name)
                                    .font(.system(size: 16, weight: .medium))
                                    .foregroundStyle(C.ink)
                                    .lineLimit(2)
                                Spacer()
                                Text("\(line.count) × \(Money.str(line.price))")
                                    .font(.system(size: 14))
                                    .foregroundStyle(C.sub)
                                Text(Money.str(line.amount))
                                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                                    .foregroundStyle(C.ink)
                                    .frame(width: 66, alignment: .trailing)
                            }
                            .padding(.vertical, 3)
                        }
                    }
                    .cardStyle(16)
                }
                .padding(16)
            }
            .background(C.bg.ignoresSafeArea())
            .navigationTitle("这单的明细")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("关闭") { dismiss() }
                }
            }
        }
    }
}
