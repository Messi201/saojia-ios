import SwiftUI

struct HomeView: View {
    @EnvironmentObject var store: Store

    @State private var showScan = false
    @State private var showManual = false
    @State private var manualCode = ""
    @State private var miss: PendingCode?
    @State private var toast: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    todayCard
                    scanBlock
                    recentCard
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 28)
            }
            .background(C.bg.ignoresSafeArea())
            .navigationTitle("扫价")
            .navigationBarTitleDisplayMode(.inline)
        }
        .fullScreenCover(isPresented: $showScan) {
            ScanScreen()
                .environmentObject(store)
        }
        .sheet(item: $miss) { pc in
            ProductFormView(presetBarcode: pc.code) { p in
                let line = store.addToCart(p)
                showToast("已建档并加购：\(line.name) ×\(line.count)")
            }
            .environmentObject(store)
        }
        .alert("输入条码", isPresented: $showManual) {
            TextField("商品条码数字", text: $manualCode)
                .keyboardType(.numberPad)
            Button("取消", role: .cancel) { manualCode = "" }
            Button("确定") { submitManual() }
        } message: {
            Text("扫不出来时，直接敲条码数字")
        }
        .overlay(alignment: .bottom) {
            if let t = toast {
                Toast(text: t)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.2), value: toast)
    }

    // MARK: - 今天

    private var todayCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("今天")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(C.sub)
                Spacer()
                Text(Fmt.day.string(from: Date()))
                    .font(.system(size: 14))
                    .foregroundStyle(C.sub)
            }

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("¥")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(C.green)
                Text(Money.str(store.todayTotal))
                    .font(.system(size: 42, weight: .heavy, design: .rounded))
                    .foregroundStyle(C.ink)
            }

            HStack(spacing: 10) {
                statPill("单数", "\(store.todayOrders.count)")
                statPill("件数", "\(store.todayItemCount)")
                statPill("待结算", "\(store.cartCount)")
            }
        }
        .cardStyle(18)
    }

    private func statPill(_ title: String, _ value: String) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundStyle(C.ink)
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(C.sub)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(C.bg)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: - 扫一扫

    private var scanBlock: some View {
        VStack(spacing: 12) {
            Button {
                showScan = true
            } label: {
                HStack(spacing: 14) {
                    Image(systemName: "barcode.viewfinder")
                        .font(.system(size: 30, weight: .semibold))
                    VStack(alignment: .leading, spacing: 3) {
                        Text("扫一扫收银")
                            .font(.system(size: 22, weight: .heavy))
                        Text("扫码 → 加购 → 结算")
                            .font(.system(size: 13, weight: .medium))
                            .opacity(0.85)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 18, weight: .bold))
                        .opacity(0.8)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 20)
                .frame(maxWidth: .infinity)
                .frame(height: 92)
                .background(
                    LinearGradient(colors: [C.green, C.green.opacity(0.82)],
                                   startPoint: .topLeading,
                                   endPoint: .bottomTrailing)
                )
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .shadow(color: C.green.opacity(0.25), radius: 14, y: 8)
            }
            .buttonStyle(.plain)

            Button {
                showManual = true
            } label: {
                Label("手动输条码", systemImage: "keyboard")
            }
            .buttonStyle(GhostButtonStyle())
        }
    }

    // MARK: - 最近的单

    private var recentCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("最近的单")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(C.sub)

            if store.orders.isEmpty {
                Text("今天还没开过单")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(C.sub)
                    .padding(.vertical, 8)
            } else {
                let latest = Array(store.orders.sorted { $0.date > $1.date }.prefix(3))
                ForEach(latest) { o in
                    HStack(alignment: .center, spacing: 10) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(Money.yuan(o.total))
                                .font(.system(size: 18, weight: .bold, design: .rounded))
                                .foregroundStyle(C.ink)
                            Text("\(Fmt.time.string(from: o.date)) · \(o.count) 件 · \(o.payMethod.rawValue)")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(C.sub)
                        }
                        Spacer()
                        Text(o.no)
                            .font(.system(size: 12))
                            .foregroundStyle(C.line)
                    }
                    .padding(.vertical, 5)

                    if o.id != latest.last?.id {
                        Divider().background(C.line)
                    }
                }
            }
        }
        .cardStyle()
    }

    // MARK: - 动作

    private func submitManual() {
        let code = manualCode.trimmingCharacters(in: .whitespacesAndNewlines)
        manualCode = ""
        guard !code.isEmpty else { return }

        if let p = store.product(barcode: code) {
            let line = store.addToCart(p)
            showToast("已加 \(line.name) ×\(line.count)")
        } else {
            Feedback.warn()
            miss = PendingCode(code: code)
        }
    }

    private func showToast(_ text: String) {
        toast = text
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
            if toast == text { toast = nil }
        }
    }
}
