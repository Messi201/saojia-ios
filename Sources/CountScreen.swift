import SwiftUI

// 扫码盘点（对应安卓 activity_count）：对着货架扫，一件算一件，扫完按实盘改账
struct CountScreen: View {
    @EnvironmentObject var store: Store
    @State private var counted: [String: Int] = [:]
    @State private var scanning = false
    @State private var toast: String? = nil
    @State private var askApply = false

    private var codes: [String] {
        counted.keys.sorted { a, b in
            (store.product(code: a)?.name ?? a) < (store.product(code: b)?.name ?? b)
        }
    }

    private var diffCount: Int {
        codes.filter { store.stockOf($0) != counted[$0] }.count
    }

    private var pieces: Int {
        counted.values.reduce(0, +)
    }

    var body: some View {
        VStack(spacing: 10) {
            Text("扫码盘点")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(C.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text("扫一下记一件 · 扫完按实盘改账")
                .font(.system(size: 12.5))
                .tracking(2.2)
                .foregroundStyle(C.sub)
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 10) {
                mini("扫过几种", String(codes.count))
                mini("共扫几件", String(pieces))
                mini("有差异", String(diffCount))
            }
            .padding(.top, 4)

            if counted.isEmpty {
                Spacer()
                VStack(spacing: 8) {
                    Image(systemName: "barcode.viewfinder")
                        .font(.system(size: 44))
                        .foregroundStyle(C.line)
                    Text("还没扫。点下面「去扫一件」，对着货架扫，一件算一件。")
                        .font(.system(size: 13))
                        .foregroundStyle(C.sub)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 30)
                }
                Spacer()
            } else {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 8) {
                        ForEach(codes, id: \.self) { c in
                            let book = store.stockOf(c)
                            let real = counted[c] ?? 0
                            HStack(spacing: 10) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(store.product(code: c)?.name ?? c)
                                        .font(.system(size: 15, weight: .medium))
                                        .foregroundStyle(C.ink)
                                        .lineLimit(1)
                                    Text("账面 " + String(book) + " → 实盘 " + String(real))
                                        .font(.system(size: 11.5, design: .monospaced))
                                        .foregroundStyle(C.sub)
                                }
                                Spacer()
                                if book == real {
                                    Text("对上了")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(C.green)
                                } else {
                                    Text(real > book ? "多了 " + String(real - book)
                                         : "少了 " + String(book - real))
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(C.orange)
                                }
                                Button {
                                    counted[c] = nil
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundStyle(C.sub.opacity(0.6))
                                        .padding(6)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 11)
                            .background(C.card)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(C.line))
                        }
                    }
                    .padding(.bottom, 100)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .background(C.bg)
        .navigationTitle("扫码盘点")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 8) {
                Button { scanning = true } label: {
                    Text(counted.isEmpty ? "去扫一件" : "接着扫")
                }
                .buttonStyle(MainButtonStyle())
                if !counted.isEmpty {
                    Button {
                        if diffCount == 0 {
                            toast = "全都对得上，账不用改"
                        } else {
                            askApply = true
                        }
                    } label: {
                        Text(applyLabel)
                    }
                    .buttonStyle(GhostButtonStyle())
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
            .background(C.bg)
        }
        .overlay(alignment: .top) {
            if let t = toast {
                Text(t)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(C.green.opacity(0.95))
                    .clipShape(Capsule())
                    .padding(.top, 6)
                    .onAppear {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { toast = nil }
                    }
            }
        }
        .fullScreenCover(isPresented: $scanning) {
            ScanOnce(title: "盘点 · 扫一件记一件") { code in
                let c = Store.norm(code)
                counted[c, default: 0] += 1
                Feedback.hit()
                if store.product(code: c) == nil {
                    toast = "这个条码价签里还没有"
                }
            }
        }
        .alert("按实盘改账？", isPresented: $askApply) {
            Button("改") { apply() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("这 " + String(diffCount) + " 种商品的库存会改成实盘数，改完库存就是真数了。")
        }
    }

    private var applyLabel: String {
        if diffCount > 0 {
            return "按实盘改账（" + String(diffCount) + " 种）"
        }
        return "按实盘改账"
    }

    private func mini(_ title: String, _ value: String) -> some View {
        VStack(spacing: 3) {
            Text(title)
                .font(.system(size: 11.5))
                .foregroundStyle(C.sub)
            Text(value)
                .font(.system(size: 19, weight: .bold, design: .rounded))
                .foregroundStyle(C.ink)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(C.card)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(C.line))
    }

    private func apply() {
        var n = 0
        for c in codes {
            let real = counted[c] ?? 0
            if store.stockOf(c) != real {
                store.setStock(c, real)
                n += 1
            }
        }
        Feedback.ok()
        toast = "已按实盘改好 " + String(n) + " 种"
        counted.removeAll()
    }
}

// 只管扫一件的摄像头页（盘点、找货绑定都用它）
struct ScanOnce: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var cam = ScannerController()
    var title: String
    var onCode: (String) -> Void

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            ScannerPreview(session: cam.session)
                .ignoresSafeArea()
                .onAppear {
                    cam.onCode = { code in
                        DispatchQueue.main.async { onCode(code) }
                    }
                    cam.start()
                }
                .onDisappear { cam.stop() }

            VStack {
                HStack {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(11)
                            .background(.black.opacity(0.35))
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                    Spacer()
                    Text(title)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                    Spacer()
                    Button {
                        cam.toggleTorch()
                    } label: {
                        Image(systemName: cam.torchOn ? "flashlight.on.fill" : "flashlight.off.fill")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(cam.torchOn ? C.orange : .white)
                            .padding(11)
                            .background(.black.opacity(0.35))
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)

                Spacer()

                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(.white.opacity(0.85), lineWidth: 2)
                    .frame(width: 240, height: 150)
                    .overlay(
                        Rectangle()
                            .fill(C.orange.opacity(0.85))
                            .frame(height: 2)
                            .padding(.horizontal, 10)
                    )

                Spacer()

                Text(cam.permissionDenied ? "没有摄像头权限，扫不了" : "对准条码 · 一件算一件")
                    .font(.system(size: 13, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.9))
                    .padding(.bottom, 30)
            }
        }
    }
}
