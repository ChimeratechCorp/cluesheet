import StoreKit
import SwiftUI

/// What Custom Game does and what it costs. Closes itself once it's bought.
struct PurchaseView: View {
    @Environment(Shop.self) private var shop
    @Environment(\.purchase) private var purchase
    @Environment(\.dismiss) private var dismiss

    @State private var isBusy = false
    @State private var notice: String?
    @State private var height: CGFloat = 560

    var body: some View {
        ScrollView {
            content.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .overlay(alignment: .topTrailing) { closeButton }
        .font(Theme.text(.body))
        .foregroundStyle(Theme.primaryText)
        .presentationBackground(Theme.background)
        // Only as tall as what's on it. It scrolls where the screen is shorter.
        .presentationDetents([.height(height)])
        // Not closed by accident while the purchase is going through.
        .interactiveDismissDisabled(isBusy)
        .task { await shop.load() }
        .onChange(of: shop.hasCustomGame) {
            if shop.hasCustomGame { dismiss() }
        }
    }

    private var content: some View {
        VStack(spacing: 22) {
            VStack(spacing: 6) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 24, weight: .medium))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 60, height: 60)
                    .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.smallRadius, style: .continuous))
                    .padding(.bottom, 8)
                    .accessibilityHidden(true)
                Text("Custom Game")
                    .font(Theme.heading(.title))
                    .accessibilityAddTraits(.isHeader)
                Text("Play any version of Clue, even one that isn't on the list.")
                    .foregroundStyle(Theme.secondaryText)
            }
            .multilineTextAlignment(.center)

            VStack(alignment: .leading, spacing: 16) {
                feature("pencil", "Type in your own cards", "Name the suspects, weapons and rooms in your box.")
                feature("doc.on.doc", "Or start from a copy", "Copy a version and change only what's different.")
                feature("tray.full", "Make as many as you like", "They're saved on your iPhone for next time.")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .cardBackground()

            VStack(spacing: 10) {
                buyButton
                Text(notice ?? standingNote)
                    .font(Theme.text(.footnote))
                    .foregroundStyle(notice == nil ? Theme.secondaryText : Theme.primaryText)
                    .multilineTextAlignment(.center)
                Button("Restore Purchase") { run { await shop.restore() } }
                    .buttonStyle(.plain)
                    .font(Theme.text(.subheadline, .semibold))
                    .foregroundStyle(Theme.accent)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                    .disabled(isBusy)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 24)
        .padding(.top, 36)
        .padding(.bottom, 14)
        .frame(maxWidth: .infinity)
    }

    private var standingNote: String {
        shop.customGame == nil && !shop.isLoading
            ? "Couldn't reach the App Store for the price."
            : "One-time purchase. No subscription."
    }

    private func feature(_ icon: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            Image(systemName: icon)
                .foregroundStyle(Theme.accent)
                .frame(width: 24)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Theme.text(.body, .semibold))
                Text(detail)
                    .font(Theme.text(.subheadline))
                    .foregroundStyle(Theme.secondaryText)
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var buyButton: some View {
        if let product = shop.customGame {
            Button { run { await buy(product) } } label: {
                label("Unlock for \(product.displayPrice)", isWaiting: isBusy)
            }
            .buttonStyle(NoirButtonStyle())
            .disabled(isBusy)
        } else {
            // No price yet, or no signal.
            Button {
                run {
                    await shop.load()
                    return shop.customGame == nil ? "Couldn't reach the App Store. Try again in a moment." : nil
                }
            } label: {
                label("Try Again", isWaiting: shop.isLoading || isBusy)
            }
            .buttonStyle(NoirButtonStyle())
            .disabled(shop.isLoading || isBusy)
        }
    }

    private func label(_ title: String, isWaiting: Bool) -> some View {
        Text(title)
            .font(Theme.heading(.headline))
            .opacity(isWaiting ? 0 : 1)
            .overlay { if isWaiting { ProgressView().tint(Theme.onAccent) } }
    }

    private var closeButton: some View {
        Button("Close", systemImage: "xmark") { dismiss() }
            .labelStyle(.iconOnly)
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .controlSize(.large)
            .foregroundStyle(Theme.primaryText)
            .padding(14)
            .disabled(isBusy)
    }

    private func buy(_ product: Product) async -> String? {
        do {
            return await shop.finish(try await purchase(product))
        } catch StoreKitError.userCancelled {
            return nil
        } catch {
            return "The purchase didn't go through, and you weren't charged. Try again in a moment."
        }
    }

    private func run(_ work: @escaping () async -> String?) {
        isBusy = true
        notice = nil
        Task {
            notice = await work()
            isBusy = false
        }
    }
}
