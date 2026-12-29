import SwiftUI
import UIKit

// 新商品建档 / 改商品
struct ProductFormView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss

    var presetBarcode: String
    var existing: Product?
    var onSaved: ((Product) -> Void)?

    @State private var barcode = ""
    @State private var name = ""
    @State private var sellText = ""
    @State private var buyText = ""
    @State private var stockText = "1"
    @State private var errorText: String?
    @State private var loaded = false

    init(presetBarcode: String = "", existing: Product? = nil, onSaved: ((Product) -> Void)? = nil) {
        self.presetBarcode = presetBarcode
        self.existing = existing
        self.onSaved = onSaved
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    field("条码", text: $barcode, keyboard: .numberPad, placeholder: "没有就留空")
                    field("商品名", text: $name, keyboard: .default, placeholder: "例如 康师傅红烧牛肉面")
                    field("卖价（元）", text: $sellText, keyboard: .decimalPad, placeholder: "0.00")
                    field("进价（元，可以不填）", text: $buyText, keyboard: .decimalPad, placeholder: "0.00")
                    field("库存数量", text: $stockText, keyboard: .numberPad, placeholder: "0")

                    if let e = errorText {
                        Text(e)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(C.red)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    Button(existing == nil ? "存进商品库并加购" : "保存修改") {
                        save()
                    }
                    .buttonStyle(MainButtonStyle())
                    .padding(.top, 4)
                }
                .padding(16)
            }
            .background(C.bg.ignoresSafeArea())
            .navigationTitle(existing == nil ? "新商品建档" : "改商品")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("关闭") { dismiss() }
                }
            }
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            if let p = existing {
                barcode = p.barcode
                name = p.name
                sellText = Money.str(p.sellPrice)
                if let b = p.buyPrice { buyText = Money.str(b) }
                stockText = "\(p.stock)"
            } else {
                barcode = presetBarcode
                stockText = "1"
            }
        }
    }

    private func field(_ label: String,
                       text: Binding<String>,
                       keyboard: UIKeyboardType,
                       placeholder: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(C.sub)
            TextField(placeholder, text: text)
                .keyboardType(keyboard)
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(C.ink)
                .padding(.horizontal, 14)
                .frame(height: 52)
                .background(C.bg)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .cardStyle(14)
    }

    private func save() {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            errorText = "商品名不能空着"
            return
        }

        let sell = Money.parse(sellText)
        guard sell > 0 else {
            errorText = "卖价要填个大于 0 的数字"
            return
        }

        let buy: Double? = buyText.trimmingCharacters(in: .whitespaces).isEmpty ? nil : Money.parse(buyText)
        let stock = Int(stockText.trimmingCharacters(in: .whitespaces)) ?? 0
        let code = barcode.trimmingCharacters(in: .whitespacesAndNewlines)

        if let other = store.products.first(where: { !code.isEmpty && $0.barcode == code && $0.id != (existing?.id) }) {
            errorText = "这个条码已经被「\(other.name)」占了"
            return
        }

        var p = existing ?? Product(barcode: code, name: trimmedName, sellPrice: sell, buyPrice: buy, stock: stock)
        p.barcode = code
        p.name = trimmedName
        p.sellPrice = sell
        p.buyPrice = buy
        p.stock = stock

        let saved = store.upsert(p)
        onSaved?(saved)
        dismiss()
    }
}
