import SwiftUI

@main
struct ExampleApp: App {
    @State private var library = WidgetLibrary()

    var body: some Scene {
        WindowGroup {
            GalleryView()
                .environment(library)
                .onOpenURL { library.handle($0) }
        }
    }
}
