import Foundation

public struct OgluLarpChannelOverlay: Codable, Equatable {
    public var chatId: Int64
    public var link: String
    public var title: String
    public var username: String
    public var participantsCount: Int
    public var fakeAdmins: String
    public var enabled: Bool

    public init(
        chatId: Int64,
        link: String,
        title: String,
        username: String,
        participantsCount: Int,
        fakeAdmins: String,
        enabled: Bool
    ) {
        self.chatId = chatId
        self.link = link
        self.title = title
        self.username = username
        self.participantsCount = participantsCount
        self.fakeAdmins = fakeAdmins
        self.enabled = enabled
    }
}

public struct OgluLarpSnapshot: Codable, Equatable {
    public var larpVisualMenu: Bool = true
    public var fakeFragmentUsernames: String = ""
    public var fakeUsernamesShow: Bool = true
    public var fakePhoneNumber: String = ""
    public var fakeProfileLevel: Int = 0
    public var fakeProfileHold: Bool = false
    public var fakeProfileMajor: Bool = false
    public var spendBalanceOnMarket: Bool = true
    public var fakeNftSlug: String = ""
    public var larpFakeGifts: Bool = true
    public var wearGiftSlug: String = ""
    public var hideRegularGifts: Bool = false
    public var fakePersonalChannelEnabled: Bool = false
    public var fakePersonalChannelLink: String = ""
    public var fakePersonalChannelSubscribers: Int = 0
    public var clonedUserId: Int64 = 0
    public var clonedFirstName: String = ""
    public var clonedLastName: String = ""
    public var clonedBio: String = ""
    public var localAdminChannels: [OgluLarpChannelOverlay] = []

    public init() {}
}

public final class OgluLarpSettings {
    public static let shared = OgluLarpSettings()
    public static let didChange = Notification.Name("OgluLarpSettingsDidChange")

    private let defaults = UserDefaults.standard
    private let key = "oglugram.larp.settings.v1"
    private let lock = NSLock()
    private var cache: OgluLarpSnapshot?

    private init() {}

    public var snapshot: OgluLarpSnapshot {
        lock.lock()
        defer { lock.unlock() }
        if let cache {
            return cache
        }
        let decoded = defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(OgluLarpSnapshot.self, from: $0) } ?? OgluLarpSnapshot()
        cache = decoded
        return decoded
    }

    public func update(_ transform: (inout OgluLarpSnapshot) -> Void) {
        lock.lock()
        var current = cache ?? (defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(OgluLarpSnapshot.self, from: $0) } ?? OgluLarpSnapshot())
        transform(&current)
        if let data = try? JSONEncoder().encode(current) {
            defaults.set(data, forKey: key)
        }
        cache = current
        lock.unlock()
        NotificationCenter.default.post(name: Self.didChange, object: self)
        if let active = AyuGramProfileRelay.shared.activeAccount {
            NotificationCenter.default.post(name: AyuGramProfileRelay.didChange, object: nil, userInfo: ["peerIds": [active]])
        }
    }

    public func resetAll() {
        lock.lock()
        let empty = OgluLarpSnapshot()
        defaults.removeObject(forKey: key)
        cache = empty
        lock.unlock()
        AyuGramLarpBalance.stars = nil
        AyuGramLarpBalance.tonNano = nil
        NotificationCenter.default.post(name: Self.didChange, object: self)
        if let active = AyuGramProfileRelay.shared.activeAccount {
            NotificationCenter.default.post(name: AyuGramProfileRelay.didChange, object: nil, userInfo: ["peerIds": [active]])
        }
    }

    public static func backupsDirectory() -> URL? {
        guard let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else {
            return nil
        }
        let dir = docs.appendingPathComponent("OgluGram", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true, attributes: nil)
        return dir
    }

    public func listBackups() -> [URL] {
        guard let dir = Self.backupsDirectory(),
              let items = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.contentModificationDateKey], options: [.skipsHiddenFiles]) else {
            return []
        }
        return items
            .filter { $0.pathExtension.lowercased() == "profile" }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
    }

    private struct BackupPayload: Codable {
        let stars: Int64?
        let tonNano: Int64?
        let larp: OgluLarpSnapshot
    }

    public func createBackup() -> URL? {
        guard let dir = Self.backupsDirectory() else {
            return nil
        }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let name = "oglugram-\(formatter.string(from: Date())).profile"
        let target = dir.appendingPathComponent(name)
        let payload = BackupPayload(stars: AyuGramLarpBalance.stars, tonNano: AyuGramLarpBalance.tonNano, larp: self.snapshot)
        guard let data = try? JSONEncoder().encode(payload) else {
            return nil
        }
        do {
            try data.write(to: target, options: .atomic)
            return target
        } catch {
            return nil
        }
    }

    public func restoreBackup(from url: URL) -> Bool {
        guard let data = try? Data(contentsOf: url),
              let payload = try? JSONDecoder().decode(BackupPayload.self, from: data) else {
            return false
        }
        AyuGramLarpBalance.stars = payload.stars
        AyuGramLarpBalance.tonNano = payload.tonNano
        update { $0 = payload.larp }
        return true
    }

    public static func extractNftSlugs(from text: String) -> String {
        let parts = text.components(separatedBy: CharacterSet(charactersIn: ",\n\r"))
        var slugs: [String] = []
        for raw in parts {
            var t = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if t.isEmpty { continue }
            if let range = t.range(of: "/nft/") {
                t = String(t[range.upperBound...])
            } else if t.hasPrefix("https://t.me/"), let last = t.split(separator: "/").last {
                t = String(last)
            }
            if let q = t.firstIndex(of: "?") { t = String(t[..<q]) }
            if let h = t.firstIndex(of: "#") { t = String(t[..<h]) }
            t = t.trimmingCharacters(in: .whitespacesAndNewlines)
            if !t.isEmpty {
                slugs.append(t)
            }
        }
        return slugs.joined(separator: ",")
    }
}
