import SwiftUI

struct PaywallView: View {
    var reason: String?
    @Environment(PurchaseManager.self) private var purchases
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    VStack(spacing: 10) {
                        Text("🔥").font(.system(size: 72))
                        HStack(spacing: 8) {
                            Text("Streakly").font(.system(size: 34, weight: .black, design: .rounded))
                            ProBadge().scaleEffect(1.4)
                        }
                        if let reason {
                            Text(reason).multilineTextAlignment(.center).foregroundStyle(.secondary)
                        }
                    }
                    .padding(.top, 24)

                    VStack(alignment: .leading, spacing: 16) {
                        ForEach(PremiumFeature.allCases) { f in
                            HStack(alignment: .top, spacing: 14) {
                                Image(systemName: f.symbol)
                                    .font(.title3)
                                    .foregroundStyle(.orange)
                                    .frame(width: 30)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(f.title).font(.headline)
                                    Text(f.detail).font(.subheadline).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))

                    if purchases.isPro {
                        Label("You have Streakly Pro. Thank you!", systemImage: "checkmark.seal.fill")
                            .font(.headline)
                            .foregroundStyle(.green)
                    } else {
                        Button {
                            Task {
                                await purchases.purchase()
                                if purchases.isPro { dismiss() }
                            }
                        } label: {
                            VStack(spacing: 2) {
                                Text("Unlock Pro for \(purchases.priceLabel)").font(.headline)
                                Text("One-time purchase. No subscription.").font(.caption)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.orange)
                        .disabled(purchases.isWorking)

                        Button("Restore purchase") { Task { await purchases.restore() } }
                            .font(.subheadline)
                            .disabled(purchases.isWorking)
                    }
                }
                .padding()
            }
            .overlay { if purchases.isWorking { ProgressView().controlSize(.large) } }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
            }
            .alert("Streakly Pro", isPresented: Binding(
                get: { purchases.errorMessage != nil },
                set: { if !$0 { purchases.errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(purchases.errorMessage ?? "")
            }
        }
        .presentationDragIndicator(.visible)
    }
}
