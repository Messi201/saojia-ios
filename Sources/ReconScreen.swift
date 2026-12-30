import SwiftUI

/// 日终对账：按收款方式分应收，实收自己填，差额必须选原因
struct ReconScreen: View {
    @EnvironmentObject var store: Store
    @State private var day = Date()
    @State private var realSqb = ""
    @State private var realCash = ""
    @State private var reason = ""
    @State private var saved = false

    private var key: String { Fmt.dayKey.string(from: day) }
    private var should: (sqb: Double, cash: Double) { store.shouldByPay(day) }
    private var rs: Double { Money.parse(realSqb) }
    private var rc: Double { Money.parse(realCash) }
    private var diff: Double { (rs - should.sqb) + (rc - should.cash) }
    private var needReason: Bool { abs(diff) > 0.005 }

    private let reasons = ["扫错了", "抹零", "熟客少收", "退过钱", "平台扣点", "算错了"]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    HStack {
                        Button { shift(-1) } label: { Image(systemName: "chevron.left") }
                        Spacer()
                        Text(Fmt.day.string(from: day))
                            .font(.system(size: 16, weight: .bold)).foregroundStyle(C.ink)
                        Spacer()
                        Button { shift(1) } label: { Image(systemName: "chevron.right") }
                            .disabled(Calendar.current.isDateInToday(day))
                    }
                    .padding(.horizontal, 4)

                    VStack(spacing: 0) {
                        head("收款方式", "账上应收", "手机实收")
                        line("收钱吧", should.sqb, $realSqb)
                        Divider().background(C.line)
                        line("现金", should.cash, $realCash)
                    }
                    .background(C.card)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(C.line))

                    VStack(spacing: 6) {
                        Text("差多少")
                            .font(.system(size: 13)).foregroundStyle(C.sub)
                        Text(abs(diff) < 0.005 ? "对上啦 ¥0.00" : (diff > 0 ? "多 " : "少 ") + Money.yuan(abs(diff)))
                            .font(.system(size: 34, weight: .heavy, design: .rounded))
                            .foregroundStyle(abs(diff) < 0.005 ? C.green : C.red)
                        Text(totalLine)
                            .font(.system(size: 13)).foregroundStyle(C.sub)
                    }
                    .frame(maxWidth: .infinity)
                    .cardStyle(18)

                    if needReason {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("对不上，一定得选个原因")
                                .font(.system(size: 13, weight: .medium)).foregroundStyle(C.orange)
                            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                                ForEach(reasons, id: \.self) { r in
                                    Button { reason = r } label: {
                                        Text(r).font(.system(size: 14, weight: .medium))
                                            .foregroundStyle(reason == r ? .white : C.ink)
                                            .frame(maxWidth: .infinity).padding(.vertical, 9)
                                            .background(reason == r ? C.green : C.bg)
                                            .clipShape(RoundedRectangle(cornerRadius: 10))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .cardStyle(14)
                    }

                    Button("存这天的对账") { commit() }
                        .buttonStyle(MainButtonStyle())
                        .disabled(needReason && reason.isEmpty)

                    if saved {
                        Text("存好了").font(.system(size: 13, weight: .semibold)).foregroundStyle(C.green)
                    }

                    history
                }
                .padding(16)
            }
            .background(C.bg)
            .navigationTitle("对账")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear { fill() }
            .onChange(of: day) { _, _ in fill() }
        }
    }

    private var history: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("最近对过的").font(.system(size: 15, weight: .bold)).foregroundStyle(C.ink)
            if store.recon.isEmpty {
                Text("还没对过账").font(.system(size: 13)).foregroundStyle(C.sub)
            }
            ForEach(store.recon.prefix(7)) { r in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(r.day).font(.system(size: 14, weight: .medium)).foregroundStyle(C.ink)
                        Text(histLine(r))
                            .font(.system(size: 11)).foregroundStyle(C.sub)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(diffLine(r))
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(r.settled ? C.green : C.red)
                        if let w = r.reason, !w.isEmpty {
                            Text(w).font(.system(size: 11)).foregroundStyle(C.sub)
                        }
                    }
                }
                .cardStyle(10)
            }
        }
    }

    private var totalLine: String { "应收合计 " + Money.yuan(should.sqb + should.cash) }

    private func histLine(_ r: Recon) -> String {
        let a: String = Money.yuan(r.shouldSqb + r.shouldCash)
        let b: String = Money.yuan(r.realSqb + r.realCash)
        return "应收 " + a + " · 实收 " + b
    }

    private func diffLine(_ r: Recon) -> String {
        if r.settled { return "对上了" }
        return "差 " + Money.yuan(r.diff)
    }

    private func head(_ a: String, _ b: String, _ c: String) -> some View {
        HStack {
            Text(a).frame(maxWidth: .infinity, alignment: .leading)
            Text(b).frame(width: 92, alignment: .trailing)
            Text(c).frame(width: 92, alignment: .trailing)
        }
        .font(.system(size: 12, weight: .semibold))
        .foregroundStyle(C.sub)
        .padding(.horizontal, 14).padding(.vertical, 10)
        .background(C.greenSoft)
    }

    private func line(_ name: String, _ should: Double, _ bind: Binding<String>) -> some View {
        HStack {
            Text(name).font(.system(size: 16, weight: .semibold)).foregroundStyle(C.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(Money.yuan(should))
                .font(.system(size: 15, design: .rounded)).foregroundStyle(C.sub)
                .frame(width: 92, alignment: .trailing)
            TextField("0.00", text: bind)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .frame(width: 92)
                .padding(.vertical, 6).padding(.horizontal, 6)
                .background(C.bg)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .onChange(of: bind.wrappedValue) { _, _ in saved = false }
        }
        .padding(.horizontal, 14).padding(.vertical, 8)
    }

    private func shift(_ d: Int) {
        if let n = Calendar.current.date(byAdding: .day, value: d, to: day) {
            if n <= Date() { day = n }
        }
    }

    private func fill() {
        let r = store.reconOf(key)
        realSqb = r.map { Money.str($0.realSqb) } ?? Money.str(should.sqb)
        realCash = r.map { Money.str($0.realCash) } ?? Money.str(should.cash)
        reason = r?.reason ?? ""
        saved = false
    }

    private func commit() {
        let r = Recon(day: key, at: Date(), shouldSqb: should.sqb, shouldCash: should.cash,
                      realSqb: rs, realCash: rc, reason: needReason ? reason : nil)
        store.saveRecon(r)
        saved = true
        Feedback.ok()
    }
}
