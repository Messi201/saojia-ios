import SwiftUI
import CoreImage
import CoreImage.CIFilterBuiltins
import UIKit

// 散装条码（对应安卓 BarcodeActivity）：瓜子、鸡蛋这类没条码的，编一个店内码贴袋子上
struct BarcodeScreen: View {
    @EnvironmentObject var store: Store
    @State private var query = ""
    @State private var show: Prod? = nil
    @State private var newOpen = false

    private var list: [Prod] {
        let q = query.trimmingCharacters(in: .whitespaces)
        if q.isEmpty { return store.products }
        return store.products.filter {
            $0.name.localizedCaseInsensitiveContains(q) || $0.code.contains(q)
        }
    }

    var body: some View {
        Group {
            VStack(spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(C.sub)
                    TextField("搜商品，给它出个条码", text: $query)
                        .textInputAutocapitalization(.never)
                }
                .padding(12)
                .background(C.card)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(C.line))
                .padding(.horizontal, 16)

                HStack {
                    Text("贴袋子上，扫码就认")
                        .font(.system(size: 12))
                        .foregroundStyle(C.sub)
                    Spacer()
                    Button {
                        newOpen = true
                    } label: {
                        Label("编个新码", systemImage: "plus.circle.fill")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(C.green)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 16)

                List {
                    ForEach(list) { p in
                        Button {
                            show = p
                            Feedback.hit()
                        } label: {
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(p.name)
                                        .font(.system(size: 16, weight: .semibold))
                                        .foregroundStyle(C.ink)
                                        .lineLimit(1)
                                    Text("条码 " + p.code + " · 库存 " + String(store.stockOf(p.code)))
                                        .font(.system(size: 12, design: .monospaced))
                                        .foregroundStyle(C.sub)
                                }
                                Spacer()
                                Text(Money.yuan(store.priceOfProduct(p)))
                                    .font(.system(size: 15, weight: .bold, design: .rounded))
                                    .foregroundStyle(C.ink)
                                Image(systemName: "barcode")
                                    .font(.system(size: 14))
                                    .foregroundStyle(C.green)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(C.card)
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .background(C.bg)
            }
            .background(C.bg)
            .navigationTitle("散装条码")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(item: $show) { p in
                BarcodeSheet(product: p).environmentObject(store)
            }
            .sheet(isPresented: $newOpen) {
                NewCodeSheet().environmentObject(store)
            }
        }
    }
}

// 一张条码卡：能看、能存相册
struct BarcodeSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let product: Prod

    @State private var saved = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    VStack(spacing: 10) {
                        Text(product.name)
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(C.ink)
                        Text("价签 " + Money.yuan(store.priceOfProduct(product)))
                            .font(.system(size: 13))
                            .foregroundStyle(C.sub)

                        if let img = BarcodeImg.code128(product.code) {
                            Image(uiImage: img)
                                .resizable()
                                .interpolation(.none)
                                .scaledToFit()
                                .frame(height: 90)
                                .padding(.horizontal, 8)
                                .padding(.top, 6)
                        } else {
                            Text("这件生成的条码不合规（要 6–20 位数字）")
                                .font(.system(size: 12.5))
                                .foregroundStyle(C.orange)
                        }
                        Text(product.code)
                            .font(.system(size: 15, weight: .bold, design: .monospaced))
                            .foregroundStyle(C.ink)
                            .tracking(2)
                    }
                    .cardStyle(15)

                    Button {
                        saveImage()
                    } label: {
                        HStack {
                            Image(systemName: saved ? "checkmark.circle" : "square.and.arrow.down")
                            Text(saved ? "已经存到相册了" : "存到相册，去打一张")
                            Spacer()
                        }
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(saved ? C.green : C.ink)
                        .padding(.horizontal, 16)
                        .frame(height: 50)
                        .background(saved ? C.greenSoft : C.card)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(C.line))
                    }
                    .buttonStyle(.plain)

                    Button {
                        UIPasteboard.general.string = product.code
                        Feedback.ok()
                    } label: {
                        Text("复制条码号 " + product.code)
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(C.green)
                    }
                    .buttonStyle(.plain)

                    Text("打印出来贴在袋子或货架标签上，收银时直接扫，不用翻名字。")
                        .font(.system(size: 12))
                        .foregroundStyle(C.sub)
                        .multilineTextAlignment(.center)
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

    private func saveImage() {
        guard let img = BarcodeImg.label(product, price: store.priceOfProduct(product)) else {
            Feedback.warn()
            return
        }
        UIImageWriteToSavedPhotosAlbum(img, nil, nil, nil)
        saved = true
        Feedback.ok()
    }
}

// 编一个新店内码
struct NewCodeSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var price = 0.0
    @State private var code = BarcodeImg.newCode()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("名字")
                            .font(.system(size: 12))
                            .foregroundStyle(C.sub)
                        TextField("比如 散装瓜子 500g", text: $name)
                            .font(.system(size: 16))
                            .padding(11)
                            .background(C.bg)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        Text("卖多少钱一份")
                            .font(.system(size: 12))
                            .foregroundStyle(C.sub)
                        TextField("0", value: $price, format: .number)
                            .keyboardType(.decimalPad)
                            .font(.system(size: 16, design: .monospaced))
                            .padding(11)
                            .background(C.bg)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .cardStyle(15)

                    VStack(spacing: 8) {
                        if let img = BarcodeImg.code128(code) {
                            Image(uiImage: img)
                                .resizable()
                                .interpolation(.none)
                                .scaledToFit()
                                .frame(height: 80)
                        }
                        Text(code)
                            .font(.system(size: 15, weight: .bold, design: .monospaced))
                            .tracking(2)
                        Button("换一个码") {
                            code = BarcodeImg.newCode()
                        }
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(C.green)
                    }
                    .cardStyle(15)

                    Button {
                        let n = name.trimmingCharacters(in: .whitespaces)
                        guard !n.isEmpty, price > 0 else {
                            Feedback.warn()
                            return
                        }
                        _ = store.upsert(Prod(code: code, name: n, price: price))
                        store.setStock(code, 0)
                        Feedback.ok()
                        dismiss()
                    } label: {
                        Text("存进商品库")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                            .background(C.green)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
                .padding(16)
            }
            .background(C.bg)
            .navigationTitle("编个店内码")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("取消") { dismiss() } }
            }
        }
    }
}

// 条码 / 标签出图
enum BarcodeImg {
    static func newCode() -> String {
        let f = DateFormatter()
        f.dateFormat = "MMddHHmmss"
        return "7" + f.string(from: Date())
    }

    static func code128(_ text: String) -> UIImage? {
        guard !text.isEmpty else { return nil }
        let filter = CIFilter.code128BarcodeGenerator()
        filter.message = Data(text.utf8)
        filter.quietSpace = 6
        guard let out = filter.outputImage else { return nil }
        let scaled = out.transformed(by: CGAffineTransform(scaleX: 3, y: 3))
        let ctx = CIContext()
        guard let cg = ctx.createCGImage(scaled, from: scaled.extent) else { return nil }
        return UIImage(cgImage: cg)
    }

    /// 一张能直接打印的价签：名字 + 价格 + 条码
    static func label(_ p: Prod, price: Double) -> UIImage? {
        let w: CGFloat = 640, h: CGFloat = 420
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: w, height: h))
        return renderer.image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))

            let nameAttr: [NSAttributedString.Key: Any] = [
                .font: UIFont.boldSystemFont(ofSize: 40),
                .foregroundColor: UIColor(red: 0.09, green: 0.13, blue: 0.17, alpha: 1)
            ]
            let priceAttr: [NSAttributedString.Key: Any] = [
                .font: UIFont.monospacedDigitSystemFont(ofSize: 46, weight: .heavy),
                .foregroundColor: UIColor(red: 0.91, green: 0.27, blue: 0.11, alpha: 1)
            ]
            (p.name as NSString).draw(in: CGRect(x: 30, y: 26, width: w - 60, height: 52),
                                      withAttributes: nameAttr)
            (("¥" + Money.str(price)) as NSString).draw(in: CGRect(x: 30, y: 88, width: w - 60, height: 56),
                                                        withAttributes: priceAttr)
            if let bar = code128(p.code) {
                bar.draw(in: CGRect(x: 30, y: 160, width: w - 60, height: 170))
            }
            let codeAttr: [NSAttributedString.Key: Any] = [
                .font: UIFont.monospacedDigitSystemFont(ofSize: 26, weight: .medium),
                .foregroundColor: UIColor.darkGray
            ]
            (p.code as NSString).draw(in: CGRect(x: 30, y: 346, width: w - 60, height: 34),
                                      withAttributes: codeAttr)
        }
    }
}
