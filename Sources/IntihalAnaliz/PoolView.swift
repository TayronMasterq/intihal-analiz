import SwiftUI
import AppKit

struct PoolView: View {
    @ObservedObject var pool: PoolStore
    let source: ExtractedDocument?
    let results: [Comparison]
    let busy: Bool
    let progress: Double
    let phase: String
    let scan: (ExtractedDocument) -> Void
    let showMatches: (URL) -> Void
    @LocalState private var selected: URL? = nil

    private var scanSource: ExtractedDocument? {
        if let selected { return pool.items.first { $0.id == selected }?.document }
        return source
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                PageHeading(title: "Belge havuzu", subtitle: "Karşılaştırmak istediğiniz yerel dosyaları bir klasörden ekleyin.")
                Spacer()
                Button(action: chooseFolder) { Label("Klasör Seç…", systemImage: "folder") }.disabled(busy)
            }
            if let folder = pool.folder {
                Label(folder.path, systemImage: "folder.fill")
                    .foregroundStyle(Theme.muted).font(.system(size: 12)).lineLimit(1).truncationMode(.middle).help(folder.path)
            }
            if pool.loading {
                ProgressView("Havuz belgeleri okunuyor…").frame(maxWidth: .infinity, minHeight: 140).card()
            } else if let error = pool.error {
                Notice(text: error, icon: "exclamationmark.triangle").frame(maxWidth: .infinity, minHeight: 140).card()
            } else if pool.items.isEmpty {
                Notice(text: pool.folder == nil ? "Başlamak için bir klasör seçin." : "Bu klasörde havuza eklenebilecek belge bulunamadı.", icon: "folder")
                    .frame(maxWidth: .infinity, minHeight: 140).card()
            } else {
                Table(pool.items, selection: $selected) {
                    TableColumn("Belge adı") { item in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.name).lineLimit(1).truncationMode(.middle).help(item.name)
                            if let error = item.error {
                                Text("Okunamadı").font(.caption).foregroundStyle(Theme.risk(90)).help(error)
                            }
                        }
                    }
                    TableColumn("Sayfa") { item in Text(item.document.map { trNumber($0.pageCount) } ?? "—") }.width(55)
                    TableColumn("Kelime") { item in Text(item.document.map { trNumber($0.wordCount) } ?? "—") }.width(72)
                    TableColumn("İşlem") { item in
                        Button("Havuzdan çıkar") {
                            if selected == item.id { selected = nil }
                            pool.remove(item)
                        }.buttonStyle(.borderless).disabled(busy).help("Dosya silinmez; yalnızca havuz listesinden kaldırılır.")
                    }.width(108)
                }.frame(minHeight: 130, idealHeight: 225).card(Theme.panel)
            }
            HStack {
                if busy { AnalysisProgress(value: progress, phase: phase) }
                else if let scanSource { Notice(text: "Tarama kaynağı: \(scanSource.fileName)", icon: "doc.text") }
                else { Notice(text: "Bir havuz belgesi seçin veya Karşılaştır sekmesinde kaynak ekleyin.") }
                Spacer()
                Button { if let scanSource { scan(scanSource) } } label: { Label("Havuzu Tara", systemImage: "viewfinder") }
                    .buttonStyle(PrimaryButton()).disabled(busy || pool.loading || scanSource == nil || !pool.items.contains { item in
                        item.document != nil && documentIdentity(item.id) != scanSource.map { documentIdentity($0.url) }
                    })
            }
            if !results.isEmpty {
                Text("Son havuz taraması").font(.system(size: 15, weight: .semibold))
                Table(results) {
                    TableColumn("Hedef belge") { item in Text(item.hedef).lineLimit(1).truncationMode(.middle) }
                    TableColumn("Skor") { item in ScoreBadge(score: item.skor) }.width(65)
                    TableColumn("Risk") { item in Text(item.risk).foregroundStyle(Theme.risk(item.skor)) }.width(125)
                    TableColumn("Pasaj") { item in Text(trNumber(item.eslesenPasaj)) }.width(50)
                    TableColumn("İşlem") { item in Button("İncele") { showMatches(item.id) }.buttonStyle(.borderless) }.width(70)
                }.frame(minHeight: 120, idealHeight: 205).card(Theme.panel)
            }
            Spacer(minLength: 0)
        }.padding(.horizontal, 30).padding(.top, 26).padding(.bottom, 22)
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.title = "Havuz klasörü seç"
        panel.prompt = "Klasörü Seç"
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.directoryURL = pool.folder
        panel.begin { response in
            if response == .OK, let url = panel.url {
                selected = nil
                pool.load(url)
            }
        }
    }
}
