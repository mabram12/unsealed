import SwiftUI

@main
struct UnsealedApp: App {
    @StateObject private var store = CapsuleStore()
    @StateObject private var premium = PremiumManager()
    @StateObject private var location = LocationService()

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environmentObject(store)
                .environmentObject(premium)
                .environmentObject(location)
                .preferredColorScheme(.dark)
                .tint(Theme.glow)
        }
    }
}
