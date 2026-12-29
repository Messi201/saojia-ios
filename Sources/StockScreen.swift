import SwiftUI

struct StockScreen: View {
    @EnvironmentObject var store: Store

    @State private var query = ""
    @State private var applied = ""
    @State private var editing: Product?
    @State private var adding = false

    private var list: [Product] {
        let q = applied.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else {
            return store.products.sorted { $0.name < $1.name }
        }
        return store.products
            .filter { $0.name.localizedCaseInsensitiveContains(q) || $0.barcode.contains(q) }
            .sorted { $0.name < $1.name }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                searchBar
                ScrollView {
                    LazyVStack(spacing: 10) {
                        if list.isEmpty {
                            emptyState
                        } else {
                            ForEach(list) { p in
                                row(p)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 24)
                }
            }
            .background(C.bg.ignoresSafeArea())
            .navigationTitle("商品")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        adding = true
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 17, weight: .bold))
                    }
                }
            }
            .sheet(isPresented: $adding) {
                ProductFormView()
                    .environmentObject(store)
            }
            .sheet(item: $editing) { p in
                ProductFormView(existing: p)
                    .environmentObject(store)
            }
        }
    }

    private var searchBar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(C.sub)
                TextField("搜商品名或条码", text: $query)
                    .submitLabel(.search)
                    .onSubmit { applied = query }
                if !query.isEmpty {
                    Button {
                        query = ""
                        applied = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(C.sub)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .frame(height: 44)
            .background(C.card)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            Button {
                applied = query
            } label: {
                Text("搜")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 56, height: 44)
                    .background(C.green)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    private func row(_ p: Product) -> some View {
        Button {
            editing = p
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(p.name)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(C.ink)
                        .lineLimit(2)
                    Text(p.barcode.isEmpty ? "没填条码" : p.barcode)
                        .font(.system(size: 12))
                        .foregroundStyle(C.sub)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Text(Money.yuan(p.sellPrice))
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(C.green)
                    Text("库存 \(p.stock)")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(p.stock <= 0 ? C.red : C.sub)
                }
            }
            .cardStyle(14)
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(role: .destructive) {
                store.deleteProduct(p.id)
            } label: {
                Label("删掉这个商品", systemImage: "trash")
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "shippingbox")
                .font(.system(size: 40))
                .foregroundStyle(C.line)
            Text(applied.isEmpty ? "商品库还是空的" : "没搜到这个商品")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(C.sub)
            Text(applied.isEmpty ? "点右上角加号建档，或者直接去扫码" : "换个名字或条码再搜")
                .font(.system(size: 13))
                .foregroundStyle(C.sub)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 60)
    }
}
