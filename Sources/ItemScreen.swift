import SwiftUI

// 查一件货（对应安卓 activity_item）：打名字或条码，看它哪天卖过、卖在哪几单
struct ItemScreen: View {
    @EnvironmentObject var store: Store
    @State private var q = ""
    @State private var pick: String? = nil

    private var list: [Prod] {
        let key = q.trimmingCharacters(in: .whitespaces).lowercased()
        if key.isEmpty { return Array(store.products.prefix(40)) }
        return store.products.filter {
            $0.name.lowercased().contains(key) || $0.code.lowercased().contains(key)
        }
    }

    var body: some View {
        VStack(spacing: 10) {
            Text("查一件货")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(C.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text("哪天卖过 · 卖在哪几单")
                .font(.system(size: 12.5))
                .tracking(2.4)
                .foregroundStyle(C.sub)
                .frame(maxWidth: .infinity, alignment: .leading)

            SearchBox(hint: "搜商品名或条码后四位", text: $q)
                .padding(.top, 6)

            if list.isEmpty {
                Spacer()
                Text("没搜到，换个词试试")
                    .font(.system(size: 14))
                    .foregroundStyle(C.sub)
                Spacer()
            } else {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 8) {
                        ForEach(list) { p in
                            Button { pick = p.name } label: {
                                HStack(spacing: 10) {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(p.name)
                                            .font(.system(size: 15, weight: .medium))
                                            .foregroundStyle(C.ink)
                                            .lineLimit(1)
                                        Text(tail(p.code) + " · 价签 " + Money.yuan(store.priceOf(p.code)))
                                            .font(.system(size: 11.5, design: .monospaced))
                                            .foregroundStyle(C.sub)
                                    }
                                    Spacer()
                                    Text("库存 " + String(store.stockOf(p.code)))
                                        .font(.system(size: 13, design: .monospaced))
                                        .foregroundStyle(store.stockOf(p.code) <= store.lowThreshold ? C.orange : C.sub)
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundStyle(C.sub.opacity(0.5))
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, 11)
                                .background(C.card)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(C.line))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.bottom, 30)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .background(C.bg)
        .navigationTitle("查一件货")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: Binding(get: { pick.map { ItemKey(name: $0) } },
                             set: { if $0 == nil { pick = nil } })) { k in
            ItemDetailSheet(name: k.name)
                .presentationDetents([.medium, .large])
        }
    }

    private func tail(_ code: String) -> String {
        code.count > 4 ? String(code.suffix(4)) : code
    }
}

struct SearchBox: View {
    var hint: String
    @Binding var text: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14))
                .foregroundStyle(C.sub)
            TextField(hint, text: $text)
                .font(.system(size: 14))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(C.sub.opacity(0.6))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 44)
        .background(C.card)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(C.line))
    }
}
