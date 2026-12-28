import SwiftUI
import UIKit

struct FriendsView: View {
    @EnvironmentObject private var settings: FishCamSettings
    @EnvironmentObject private var fishDexStore: FishDexStore

    @State private var copiedCode: Bool = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // Angler Code Card
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("TU CÓDIGO DE PESCADOR")
                                    .font(.caption.bold())
                                    .foregroundColor(.secondary)
                                Text(settings.friendCode)
                                    .font(.title2.bold().monospaced())
                                    .foregroundColor(.primary)
                            }
                            Spacer()
                            Button {
                                UIPasteboard.general.string = settings.friendCode
                                FeedbackService.lightTap()
                                copiedCode = true
                                DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                                    copiedCode = false
                                }
                            } label: {
                                Label(copiedCode ? "Copiado" : "Copiar", systemImage: copiedCode ? "checkmark" : "doc.on.doc")
                                    .font(.caption.bold())
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(Color.teal)
                                    .clipShape(Capsule())
                            }
                        }

                        Text("Comparte este código con tus amigos cuando activemos el modo online para agregaros y ver vuestras capturas y clips.")
                            .font(.footnote)
                            .foregroundColor(.secondary)
                    }
                    .padding(16)
                    .background(Color(.secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

                    // Personal Summary for Leaderboard
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("TU CLASIFICACIÓN ACTUAL")
                                .font(.caption.bold())
                                .foregroundColor(.secondary)
                            Spacer()
                            Image(systemName: "trophy.fill")
                                .font(.caption)
                                .foregroundColor(.orange)
                        }

                        HStack {
                            Text("1")
                                .font(.headline.monospacedDigit())
                                .foregroundColor(.teal)
                                .frame(width: 24, alignment: .leading)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(settings.anglerName)
                                    .font(.subheadline.weight(.semibold))
                                Text("Nivel \(fishDexStore.level) · \(fishDexStore.unlockedSpeciesIds.count) especies")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            Text("\(fishDexStore.totalXP) XP")
                                .font(.subheadline.bold().monospacedDigit())
                                .foregroundColor(.teal)
                        }
                    }
                    .padding(16)
                    .background(Color(.secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

                    // Phase 2 Social Preview Card
                    VStack(alignment: .leading, spacing: 10) {
                        Label("Próximamente: Modo Social (Fase 2)", systemImage: "person.2.wave.2.fill")
                            .font(.headline)
                            .foregroundColor(.primary)

                        featureLine(icon: "person.badge.plus", text: "Añadir amigos por código y ver su perfil y nivel.")
                        featureLine(icon: "play.rectangle.on.rectangle", text: "Feed compartido de capturas del FishDex y clips en 0,5x.")
                        featureLine(icon: "chart.bar.fill", text: "Ranking mensual de experiencia y mayor pieza por especie.")
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .padding(16)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Amigos")
        }
    }

    private func featureLine(icon: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .foregroundColor(.teal)
                .frame(width: 20)
                .padding(.top, 1)
            Text(text)
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
    }
}
