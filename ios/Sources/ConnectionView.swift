import AuthenticationServices
import SwiftUI

struct ConnectionView: View {
  @Environment(BrowserStore.self) private var store
  @Environment(\.webAuthenticationSession) private var login

  var body: some View {
    ViewThatFits(in: .vertical) {
      signIn
      ScrollView { signIn.frame(maxWidth: .infinity) }
    }
  }

  private var signIn: some View {
    VStack(spacing: 24) {
      Image(decorative: "Bonsai")
        .resizable()
        .frame(width: 84, height: 84)
        .clipShape(.rect(cornerRadius: 19, style: .continuous))
      Text("Bonsai").font(.largeTitle.bold())
      Text("Browse schedules and recent runs from your Mac.")
        .foregroundStyle(.secondary)
      if let message = store.message {
        Text(message).font(.callout)
      }
      if store.loading {
        ProgressView("Connecting…")
      } else {
        Button(store.local ? "Retry local connection" : "Sign in with Cloudflare", action: connect)
          .buttonStyle(.borderedProminent)
          .controlSize(.large)
      }
    }
    .multilineTextAlignment(.center)
    .padding(32)
  }

  private func connect() {
    Task { await store.load(login: login) }
  }
}
