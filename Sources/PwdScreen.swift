import SwiftUI

// 管理密码（对应安卓 activity_pwd）：改账、退单、删单、清流水之前都要输它
struct PwdScreen: View {
    @EnvironmentObject var store: Store
    @State private var old = ""
    @State private var p1 = ""
    @State private var p2 = ""
    @State private var hint = ""
    @State private var toast: String? = nil

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 12) {
                Text("管理密码")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(C.ink)
                Text("退单、删单、清账本都要这个密码")
                    .font(.system(size: 12.5))
                    .tracking(1.6)
                    .foregroundStyle(C.sub)

                VStack(alignment: .leading, spacing: 10) {
                    Text(store.hasAdminPwd ? "改密码" : "先设一个")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(C.ink)
                    if store.hasAdminPwd {
                        SecureField("现在的密码", text: $old)
                            .fieldStyle()
                    }
                    SecureField("新密码（4 位以上）", text: $p1)
                        .fieldStyle()
                    SecureField("再输一遍", text: $p2)
                        .fieldStyle()
                    if !hint.isEmpty {
                        Text(hint)
                            .font(.system(size: 12.5))
                            .foregroundStyle(C.red)
                    }
                    Button("存密码") { save() }
                        .buttonStyle(MainButtonStyle())
                }
                .padding(14)
                .background(C.card)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(C.line))

                Text("密码是本机存着的，忘了只能重设。设好之后，仓库里改库存、订单里退单删单，都会先问一次这个密码。")
                    .font(.system(size: 12))
                    .foregroundStyle(C.sub)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 30)
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
        }
        .background(C.bg)
        .navigationTitle("管理密码")
        .navigationBarTitleDisplayMode(.inline)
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
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { toast = nil }
                    }
            }
        }
    }

    private func save() {
        if store.hasAdminPwd && !store.checkAdminPwd(old) { hint = "现在的密码不对"; return }
        if p1.count < 4 { hint = "太短了，至少 4 位"; return }
        if p1 != p2 { hint = "两次输的不一样"; return }
        store.setAdminPwd(p1)
        hint = ""
        old = ""; p1 = ""; p2 = ""
        Feedback.ok()
        toast = store.hasAdminPwd ? "密码改好了" : "密码设好了"
    }
}

extension View {
    func fieldStyle() -> some View {
        self
            .padding(12)
            .background(C.bg)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(C.line))
    }
}
