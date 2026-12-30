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

struct RootView: View {
    @EnvironmentObject var store: Store

    var body: some View {
        TabView {
            HomeView()
                .tabItem { Label("首页", systemImage: "house.fill") }

            ScanScreen()
                .tabItem { Label("收银", systemImage: "barcode.viewfinder") }

            StockScreen()
                .tabItem { Label("商品", systemImage: "shippingbox.fill") }

            OrdersScreen()
                .tabItem { Label("订单", systemImage: "list.bullet.rectangle") }

            MineScreen()
                .tabItem { Label("我的", systemImage: "person.crop.circle") }
        }
        .tint(C.green)
    }
}
