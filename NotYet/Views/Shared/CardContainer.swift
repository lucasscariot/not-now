import SwiftUI
import UIKit

struct CardContainer<Content: View>: View {
    private let padding: CGFloat
    private let content: Content

    init(padding: CGFloat = AppSpacing.md, @ViewBuilder content: () -> Content) {
        self.padding = padding
        self.content = content()
    }

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous)
                    .fill(AppTheme.cardBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous)
                    .stroke(AppTheme.cardStroke, lineWidth: 1)
            )
    }
}

struct DecisionFeedback: Identifiable, Equatable {
    enum Kind: Equatable {
        case notBought
        case bought
    }

    let id = UUID()
    let kind: Kind
    let title: String
    let message: String

    static func notBought(item: PurchaseItem, items: [PurchaseItem]) -> DecisionFeedback {
        guard let priceMinorUnits = item.priceMinorUnits else {
            return DecisionFeedback(
                kind: .notBought,
                title: "Nice — you let this one go",
                message: "Decision logged. No spending added."
            )
        }

        let formatter = MoneyFormatter()
        let totalSavedMinorUnits = items
            .filter { $0.status == .notBought && $0.currencyCode == item.currencyCode }
            .compactMap(\.priceMinorUnits)
            .reduce(0, +)
        let itemAmount = formatter.format(minorUnits: priceMinorUnits, currencyCode: item.currencyCode)
        let totalAmount = formatter.format(minorUnits: totalSavedMinorUnits, currencyCode: item.currencyCode)

        return DecisionFeedback(
            kind: .notBought,
            title: "\(itemAmount) stayed with you",
            message: "\(totalAmount) saved in total."
        )
    }

    static func bought() -> DecisionFeedback {
        DecisionFeedback(
            kind: .bought,
            title: "Decision logged",
            message: "No judgment — you chose with a clearer head."
        )
    }
}

private struct DecisionFeedbackBanner: View {
    let feedback: DecisionFeedback
    let onDismiss: () -> Void

    private var tint: Color {
        feedback.kind == .notBought ? AppTheme.success : AppTheme.accent
    }

    private var systemName: String {
        feedback.kind == .notBought ? "checkmark.circle.fill" : "checkmark"
    }

    var body: some View {
        HStack(alignment: .top, spacing: AppSpacing.md) {
            Image(systemName: systemName)
                .font(.title3.weight(.semibold))
                .foregroundStyle(tint)

            VStack(alignment: .leading, spacing: AppSpacing.xs) {
                Text(feedback.title)
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)

                Text(feedback.message)
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: AppSpacing.xs)

            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AppTheme.secondaryText)
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss")
        }
        .padding(AppSpacing.md)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: AppRadius.button, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: AppRadius.button, style: .continuous)
                .stroke(tint.opacity(0.2), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.12), radius: 16, y: 6)
        .accessibilityElement(children: .combine)
    }
}

extension EnvironmentValues {
    /// Called once a "Not Bought" confirmation has left the screen.
    /// Defaults to doing nothing, so a view presented without it stays safe.
    @Entry var onNotBoughtConfirmationSeen: () -> Void = {}
}

private struct DecisionFeedbackOverlay: ViewModifier {
    @Binding var feedback: DecisionFeedback?
    @Environment(\.onNotBoughtConfirmationSeen) private var onNotBoughtConfirmationSeen

    func body(content: Content) -> some View {
        content.overlay(alignment: .top) {
            if let feedback {
                DecisionFeedbackBanner(feedback: feedback) {
                    withAnimation(.easeOut(duration: 0.2)) {
                        self.feedback = nil
                    }
                }
                .padding(.horizontal, AppSpacing.md)
                .padding(.top, AppSpacing.sm)
                .transition(.move(edge: .top).combined(with: .opacity))
                .zIndex(1)
            }
        }
        .onChange(of: feedback) { previous, current in
            if previous?.kind == .notBought && current == nil {
                onNotBoughtConfirmationSeen()
            }
        }
        .onDisappear {
            // Closing the item detail takes the banner away before it times out.
            if feedback?.kind == .notBought {
                onNotBoughtConfirmationSeen()
            }
        }
    }
}

extension View {
    func decisionFeedbackOverlay(_ feedback: Binding<DecisionFeedback?>) -> some View {
        modifier(DecisionFeedbackOverlay(feedback: feedback))
    }
}

@MainActor
func presentDecisionFeedback(_ feedback: DecisionFeedback, binding: Binding<DecisionFeedback?>) {
    withAnimation(.spring(response: 0.35, dampingFraction: 0.82)) {
        binding.wrappedValue = feedback
    }

    switch feedback.kind {
    case .notBought:
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    case .bought:
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    UIAccessibility.post(notification: .announcement, argument: "\(feedback.title). \(feedback.message)")

    Task { @MainActor in
        try? await Task.sleep(nanoseconds: 3_500_000_000)
        guard binding.wrappedValue?.id == feedback.id else { return }

        withAnimation(.easeOut(duration: 0.2)) {
            binding.wrappedValue = nil
        }
    }
}
