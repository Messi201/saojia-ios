import SwiftUI
import UIKit

struct ScanScreen: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss

    @StateObject private var scanner = ScannerController()

    @State private var sheet: ScanSheet?
    @State private var flashText: String?
    @State private var paused = false

    // 相机 + 购物车 / 新建档 两个弹层用同一个 sheet 管，避免抢弹层
    private enum ScanSheet: Identifiable, Equatable {
        case cart
        case newCode(String)

        var id: String {
            switch self {
            case .cart: return "cart"
            case .newCode(let c): return "new-" + c
            }
        }
    }

    var body: some View {
        ZStack {
            ScannerPreview(session: scanner.session)
                .ignoresSafeArea()

            Color.black.opacity(0.26)
                .ignoresSafeArea()

            if scanner.permissionDenied {
                permissionBlock
            } else {
                VStack(spacing: 0) {
                    topBar
                    Spacer()
                    scanFrame
                    Spacer()
                    bottomBar
                }
            }
        }
        .background(Color.black)
        .onAppear {
            scanner.onCode = { code in
                handle(code)
            }
            scanner.start()
        }
        .onDisappear {
            scanner.stop()
        }
        .sheet(item: $sheet, onDismiss: {
            paused = false
            scanner.start()
        }) { s in
            switch s {
            case .cart:
                CartFlowView {
                    closeAll()
                }
                .environmentObject(store)

            case .newCode(let code):
                ProductFormView(presetBarcode: code) { p in
                    let line = store.addToCart(p)
                    flash("已建档并加购：\(line.name) ×\(line.count)")
                }
                .environmentObject(store)
            }
        }
    }

    // MARK: - 顶栏

    private var topBar: some View {
        HStack {
            Button {
                closeAll()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(Color.black.opacity(0.35))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)

            Spacer()

            Button {
                scanner.toggleTorch()
            } label: {
                Image(systemName: scanner.torchOn ? "flashlight.on.fill" : "flashlight.off.fill")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(scanner.torchOn ? C.orange : Color.white)
                    .frame(width: 44, height: 44)
                    .background(Color.black.opacity(0.35))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    // MARK: - 扫描框

    private var scanFrame: some View {
        VStack(spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Color.white.opacity(0.08))
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(Color.white.opacity(0.95), lineWidth: 3)
            }
            .frame(height: 190)
            .padding(.horizontal, 36)
            .shadow(color: .black.opacity(0.25), radius: 12, y: 4)

            Text("把条码放进框里，听到「滴」就加进去了")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.white.opacity(0.92))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
        }
    }

    // MARK: - 底部购物车

    private var bottomBar: some View {
        VStack(spacing: 10) {
            if let f = flashText {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(C.green)
                    Text(f)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(C.ink)
                        .lineLimit(1)
                }
                .padding(.horizontal, 14)
                .frame(height: 40)
                .background(C.greenSoft)
                .clipShape(Capsule())
                .transition(.opacity)
            }

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("购物车 \(store.cartCount) 件")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(C.sub)
                    Text(Money.yuan(store.cartTotal))
                        .font(.system(size: 27, weight: .heavy, design: .rounded))
                        .foregroundStyle(C.ink)
                }

                Spacer()

                Button {
                    scanner.stop()
                    sheet = .cart
                } label: {
                    Text("结算")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 118, height: 52)
                        .background(C.green)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(store.cart.isEmpty)
                .opacity(store.cart.isEmpty ? 0.45 : 1)
            }
            .padding(16)
            .background(C.card)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 22)
    }

    // MARK: - 没给相机权限

    private var permissionBlock: some View {
        VStack(spacing: 14) {
            Image(systemName: "camera.fill")
                .font(.system(size: 40))
                .foregroundStyle(.white)
            Text("相机没开权限")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(.white)
            Text("去手机「设置 → 扫价 → 相机」打开，才能扫码")
                .font(.system(size: 14))
                .foregroundStyle(.white.opacity(0.8))
                .multilineTextAlignment(.center)

            Button("去设置") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            .font(.system(size: 17, weight: .bold))
            .foregroundStyle(C.green)
            .frame(width: 160, height: 48)
            .background(Color.white)
            .clipShape(Capsule())

            Button("先关掉") { closeAll() }
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.white.opacity(0.8))
                .padding(.top, 4)
        }
        .padding(24)
    }

    // MARK: - 扫到码

    private func handle(_ code: String) {
        guard !paused else { return }
        if let p = store.product(barcode: code) {
            let line = store.addToCart(p)
            flash("\(line.name)  \(Money.str(line.price))  ×\(line.count)")
        } else {
            Feedback.warn()
            flash("商品库里没有这个条码")
            paused = true
            sheet = .newCode(code)
        }
    }

    private func flash(_ text: String) {
        flashText = text
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            if flashText == text {
                withAnimation(.easeOut(duration: 0.2)) { flashText = nil }
            }
        }
    }

    private func closeAll() {
        scanner.stop()
        dismiss()
    }
}
