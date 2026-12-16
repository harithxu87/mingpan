import MingPanCore
import SwiftUI

@main
struct MingPanApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup("明盘") {
            ContentView()
                .environmentObject(model)
        }
        .defaultSize(width: 1220, height: 800)
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandMenu("清理") {
                Button("重新扫描") {
                    model.startScan()
                }
                .keyboardShortcut("r", modifiers: .command)
                .disabled(model.isBusy)

                Divider()

                Button("打开废纸篓") {
                    model.openTrash()
                }

                Button("安全说明") {
                    model.activeSheet = .safety
                }

                Button("免责声明") {
                    model.activeSheet = .disclaimer
                }
            }
        }
    }
}
