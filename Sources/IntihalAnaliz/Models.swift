import Foundation

struct PagePosition: Sendable {
    let page: Int
    /// UTF-16 konumu ve uzunluğu; NSRange ve PDFKit ile uyumludur.
    let range: NSRange
}

struct ExtractedDocument: Sendable {
    let url: URL
    let text: String
    let pages: [PagePosition]
    let wordCount: Int
    var fileName: String { url.lastPathComponent }
    var pageCount: Int { pages.count }
    var characterCount: Int { text.count }
}

struct AnalysisOptions: Codable, Sendable {
    var threshold = 0.65
    var shingle = 5
    var excludeBibliography = true
    enum CodingKeys: String, CodingKey {
        case threshold = "esik", shingle = "shingleUzunlugu", excludeBibliography = "kaynakcaHaric"
    }
}

struct Match: Identifiable, Codable, Sendable {
    let kaynakCumle: String
    let hedefCumle: String
    let skor: Double
    let kaynakCumleIndex: Int
    let hedefCumleIndex: Int
    let kaynakKelimeSayisi: Int
    var id: String { "\(kaynakCumleIndex):\(hedefCumleIndex)" }
}

struct Comparison: Identifiable, Sendable {
    let id: URL
    let hedef: String
    /// Kopya kapsamı: kaynağın eşiği geçen cümle eşleşmelerine giren kelime oranı (%).
    let skor: Double
    let enUzunBlok: Int
    let eslesmeler: [Match]
    let baglam: [Match]
    /// TF-IDF kosinüs: konu/sözlük benzerliği. İntihal ölçütü değildir.
    let konuBenzerligi: Double
    /// Kelime dizisi (shingle) örtüşmesi. Kopya kanıtı için ikincil ölçüt.
    let kelimeOrtusmesi: Double
    var eslesenPasaj: Int { eslesmeler.count }
    var risk: String {
        switch skor {
        case 50...: return "Yüksek Benzerlik"
        case 25..<50: return "Orta Benzerlik"
        case 10..<25: return "Düşük Benzerlik"
        default: return "Özgün"
        }
    }
}

struct AnalysisReport: Sendable {
    let kaynak: String
    let ayarlar: AnalysisOptions
    let sonuclar: [Comparison]
    let tarih: Date

    func json() throws -> Data {
        struct Row: Encodable {
            let hedef: String
            let skor: Double
            let risk: String
            let eslesenPasaj: Int
            let enUzunBlok: Int
            let konuBenzerligi: Double
            let kelimeOrtusmesi: Double
            let eslesmeler: [Match]
        }
        struct Payload: Encodable {
            let kaynak: String
            let ayarlar: AnalysisOptions
            let sonuclar: [Row]
            let tarih: Date
        }
        let rows = sonuclar.map { Row(hedef: $0.hedef, skor: $0.skor, risk: $0.risk,
            eslesenPasaj: $0.eslesenPasaj, enUzunBlok: $0.enUzunBlok,
            konuBenzerligi: $0.konuBenzerligi, kelimeOrtusmesi: $0.kelimeOrtusmesi,
            eslesmeler: $0.eslesmeler) }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(Payload(kaynak: kaynak, ayarlar: ayarlar, sonuclar: rows, tarih: tarih))
    }

    func csv() -> Data {
        func quote(_ field: String) -> String {
            // Elektronik tabloların dosya adlarını formül olarak yürütmesini önle.
            let prefix = field.first.map { "=+-@\t\r\n".contains($0) } == true ? "'" : ""
            return "\"" + prefix + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        let rows = sonuclar.map { [quote(kaynak), quote($0.hedef),
            String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), $0.skor),
            quote($0.risk), String($0.eslesenPasaj), String($0.enUzunBlok),
            String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), $0.konuBenzerligi),
            String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), $0.kelimeOrtusmesi)].joined(separator: ",") }
        return Data(("\u{FEFF}" + (["Kaynak,Hedef,Skor,Risk,Eşleşen pasaj,En uzun blok,Konu benzerliği,Kelime örtüşmesi"] + rows).joined(separator: "\r\n") + "\r\n").utf8)
    }
}

func trNumber(_ value: Int) -> String {
    value.formatted(.number.locale(Locale(identifier: "tr_TR")))
}

func trScore(_ value: Double) -> String {
    value.formatted(.number.precision(.fractionLength(1)).locale(Locale(identifier: "tr_TR")))
}

func sortComparisons(_ results: [Comparison]) -> [Comparison] {
    results.sorted { $0.skor == $1.skor ? $0.id.path < $1.id.path : $0.skor > $1.skor }
}
