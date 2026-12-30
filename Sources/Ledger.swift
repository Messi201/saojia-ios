import Foundation
import SwiftUI

/// 共享账本：iPhone 和安卓共用同一份账。
/// 服务器（Win7 那台 C:\saojia-server）做三方合并，客户端只管「推」和「收」。
/// 口径完全照《扫价-苹果端接共享账本-口令.md》：
///  - 账本 = 25 个 key，值就是字符串/整数/小数/布尔，跟安卓 SharedPreferences 里那串一模一样
///  - 首次绑定：全量推 + 再拉一次全量定 base
///  - 改账：250ms 防抖推，带回 base 做三方合并
///  - 收别人的：长轮询 /api/now，一返回就续下一轮
///  - 断网不影响收银，只在状态卡上加一句
final class Ledger: ObservableObject {

    static let shared = Ledger()

    /// 25 个 key，一个都不挑
    static let allKeys: [String] = [
        "stock", "price", "cost", "orders", "repl", "chan2", "channel", "custom",
        "alias", "retired", "hidden", "counts", "sprice", "recon", "pend", "phist",
        "inflow", "gphoto", "bc", "bcseq", "extno", "sfx",
        "big_th", "low_th", "dailyrep", "last_pay"
    ]

    /// 苹果端自己有模型、能双向映射的 key
    static let mappedKeys: Set<String> = [
        "stock", "price", "cost", "orders", "chan2", "recon", "custom", "pend",
        "low_th", "big_th", "dailyrep", "last_pay"
    ]

    // MARK: - 用户设置（存 UserDefaults）

    @Published var enabled: Bool = false
    @Published var addr: String = "http://192.168.1.5:8080"
    @Published var token: String = "sk-cae0cf191266af695e"
    @Published var name: String = "苹果手机"
    @Published var dev: String = ""

    // MARK: - 状态

    @Published var rev: Int = 0
    @Published var online: Bool = false
    @Published var lastSync: Date? = nil
    @Published var hint: String = "还没连服务器"
    @Published var busy: Bool = false
    @Published var foreground: Bool = true

    // MARK: - 内部

    private var kv: [String: Any] = [:]              // 本机账本（含只透传的 key）
    private var base: [String: String] = [:]         // 上次同步时服务器上的值
    private var pushedAt: [String: String] = [:]     // 这一轮推上去的值
    private var gen: Int = 0
    private var dirty = false
    private var applying = false
    private var pollTask: Task<Void, Never>? = nil
    private var pushTask: Task<Void, Never>? = nil
    private var failCount = 0

    private let d = UserDefaults.standard

    private init() {
        loadLocal()
        enabled = d.bool(forKey: "ld.enabled")
        if let s = d.string(forKey: "ld.addr"), !s.isEmpty { addr = s }
        if let s = d.string(forKey: "ld.token"), !s.isEmpty { token = s }
        if let s = d.string(forKey: "ld.name"), !s.isEmpty { name = s }
        if let s = d.string(forKey: "ld.dev"), !s.isEmpty { dev = s }
        rev = d.integer(forKey: "ld.rev")
        if let t = d.object(forKey: "ld.last") as? Date { lastSync = t }
    }

    // MARK: - 本地存

    private func loadLocal() {
        if let data = d.data(forKey: "ld.kv"),
           let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            kv = obj
        }
        if let data = d.data(forKey: "ld.base"),
           let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            var b: [String: String] = [:]
            for (k, v) in obj { if let s = v as? String { b[k] = s } }
            base = b
        }
    }

    private func saveLocal() {
        if let data = try? JSONSerialization.data(withJSONObject: kv) {
            d.set(data, forKey: "ld.kv")
        }
        if let data = try? JSONSerialization.data(withJSONObject: base) {
            d.set(data, forKey: "ld.base")
        }
        d.set(rev, forKey: "ld.rev")
        d.set(lastSync, forKey: "ld.last")
    }

    /// 用户点了「保存并连上」之后才会写设置
    func saveSettings() {
        d.set(enabled, forKey: "ld.enabled")
        d.set(addr, forKey: "ld.addr")
        d.set(token, forKey: "ld.token")
        d.set(name, forKey: "ld.name")
        d.set(dev, forKey: "ld.dev")
    }

    var hasDev: Bool { !dev.isEmpty }

    func makeDev() -> String {
        var s = "ip15-" + String(UUID().uuidString.prefix(6)).lowercased()
        if s.isEmpty { s = "iphone" }
        return s
    }

    // MARK: - 值的类型

    private func isBool(_ v: Any) -> Bool {
        return CFGetTypeID(v as CFTypeRef) == CFBooleanGetTypeID()
    }

    func canon(_ v: Any?) -> String {
        guard let v = v else { return "z:null" }
        if isBool(v) { return "b:" + ((v as? Bool) == true ? "1" : "0") }
        if let s = v as? String { return "s:" + s }
        if let n = v as? NSNumber { return "n:" + n.stringValue }
        return "s:" + String(describing: v)
    }

    private func jsonText(_ obj: Any) -> String {
        guard JSONSerialization.isValidJSONObject(obj),
              let data = try? JSONSerialization.data(withJSONObject: obj, options: [.sortedKeys]),
              let s = String(data: data, encoding: .utf8) else { return "" }
        return s
    }

    // MARK: - 本机账本（从 Store 摊成 25 个 key）

    private func encodeStore() -> [String: Any] {
        let s = Store.shared
        var out: [String: Any] = [:]

        var st: [String: Int] = [:]
        for (k, v) in s.stock { st[k] = v }
        out["stock"] = jsonText(st)

        var pr: [String: Double] = [:]
        for (k, v) in s.priceOverride { pr[k] = Money.round2(v) }
        out["price"] = jsonText(pr)

        var co: [String: Double] = [:]
        for (k, v) in s.cost { co[k] = Money.round2(v) }
        out["cost"] = jsonText(co)

        var orders: [Any] = []
        for o in s.orders { orders.append(Self.orderDict(o)) }
        out["orders"] = jsonText(orders)

        var chans: [String: Any] = [:]
        for (code, list) in s.chans where !list.isEmpty {
            var rows: [Any] = []
            for c in list {
                var r: [String: Any] = [:]
                r["n"] = c.name
                r["p"] = Money.round2(c.packPrice)
                r["q"] = c.qty
                r["u"] = c.unit
                r["d"] = c.days
                r["lo"] = (c.loose == true) ? 1 : 0
                rows.append(r)
            }
            var box: [String: Any] = [:]
            box["n"] = list.min { $0.unitPrice < $1.unitPrice }?.name ?? (list.first?.name ?? "")
            box["use"] = s.chanUse[code] ?? 0
            box["c"] = rows
            chans[code] = box
        }
        out["chan2"] = jsonText(chans)

        var recons: [Any] = []
        for r in s.recon {
            var o: [String: Any] = [:]
            o["d"] = r.day
            o["t"] = Int(r.at.timeIntervalSince1970 * 1000)
            o["as"] = Money.round2(r.shouldSqb)
            o["ac"] = Money.round2(r.shouldCash)
            o["rs"] = Money.round2(r.realSqb)
            o["rc"] = Money.round2(r.realCash)
            // 安卓的 recon 只有 d/t/as/ac/rs/rc，没有 why；这边多写一个字段，
            // 服务器按整条 JSON 判身份，同一天会对不上号被当成两条并进来。
            recons.append(o)
        }
        out["recon"] = jsonText(recons)

        // 只把「自己录的货」当成 custom 推上去；价签库那 141 条由两端各自的 catalog 提供，
        // 整表推过去会在安卓那边多出一堆重复货。
        var custom: [Any] = []
        for p in s.customGoods {
            var o: [String: Any] = [:]
            o["c"] = p.code
            o["n"] = p.name
            o["p"] = Money.round2(p.price)
            custom.append(o)
        }
        out["custom"] = jsonText(custom)

        out["pend"] = jsonText(Array(s.awaiting).sorted())
        out["low_th"] = s.lowThreshold
        out["big_th"] = s.bigThreshold
        out["dailyrep"] = s.dailyReport
        out["last_pay"] = s.lastPay.rawValue
        return out
    }

    static func orderDict(_ o: Order) -> [String: Any] {
        var d: [String: Any] = [:]
        d["at"] = Int(o.at.timeIntervalSince1970 * 1000)
        d["count"] = o.count
        d["total"] = Money.round2(o.total)
        var items: [Any] = []
        for it in o.items {
            var r: [String: Any] = [:]
            r["c"] = it.c
            r["n"] = it.n
            r["q"] = it.q
            r["p"] = Money.round2(it.p)
            items.append(r)
        }
        d["items"] = items
        if o.ext { d["x"] = 1 }
        if let no = o.no, !no.isEmpty { d["no"] = no }
        if let room = o.room, !room.isEmpty { d["room"] = room }
        if o.manual { d["m"] = 1 }
        if !o.cutStock { d["cs"] = 0 }
        if let p = o.pay {
            d["pay"] = p.rawValue
            if p == .cash { d["pe"] = 1 }   // 跟安卓一样：手点现金才留这个印子
        }
        if o.paid > 0 { d["paid"] = Money.round2(o.paid) }
        if let why = o.why, !why.isEmpty { d["why"] = why }
        return d
    }

    /// 摊好的全部 key：本机能编码的按 Store 出，其余原样透传。
    /// 不按固定白名单挑——安卓那边是把 saojia_store 里所有 key 都同步，以后新加 key 也自动跟着走，
    /// 苹果这边跟着一个道理，才不会出现「安卓有、苹果没有」。
    private func localAll() -> [String: Any] {
        let enc = encodeStore()
        var out: [String: Any] = [:]
        for (k, v) in kv where enc[k] == nil { out[k] = v }
        for (k, v) in enc { out[k] = v }
        return out
    }

    // MARK: - 时机①：Store 写盘 → 有改动

    /// Store 每次落盘都会喊一声，这里只记一个「有改动」的印子
    func storeDidSave() {
        if applying { return }
        gen += 1
        dirty = true
        guard enabled else { return }
        schedulePush()
    }

    private func schedulePush() {
        pushTask?.cancel()
        pushTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 250_000_000)
            if Task.isCancelled { return }
            await self?.push()
        }
    }

    // MARK: - 网络

    private func url(_ path: String, query: [String: String] = [:]) -> URL? {
        var a = addr.trimmingCharacters(in: .whitespaces)
        if a.hasSuffix("/") { a.removeLast() }
        if !a.lowercased().hasPrefix("http") { a = "http://" + a }
        var comps = URLComponents(string: a + path)
        var qs = query
        if comps?.queryItems == nil || comps!.queryItems!.isEmpty {
            qs["token"] = token
        } else {
            qs["token"] = token
        }
        comps?.queryItems = qs.map { URLQueryItem(name: $0.key, value: $0.value) }.sorted { $0.name < $1.name }
        return comps?.url
    }

    private func get(_ path: String, since: Int? = nil, timeout: Int? = nil) async throws -> [String: Any] {
        var q: [String: String] = [:]
        if let since = since { q["since"] = String(since) }
        if let timeout = timeout { q["timeout"] = String(timeout) }
        guard let u = url(path, query: q) else { throw LErr.badURL }
        var req = URLRequest(url: u)
        req.timeoutInterval = Double((timeout ?? 20) + 12)
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, resp) = try await URLSession.shared.data(for: req)
        return try parse(data, resp)
    }

    private func post(_ path: String, body: [String: Any]) async throws -> [String: Any] {
        guard let u = url(path) else { throw LErr.badURL }
        var req = URLRequest(url: u)
        req.httpMethod = "POST"
        req.timeoutInterval = 30
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try? JSONSerialization.data(withJSONObject: body)
        let (data, resp) = try await URLSession.shared.data(for: req)
        return try parse(data, resp)
    }

    private func parse(_ data: Data, _ resp: URLResponse) throws -> [String: Any] {
        if let http = resp as? HTTPURLResponse, http.statusCode == 403 { throw LErr.badToken }
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw LErr.badBody
        }
        if (obj["ok"] as? Bool) == false {
            let err = (obj["err"] as? String) ?? "服务器说不行"
            throw LErr.server(err)
        }
        return obj
    }

    enum LErr: Error, LocalizedError {
        case badURL, badToken, badBody, server(String)
        var errorDescription: String? {
            switch self {
            case .badURL: return "地址填得不对"
            case .badToken: return "口令不对"
            case .badBody: return "服务器返回的不是 JSON（同 Wi-Fi 下打开 http://192.168.1.5:8080/ 看看）"
            case .server(let s): return s
            }
        }
    }

    private func say(_ s: String) {
        Task { @MainActor in self.hint = s }
    }

    private func okMark() {
        Task { @MainActor in
            self.online = true
            self.lastSync = Date()
            self.failCount = 0
            self.hint = "上次同步 " + Self.hhmm.string(from: Date())
        }
        d.set(Date(), forKey: "ld.last")
    }

    private func failMark(_ e: Error) {
        failCount += 1
        let msg = (e as? LocalizedError)?.errorDescription ?? "连不上服务器"
        Task { @MainActor in
            self.online = false
            var tail = " · " + msg
            if self.failCount > 1 { tail += "，会自动重试" }
            if let last = self.lastSync {
                self.hint = "上次同步 " + Self.hhmm.string(from: last) + tail
            } else {
                self.hint = "还没同步成功" + tail
            }
        }
    }

    static let hhmm: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f
    }()

    // MARK: - 时机①（首次绑定）

    func bind() async {
        await MainActor.run { self.busy = true }
        if dev.isEmpty {
            dev = makeDev()
        }
        saveSettings()
        do {
            let local = localAll()
            self.kv = local
            var body: [String: Any] = [:]
            body["token"] = token
            body["dev"] = dev
            body["name"] = name
            body["set"] = local
            body["drop"] = [String]()
            body["base"] = [String: Any]()
            let r = try await post("/api/sync", body: body)
            if let kvIn = r["kv"] as? [String: Any] {
                mergeRemote(kvIn, force: true)
            }
            // 关键：再拉一次全量，让 base 和服务器完全对齐
            let st = try await get("/api/state")
            if let kvIn = st["kv"] as? [String: Any] {
                // 服务器上有什么 key 就收什么，不挑
                kvIn.forEach { (k, v) in self.kv[k] = v }
            }
            // 顺序不能反：先把拉下来的整份账落进 Store，再按 Store 重建 kv。
            // 反了的话 encodeStore() 会拿手机上的旧值把刚拉下来的账又盖掉——订单就是这么丢的。
            applyToStore()
            let all = localAll()
            base = [:]
            for (k, v) in all { base[k] = canon(v) }
            rev = (st["rev"] as? Int) ?? rev
            self.kv = all
            saveLocal()
            okMark()
            if enabled { startPoll() }
        } catch {
            failMark(error)
        }
        await MainActor.run { self.busy = false }
    }

    // MARK: - 时机②：推送

    func push() async {
        guard enabled else { return }
        self.kv = localAll()
        let local = kv
        var set: [String: Any] = [:]
        var baseSub: [String: Any] = [:]
        var drop: [String] = []

        var keys = Set(local.keys)
        keys.formUnion(base.keys)
        for k in keys.sorted() {
            let lv = local[k]
            let lc = canon(lv)
            let b = base[k]
            if let lv = lv {
                if b == nil || b != lc {
                    set[k] = lv
                    if let b = b { baseSub[k] = b }
                }
            } else if b != nil {
                drop.append(k)
                if let b = b { baseSub[k] = b }
            }
        }
        if set.isEmpty && drop.isEmpty {
            return
        }

        var body: [String: Any] = [:]
        body["token"] = token
        body["dev"] = dev
        body["name"] = name
        body["set"] = set
        body["drop"] = drop
        body["base"] = baseSub

        do {
            let r = try await post("/api/sync", body: body)
            pushedAt = [:]
            for (k, v) in set { pushedAt[k] = canon(v) }
            for k in drop { pushedAt[k] = "z:null" }
            if let kvIn = r["kv"] as? [String: Any] {
                mergeRemote(kvIn, force: false)
            }
            // 先落进 Store，再重建 kv（顺序不能反，反了服务器回来的账会被本机旧值盖掉）
            applyToStore()
            // 服务器没回话的 key：按「接受了我的」记 base
            for k in pushedAt.keys {
                if base[k] != nil, pushedAt[k] == "z:null" {
                    base.removeValue(forKey: k)
                } else if let lv = self.kv[k] ?? localAll()[k] {
                    base[k] = canon(lv)
                }
            }
            rev = (r["rev"] as? Int) ?? rev
            self.kv = localAll()
            saveLocal()
            okMark()
            dirty = false
        } catch {
            failMark(error)
            // 退避：1s→2s→5s→10s→30s
            let waits: [UInt64] = [1, 2, 5, 10, 30]
            let idx = min(failCount - 1, waits.count - 1)
            let sec = waits[max(0, idx)]
            pushTask?.cancel()
            pushTask = Task { [weak self] in
                try? await Task.sleep(nanoseconds: sec * 1_000_000_000)
                if Task.isCancelled { return }
                await self?.push()
            }
        }
    }

    // MARK: - 时机③：收别人的（长轮询）

    func startPoll() {
        stopPoll()
        guard enabled else { return }
        pollTask = Task { [weak self] in
            while true {
                if Task.isCancelled { return }
                guard let self = self else { return }
                let go = await MainActor.run { self.enabled && self.foreground }
                if !go { return }
                do {
                    let r = try await self.get("/api/now", since: self.rev, timeout: 25)
                    let newRev = (r["rev"] as? Int) ?? self.rev
                    if let kvIn = r["kv"] as? [String: Any], !kvIn.isEmpty {
                        // 先把本机还没推上去的最新值并进 kv，再合并服务器给的
                        self.kv = self.localAll()
                        self.mergeRemote(kvIn, force: false)
                        // 先落进 Store，再重建 kv
                        self.applyToStore()
                        self.kv = self.localAll()
                        self.saveLocal()
                    }
                    self.rev = newRev
                    self.okMark()
                } catch {
                    self.failMark(error)
                    try? await Task.sleep(nanoseconds: 3_000_000_000)
                }
                try? await Task.sleep(nanoseconds: 300_000_000)
            }
        }
    }

    func stopPoll() {
        pollTask?.cancel()
        pollTask = nil
    }

    /// 把服务器给的 kv 合进本机。
    /// force=false 时：本机这个 key 还有没推上去的改动就跳过，留给下一轮推送合并（防丢单）。
    private func mergeRemote(_ kvIn: [String: Any], force: Bool) {
        for (k, v) in kvIn {
            if isNull(v) {
                if !force && canon(nil) != (base[k] ?? "z:null") { continue }
                self.kv.removeValue(forKey: k)
                base.removeValue(forKey: k)
                continue
            }
            if !force {
                // 本机值 ≠ base 说明有没推上去的改动
                if let local = self.kv[k], base[k] != canon(local) { continue }
            }
            self.kv[k] = v
            base[k] = canon(v)
        }
    }

    private func isNull(_ v: Any) -> Bool {
        if v is NSNull { return true }
        return false
    }

    // MARK: - 账本 → Store（刷新界面）

    private func applyToStore() {
        guard !applying else { return }
        applying = true
        let s = Store.shared

        var stock: [String: Int]? = nil
        if let t = kv["stock"] as? String, let o = Self.obj(t) as? [String: Any] {
            var m: [String: Int] = [:]
            for (c, v) in o {
                if let n = v as? NSNumber { m[c] = n.intValue }
                else if let n = v as? Int { m[c] = n }
            }
            stock = m
        }
        var price: [String: Double]? = nil
        if let t = kv["price"] as? String, let o = Self.obj(t) as? [String: Any] {
            var m: [String: Double] = [:]
            for (c, v) in o {
                if let n = v as? NSNumber { m[c] = n.doubleValue }
            }
            price = m
        }
        var cost: [String: Double]? = nil
        if let t = kv["cost"] as? String, let o = Self.obj(t) as? [String: Any] {
            var m: [String: Double] = [:]
            for (c, v) in o {
                if let n = v as? NSNumber { m[c] = n.doubleValue }
            }
            cost = m
        }
        var orders: [Order]? = nil
        if let t = kv["orders"] as? String, let a = Self.obj(t) as? [Any] {
            orders = a.compactMap { Self.order(from: $0) }
        }
        var recons: [Recon]? = nil
        if let t = kv["recon"] as? String, let a = Self.obj(t) as? [Any] {
            recons = a.compactMap { Self.recon(from: $0) }
        }
        var chans: [String: [Chan]]? = nil
        var chanUse: [String: Int]? = nil
        if let t = kv["chan2"] as? String, let o = Self.obj(t) as? [String: Any] {
            var cm: [String: [Chan]] = [:]
            var um: [String: Int] = [:]
            for (code, boxAny) in o {
                guard let box = boxAny as? [String: Any] else { continue }
                if let u = box["use"] as? NSNumber { um[code] = u.intValue }
                guard let rows = box["c"] as? [Any] else { continue }
                var list: [Chan] = []
                for r in rows {
                    guard let r = r as? [String: Any] else { continue }
                    let nm = (r["n"] as? String) ?? ""
                    let p = (r["p"] as? NSNumber)?.doubleValue ?? 0
                    let q = (r["q"] as? NSNumber)?.intValue ?? 1
                    let u = (r["u"] as? String) ?? "件"
                    let dd = (r["d"] as? NSNumber)?.intValue ?? 0
                    let lo = ((r["lo"] as? NSNumber)?.intValue ?? 0) == 1
                    if !nm.isEmpty {
                        list.append(Chan(name: nm, packPrice: p, qty: max(1, q), unit: u, days: dd, loose: lo))
                    }
                }
                if !list.isEmpty { cm[code] = list }
            }
            chans = cm
            chanUse = um
        }
        var custom: [Prod]? = nil
        if let t = kv["custom"] as? String, let a = Self.obj(t) as? [Any] {
            var list: [Prod] = []
            for r in a {
                guard let r = r as? [String: Any] else { continue }
                let c = (r["c"] as? String) ?? ""
                let n = (r["n"] as? String) ?? ""
                let p = (r["p"] as? NSNumber)?.doubleValue ?? 0
                if !c.isEmpty && !n.isEmpty { list.append(Prod(code: c, name: n, price: p)) }
            }
            custom = list
        }
        var awaiting: Set<String>? = nil
        if let t = kv["pend"] as? String, let a = Self.obj(t) as? [Any] {
            awaiting = Set(a.compactMap { $0 as? String })
        }
        // 服务器把每个 key 都当字符串存（low_th -> "5"、big_th -> "50.0"、dailyrep -> "true"），
        // 安卓那边按本机类型写回；这边要能认字符串，否则阈值/日报开关永远同步不过来。
        let low: Int? = Self.numOf(kv["low_th"]).map { Int($0.rounded()) }
        let big: Double? = Self.numOf(kv["big_th"])
        let rep: Bool? = Self.boolOf(kv["dailyrep"])
        var pay: Pay? = nil
        if let s = kv["last_pay"] as? String { pay = Pay(rawValue: s) }

        s.ledgerApply(stock: stock, price: price, cost: cost, orders: orders, recon: recons,
                      chans: chans, chanUse: chanUse, custom: custom, awaiting: awaiting,
                      lowTh: low, bigTh: big, dailyRep: rep, lastPay: pay)
        applying = false
    }

    /// 本机账本里有没有东西（首次绑定前用来判断要不要先合并）
    var kvCount: Int { kv.count }

    /// 数字宽松解析：NSNumber 或 "5" / "50.0" 这类字符串
    static func numOf(_ v: Any?) -> Double? {
        guard let v = v else { return nil }
        if CFGetTypeID(v as CFTypeRef) == CFBooleanGetTypeID() { return nil }
        if let s = v as? String {
            let t = s.trimmingCharacters(in: .whitespaces)
            if let d = Double(t) { return d }
            return nil
        }
        if let n = v as? NSNumber { return n.doubleValue }
        return nil
    }

    /// 布尔宽松解析：真 Bool / NSNumber / "true" / "1"
    static func boolOf(_ v: Any?) -> Bool? {
        guard let v = v else { return nil }
        if let s = v as? String {
            let t = s.lowercased()
            if t == "true" || t == "1" { return true }
            if t == "false" || t == "0" { return false }
            return nil
        }
        if CFGetTypeID(v as CFTypeRef) == CFBooleanGetTypeID() { return (v as? Bool) ?? false }
        return nil
    }

    private static func obj(_ text: String) -> Any? {
        guard let d = text.data(using: .utf8) else { return nil }
        return try? JSONSerialization.jsonObject(with: d)
    }

    private static func order(from any: Any) -> Order? {
        guard let o = any as? [String: Any] else { return nil }
        let atMs = (o["at"] as? NSNumber)?.doubleValue ?? 0
        let at = Date(timeIntervalSince1970: atMs / 1000)
        var items: [OrderItem] = []
        if let arr = o["items"] as? [Any] {
            for r in arr {
                guard let r = r as? [String: Any] else { continue }
                let c = (r["c"] as? String) ?? ""
                let n = (r["n"] as? String) ?? ""
                let q = (r["q"] as? NSNumber)?.intValue ?? 0
                let p = (r["p"] as? NSNumber)?.doubleValue ?? 0
                items.append(OrderItem(c: c, n: n, q: q, p: p))
            }
        }
        if items.isEmpty { return nil }
        var order = Order(at: at,
                          count: (o["count"] as? NSNumber)?.intValue ?? items.reduce(0) { $0 + $1.q },
                          total: (o["total"] as? NSNumber)?.doubleValue ?? 0,
                          items: items)
        order.ext = ((o["x"] as? NSNumber)?.intValue ?? 0) == 1
        order.no = o["no"] as? String
        order.room = o["room"] as? String
        order.manual = ((o["m"] as? NSNumber)?.intValue ?? 0) == 1
        order.cutStock = ((o["cs"] as? NSNumber)?.intValue ?? 1) != 0
        if let ps = o["pay"] as? String { order.pay = Pay(rawValue: ps) }
        order.paid = (o["paid"] as? NSNumber)?.doubleValue ?? 0
        order.why = o["why"] as? String
        return order
    }

    private static func recon(from any: Any) -> Recon? {
        guard let o = any as? [String: Any] else { return nil }
        let day = (o["d"] as? String) ?? ""
        if day.isEmpty { return nil }
        let atMs = (o["t"] as? NSNumber)?.doubleValue ?? 0
        return Recon(day: day,
                     at: Date(timeIntervalSince1970: atMs / 1000),
                     shouldSqb: (o["as"] as? NSNumber)?.doubleValue ?? 0,
                     shouldCash: (o["ac"] as? NSNumber)?.doubleValue ?? 0,
                     realSqb: (o["rs"] as? NSNumber)?.doubleValue ?? 0,
                     realCash: (o["rc"] as? NSNumber)?.doubleValue ?? 0,
                     reason: o["why"] as? String)
    }

    // MARK: - 前后台

    func willEnterBackground() {
        foreground = false
        stopPoll()
    }

    func didEnterForeground() {
        foreground = true
        guard enabled else { return }
        Task { [weak self] in
            guard let self = self else { return }
            // 回前台先拉一刀全量，把 base 和本机对齐
            do {
                let st = try await self.get("/api/state")
                if let kvIn = st["kv"] as? [String: Any] {
                    self.kv = self.localAll()          // 本机最新值先进 kv，才有得比
                    self.mergeRemote(kvIn, force: false)   // 还没推上去的 key 跳过，留给推送合并
                    self.applyToStore()               // 先落 Store
                    self.kv = self.localAll()         // 再重建 kv
                    self.rev = (st["rev"] as? Int) ?? self.rev
                    self.saveLocal()
                    // 上一次离线/被杀掉前没推上去的改动，顺手补推一次；没差异时 push() 自己会空转
                    self.schedulePush()
                }
                self.okMark()
            } catch {
                self.failMark(error)
            }
            self.startPoll()
        }
    }

    /// 手动「重新对齐」
    func realign() async {
        await MainActor.run { self.busy = true }
        do {
            let st = try await get("/api/state")
            if let kvIn = st["kv"] as? [String: Any] {
                mergeRemote(kvIn, force: true)
                applyToStore()          // 先落 Store，再重建 kv（顺序不能反）
                self.kv = localAll()
                rev = (st["rev"] as? Int) ?? rev
                saveLocal()
            }
            okMark()
        } catch {
            failMark(error)
        }
        await MainActor.run { self.busy = false }
    }

    /// 健康探测
    func health() async -> String {
        do {
            let r = try await get("/api/health")
            let shop = (r["shop"] as? String) ?? "?"
            let ver = (r["version"] as? String) ?? "?"
            let rev = (r["rev"] as? Int) ?? 0
            let keys = (r["keys"] as? Int) ?? 0
            let devs = (r["devices"] as? Int) ?? 0
            okMark()
            return shop + " · v" + ver + " · rev " + String(rev) + " · " + String(keys) + " 个 key · " + String(devs) + " 台设备"
        } catch {
            failMark(error)
            return (error as? LocalizedError)?.errorDescription ?? "连不上"
        }
    }
}

// MARK: - 设置页

struct LedgerScreen: View {
    @ObservedObject var led: Ledger = .shared
    @EnvironmentObject var store: Store

    @State private var probe = ""
    @State private var showToken = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 12) {
                statusCard
                formCard
                actionCard
                Text("服务器是家里那台 Win7 上的 8080，手机要跟它同一个 Wi-Fi。连不上也不影响扫码收银，联网后会自动补上；回到 App 会立刻补齐。")
                    .font(.system(size: 12))
                    .foregroundStyle(C.sub)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 24)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
        }
        .background(C.bg)
        .navigationTitle("共享账本")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { probe = led.enabled ? led.hint : "" }
    }

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Circle()
                    .fill(led.enabled ? (led.online ? C.green : C.orange) : C.sub.opacity(0.4))
                    .frame(width: 9, height: 9)
                Text(led.enabled ? (led.online ? "已连上" : "开着，暂没连上") : "没开")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(C.ink)
                Spacer()
                Text("rev " + String(led.rev))
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(C.sub)
            }
            Text(led.hint.isEmpty ? "跟安卓共用一份账：哪台卖了单，另一台 1~3 秒就看到" : led.hint)
                .font(.system(size: 12.5))
                .foregroundStyle(C.sub)
                .fixedSize(horizontal: false, vertical: true)
            if !probe.isEmpty && probe != led.hint {
                Text(probe)
                    .font(.system(size: 12))
                    .foregroundStyle(C.green)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .cardStyle()
    }

    private var formCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("开着（跟安卓同步）")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(C.ink)
                Spacer()
                Toggle("", isOn: Binding(get: { led.enabled }, set: { v in
                    led.enabled = v
                    led.saveSettings()
                    if v {
                        Task { await led.bind() }
                    } else {
                        led.stopPoll()
                    }
                    Feedback.hit()
                }))
                .labelsHidden()
                .tint(C.green)
            }

            field("服务器地址", text: Binding(get: { led.addr }, set: { led.addr = $0 }), hint: "http://192.168.1.5:8080")

            VStack(alignment: .leading, spacing: 4) {
                Text("口令 token")
                    .font(.system(size: 12))
                    .foregroundStyle(C.sub)
                HStack(spacing: 8) {
                    Group {
                        if showToken {
                            TextField("sk-…", text: Binding(get: { led.token }, set: { led.token = $0 }))
                        } else {
                            SecureField("sk-…", text: Binding(get: { led.token }, set: { led.token = $0 }))
                        }
                    }
                    .font(.system(size: 14, design: .monospaced))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    Button(showToken ? "藏" : "看") { showToken.toggle() }
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(C.green)
                }
                .padding(10)
                .background(C.bg)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            field("这台手机叫", text: Binding(get: { led.name }, set: { led.name = $0 }), hint: "苹果手机")
        }
        .cardStyle()
    }

    private func field(_ label: String, text: Binding<String>, hint: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 12))
                .foregroundStyle(C.sub)
            TextField(hint, text: text)
                .font(.system(size: 14, design: .monospaced))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .padding(10)
                .background(C.bg)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
    }

    private var actionCard: some View {
        VStack(spacing: 10) {
            Button {
                Task {
                    led.saveSettings()
                    await led.bind()
                    probe = led.hint
                }
            } label: {
                HStack {
                    if led.busy { ProgressView().tint(.white) }
                    Text(led.busy ? "正在连…" : (led.enabled ? "保存并重新对齐" : "保存并连上"))
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(led.enabled ? C.green : C.orange)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)

            HStack(spacing: 10) {
                Button {
                    Task {
                        await led.push()
                        probe = led.hint
                    }
                } label: {
                    Text("手动推一次")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(C.ink)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(C.card)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(C.line))
                }
                .buttonStyle(.plain)

                Button {
                    Task { probe = await led.health() }
                } label: {
                    Text("测一下通不通")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(C.green)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(C.greenSoft)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }
}
