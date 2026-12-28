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

            customTabBar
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

    private var customTabBar: some View {
        HStack(spacing: 0) {
            tabButton(tab: .home, title: "Inicio", icon: "house.fill")
            tabButton(tab: .fishdex, title: "FishDex", icon: "book.closed.fill")

            // Prominent center Dashcam launcher
            Button {
                FeedbackService.lightTap()
                showDashcam = true
            } label: {
                VStack(spacing: 3) {
                    ZStack {
                        Circle()
                            .fill(Color.teal)
                            .frame(width: 48, height: 48)
                            .shadow(color: Color.teal.opacity(0.35), radius: 6, y: 3)

                        Image(systemName: "video.fill")
                            .font(.system(size: 19, weight: .semibold))
                            .foregroundColor(.white)
                    }
                    .offset(y: -10)

                    Text("Pescar")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.teal)
                        .offset(y: -8)
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.plain)

            tabButton(tab: .clips, title: "Clips", icon: "film.stack.fill")
            tabButton(tab: .friends, title: "Amigos", icon: "person.2.fill")
        }
        .padding(.horizontal, 6)
        .padding(.top, 6)
        .padding(.bottom, 6)
        .background(
            Color(.secondarySystemGroupedBackground)
                .shadow(color: Color.black.opacity(0.08), radius: 8, y: -2)
                .ignoresSafeArea(edges: .bottom)
        )
    }

    private func tabButton(tab: MainTab, title: String, icon: String) -> some View {
        let isSelected = (selectedTab == tab)
        return Button {
            FeedbackService.lightTap()
            selectedTab = tab
        } label: {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 19, weight: isSelected ? .semibold : .regular))
                Text(title)
                    .font(.system(size: 10, weight: isSelected ? .semibold : .medium))
            }
            .foregroundColor(isSelected ? .teal : .secondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
    }
}
