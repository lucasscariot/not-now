import Foundation
import SwiftData
import SwiftUI

@main
struct NotYetApp: App {
    @StateObject private var router = AppRouter()
    private let modelContainer: ModelContainer

    init() {
        do {
            _ = try FileManager.default.url(
                for: .applicationSupportDirectory,
                in: .userDomainMask,
                appropriateFor: nil,
                create: true
            )
            #if DEBUG
            if ScreenshotDemo.isEnabled {
                modelContainer = try ScreenshotDemo.makeContainer()
                return
            }
            #endif
            modelContainer = try ModelContainer(for: PurchaseItem.self)
        } catch {
            fatalError("Failed to create SwiftData model container: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(router)
                .onAppear {
                    NotificationService.shared.notificationTapHandler = { itemID in
                        router.openAllItems(itemID: itemID)
                    }
                }
        }
        .modelContainer(modelContainer)
    }
}

private struct RootView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var router: AppRouter
    @Query(sort: \PurchaseItem.createdAt, order: .reverse) private var items: [PurchaseItem]

    @State private var isShowingNewPurchase = false
    @State private var notificationWarning: String?

    @AppStorage(AppPreferences.hasCompletedFirstCaptureKey) private var hasCompletedFirstCapture = false

    var body: some View {
        TabView(selection: $router.selectedTab) {
            HomeView(onAddItem: showNewPurchase)
                .tabItem {
                    Label("Home", systemImage: "house.fill")
                }
                .tag(AppTab.home)

            AllItemsView(onAddItem: showNewPurchase)
                .tabItem {
                    Label("All Items", systemImage: "tray.full.fill")
                }
                .tag(AppTab.allItems)
        }
        .tint(AppTheme.accent)
        .sheet(isPresented: $isShowingNewPurchase) {
            NewPurchaseView { warning in
                hasCompletedFirstCapture = true
                isShowingNewPurchase = false
                notificationWarning = warning
            }
        }
        .alert(
            "Reminder disabled",
            isPresented: Binding(
                get: { notificationWarning != nil },
                set: { if !$0 { notificationWarning = nil } }
            )
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(notificationWarning ?? "")
        }
        .onAppear(perform: updateReadiness)
        #if DEBUG
        .onAppear(perform: applyScreenshotDemoLaunchState)
        #endif
        .onChange(of: router.selectedTab) { _, _ in
            updateReadiness()
        }
    }

    private func showNewPurchase() {
        isShowingNewPurchase = true
    }

    #if DEBUG
    private func applyScreenshotDemoLaunchState() {
        guard ScreenshotDemo.isEnabled else { return }
        if ScreenshotDemo.opensDetail {
            router.openAllItems(itemID: ScreenshotDemo.headphonesID)
        } else if ScreenshotDemo.opensAllItems {
            router.selectedTab = .allItems
        }
        if ScreenshotDemo.opensNewPurchase {
            isShowingNewPurchase = true
        }
    }
    #endif

    private func updateReadiness() {
        do {
            try ReadinessService(context: modelContext).updateReadiness(for: items)
        } catch {
            assertionFailure("Failed to update purchase readiness: \(error)")
        }
    }
}
