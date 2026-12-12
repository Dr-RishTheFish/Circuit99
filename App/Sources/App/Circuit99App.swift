import SwiftUI
import Circuit99Engine

@main
struct Circuit99App: App {
    var body: some Scene {
        WindowGroup {
            Text("CIRCUIT 99")
                .foregroundStyle(Color(red: 0.945, green: 0.890, blue: 0.765))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(red: 0.094, green: 0.090, blue: 0.063))
        }
    }
}
