import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct ContentView: View {
    @StateObject private var pool = PoolStore()
    @AppStorage("benzerlikEsigi") private var threshold = 0.65
    @AppStorage("shingleUzunlugu") private var shingle = 5
    @AppStorage("kaynakcaHaric") private var excludeBibliography = true
    @AppStorage("yalnizEsikUstu") private var onlyAbove = true
    @LocalState private var tab = WorkspaceTab.compare
    @LocalState private var source: ExtractedDocument?
    @LocalState private var target: ExtractedDocument?
    @LocalState private var usePool = false
    @LocalState private var sourceLoading = false
    @LocalState private var targetLoading = false
    @LocalState private var busy = false
    @LocalState private var progress = 0.0
    @LocalState private var phase = ""
    @LocalState private var error: String?
    @LocalState private var report: AnalysisReport?
    @LocalState private var poolReport: AnalysisReport?
    @LocalState private var pair: URL?

    var body: some View {
        HStack(spacing: 0) {
            Sidebar(tab: $tab, selectedFiles: (source == nil ? 0 : 1) + (target == nil || usePool ? 0 : 1))
            Rectangle().fill(Theme.line).frame(width: 1)
            Group {
                switch tab {
                case .compare:
                    CompareView(source: source, target: target, usePool: $usePool, sourceLoading: sourceLoading,
                        targetLoading: targetLoading, poolReady: !pool.items.isEmpty && !pool.loading,
                        busy: busy, progress: progress, phase: phase, report: report,
                        choose: choose, receive: receive, remove: remove, invalidDrop: { error = $0 },
                        analyze: { if let source { analyze(source, inPool: usePool || target == nil) } },
                        showMatches: showMatches)
                case .pool:
                    PoolView(pool: pool, source: source, results: poolReport?.sonuclar ?? [], busy: busy,
                        progress: progress, phase: phase, scan: { analyze($0, inPool: true) }, showMatches: { id in
                            if let poolReport { report = poolReport; showMatches(id) }
                        })
                case .matches:
                    MatchesView(report: report, selection: $pair, onlyAbove: onlyAbove)
                case .settings:
                    SettingsView(threshold: $threshold, shingle: $shingle, excludeBibliography: $excludeBibliography,
                        onlyAbove: $onlyAbove, canExport: report != nil, export: export)
                }
            }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .background(Theme.base).foregroundStyle(Theme.text)
        .alert("İntihal Analiz", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("Tamam", role: .cancel) { error = nil }
        } message: { Text(error ?? "") }
    }

    private func showMatches(_ id: URL) { pair = id; tab = .matches }

    private func choose(_ isSource: Bool) {
        let panel = NSOpenPanel()
        panel.title = isSource ? "Kaynak belge seç" : "Hedef belge seç"
        panel.prompt = "Seç"
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = supportedExtensions.compactMap { UTType(filenameExtension: $0) }
        panel.begin { response in
            if response == .OK, let url = panel.url { receive(url, isSource) }
        }
    }

    private func receive(_ url: URL, _ isSource: Bool) {
        guard !busy, !(isSource ? sourceLoading : targetLoading) else { return }
        if isSource { sourceLoading = true } else { targetLoading = true }
        DispatchQueue.global(qos: .userInitiated).async {
            let result = Result { try autoreleasepool { try extractText(from: url) } }
            DispatchQueue.main.async {
                if isSource { sourceLoading = false } else { targetLoading = false }
                switch result {
                case .success(let document):
                    if isSource { source = document } else { target = document }
                case .failure(let failure): error = failure.localizedDescription
                }
            }
        }
    }

    private func remove(_ isSource: Bool) { if isSource { source = nil } else { target = nil } }

    private func analyze(_ chosen: ExtractedDocument, inPool: Bool) {
        guard !busy else { return }
        let urls = inPool ? pool.items.map(\.id).filter { documentIdentity($0) != documentIdentity(chosen.url) } : [target?.url].compactMap { $0 }
        guard !urls.isEmpty else { error = "Karşılaştırılacak başka belge yok. Havuzdan farklı bir belge ekleyin."; return }
        let options = AnalysisOptions(threshold: threshold, shingle: shingle, excludeBibliography: excludeBibliography)
        busy = true
        progress = 0
        phase = "Metin çıkarılıyor…"
        DispatchQueue.global(qos: .userInitiated).async {
            var results: [Comparison] = []
            var issues: [String] = []
            do {
                let document = try autoreleasepool { try extractText(from: chosen.url) }
                for (i, url) in urls.enumerated() {
                    let start = Double(i) / Double(urls.count)
                    let step = 1 / Double(urls.count)
                    DispatchQueue.main.async { phase = "Metin çıkarılıyor…"; progress = start }
                    do {
                        let item = try autoreleasepool { try extractText(from: url) }
                        DispatchQueue.main.async { phase = "Karşılaştırılıyor…"; progress = start + step * 0.25 }
                        let result = autoreleasepool { compare(document, to: item, options: options) }
                        results.append(result)
                    } catch { issues.append(error.localizedDescription) }
                    DispatchQueue.main.async { progress = start + step }
                }
            } catch { issues.append(error.localizedDescription) }
            let sorted = sortComparisons(results)
            let failures = issues
            DispatchQueue.main.async {
                busy = false
                if !sorted.isEmpty {
                    let completed = AnalysisReport(kaynak: chosen.fileName, ayarlar: options, sonuclar: sorted, tarih: Date())
                    report = completed
                    pair = sorted.first?.id
                    if inPool { poolReport = completed }
                }
                if !failures.isEmpty { error = failures.prefix(5).joined(separator: "\n") + (failures.count > 5 ? "\n+\(failures.count - 5) belge daha okunamadı." : "") }
            }
        }
    }

    private func export(_ json: Bool) {
        guard let report else { return }
        let panel = NSSavePanel()
        panel.title = json ? "JSON raporu kaydet" : "CSV kaydet"
        panel.prompt = "Kaydet"
        panel.nameFieldStringValue = json ? "benzerlik-raporu.json" : "benzerlik-raporu.csv"
        panel.allowedContentTypes = json ? [.json] : [.commaSeparatedText]
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            let protectedURLs = [source?.url, target?.url].compactMap { $0 } + pool.items.map(\.id) + report.sonuclar.map(\.id)
            guard !protectedURLs.map(documentIdentity).contains(documentIdentity(url)) else {
                error = "Rapor bir analiz belgesinin üzerine yazılamaz."
                return
            }
            do { try (json ? report.json() : report.csv()).write(to: url, options: .atomic) }
            catch let failure { error = "Rapor kaydedilemedi: \(failure.localizedDescription)" }
        }
    }
}
