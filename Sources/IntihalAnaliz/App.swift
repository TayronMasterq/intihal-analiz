import SwiftUI
import AppKit
import Darwin

@main enum EntryPoint {
    @MainActor static func main() {
        let arguments = Array(CommandLine.arguments.dropFirst())
        if let cli = arguments.firstIndex(of: "--cli") {
            exit(runCLI(Array(arguments.dropFirst(cli + 1))))
        }
        if arguments.contains("--help") { print(cliHelp); exit(0) }
        NSApplication.shared.appearance = NSAppearance(named: .darkAqua)
        IntihalApplication.main()
    }
}

struct IntihalApplication: App {
    var body: some Scene {
        Window("İntihal Analiz", id: "ana") {
            ContentView()
                .frame(minWidth: 980, minHeight: 640)
                .preferredColorScheme(.dark)
                .tint(Theme.blue)
                .environment(\.locale, Locale(identifier: "tr_TR"))
        }
        .defaultSize(width: 1180, height: 760)
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing: .appInfo) { }
        }
    }
}
