import Foundation
import StoreKit
import SwiftData
import SwiftUI
import UIKit

@main
struct NotYetApp: App {
    @StateObject private var router = AppRouter()
    private let modelContainer: ModelContainer

    init() {
        ReviewPromptGate().recordLaunch()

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
    @Environment(\.requestReview) private var requestReview
    @EnvironmentObject private var router: AppRouter
    @Query(sort: \PurchaseItem.createdAt, order: .reverse) private var items: [PurchaseItem]

    @State private var isShowingNewPurchase = false
    @State private var notificationWarning: String?
    @State private var pendingReviewID: UUID?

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
        .environment(\.onNotBoughtConfirmationSeen) {
            pendingReviewID = UUID()
        }
        .task(id: pendingReviewID) {
            await askForReviewIfAllowed()
        }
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

    private func askForReviewIfAllowed() async {
        guard pendingReviewID != nil else { return }

        // Let the confirmation finish animating out so the prompt never covers it.
        do {
            try await Task.sleep(for: .milliseconds(600))
        } catch {
            return
        }
        guard !isShowingNewPurchase else { return }

        let gate = ReviewPromptGate()
        let decisionCount = (try? modelContext.fetch(FetchDescriptor<PurchaseItem>()))?
            .filter(\.status.isDecided)
            .count ?? 0
        // Read the live state: an environment scenePhase would be stale inside this task.
        guard gate.canAsk(
            decisionCount: decisionCount,
            isForeground: UIApplication.shared.applicationState == .active
        ) else { return }

        gate.recordAsk()
        requestReview()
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
