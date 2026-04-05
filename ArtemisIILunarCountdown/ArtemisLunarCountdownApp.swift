import SwiftUI

@main
struct ArtemisLunarCountdownApp: App {
    @StateObject private var viewModel = MissionTimerViewModel()

    var body: some Scene {
        MenuBarExtra {
            CountdownView(viewModel: viewModel)
        } label: {
            Label(viewModel.menuBarTitle, systemImage: "moon.stars.fill")
        }
        .menuBarExtraStyle(.window)
    }
}
