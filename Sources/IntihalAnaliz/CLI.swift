import Foundation

let cliHelp = """
İntihal Analiz — çevrimdışı belge karşılaştırma

Kullanım:
  IntihalAnaliz --cli <kaynak> [<hedef> ...] [--json çıktı.json]
                    [--threshold 0.65] [--shingle 5] [--no-bib]

Hedef verilmezse kaynak klasöründeki diğer desteklenen dosyalar kullanılır.
  --threshold   Pasaj benzerlik eşiği (0.40–0.90; varsayılan 0.65).
  --shingle     Kelime dizisi uzunluğu (3–8; varsayılan 5).
  --no-bib      Kaynakça ayıklamasını kapatır; kaynakçayı analize dahil eder.
  --json        Raporu belirtilen JSON dosyasına kaydeder.
  --help        Bu yardımı gösterir.

Çıkış kodları: 0 başarılı, 2 dosya veya rapor hatası, 64 kullanım hatası.
"""

private func cliError(_ message: String) {
    FileHandle.standardError.write(Data((message + "\n").utf8))
}

func runCLI(_ arguments: [String]) -> Int32 {
    if arguments.contains("--help") { print(cliHelp); return 0 }
    var index = 0, positionals: [String] = [], options = AnalysisOptions()
    var jsonPath: String?
    var literal = false
    while index < arguments.count {
        let arg = arguments[index]
        if literal { positionals.append(arg) }
        else if arg == "--" { literal = true }
        else if arg == "--no-bib" { options.excludeBibliography = false }
        else if ["--json", "--threshold", "--shingle"].contains(arg) {
            guard index + 1 < arguments.count, !arguments[index + 1].hasPrefix("--") else {
                cliError("\(arg) için değer gerekli. Kullanım: --help"); return 64
            }
            index += 1
            let value = arguments[index]
            switch arg {
            case "--threshold":
                guard let threshold = Double(value), (0.40...0.90).contains(threshold) else {
                    cliError("Eşik 0.40 ile 0.90 arasında olmalı."); return 64
                }
                options.threshold = threshold
            case "--shingle":
                guard let shingle = Int(value), (3...8).contains(shingle) else {
                    cliError("Kelime dizisi uzunluğu 3 ile 8 arasında olmalı."); return 64
                }
                options.shingle = shingle
            default: jsonPath = value
            }
        } else if arg.hasPrefix("--") {
            cliError("Bilinmeyen seçenek: \(arg). Kullanım: --help"); return 64
        } else { positionals.append(arg) }
        index += 1
    }
    guard let first = positionals.first else { cliError("Kaynak belge gerekli. Kullanım: --help"); return 64 }
    do {
        let source = try extractText(from: URL(fileURLWithPath: first))
        print("Kaynak: \(source.fileName) · \(trNumber(source.pageCount)) sayfa · \(trNumber(source.wordCount)) kelime")
        var targets = positionals.dropFirst().map { URL(fileURLWithPath: $0) }
        if targets.isEmpty {
            targets = try documentURLs(in: source.url.deletingLastPathComponent()).filter { documentIdentity($0) != documentIdentity(source.url) }
        }
        if targets.isEmpty { print("Karşılaştırılacak başka belge bulunamadı.") }
        var results: [Comparison] = []
        var failed = false
        for url in targets {
            do { results.append(compare(source, to: try extractText(from: url), options: options)) }
            catch { failed = true; cliError("Hata: \(error.localizedDescription)") }
        }
        let sorted = sortComparisons(results)
        for result in sorted {
            print("\(result.hedef) → %\(trScore(result.skor)) kopya (\(result.risk)) · \(result.eslesenPasaj) pasaj · en uzun blok: \(result.enUzunBlok) kelime")
            print("   konu benzerliği: %\(trScore(result.konuBenzerligi)) · kelime örtüşmesi: %\(trScore(result.kelimeOrtusmesi)) (intihal ölçütü değil)")
        }
        if let jsonPath {
            let url = URL(fileURLWithPath: jsonPath)
            guard !([source.url] + targets).map(documentIdentity).contains(documentIdentity(url)) else {
                cliError("JSON raporu kaynak veya hedef belgenin üzerine yazılamaz."); return 2
            }
            try AnalysisReport(kaynak: source.fileName, ayarlar: options, sonuclar: sorted, tarih: Date()).json().write(to: url, options: .atomic)
            print("JSON raporu: \(url.path)")
        }
        return failed ? 2 : 0
    } catch { cliError("Hata: \(error.localizedDescription)"); return 2 }
}
