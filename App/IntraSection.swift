import AuthenticationServices
import IntraAPI
import SwiftUI
import WidgetKit

struct IntraSection: View {
    @Environment(\.webAuthenticationSession) private var webAuthenticationSession
    @Environment(\.scenePhase) private var scenePhase
    @State private var state = IntraSync.saved
    @State private var loggedIn = KeychainStore().loadToken() != nil
    @State private var hasCredentials = KeychainStore().loadCredentials() != nil
    @State private var uid = ""
    @State private var secret = ""
    @State private var busy = false
    @State private var message: String?

    var body: some View {
        CardSection("Intra") {
            if loggedIn, !state.needsLogin { dataCards } else { loginCard }
            if let text = message ?? state.message {
                Label(text, systemImage: "exclamationmark.triangle").font(.callout).foregroundStyle(.orange)
            }
        }
        .task(id: scenePhase) {
            if scenePhase == .active { await refresh(ifOlderThan: 5 * 60) }
        }
    }

    @ViewBuilder private var dataCards: some View {
        if let snapshot = state.snapshot { IntraCards(snapshot: snapshot, now: .now) }
        HStack {
            Button(busy ? "Updating…" : "Update now") { Task { await refresh() } }
                .buttonStyle(PillButtonStyle(isPrimary: true))
                .disabled(busy)
            logOutButton
        }
    }

    private var logOutButton: some View {
        Button("Log out", role: .destructive) {
            IntraSync.logOut()
            state = IntraState()
            loggedIn = false
            hasCredentials = false
            message = nil
            WidgetCenter.shared.reloadAllTimelines()
        }
        .buttonStyle(PillButtonStyle())
    }

    private var loginCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            TextField("UID", text: $uid).autocorrectionDisabled()
            SecureField("Secret", text: $secret)
            HStack {
                Button(busy ? "Logging in…" : "Log in to the intra") { Task { await logIn() } }
                    .buttonStyle(PillButtonStyle(isPrimary: true))
                    .disabled(busy || uid.isEmpty || secret.isEmpty)
                // An expired session or a canceled login leaves the UID and the secret in the Keychain.
                if hasCredentials { logOutButton.disabled(busy) }
            }
            CardNote(
                "The UID and the secret are on the page of your application on the intra. They are kept only in the Keychain of this device."
            )
        }
        .textFieldStyle(.roundedBorder)
        .settingsCard()
    }

    private func logIn() async {
        busy = true
        message = nil
        defer { busy = false }
        do {
            let store = KeychainStore()
            try store.save(
                Credentials(
                    uid: uid.trimmingCharacters(in: .whitespacesAndNewlines),
                    secret: secret.trimmingCharacters(in: .whitespacesAndNewlines)))
            hasCredentials = true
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

/// The same cards as the large widget, with room for more.
struct IntraCards: View {
    let snapshot: IntraSnapshot
    let now: Date

    var body: some View {
        HStack(spacing: 10) {
            WeekCard(snapshot: snapshot, now: now)
            VStack(alignment: .leading, spacing: 6) {
                Figure(label: String(localized: "Level"), value: snapshot.levelText)
                Figure(label: String(localized: "Ev. points"), value: snapshot.correctionPoints.map(String.init) ?? "–")
            }
            .card(fillsHeight: true)
            .frame(width: 110)
        }
        .frame(minHeight: 92)
        .fixedSize(horizontal: false, vertical: true)
        IntraLists(snapshot: snapshot, now: now, upcoming: 6, finished: 5, font: .callout)
        VStack(spacing: 8) {
            SettingRow("Account") { Text(snapshot.login ?? "–") }
            SettingRow("Project") {
                Text(
                    snapshot.projects.isEmpty ? String(localized: "None") : snapshot.projects.map(\.name).joined(separator: ", "))
            }
            SettingRow("Updated") { Text(snapshot.fetchedAt.agendaText) }
            DisclosureGroup("API dates") {
                VStack(spacing: 8) {
                    SettingRow("begin_at") { Text(snapshot.cursusBeginAt?.agendaText ?? "–") }
                    SettingRow("blackholed_at") { Text(snapshot.blackholedAt.map(Campus.format.dateAndTime) ?? "–") }
                }
                .padding(.top, 8)
            }
        }
        .monospacedDigit()
        .settingsCard()
    }
}
