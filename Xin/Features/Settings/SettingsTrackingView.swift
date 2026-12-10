//
//  SettingsTrackingView.swift
//  Aidoku
//
//  Created by Skitty on 9/19/25.
//

import AidokuRunner
import AuthenticationServices
import SwiftUI

struct SettingsTrackingView: View {
    @State private var trackers: [Tracker]
    @State private var trackersNeedingRelogin: Set<String> = []

    @State private var komgaSources: [AidokuRunner.Source] = []
    @State private var kavitaSources: [AidokuRunner.Source] = []
    @State private var suwayomiSources: [AidokuRunner.Source] = []
    @State private var enhancedTrackingStates: [String: Bool] = [:]

    @State private var loadedData = false
    @State private var loadingTrackerId: String?
    @State private var logoutTrackerName: String?
    @State private var showLogoutAlert = false

    // username/password login sheet (for CredentialsTracker, e.g. MangaUpdates)
    @State private var credentialsTracker: (any CredentialsTracker)?
    @State private var credentialsUsername = ""
    @State private var credentialsPassword = ""
    @State private var credentialsError: String?
    @State private var credentialsLoading = false
    @State private var showingCredentialsLogin = false

    private let iconSize: CGFloat = 42
    private let iconCornerRadius: CGFloat = 42 * 0.225

    // empty view controller to support login view presentation
    private static var loginShimController = LoginShimViewController()

    init() {
        self._trackers = State(initialValue: TrackerManager.trackers.filter { !($0 is EnhancedTracker) })
    }

    var body: some View {
        List {
            Section {
                SettingView(setting: .init(
                    key: AppSettings.tracking.updateAfterReading.key,
                    title: NSLocalizedString("UPDATE_AFTER_READING"),
                    value: .toggle(.init())
                ))
            } footer: {
                Text(NSLocalizedString("UPDATE_AFTER_READING_INFO"))
            }

            Section {
                SettingView(setting: .init(
                    key: AppSettings.tracking.autoSyncFromTracker.key,
                    title: NSLocalizedString("AUTO_SYNC_HISTORY"),
                    value: .toggle(.init())
                ))
            } footer: {
                Text(NSLocalizedString("AUTO_SYNC_HISTORY_INFO"))
            }

            Section(NSLocalizedString("TRACKERS")) {
                ForEach(trackers.indices, id: \.self) { index in
                    let tracker = trackers[index]
                    let needsRelogin = trackersNeedingRelogin.contains(tracker.id)
                    Button {
                        if tracker.isLoggedIn && !needsRelogin {
                            logoutTrackerName = tracker.name
                            showLogoutAlert = true
                        } else {
                            Task {
                                await login(to: tracker)
                            }
                        }
                    } label: {
                        HStack(spacing: 12) {
                            if let icon = tracker.icon {
                                Image(uiImage: icon)
                                    .resizable()
                                    .frame(width: iconSize, height: iconSize)
                                    .clipShape(RoundedRectangle(cornerRadius: iconCornerRadius))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: iconCornerRadius)
                                            .strokeBorder(Color(UIColor.quaternarySystemFill), lineWidth: 1)
                                    )
                            }
                            Text(tracker.name)
                                .foregroundStyle(.primary)
                                .tint(.primary)

                            Spacer()

                            if loadingTrackerId == tracker.id {
                                ProgressView()
                                    .progressViewStyle(.circular)
                            } else if needsRelogin {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundStyle(.yellow)
                            } else if tracker.isLoggedIn {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(.tint)
                            }
                        }
                    }
                    .contextMenu {
                        if tracker.isLoggedIn {
                            Button {
                                Task {
                                    await login(to: tracker)
                                }
                            } label: {
                                Label(NSLocalizedString("REFRESH_LOGIN"), systemImage: "arrow.clockwise")
                            }
                        }
                    }
                }
            }

            if !komgaSources.isEmpty || !kavitaSources.isEmpty || !suwayomiSources.isEmpty {
                Section {
                    let items: [(tracker: Tracker, sources: [AidokuRunner.Source])] = [
                        (TrackerManager.komga, komgaSources),
                        (TrackerManager.kavita, kavitaSources),
                        (TrackerManager.suwayomi, suwayomiSources)
                    ]
                    ForEach(items, id: \.tracker.id) { tracker, sources in
                        if !sources.isEmpty {
                            NavigationLink(destination: enhancedTrackerPage(name: tracker.name, sources: sources)) {
                                HStack(spacing: 12) {
                                    if let icon = tracker.icon {
                                        Image(uiImage: icon)
                                            .resizable()
                                            .frame(width: iconSize, height: iconSize)
                                            .clipShape(RoundedRectangle(cornerRadius: iconCornerRadius))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: iconCornerRadius)
                                                    .strokeBorder(Color(UIColor.quaternarySystemFill), lineWidth: 1)
                                            )
                                    }
                                    Text(tracker.name)
                                        .foregroundStyle(.primary)
                                        .tint(.primary)

                                    Spacer()
                                }
                            }
                        }
                    }
                } header: {
                    Text(NSLocalizedString("ENHANCED_TRACKERS"))
                } footer: {
                    Text(NSLocalizedString("ENHANCED_TRACKERS_INFO"))
                        .padding(.bottom, 8) // fix tab bar being too close to text on ios 26
                }
            }
        }
        // TRACKING 键是共享键（备份内容勾选里也用它指“追踪数据”，
        // 改值会改坏备份页），故页标题直接写 Yomu 原文，不走该键。
        .navigationTitle("追踪器")
        .scrollBackgroundHiddenPlease()
        .background(YomuTheme.groupedBackground)
        .sheet(isPresented: $showingCredentialsLogin) {
            credentialsLoginSheet
        }
        .alert(String(format: NSLocalizedString("LOGOUT_FROM_%@"), logoutTrackerName ?? ""), isPresented: $showLogoutAlert) {
            Button(NSLocalizedString("CANCEL"), role: .cancel) {}
            Button(NSLocalizedString("LOGOUT"), role: .destructive) {
                if let name = logoutTrackerName, let tracker = trackers.first(where: { $0.name == name }) {
                    Task {
                        // Call tracker logout to clear authentication data
                        do {
                            try await tracker.logout()

                            if let index = trackers.firstIndex(where: { $0.id == tracker.id }) {
                                trackers[index] = tracker
                            }
                        } catch {
                            LogManager.logger.error("Unable to log out from \(tracker.name) tracker: \(error)")
                        }
                        NotificationCenter.default.post(name: .updateTrackers, object: nil)
                        // Remove all tracked items for this tracker
                        await CoreDataManager.shared.container.performBackgroundTask { @Sendable context in
                            CoreDataManager.shared.removeTracks(trackerId: tracker.id, context: context)
                            try? context.save()
                        }
                    }
                }
            }
        } message: {
            Text(NSLocalizedString("TRACKER_LOGOUT_INFO"))
        }
        .onReceive(NotificationCenter.default.publisher(for: .updateSourceList)) { _ in
            Task {
                await loadEnhancedTrackerSources()
            }
        }
        .task {
            guard !loadedData else { return }

            for tracker in trackers {
                if let credentialsTracker = tracker as? CredentialsTracker {
                    if credentialsTracker.needsRelogin {
                        trackersNeedingRelogin.insert(tracker.id)
                    }
                    continue
                }
                guard let oauthTracker = tracker as? OAuthTracker else { continue }
                await oauthTracker.oauthClient.loadTokens()
                let needsRelogin = await oauthTracker.oauthClient.tokens?.askedForRefresh == true
                if needsRelogin {
                    trackersNeedingRelogin.insert(tracker.id)
                }
            }

            await loadEnhancedTrackerSources()

            loadedData = true
        }
    }

    func enhancedTrackerPage(name: String, sources: [AidokuRunner.Source]) -> some View {
        List {
            Section {
                ForEach(sources) { source in
                    HStack(spacing: 12) {
                        SourceIconView(sourceId: source.key, imageUrl: source.imageUrl)

                        Text(source.name)
                            .foregroundStyle(.primary)
                            .tint(.primary)

                        Spacer()

                        Toggle(isOn: stateBinding(sourceKey: source.id)) {
                            EmptyView()
                        }
                    }
                }
            } footer: {
                Text(NSLocalizedString("ENHANCED_TRACKERS_TOGGLE_INFO"))
            }
        }
        .navigationTitle(name)
    }
}

extension SettingsTrackingView {
    func loadEnhancedTrackerSources() async {
        var komgaSources: [AidokuRunner.Source] = []
        var kavitaSources: [AidokuRunner.Source] = []
        var suwayomiSources: [AidokuRunner.Source] = []
        let allSources = await SourceManager.shared.getLoadedSources()
        for source in allSources {
            if source.key.hasPrefix(KomgaSourceRunner.sourceKeyPrefix) {
                komgaSources.append(source)
            } else if source.key.hasPrefix(KavitaSourceRunner.sourceKeyPrefix) {
                kavitaSources.append(source)
            } else if source.key.hasPrefix(SuwayomiSourceRunner.sourceKeyPrefix) {
                suwayomiSources.append(source)
            }
        }
        var enhancedTrackingStates: [String: Bool] = [:]
        for source in (komgaSources + kavitaSources + suwayomiSources) {
            let trackingDisabled = UserDefaults.standard.bool(forKey: "\(source.key).disableTracking")
            enhancedTrackingStates[source.key] = !trackingDisabled
        }
        komgaSources.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        kavitaSources.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        suwayomiSources.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        self.komgaSources = komgaSources
        self.kavitaSources = kavitaSources
        self.suwayomiSources = suwayomiSources
        self.enhancedTrackingStates = enhancedTrackingStates
    }

    func handleEnhancedTrackingStateChange(sourceKey: String, enabled: Bool) {
        UserDefaults.standard.set(!enabled, forKey: "\(sourceKey).disableTracking")
        Task {
            let tracker: EnhancedTracker
            if sourceKey.hasPrefix(KomgaSourceRunner.sourceKeyPrefix) {
                tracker = TrackerManager.komga
            } else if sourceKey.hasPrefix(KavitaSourceRunner.sourceKeyPrefix) {
                tracker = TrackerManager.kavita
            } else {
                return
            }
            if enabled {
                // enable tracking for all items in library
                let libraryManga = await CoreDataManager.shared.container.performBackgroundTask { context in
                    let manga = CoreDataManager.shared.getLibraryManga(sourceKey: sourceKey, context: context)
                    return manga.compactMap { $0.manga?.toNewManga() }
                }
                for manga in libraryManga {
                    guard tracker.canRegister(mangaId: manga.identifier) else {
                        continue
                    }
                    do {
                        let items = try await tracker.search(for: manga, includeNsfw: true)
                        guard let item = items.first else {
                            LogManager.logger.error("Unable to find track item from tracker \(tracker.id)")
                            return
                        }
                        await TrackerManager.shared.register(tracker: tracker, manga: manga, item: item)
                    } catch {
                        LogManager.logger.error("Unable to find track item from tracker \(tracker.id): \(error)")
                    }
                }
            } else {
                // remove existing linked trackers on all items
                do {
                    try await tracker.removeTrackItems(sourceKey: sourceKey)
                } catch {
                    LogManager.logger.error("Unable to remove tracker items from source: \(error)")
                }
            }
        }
    }

    func login(to tracker: Tracker) async {
        if let credentialsTracker = tracker as? CredentialsTracker {
            await MainActor.run {
                self.credentialsTracker = credentialsTracker
                credentialsUsername = credentialsTracker.username ?? ""
                credentialsPassword = ""
                credentialsError = nil
                showingCredentialsLogin = true
            }
            return
        }
        if let tracker = tracker as? OAuthTracker {
            guard let url = await tracker.getAuthenticationUrl() else { return }
            let session = ASWebAuthenticationSession(url: url, callbackURLScheme: "aidoku") { callbackURL, error in
                if let error {
                    LogManager.logger.error("Tracker authentication error: \(error.localizedDescription)")
                }
                if let callbackURL {
                    Task { @MainActor in
                        let loadingIndicator = UIActivityIndicatorView(style: .medium)
                        loadingIndicator.startAnimating()

                        loadingTrackerId = tracker.id
                        await tracker.handleAuthenticationCallback(url: callbackURL)
                        loadingTrackerId = nil

                        if let index = trackers.firstIndex(where: { $0.id == tracker.id }) {
                            trackers[index] = tracker
                        }

                        if tracker.isLoggedIn {
                            await tracker.oauthClient.loadTokens()
                            trackersNeedingRelogin.remove(tracker.id)
                        }

                        NotificationCenter.default.post(name: .updateTrackers, object: nil)
                    }
                }
            }
            session.presentationContextProvider = Self.loginShimController
            session.start()
        }
    }
}

extension SettingsTrackingView {
    func stateBinding(sourceKey: String) -> Binding<Bool> {
        Binding {
            enhancedTrackingStates[sourceKey, default: true]
        } set: {
            enhancedTrackingStates[sourceKey] = $0
            handleEnhancedTrackingStateChange(sourceKey: sourceKey, enabled: $0)
        }
    }
}

// MARK: - Username/password login (CredentialsTracker, e.g. MangaUpdates)
extension SettingsTrackingView {
    @ViewBuilder
    var credentialsLoginSheet: some View {
        PlatformNavigationStack {
            Form {
                Section {
                    TextField(NSLocalizedString("USERNAME"), text: $credentialsUsername)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField(NSLocalizedString("PASSWORD"), text: $credentialsPassword)
                } footer: {
                    Text(NSLocalizedString("MANGAUPDATES_LOGIN_TEXT"))
                }

                if let credentialsError {
                    Section {
                        Text(credentialsError)
                            .foregroundStyle(.red)
                    }
                }
            }
            .scrollBackgroundHiddenPlease()
            .background(YomuTheme.groupedBackground)
            .navigationTitle(credentialsTracker?.name ?? "")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(NSLocalizedString("CANCEL")) {
                        showingCredentialsLogin = false
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(NSLocalizedString("LOGIN")) {
                        Task {
                            await submitCredentialsLogin()
                        }
                    }
                    .disabled(
                        credentialsUsername.isEmpty || credentialsPassword.isEmpty || credentialsLoading
                    )
                }
            }
        }
    }

    func submitCredentialsLogin() async {
        guard let tracker = credentialsTracker else { return }
        credentialsLoading = true
        defer { credentialsLoading = false }
        do {
            try await tracker.login(username: credentialsUsername, password: credentialsPassword)
            showingCredentialsLogin = false
            if let index = trackers.firstIndex(where: { $0.id == tracker.id }) {
                trackers[index] = tracker
            }
            trackersNeedingRelogin.remove(tracker.id)
            NotificationCenter.default.post(name: .updateTrackers, object: nil)
        } catch {
            credentialsError = NSLocalizedString("LOGIN_FAILED_TEXT")
            LogManager.logger.error("Credentials tracker login failed (\(tracker.id)): \(error)")
        }
    }
}
