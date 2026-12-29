import SwiftUI

// 购物车 → 收款 → 收款成功，一个弹层里走完
struct CartFlowView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss

    var onClose: () -> Void

    @State private var step = 0            // 0 购物车 / 1 收款 / 2 成功
    @State private var pay: PayMethod = .cash
    @State private var receivedText = ""
    @State private var lastOrder: Order?

    init(onClose: @escaping () -> Void) {
        self.onClose = onClose
    }

    var body: some View {
        NavigationStack {
            Group {
                switch step {
                case 0: cartStep
                case 1: payStep
                default: doneStep
                }
            }
            .background(C.bg.ignoresSafeArea())
            .navigationTitle(navTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    if step == 0 {
                        Button("关闭") { dismiss() }
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    if step == 1 {
                        Button("返回") { step = 0 }
                    }
                }
            }
        }
    }

    private var navTitle: String {
        switch step {
        case 0: return "购物车"
        case 1: return "收款"
        default: return "收款成功"
        }
    }

    // MARK: - 购物车

    private var cartStep: some View {
        VStack(spacing: 0) {
            if store.cart.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "cart")
                        .font(.system(size: 44))
                        .foregroundStyle(C.line)
                    Text("购物车是空的")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(C.sub)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(spacing: 10) {
                        ForEach(store.cart) { line in
                            cartRow(line)
                        }
                    }
                    .padding(16)
                }
            }
            cartBottom
        }
    }

    private func cartRow(_ line: CartLine) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(line.name)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(C.ink)
                    .lineLimit(2)
                Text("\(Money.str(line.price)) × \(line.count) = \(Money.str(line.amount))")
                    .font(.system(size: 13))
                    .foregroundStyle(C.sub)
            }
            Spacer()
            HStack(spacing: 6) {
                stepButton("minus") { store.bump(line.id, by: -1) }
                Text("\(line.count)")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(C.ink)
                    .frame(width: 28)
                stepButton("plus") { store.bump(line.id, by: 1) }
            }
        }
        .cardStyle(14)
    }

    private func stepButton(_ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(C.green)
                .frame(width: 34, height: 34)
                .background(C.greenSoft)
                .clipShape(Circle())
        }
        .buttonStyle(.plain)
    }

    private var cartBottom: some View {
        VStack(spacing: 12) {
            HStack {
                Text("合计")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(C.sub)
                Spacer()
                Text(Money.yuan(store.cartTotal))
                    .font(.system(size: 30, weight: .heavy, design: .rounded))
                    .foregroundStyle(C.ink)
            }
            Button("去收款") {
                receivedText = Money.str(store.cartTotal)
                step = 1
            }
            .buttonStyle(MainButtonStyle())
            .disabled(store.cart.isEmpty)
            .opacity(store.cart.isEmpty ? 0.45 : 1)
        }
        .padding(16)
        .background(C.card)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .padding(.horizontal, 12)
        .padding(.bottom, 10)
    }

    // MARK: - 收款

    private var payStep: some View {
        ScrollView {
            VStack(spacing: 14) {
                VStack(spacing: 6) {
                    Text("应收")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(C.sub)
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text("¥")
                            .font(.system(size: 24, weight: .bold))
                            .foregroundStyle(C.green)
                        Text(Money.str(store.cartTotal))
                            .font(.system(size: 46, weight: .heavy, design: .rounded))
                            .foregroundStyle(C.ink)
                    }
                }
                .cardStyle(18)

                VStack(alignment: .leading, spacing: 10) {
                    Text("怎么付的")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(C.sub)
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)],
                              spacing: 8) {
                        ForEach(PayMethod.allCases) { m in
                            Button {
                                pay = m
                            } label: {
                                PayChip(title: m.rawValue, selected: pay == m)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .cardStyle(16)

                if pay == .cash {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("实收现金")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(C.sub)

                        HStack(spacing: 8) {
                            Text("¥")
                                .font(.system(size: 22, weight: .bold))
                                .foregroundStyle(C.sub)
                            TextField("0.00", text: $receivedText)
                                .keyboardType(.decimalPad)
                                .font(.system(size: 30, weight: .heavy, design: .rounded))
                                .foregroundStyle(C.ink)
                        }
                        .padding(.horizontal, 14)
                        .frame(height: 62)
                        .background(C.bg)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                        Text("应找 \(Money.yuan(changeAmount))")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(changeAmount > 0 ? C.orange : C.sub)
                    }
                    .cardStyle(16)
                }

                Button("确认收款") { confirm() }
                    .buttonStyle(MainButtonStyle())
                    .padding(.top, 4)
            }
            .padding(16)
        }
    }

    private var receivedValue: Double {
        Money.parse(receivedText)
    }

    private var changeAmount: Double {
        max(0, receivedValue - store.cartTotal)
    }

    private func confirm() {
        let received = pay == .cash ? max(receivedValue, store.cartTotal) : store.cartTotal
        let order = store.checkout(pay: pay, received: received)
        lastOrder = order
        Feedback.ok()
        step = 2
    }

    // MARK: - 成功

    private var doneStep: some View {
        VStack(spacing: 14) {
            Spacer()

            Image(systemName: "checkmark")
                .font(.system(size: 44, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 96, height: 96)
                .background(C.green)
                .clipShape(Circle())

            Text("收款成功")
                .font(.system(size: 22, weight: .heavy))
                .foregroundStyle(C.ink)

            Text(Money.yuan(lastOrder?.total ?? 0))
                .font(.system(size: 46, weight: .heavy, design: .rounded))
                .foregroundStyle(C.green)

            if let o = lastOrder {
                Text("\(o.count) 件 · \(o.payMethod.rawValue) · 实收 \(Money.yuan(o.received))")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(C.sub)

                if o.change > 0 {
                    Text("记得找零 \(Money.yuan(o.change))")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(C.orange)
                        .padding(.horizontal, 16)
                        .frame(height: 40)
                        .background(C.orange.opacity(0.12))
                        .clipShape(Capsule())
                }

                Text("单号 \(o.no)")
                    .font(.system(size: 12))
                    .foregroundStyle(C.sub)
                    .padding(.top, 2)
            }

            Spacer()

            Button("继续扫码") { onClose() }
                .buttonStyle(MainButtonStyle())
                .padding(.horizontal, 16)
                .padding(.bottom, 18)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
