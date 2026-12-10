import Foundation
import Combine
import AppKit

/// Licence handling, start to finish.
///
/// Dodo Payments issues the key at checkout and emails it. Their three licence
/// endpoints are public — they take no API key — so nothing secret ships inside
/// this app and there is no server of ours in the loop at all.
///
/// The app talks to the network for this and nothing else.
enum Dodo {
    /// Flip to `test` while wiring up a sandbox product in the Dodo dashboard.
    enum Mode: String {
        case live = "https://live.dodopayments.com"
        case test = "https://test.dodopayments.com"
    }

    static let mode: Mode = .live

    struct Activation: Decodable {
        let id: String                 // "lki_…" — the activation instance
        let customer: Customer
        let product: Product

        struct Customer: Decodable { let email: String; let name: String? }
        struct Product: Decodable { let name: String? }
    }

    /// The shape Dodo returns on a 4xx: `{"code": "...", "message": "..."}`.
    struct APIError: Decodable, Error, LocalizedError {
        let code: String?
        let message: String?

        var errorDescription: String? {
            // Dodo's codes are not as documented — an unknown key comes back as
            // a plain "NOT_FOUND", and its stock message is a wall of API prose
            // nobody who just bought this should have to read. Match loosely and
            // say something useful instead.
            let code = (code ?? "").uppercased()
            if code.contains("LIMIT") {
                return "That key is already in use on another Mac. Deactivate it there first, or email support and I'll free it up."
            }
            if code.contains("NOT_FOUND") {
                return "No licence found with that key. Check it against the email from checkout — it's easy to miss a character."
            }
            if code.contains("INACTIVE") || code.contains("EXPIRED") || code.contains("REVOKED") {
                return "That licence is no longer active. If that's a surprise, email support."
            }
            return message ?? "Something went wrong talking to the licence server."
        }
    }

    enum Failure: Error, LocalizedError {
        case offline
        case unexpected(Int)

        var errorDescription: String? {
            switch self {
            case .offline:
                return "Couldn't reach the licence server. Check your connection and try again."
            case .unexpected(let status):
                return "The licence server returned an unexpected response (\(status))."
            }
        }
    }

    private static func post<T: Decodable>(_ path: String,
                                           body: [String: String],
                                           decode: T.Type) async throws -> T {
        var request = URLRequest(url: URL(string: mode.rawValue + path)!)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        request.timeoutInterval = 20

        let data: Data, response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw Failure.offline
        }

        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            if let apiError = try? JSONDecoder().decode(APIError.self, from: data) {
                throw apiError
            }
            throw Failure.unexpected(status)
        }
        return try JSONDecoder().decode(T.self, from: data)
    }

    private struct Validation: Decodable { let valid: Bool }
    private struct Empty: Decodable {}

    static func activate(key: String, deviceName: String) async throws -> Activation {
        try await post("/licenses/activate",
                       body: ["license_key": key, "name": deviceName],
                       decode: Activation.self)
    }

    static func validate(key: String, instanceID: String) async throws -> Bool {
        try await post("/licenses/validate",
                       body: ["license_key": key, "license_key_instance_id": instanceID],
                       decode: Validation.self).valid
    }

    static func deactivate(key: String, instanceID: String) async {
        _ = try? await post("/licenses/deactivate",
                            body: ["license_key": key, "license_key_instance_id": instanceID],
                            decode: Empty.self)
    }
}

/// The licence key is the one credential this app holds, so it lives in the
/// Keychain rather than in `UserDefaults`, where any process running as the
/// user could read it straight off disk and pass it around.
enum LicenseKeychain {
    private static let service = "com.rajatharne.stillhere.license"
    private static let account = "license-key"

    static func save(_ key: String) {
        let data = Data(key.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
        var insert = query
        insert[kSecValueData as String] = data
        insert[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(insert as CFDictionary, nil)
    }

    static func read() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func clear() {
        SecItemDelete([
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ] as CFDictionary)
    }
}

/// Owns whether this copy is licensed, and re-checks it occasionally.
@MainActor
final class LicenseManager: ObservableObject {

    /// How often to re-check with Dodo, and how long the app keeps working when
    /// those checks cannot happen. A month of grace means a bad connection, a
    /// holiday, or an outage on their side never locks anyone out of software
    /// they have paid for.
    private static let recheckInterval: TimeInterval = 7 * 24 * 3600
    private static let graceInterval: TimeInterval = 30 * 24 * 3600

    enum State: Equatable {
        case unlicensed
        case checking
        case licensed(email: String)
        /// Licensed, but we have not reached the server in a while.
        case grace(email: String, daysLeft: Int)
        case lapsed(reason: String)

        var allowsUse: Bool {
            switch self {
            case .licensed, .grace: return true
            case .unlicensed, .checking, .lapsed: return false
            }
        }
    }

    @Published private(set) var state: State = .unlicensed
    @Published private(set) var lastError: String?

    private let defaults: UserDefaults
    private var instanceID: String? {
        get { defaults.string(forKey: "licenseInstanceID") }
        set { defaults.set(newValue, forKey: "licenseInstanceID") }
    }
    private var email: String? {
        get { defaults.string(forKey: "licenseEmail") }
        set { defaults.set(newValue, forKey: "licenseEmail") }
    }
    private var lastValidated: Date? {
        get { defaults.object(forKey: "licenseLastValidated") as? Date }
        set { defaults.set(newValue, forKey: "licenseLastValidated") }
    }

    var isActive: Bool { state.allowsUse }

    static var deviceName: String {
        Host.current().localizedName ?? ProcessInfo.processInfo.hostName
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        restore()
    }

    /// Decide an initial state from what is already on disk, without blocking
    /// launch on the network.
    private func restore() {
        guard LicenseKeychain.read() != nil,
              instanceID != nil,
              let email else {
            state = .unlicensed
            return
        }

        let since = Date().timeIntervalSince(lastValidated ?? .distantPast)
        if since > Self.graceInterval {
            state = .lapsed(reason: "Still Here hasn't been able to check your licence for over a month.")
        } else if since > Self.recheckInterval {
            let daysLeft = Int((Self.graceInterval - since) / 86400)
            state = .grace(email: email, daysLeft: max(0, daysLeft))
        } else {
            state = .licensed(email: email)
        }
    }

    /// Exchange a key for an activation on this Mac.
    func activate(key rawKey: String) async {
        let key = rawKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return }

        state = .checking
        lastError = nil
        do {
            let activation = try await Dodo.activate(key: key, deviceName: Self.deviceName)
            LicenseKeychain.save(key)
            instanceID = activation.id
            email = activation.customer.email
            lastValidated = Date()
            state = .licensed(email: activation.customer.email)
        } catch {
            lastError = error.localizedDescription
            restore()
        }
    }

    /// Quietly re-check in the background. Never downgrades the user for being
    /// offline — only an explicit `valid: false` from Dodo does that.
    func refreshIfDue() async {
        guard let key = LicenseKeychain.read(), let instance = instanceID else { return }
        guard Date().timeIntervalSince(lastValidated ?? .distantPast) > Self.recheckInterval
        else { return }

        do {
            if try await Dodo.validate(key: key, instanceID: instance) {
                lastValidated = Date()
                restore()
            } else {
                state = .lapsed(reason: "This licence is no longer valid for this Mac.")
            }
        } catch {
            // Offline or server trouble: stay on whatever the grace window says.
            restore()
        }
    }

    /// Frees the activation so the same key can be used on another Mac.
    func deactivate() async {
        if let key = LicenseKeychain.read(), let instance = instanceID {
            await Dodo.deactivate(key: key, instanceID: instance)
        }
        LicenseKeychain.clear()
        instanceID = nil
        email = nil
        lastValidated = nil
        lastError = nil
        state = .unlicensed
    }
}
