import SwiftUI

// 月流水核对（对应安卓 ExtCheckActivity）：收钱吧里的月总额 vs 你从截屏补录的
struct ExtCheckScreen: View {
    @EnvironmentObject var store: Store

    /// 0 这个月 / 1 上个月
    @State private var period = 0
    @State private var input = ""
    @State private var result: String = ""
    @State private var resultOn = false

    private var range: (from: Date, to: Date) { store.monthRange(period) }

    private var ext: (money: Double, orders: Int) { store.extRange(from: range.from, to: range.to) }
    private var all: (sum: Double, orders: Int, pieces: Int) { store.stats(from: range.from, to: range.to) }

    private var rangeLine: String {
        Fmt.mdhm.string(from: range.from) + " – " + Fmt.mdhm.string(from: range.to)
            + " · 共 " + String(all.orders) + " 单"
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    chip("这个月", 0)
                    chip("上个月", 1)
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text(rangeLine)
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(C.sub)
                    Text("从截屏补录的收钱吧：" + String(ext.orders) + " 单 · " + Money.yuan(ext.money))
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(C.ink)
                    Text("这个月全部卖出：" + Money.yuan(all.sum)
                         + "（含扫码卖的 " + Money.yuan(max(0, all.sum - ext.money)) + "）")
                        .font(.system(size: 12.5))
                        .foregroundStyle(C.sub)
                }
                .cardStyle()

                VStack(alignment: .leading, spacing: 10) {
                    Text("收钱吧 App 里这个月的总额是多少？")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(C.ink)
                    TextField("比如 1234.5", text: $input)
                        .keyboardType(.decimalPad)
                        .font(.system(size: 18, weight: .bold, design: .monospaced))
                        .padding(12)
                        .background(C.bg)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    Button {
                        compare()
                    } label: {
                        Text("对一下")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(C.orange)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
                .cardStyle()

                if !result.isEmpty {
                    Text(result)
                        .font(.system(size: 13))
                        .foregroundStyle(resultOn ? C.ink : C.orange)
                        .lineSpacing(3)
                        .cardStyle()
                }

                Text("截图没截全的单（上面有房号、底下没有订单编号）是进不来的，所以有差额是正常的。")
                    .font(.system(size: 12))
                    .foregroundStyle(C.sub)
                    .padding(.bottom, 20)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
        }
        .background(C.bg)
        .navigationTitle("月流水核对")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func chip(_ t: String, _ i: Int) -> some View {
        let on = period == i
        return Button {
            period = i
            result = ""
            input = ""
            Feedback.hit()
        } label: {
            Text(t)
                .font(.system(size: 13, weight: on ? .semibold : .regular))
                .foregroundStyle(on ? .white : C.ink)
                .padding(.horizontal, 13)
                .frame(height: 32)
                .background(on ? C.orange : C.card)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(on ? C.orange : C.line))
        }
        .buttonStyle(.plain)
    }

    private func compare() {
        let text = input.trimmingCharacters(in: .whitespaces)
        guard let seen = Double(text), seen > 0 else {
            resultOn = false
            result = text.isEmpty ? "先填个数再点「对一下」" : "数填得不对，再填一次"
            Feedback.warn()
            return
        }
        let diff = seen - ext.money
        var lines: [String] = []
        if abs(diff) < 0.5 {
            resultOn = true
            lines.append("对上了，一毛不差。")
            lines.append((period == 0 ? "这个月" : "上个月") + "的收钱吧单，你一张没漏。")
        } else if diff > 0 {
            resultOn = false
            lines.append("收钱吧里比你这儿多 " + Money.yuan(diff))
            lines.append("说明有 " + guess(diff) + "。翻翻那阵子的截屏，缺的补一遍就行 —— 没截全的单（上面有房号、底下没订单编号）是进不来的。")
        } else {
            resultOn = false
            lines.append("你这儿比收钱吧多 " + Money.yuan(-diff))
            lines.append("多半是同一张单认了两遍，或者把退款单也当订单录进去了。去订单页翻翻有没有重复的。")
        }
        result = lines.joined(separator: "\n")
        if resultOn { Feedback.ok() } else { Feedback.warn() }
    }

    private func guess(_ diff: Double) -> String {
        guard ext.orders > 0, ext.money > 0 else { return "单没录进来" }
        let avg = ext.money / Double(ext.orders)
        let n = max(1, Int((diff / max(0.5, avg)).rounded()))
        return "大概 " + String(n) + " 单没录"
    }
}
