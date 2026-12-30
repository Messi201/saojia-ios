import SwiftUI

@main
struct SaoJiaApp: App {
    @StateObject private var store = Store.shared

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .preferredColorScheme(.light)
        }
    }
}

// 底部就两个页签：首页 / 我的（跟安卓 activity_main 一模一样）
struct RootView: View {
    @State private var tab: Int = 0
    @State private var goScan = false
    @Environment(\.scenePhase) private var phase

    var body: some View {
        ZStack {
            C.bg.ignoresSafeArea()

            if tab == 0 {
                HomeTab(onScan: { goScan = true })
            } else {
                MineTab()
            }

            VStack {
                Spacer()
                BottomBar(tab: $tab)
            }
            .ignoresSafeArea(.keyboard)
        }
        .fullScreenCover(isPresented: $goScan) {
            ScanScreen()
        }
        .onAppear {
            // 开着共享账本的话，一启动就补一刀全量 + 挂长轮询
            if Ledger.shared.enabled {
                Ledger.shared.didEnterForeground()
            }
        }
        .onChange(of: phase) { _, p in
            if p == .active {
                Ledger.shared.didEnterForeground()
            } else if p == .background {
                Ledger.shared.willEnterBackground()
            }
        }
    }
}

struct BottomBar: View {
    @Binding var tab: Int

    var body: some View {
        HStack(spacing: 0) {
            item(index: 0, icon: "house", label: "首页")
            item(index: 1, icon: "person", label: "我的")
        }
        .padding(.top, 8)
        .padding(.bottom, 2)
        .background(
            C.card
                .overlay(alignment: .top) { Rectangle().fill(C.line).frame(height: 0.5) }
                .ignoresSafeArea(edges: .bottom)
        )
    }

    private func item(index: Int, icon: String, label: String) -> some View {
        let on = tab == index
        return Button {
            if tab != index { Feedback.hit() }
            tab = index
        } label: {
            VStack(spacing: 3) {
                Image(systemName: on ? icon + ".fill" : icon)
                    .font(.system(size: 21, weight: .regular))
                    .foregroundStyle(on ? C.green : C.sub)
                Text(label)
                    .font(.system(size: 12.5, weight: on ? .semibold : .regular))
                    .foregroundStyle(on ? C.green : C.sub)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 首页 tab（带自己的导航跳转）

struct HomeTab: View {
    var onScan: () -> Void
    @State private var route: MineRoute?

    var body: some View {
        NavigationStack {
            HomeView(goScan: Binding(get: { false }, set: { if $0 { onScan() } }),
                     onToday: { route = .orders },
                     onWorth: { route = .stock })
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(item: $route) { r in
                    MineDestination(route: r)
                }
        }
    }
}

// MARK: - 我的 tab

struct MineTab: View {
    @State private var route: MineRoute?

    var body: some View {
        NavigationStack {
            MineScreen(onOpen: { route = $0 })
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(item: $route) { r in
                    MineDestination(route: r)
                }
        }
    }
}

struct MineDestination: View {
    var route: MineRoute

    var body: some View {
        switch route {
        case .orders:   OrdersScreen()
        case .recon:    ReconScreen()
        case .daily:    DailyScreen()
        case .stock:    StockScreen()
        case .price:    PriceScreen()
        case .data:     DataScreen()
        case .item:     ItemScreen()
        case .channel:  ChannelScreen()
        case .replen:   ReplenScreen()
        case .ext:      ExtScreen()
        case .count:    CountScreen()
        case .pwd:      PwdScreen()
        case .ledger:   LedgerScreen()
        }
    }
}
