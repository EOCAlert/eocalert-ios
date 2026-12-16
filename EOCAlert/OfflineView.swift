import SwiftUI

/// Shown when the site can't be reached and there's no page to show. Keeps
/// trying by itself, so it goes away when the connection, or the site, is back.
struct OfflineView: View {
    let tryAgain: () async -> Void

    var body: some View {
        ZStack {
            Color.launchBackground.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 16) {
                    Image(.launchLogo)
                    Text("Can't reach \(appName)")
                        .font(.title2.bold())
                    Text("Check your connection. This page will open by itself when the site can be reached.")
                        .foregroundStyle(.secondary)
                    Button("Try again") { Task { await tryAgain() } }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .tint(.brand)
                        .padding(.top, 8)
                }
                .multilineTextAlignment(.center)
                .padding(32)
                .frame(maxWidth: 480)
            }
            .defaultScrollAnchor(.center)
        }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(5))
                await tryAgain()
            }
        }
    }
}

#Preview {
    OfflineView {}
}
