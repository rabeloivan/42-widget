import AuthenticationServices
import IntraAPI
import SwiftUI
import WidgetKit

struct IntraSection: View {
    @Environment(\.webAuthenticationSession) private var webAuthenticationSession
    @Environment(\.scenePhase) private var scenePhase
    @State private var state = IntraSync.saved
    @State private var loggedIn = KeychainStore().loadToken() != nil
    @State private var uid = ""
    @State private var secret = ""
    @State private var busy = false
    @State private var message: String?

    var body: some View {
        Section {
            if loggedIn, !state.needsLogin { dataRows } else { loginRows }
            if let text = message ?? state.message {
                Label(text, systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
            }
        } header: {
            Text("Intra")
        } footer: {
            if !loggedIn || state.needsLogin {
                Text("The UID and the secret are on the page of your application on the intra. They are kept only in the Keychain of this device.")
            }
        }
        .task(id: scenePhase) {
            if scenePhase == .active { await refresh(ifOlderThan: 5 * 60) }
        }
    }

    @ViewBuilder private var dataRows: some View {
        if let snapshot = state.snapshot {
            LabeledContent("Account", value: snapshot.login ?? "–")
            LabeledContent("Level", value: snapshot.levelText)
            LabeledContent("Project", value: snapshot.projects.isEmpty ? String(localized: "None") : snapshot.projects.map(\.name).joined(separator: ", "))
            LabeledContent("Evaluation points", value: snapshot.correctionPoints.map(String.init) ?? "–")
            LabeledContent("Scheduled evaluations", value: snapshot.evaluations.map { String($0.count) } ?? String(localized: "Unavailable"))
            LabeledContent("Upcoming events", value: snapshot.events.map { String($0.count) } ?? String(localized: "Unavailable"))
            DisclosureGroup("API dates") {
                LabeledContent("begin_at", value: snapshot.cursusBeginAt?.agendaText ?? "–")
                LabeledContent("blackholed_at", value: snapshot.blackholedAt.map(Campus.format.dateAndTime) ?? "–")
            }
            LabeledContent("Updated", value: snapshot.fetchedAt.agendaText)
        }
        Button(busy ? "Updating…" : "Update now") { Task { await refresh() } }.disabled(busy)
        Button("Log out", role: .destructive) {
            IntraSync.logOut()
            state = IntraState()
            loggedIn = false
            message = nil
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    @ViewBuilder private var loginRows: some View {
        TextField("UID", text: $uid).autocorrectionDisabled()
        SecureField("Secret", text: $secret)
        Button(busy ? "Logging in…" : "Log in to the intra") { Task { await logIn() } }
            .disabled(busy || uid.isEmpty || secret.isEmpty)
    }

    private func logIn() async {
        busy = true
        message = nil
        defer { busy = false }
        do {
            let store = KeychainStore()
            try store.save(Credentials(
                uid: uid.trimmingCharacters(in: .whitespacesAndNewlines),
                secret: secret.trimmingCharacters(in: .whitespacesAndNewlines)))
            let client = IntraClient(store: store)
            let oauthState = UUID().uuidString
            let callback = try await webAuthenticationSession.authenticate(
                using: client.authorizeURL(state: oauthState),
                callbackURLScheme: IntraClient.callbackScheme,
                // Does not reuse the Safari session, so the account can be chosen.
                preferredBrowserSession: .ephemeral)
            try await client.finishLogin(callback: callback, state: oauthState)
            uid = ""
            secret = ""
            loggedIn = true
            state = await IntraSync.refresh()
            WidgetCenter.shared.reloadAllTimelines()
        } catch let error as ASWebAuthenticationSessionError where error.code == .canceledLogin {
            message = String(localized: "Login canceled.")
        } catch {
            message = error.localizedDescription
        }
    }

    private func refresh(ifOlderThan age: TimeInterval = 0) async {
        guard loggedIn, !busy else { return }
        busy = true
        defer { busy = false }
        let new = await IntraSync.refresh(ifOlderThan: age)
        guard new != state else { return }
        state = new
        WidgetCenter.shared.reloadAllTimelines()
    }
}
