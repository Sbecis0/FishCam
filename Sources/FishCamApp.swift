import SwiftUI

@main
struct FishCamApp: App {
    @StateObject private var settings = FishCamSettings()
    @StateObject private var fishDexStore = FishDexStore()
    @StateObject private var clipLibrary = ClipLibraryService()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(settings)
                .environmentObject(fishDexStore)
                .environmentObject(clipLibrary)
                .preferredColorScheme(settings.theme.colorScheme)
        }
    }
}
