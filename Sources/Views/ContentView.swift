import SwiftUI

enum MainTab: String {
    case home
    case fishdex
    case clips
    case friends
}

struct ContentView: View {
    @EnvironmentObject private var settings: FishCamSettings
    @EnvironmentObject private var fishDexStore: FishDexStore
    @EnvironmentObject private var clipLibrary: ClipLibraryService

    @State private var selectedTab: MainTab = .home
    @State private var showDashcam: Bool = false
    @State private var showRegisterCatch: Bool = false
    @State private var preselectedSpecies: FishSpecies? = nil
    @State private var showSettings: Bool = false

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: 0) {
            Group {
                switch selectedTab {
                case .home:
                    HomeView(
                        onOpenDashcam: { showDashcam = true },
                        onOpenRegisterCatch: {
                            preselectedSpecies = nil
                            showRegisterCatch = true
                        },
                        onOpenSettings: { showSettings = true },
                        onSelectTab: { selectedTab = $0 }
                    )
                case .fishdex:
                    FishDexView(
                        onOpenRegisterCatch: { species in
                            preselectedSpecies = species
                            showRegisterCatch = true
                        }
                    )
                case .clips:
                    ClipsView(onOpenDashcam: { showDashcam = true })
                case .friends:
                    FriendsView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            minimalTabBar
        }
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .fullScreenCover(isPresented: $showDashcam) {
            DashcamView(
                settings: settings,
                onClipSaved: {
                    fishDexStore.recordDashcamClipSaved()
                    clipLibrary.refresh(albumName: settings.albumName)
                },
                onClose: {
                    showDashcam = false
                    clipLibrary.refresh(albumName: settings.albumName)
                }
            )
            .preferredColorScheme(.dark)
        }
        .sheet(isPresented: $showRegisterCatch) {
            RegisterCatchView(preselectedSpecies: preselectedSpecies)
        }
        .sheet(isPresented: $showSettings) {
            SettingsView(
                settings: settings,
                isOfflineSpeechSupported: true,
                isUltraWideAvailable: true,
                onApplyChanges: {
                    clipLibrary.refresh(albumName: settings.albumName)
                }
            )
        }
        .onAppear {
            clipLibrary.refresh(albumName: settings.albumName)
        }
    }

    private var minimalTabBar: some View {
        VStack(spacing: 0) {
            Divider()
            HStack(spacing: 0) {
                tabButton(tab: .home, title: "Inicio", icon: "house", activeIcon: "house.fill")
                tabButton(tab: .fishdex, title: "FishDex", icon: "book.closed", activeIcon: "book.closed.fill")

                // Clean flush camera button (no floating neon bubble)
                Button {
                    FeedbackService.lightTap()
                    showDashcam = true
                } label: {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(colorScheme == .dark ? Color.white : Color.black)
                            .frame(width: 46, height: 34)
                        Image(systemName: "video.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(colorScheme == .dark ? .black : .white)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Modo Pesca")

                tabButton(tab: .clips, title: "Clips", icon: "film", activeIcon: "film.fill")
                tabButton(tab: .friends, title: "Amigos", icon: "person.2", activeIcon: "person.2.fill")
            }
            .padding(.horizontal, 6)
            .padding(.top, 4)
            .padding(.bottom, 6)
            .background(Color(.systemBackground).ignoresSafeArea(edges: .bottom))
        }
    }

    private func tabButton(tab: MainTab, title: String, icon: String, activeIcon: String) -> some View {
        let isSelected = (selectedTab == tab)
        return Button {
            FeedbackService.lightTap()
            selectedTab = tab
        } label: {
            VStack(spacing: 3) {
                Image(systemName: isSelected ? activeIcon : icon)
                    .font(.system(size: 18, weight: isSelected ? .semibold : .regular))
                Text(title)
                    .font(.system(size: 10, weight: isSelected ? .semibold : .regular))
            }
            .foregroundColor(isSelected ? .primary : .secondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 5)
        }
        .buttonStyle(.plain)
    }
}
