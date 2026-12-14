import SwiftUI

/// Shown until the first page is ready. The logo sits exactly where iOS's own
/// launch screen has it (see Info.plist), so the change from one to the other
/// doesn't show. That screen can't show text, so the name fades in here.
struct SplashView: View {
    @State private var showsName = false
    @State private var showsProgress = false

    var body: some View {
        ZStack {
            Color.launchBackground.ignoresSafeArea()
            Image(.launchLogo)
                .overlay(alignment: .top) {
                    VStack(spacing: 24) {
                        Text(appName)
                            .font(.title.bold())
                            .opacity(showsName ? 1 : 0)
                        ProgressView()
                            .opacity(showsProgress ? 1 : 0)
                    }
                    .multilineTextAlignment(.center)
                    .frame(width: 280)
                    .fixedSize(horizontal: false, vertical: true)
                    .offset(y: 112)  // just below the 96-point logo
                }
        }
        .task {
            withAnimation(.easeIn(duration: 0.2)) { showsName = true }
            // On a slow connection, show that the app is still working.
            try? await Task.sleep(for: .seconds(2))
            withAnimation { showsProgress = true }
        }
    }
}

#Preview {
    SplashView()
}
