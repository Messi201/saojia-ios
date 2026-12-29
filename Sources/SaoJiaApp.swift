import SwiftUI

@main
struct SaoJiaApp: App {
    @StateObject private var store = Store()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .preferredColorScheme(.light)
        }
    }
}

struct RootView: View {
    var body: some View {
        TabView {
            HomeView()
                .tabItem { Label("收银", systemImage: "barcode.viewfinder") }

            StockScreen()
                .tabItem { Label("商品", systemImage: "shippingbox") }

            OrdersScreen()
                .tabItem { Label("订单", systemImage: "list.bullet.rectangle") }
        }
        .tint(C.green)
    }
}
