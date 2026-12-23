import CloudKit
import Foundation
import LevelsetCore
import UIKit
import UserNotifications

private struct SavedState: Codable {
    var shareCode = UUID().uuidString
    var scales: [Scale] = []
    var following: [String] = []
}

@MainActor
final class LevelsetStore: ObservableObject {
    @Published private(set) var scales: [Scale]
    @Published private(set) var following: [String]
    @Published private(set) var updates: [String: [Scale]] = [:]
    @Published var errorMessage: String?

    let shareCode: String
    private let database = CKContainer.default().publicCloudDatabase
    private let stateKey = "levelset.state"
    private var pendingWrites: [UUID: Task<Void, Never>] = [:]
    private var deletedOrDeleting: Set<UUID> = []

    init() {
        let state = UserDefaults.standard.data(forKey: "levelset.state")
            .flatMap { try? JSONDecoder().decode(SavedState.self, from: $0) } ?? SavedState()
        shareCode = state.shareCode
        scales = state.scales
        following = state.following
        persist()
    }

    private func persist() {
        let state = SavedState(shareCode: shareCode, scales: scales, following: following)
        if let data = try? JSONEncoder().encode(state) {
            UserDefaults.standard.set(data, forKey: stateKey)
        }
    }

    func save(_ scale: Scale) async {
        guard !deletedOrDeleting.contains(scale.id) else { return }
        if let index = scales.firstIndex(where: { $0.id == scale.id }) {
            scales[index] = scale
        } else {
            scales.append(scale)
        }
        persist()
        await enqueuePublish(scale)
    }

    private func enqueuePublish(_ scale: Scale) async {
        guard !deletedOrDeleting.contains(scale.id) else { return }
        let previous = pendingWrites[scale.id]
        let task = Task {
            await previous?.value
            await publish(scale)
        }
        pendingWrites[scale.id] = task
        await task.value
    }

    private func publish(_ scale: Scale) async {
        do {
            let id = CKRecord.ID(recordName: "scale-\(scale.id.uuidString)")
            let record: CKRecord
            do {
                record = try await database.record(for: id)
            } catch let error as CKError where error.code == .unknownItem {
                record = CKRecord(recordType: "LevelsetScale", recordID: id)
            }
            record["ownerCode"] = shareCode as CKRecordValue
            record["payload"] = String(decoding: try JSONEncoder().encode(scale), as: UTF8.self) as CKRecordValue
            _ = try await database.save(record)
        } catch {
            errorMessage = "Couldn't share your scale: \(error.localizedDescription). Your changes are saved on this device; try Sync again."
        }
    }

    func sync() async {
        for scale in scales {
            await enqueuePublish(scale)
        }
    }

    func delete(_ scale: Scale) async {
        guard deletedOrDeleting.insert(scale.id).inserted else { return }
        await pendingWrites[scale.id]?.value
        do {
            let id = CKRecord.ID(recordName: "scale-\(scale.id.uuidString)")
            do {
                _ = try await database.deleteRecord(withID: id)
            } catch let error as CKError where error.code == .unknownItem {
                // The scale was never uploaded.
            }
            scales.removeAll { $0.id == scale.id }
            pendingWrites[scale.id] = nil
            persist()
        } catch {
            deletedOrDeleting.remove(scale.id)
            errorMessage = "Couldn't delete the shared scale: \(error.localizedDescription)"
        }
    }

    func follow(_ input: String) async -> Bool {
        guard let id = UUID(uuidString: input.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            errorMessage = "Enter a valid share code."
            return false
        }
        let code = id.uuidString
        guard code != shareCode, !following.contains(code) else {
            errorMessage = "You're already following this code, or it's your own."
            return false
        }
        do {
            let granted = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
            if !granted {
                errorMessage = "Notifications are off. Enable them in Settings to receive alerts."
            }
            UIApplication.shared.registerForRemoteNotifications()
            let subscription = CKQuerySubscription(
                recordType: "LevelsetScale",
                predicate: NSPredicate(format: "ownerCode == %@", code),
                subscriptionID: "follow-\(code)",
                options: [.firesOnRecordCreation, .firesOnRecordUpdate, .firesOnRecordDeletion]
            )
            let info = CKSubscription.NotificationInfo()
            info.alertBody = "Someone you follow updated a scale."
            info.soundName = "default"
            info.shouldSendContentAvailable = true
            subscription.notificationInfo = info
            _ = try await database.save(subscription)
            following.append(code)
            persist()
            await refresh()
            return true
        } catch {
            errorMessage = "Couldn't follow this code: \(error.localizedDescription)"
            return false
        }
    }

    func unfollow(_ code: String) async {
        do {
            do {
                _ = try await database.deleteSubscription(withID: "follow-\(code)")
            } catch let error as CKError where error.code == .unknownItem {
                // The subscription has already been removed.
            }
            following.removeAll { $0 == code }
            updates[code] = nil
            persist()
        } catch {
            errorMessage = "Couldn't unfollow: \(error.localizedDescription)"
        }
    }

    func refresh() async {
        for code in following {
            do {
                let query = CKQuery(recordType: "LevelsetScale", predicate: NSPredicate(format: "ownerCode == %@", code))
                var (matches, cursor) = try await database.records(matching: query)
                var records = matches
                while let next = cursor {
                    (matches, cursor) = try await database.records(continuingMatchFrom: next)
                    records.append(contentsOf: matches)
                }
                updates[code] = try records.map { _, result in
                    let record = try result.get()
                    guard let payload = record["payload"] as? String, let data = payload.data(using: .utf8) else {
                        throw CocoaError(.coderReadCorrupt)
                    }
                    return try JSONDecoder().decode(Scale.self, from: data)
                }.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
            } catch {
                errorMessage = "Couldn't refresh followed scales: \(error.localizedDescription)"
            }
        }
    }
}
