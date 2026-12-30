import SwiftUI
import Vision
import PhotosUI

// 截屏认单（对应安卓 activity_ext_order）：选一张收钱吧订单截屏 → 认出每一行 →
// 对不上的当场找货或扫码绑上 → 一次性入账、自动扣库存。
struct ExtScreen: View {
    @EnvironmentObject var store: Store
    @State private var pickItem: PhotosPickerItem? = nil
    @State private var image: UIImage? = nil
    @State private var reading = false
    @State private var rows: [ExtRow] = []
    @State private var at = Date()
    @State private var toast: String? = nil
    @State private var bindTarget: ExtRow? = nil

    var body: some View {
        VStack(spacing: 10) {
            Text("截屏认单")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(C.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text("在收钱吧里把这一单收款详情截屏存相册，再从这儿选进来")
                .font(.system(size: 12.5))
                .tracking(1.4)
                .foregroundStyle(C.sub)
                .frame(maxWidth: .infinity, alignment: .leading)

            PhotosPicker(selection: $pickItem, matching: .images) {
                HStack {
                    Image(systemName: "photo.on.rectangle.angled")
                    Text(image == nil ? "选一张订单截屏" : "换一张截屏")
                    Spacer()
                }
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(C.green)
                .padding(.horizontal, 14)
                .frame(height: 48)
                .background(C.greenSoft)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .onChange(of: pickItem) { _, v in
                guard let v else { return }
                Task { await load(v) }
            }

            if reading {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("正在认字…")
                        .font(.system(size: 13))
                        .foregroundStyle(C.sub)
                }
                .padding(.top, 8)
            }

            NavigationLink {
                ExtCheckScreen()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.seal")
                    Text("跟收钱吧的月总额对一下")
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                }
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(C.ink)
                .padding(.horizontal, 13)
                .frame(height: 40)
                .background(C.card)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(C.line))
            }
            .buttonStyle(.plain)

            if let img = image {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 130)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(C.line))
            }

            if !rows.isEmpty {
                HStack {
                    Text(ocrLine)
                        .font(.system(size: 12.5, design: .monospaced))
                        .foregroundStyle(C.sub)
                    Spacer()
                    Text(Money.yuan(total))
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(C.ink)
                }
            }

            ScrollView(showsIndicators: false) {
                VStack(spacing: 8) {
                    ForEach($rows) { $r in
                        rowCard(r: $r)
                    }
                }
                .padding(.bottom, 110)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .background(C.bg)
        .navigationTitle("截屏认单")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            if !rows.isEmpty {
                VStack(spacing: 6) {
                    Button {
                        commit()
                    } label: {
                        Text("入账 · " + Money.yuan(total))
                    }
                    .buttonStyle(MainButtonStyle())
                    Text("入账后按件数扣库存，记成收钱吧的单")
                        .font(.system(size: 11.5))
                        .foregroundStyle(C.sub)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
                .background(C.bg)
            }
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
        .sheet(item: $bindTarget) { r in
            BindSheet(row: r) { code in
                if let i = rows.firstIndex(where: { $0.id == r.id }) {
                    rows[i].code = code
                    rows[i].name = store.product(code: code)?.name ?? rows[i].name
                    rows[i].price = store.priceOf(code)
                }
                toast = "绑上了 · 下次同名自动认"
            }
        }
    }

    private var ocrLine: String {
        let all = rows.count
        let hit = rows.filter { $0.code != nil }.count
        return "认出 " + String(all) + " 行 · 对上 " + String(hit) + " 行"
    }

    // MARK: 一行

    private func rowCard(r: Binding<ExtRow>) -> some View {
        let row = r.wrappedValue
        let has = row.code != nil
        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text(has ? row.name : "没对上 · " + row.raw)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(has ? C.ink : C.orange)
                    .lineLimit(2)
                HStack(spacing: 6) {
                    Text("单价")
                        .font(.system(size: 11))
                        .foregroundStyle(C.sub)
                    TextField("0", value: r.price, format: .number)
                        .keyboardType(.decimalPad)
                        .font(.system(size: 13, design: .monospaced))
                        .frame(width: 62)
                        .padding(.vertical, 3)
                        .padding(.horizontal, 6)
                        .background(C.bg)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
            }
            Spacer(minLength: 4)
            QtyStepper(qty: r.qty)
            if !has {
                Button {
                    bindTarget = row
                } label: {
                    Text("找货")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(C.orange)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(C.card)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
            .stroke(has ? C.line : C.orange.opacity(0.5)))
    }

    private var total: Double {
        var t = 0.0
        for r in rows where r.code != nil {
            t += r.price * Double(r.qty)
        }
        return Money.round2(t)
    }

    // MARK: 认字

    private func load(_ item: PhotosPickerItem) async {
        reading = true
        defer { reading = false }
        guard let data = try? await item.loadTransferable(type: Data.self),
              let img = UIImage(data: data) else {
            toast = "这张图读不出来"
            return
        }
        image = img
        at = Date()
        let lines = await Ocr.lines(in: img)
        rows = ExtParse.rows(from: lines, store: store)
        if rows.isEmpty {
            toast = "没认出商品行，换张更清楚的截屏"
        }
    }

    private func commit() {
        let good = rows.filter { $0.code != nil && $0.qty > 0 }
        guard !good.isEmpty else {
            toast = "一行都没对上，先「找货」绑上"
            return
        }
        let lines = good.map { Line(code: $0.code!, name: $0.name, price: $0.price, qty: $0.qty) }
        if store.checkoutExt(lines: lines, at: at, no: nil, room: nil) != nil {
            Feedback.ok()
            toast = "已入账 " + String(good.reduce(0) { $0 + $1.qty }) + " 件"
            rows = []
            image = nil
            pickItem = nil
        } else {
            Feedback.warn()
            toast = "入账没成功，再试一次"
        }
    }
}

struct ExtRow: Identifiable, Hashable {
    var id = UUID()
    var raw: String
    var name: String
    var qty: Int
    var price: Double
    var code: String?
}

// 把 OCR 出来的文字行拆成商品行（尽量跟安卓一个口径：一行一件、数量 ×N、单价金额）
enum ExtParse {
    static func rows(from lines: [String], store: Store) -> [ExtRow] {
        var out: [ExtRow] = []
        let skipWords = ["收钱吧", "收款", "合计", "实收", "优惠", "订单", "时间", "支付", "到账",
                         "退款", "备注", "商品", "数量", "单价", "金额", "总计", "小计", "扫码"]
        for raw in lines {
            let t = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if t.count < 2 { continue }
            if skipWords.contains(where: { t.hasPrefix($0) }) { continue }
            // 纯数字行当条码
            if t.allSatisfy({ $0.isNumber }), t.count >= 6 {
                let c = Store.norm(t)
                if let p = store.product(code: c) {
                    out.append(ExtRow(raw: t, name: p.name, qty: 1, price: store.priceOf(c), code: c))
                }
                continue
            }
            // 找商品名
            var hit: Prod? = nil
            for p in store.products where p.name.count >= 2 {
                if t.contains(p.name) { hit = p; break }
            }
            guard let p = hit else { continue }
            let qty = qtyOf(t)
            out.append(ExtRow(raw: t, name: p.name, qty: qty,
                              price: store.priceOf(p.code), code: p.code))
            if out.count >= 40 { break }
        }
        return out
    }

    private static func qtyOf(_ t: String) -> Int {
        // 先看 ×2 / x2 / *2
        let lower = t.lowercased()
        for mark in ["×", "x", "*"] {
            if let r = lower.range(of: mark) {
                let tail = lower[r.upperBound...]
                let digits = tail.prefix { $0.isNumber }
                if let n = Int(digits), n >= 1, n <= 99 { return n }
            }
        }
        // 再看有没有单独一个 1-2 位的整数（排除金额里的小数）
        let nums = t.split(whereSeparator: { !$0.isNumber && $0 != "." })
        var cands: [Int] = []
        for s in nums {
            if s.contains(".") { continue }
            if let n = Int(s), n >= 1, n <= 99 { cands.append(n) }
        }
        if cands.count == 1 { return cands[0] }
        return 1
    }
}

enum Ocr {
    static func lines(in image: UIImage) async -> [String] {
        guard let cg = image.cgImage else { return [] }
        return await withCheckedContinuation { (cont: CheckedContinuation<[String], Never>) in
            DispatchQueue.global(qos: .userInitiated).async {
                let req = VNRecognizeTextRequest()
                req.recognitionLevel = .accurate
                req.usesLanguageCorrection = true
                req.recognitionLanguages = ["zh-Hans", "en-US"]
                let handler = VNImageRequestHandler(cgImage: cg, options: [:])
                do {
                    try handler.perform([req])
                } catch {
                    cont.resume(returning: [])
                    return
                }
                var items: [(y: CGFloat, x: CGFloat, s: String)] = []
                if let obs = req.results {
                    for o in obs {
                        guard let top = o.topCandidates(1).first else { continue }
                        items.append((o.boundingBox.midY, o.boundingBox.minX, top.string))
                    }
                }
                items.sort { a, b in
                    if abs(a.y - b.y) < 0.012 { return a.x < b.x }
                    return a.y > b.y
                }
                cont.resume(returning: items.map { $0.s })
            }
        }
    }
}

// 对不上的行：搜货（名字/拼音首字母）或扫码绑
struct BindSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    var row: ExtRow
    var onPick: (String) -> Void

    @State private var q = ""
    @State private var scanning = false

    private var list: [Prod] {
        let key = q.trimmingCharacters(in: .whitespaces).lowercased()
        if key.isEmpty { return Array(store.products.prefix(30)) }
        return store.products.filter {
            $0.name.lowercased().contains(key)
                || $0.code.contains(key)
                || PinYin.initials($0.name).contains(key)
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 10) {
                Text("这一行认的是：" + row.raw)
                    .font(.system(size: 12.5, design: .monospaced))
                    .foregroundStyle(C.sub)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                SearchBox(hint: "打名字或拼音首字母，比如 ht", text: $q)
                    .padding(.horizontal, 16)
                Button {
                    scanning = true
                } label: {
                    Text("扫商品的条码绑上")
                }
                .buttonStyle(GhostButtonStyle())
                .padding(.horizontal, 16)

                ScrollView {
                    VStack(spacing: 8) {
                        ForEach(list) { p in
                            Button {
                                onPick(p.code)
                                dismiss()
                            } label: {
                                HStack {
                                    Text(p.name)
                                        .font(.system(size: 15))
                                        .foregroundStyle(C.ink)
                                    Spacer()
                                    Text(Money.yuan(store.priceOf(p.code)))
                                        .font(.system(size: 13, design: .monospaced))
                                        .foregroundStyle(C.sub)
                                }
                                .padding(.horizontal, 14)
                                .frame(height: 44)
                                .background(C.card)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 20)
                }
            }
            .padding(.top, 8)
            .background(C.bg)
            .navigationTitle("找货")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("关") { dismiss() } }
            }
            .fullScreenCover(isPresented: $scanning) {
                ScanOnce(title: "扫商品条码") { code in
                    onPick(Store.norm(code))
                    scanning = false
                    dismiss()
                }
            }
        }
    }
}

// 拼音首字母（搜货用，「冰红茶」→ bhc）；不认识的字就当没有，不影响按名字搜
enum PinYin {
    static func initials(_ name: String) -> String {
        var out = ""
        for ch in name {
            if let s = letter(ch) { out += s }
        }
        return out
    }

    private static func letter(_ ch: Character) -> String? {
        switch ch {
        case "阿", "奥": return "a"
        case "白", "冰", "饼", "八", "百", "薄": return "b"
        case "茶", "橙", "脆", "草": return "c"
        case "大", "东", "豆", "蛋", "多": return "d"
        case "二", "儿": return "e"
        case "方", "芬", "凤", "肥": return "f"
        case "果", "干", "光", "瓜": return "g"
        case "红", "火", "黄", "汇": return "h"
        case "鸡", "卷", "菊", "劲": return "j"
        case "可", "矿", "苦", "咖": return "k"
        case "乐", "露", "辣", "绿", "蓝": return "l"
        case "脉", "面", "芒", "麦": return "m"
        case "牛", "农", "奶", "南": return "n"
        case "啤", "苹", "片", "泡", "葡": return "p"
        case "汽", "泉", "清", "趣": return "q"
        case "日", "肉", "软": return "r"
        case "三", "水", "酸", "丝", "莎": return "s"
        case "糖", "天", "条", "桃", "土": return "t"
        case "王", "乌", "维", "五": return "w"
        case "雪", "鲜", "小", "西": return "x"
        case "养", "饮", "优", "元", "椰", "益": return "y"
        case "咋", "子", "滋", "紫": return "z"
        default: return ch.isLetter && ch.isASCII ? String(ch).lowercased() : nil
        }
    }
}

// 加减件数
struct QtyStepper: View {
    @Binding var qty: Int

    var body: some View {
        HStack(spacing: 4) {
            Button {
                if qty > 1 { qty -= 1 }
            } label: {
                Text("−")
                    .font(.system(size: 15, weight: .bold))
                    .frame(width: 26, height: 26)
            }
            .buttonStyle(.plain)
            Text(String(qty))
                .font(.system(size: 15, weight: .semibold, design: .monospaced))
                .frame(width: 22)
            Button {
                qty += 1
            } label: {
                Text("+")
                    .font(.system(size: 15, weight: .bold))
                    .frame(width: 26, height: 26)
            }
            .buttonStyle(.plain)
        }
        .foregroundStyle(C.green)
    }
}
