import SwiftUI
import UIKit

@main
struct KazakhDraw2App: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        WindowGroup {
            MainEditorView()
                .ignoresSafeArea(.keyboard)
        }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        supportedInterfaceOrientationsFor window: UIWindow?
    ) -> UIInterfaceOrientationMask {
        // Default classic landscape orientation like Drawing Cartoons 2 ("Рисуем мультфильмы 2")
        return .landscape
    }
}
