import SwiftUI

@main
struct SleepbudsApp: App {
    @StateObject private var bluetooth = SleepbudsBluetooth()
    var body: some Scene {
        WindowGroup { ContentView().environmentObject(bluetooth) }
    }
}
