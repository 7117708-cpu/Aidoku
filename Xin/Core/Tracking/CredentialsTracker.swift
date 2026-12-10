//
//  CredentialsTracker.swift
//  Xin
//
//  A protocol for trackers that authenticate with a username and password
//  (no OAuth app registration). The password itself is never stored: only
//  the session token returned by the tracker is kept, like OAuthTracker.

import Foundation

/// A protocol for trackers that utilize username/password authentication.
protocol CredentialsTracker: Tracker {
    /// The session token for the tracker.
    var token: String? { get set }
    /// The logged-in username, if any.
    var username: String? { get set }
    /// Whether the stored session expired and the user needs to log in again.
    var needsRelogin: Bool { get set }

    /// Log in with a username and password.
    ///
    /// - Parameters:
    ///   - username: The account username.
    ///   - password: The account password. Sent directly to the tracker and never stored.
    func login(username: String, password: String) async throws
}

extension CredentialsTracker {
    var token: String? {
        get {
            UserDefaults.standard.string(forKey: "Tracker.\(id).token")
        }
        set {
            UserDefaults.standard.set(newValue, forKey: "Tracker.\(id).token")
        }
    }

    var username: String? {
        get {
            UserDefaults.standard.string(forKey: "Tracker.\(id).username")
        }
        set {
            UserDefaults.standard.set(newValue, forKey: "Tracker.\(id).username")
        }
    }

    var needsRelogin: Bool {
        get {
            UserDefaults.standard.bool(forKey: "Tracker.\(id).needsRelogin")
        }
        set {
            UserDefaults.standard.set(newValue, forKey: "Tracker.\(id).needsRelogin")
        }
    }

    var isLoggedIn: Bool {
        token != nil
    }
}
