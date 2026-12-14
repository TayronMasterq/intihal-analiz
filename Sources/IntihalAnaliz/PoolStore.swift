import Foundation
import SwiftUI

struct PoolItem: Identifiable, Sendable {
    let id: URL
    let document: ExtractedDocument?
    let error: String?
    var name: String { id.lastPathComponent }
}

@MainActor final class PoolStore: ObservableObject {
    @Published private(set) var folder: URL?
    @Published private(set) var items: [PoolItem] = []
    @Published private(set) var loading = false
    @Published private(set) var error: String?
    private var generation = UUID()
    private let defaults = UserDefaults.standard
    private let folderKey = "havuzKlasoru"
    private let excludedKey = "havuzHaricBelgeler"

    init() {
        if let path = defaults.string(forKey: folderKey) { load(URL(fileURLWithPath: path, isDirectory: true)) }
    }

    func load(_ folder: URL) {
        let folder = documentIdentity(folder)
        self.folder = folder
        defaults.set(folder.path, forKey: folderKey)
        items = []
        error = nil
        loading = true
        generation = UUID()
        let token = generation
        let excluded = Set(defaults.stringArray(forKey: excludedKey) ?? [])
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            do {
                let documents = try documentURLs(in: folder)
                let rows = documents.filter { !excluded.contains($0.path) }.map { url in
                    autoreleasepool {
                        do { return PoolItem(id: url, document: try extractText(from: url), error: nil) }
                        catch { return PoolItem(id: url, document: nil, error: error.localizedDescription) }
                    }
                }
                DispatchQueue.main.async { [weak self] in
                    guard let self, self.generation == token else { return }
                    self.items = rows
                    self.loading = false
                }
            } catch {
                DispatchQueue.main.async { [weak self] in
                    guard let self, self.generation == token else { return }
                    self.error = "Havuz klasörü okunamadı. Başka bir klasör seçin."
                    self.loading = false
                }
            }
        }
    }

    func remove(_ item: PoolItem) {
        var excluded = Set(defaults.stringArray(forKey: excludedKey) ?? [])
        excluded.insert(item.id.path)
        defaults.set(excluded.sorted(), forKey: excludedKey)
        items.removeAll { $0.id == item.id }
    }
}
