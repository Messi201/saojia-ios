import SwiftUI

// 缺货门槛 / 大额门槛（安卓的「预警 N 件」那个弹窗）
struct ThresholdSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                Text("库存剩多少就提醒补货？")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(C.ink)
                Text("低于等于这个数就算快没了。填 5，剩 5 件及以下就提醒。")
                    .font(.system(size: 12.5))
                    .foregroundStyle(C.sub)
                Picker("", selection: Binding(get: { store.lowThreshold },
                                              set: { store.lowThreshold = $0 })) {
                    Text("3").tag(3)
                    Text("5").tag(5)
                    Text("10").tag(10)
                    Text("20").tag(20)
                }
                .pickerStyle(.segmented)

                Text("大额单门槛（超过就算大单，对账时要留意）")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(C.ink)
                    .padding(.top, 6)
                HStack(spacing: 8) {
                    Text("¥")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(C.sub)
                    TextField("20", value: Binding(get: { store.bigThreshold },
                                                   set: { store.bigThreshold = $0 }), format: .number)
                        .keyboardType(.decimalPad)
                        .font(.system(size: 18, weight: .semibold, design: .rounded))
                        .padding(10)
                        .background(C.bg)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }
                Spacer()
                Button("好了") { dismiss() }
                    .buttonStyle(MainButtonStyle())
            }
            .padding(16)
            .background(C.bg)
            .navigationTitle("门槛")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

// 管理密码：退单 / 删单 / 清账本前要输
struct AdminPwdSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var old = ""
    @State private var p1 = ""
    @State private var p2 = ""
    @State private var hint = ""

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                if store.hasAdminPwd {
                    SecureField("现在的密码", text: $old)
                        .padding().background(C.bg).clipShape(RoundedRectangle(cornerRadius: 10))
                }
                SecureField("新密码（4 位以上）", text: $p1)
                    .padding().background(C.bg).clipShape(RoundedRectangle(cornerRadius: 10))
                SecureField("再输一遍", text: $p2)
                    .padding().background(C.bg).clipShape(RoundedRectangle(cornerRadius: 10))
                if !hint.isEmpty {
                    Text(hint).font(.system(size: 13)).foregroundStyle(C.red)
                }
                Button("存密码") {
                    if store.hasAdminPwd && !store.checkAdminPwd(old) { hint = "现在的密码不对"; return }
                    if p1.count < 4 { hint = "太短了，至少 4 位"; return }
                    if p1 != p2 { hint = "两次输的不一样"; return }
                    store.setAdminPwd(p1)
                    dismiss()
                }
                .buttonStyle(MainButtonStyle())
                Text("退单、删单、清账本都要这个密码")
                    .font(.system(size: 12)).foregroundStyle(C.sub)
                Spacer()
            }
            .padding(16)
            .background(C.bg)
            .navigationTitle("管理密码")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
