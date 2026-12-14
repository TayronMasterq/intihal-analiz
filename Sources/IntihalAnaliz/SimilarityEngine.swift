import Foundation

private struct Sentence {
    let original: String
    let words: [String]
}

private let bibliographyHeading = try! NSRegularExpression(
    pattern: #"(?im)^[\t ]*(?:#{1,6}[\t ]+)?(?:(?:\d+(?:\.\d+)*[.)]?)\s+)?(?:kaynaklar|kaynak[çc]a|references|bibliyografya)[\t ]*:?[\t ]*$"#)

private func sentences(_ text: String, excludeBibliography: Bool) -> [Sentence] {
    let content: Substring
    if excludeBibliography,
       let heading = bibliographyHeading.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
       let range = Range(heading.range, in: text) {
        content = text[..<range.lowerBound]
    } else { content = text[...] }
    let locale = Locale(identifier: "tr_TR")
    let folding: [Character: Character] = ["ı":"i", "ş":"s", "ğ":"g", "ü":"u", "ö":"o", "ç":"c"]
    var result: [Sentence] = []
    var fragment = ""
    func appendFragment() {
        let original = fragment.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !original.isEmpty else { return }
        let lower = original.precomposedStringWithCanonicalMapping.lowercased(with: locale)
        let normalized = String(lower.map { folding[$0] ?? $0 })
        let words = normalized.split { !$0.isLetter && !$0.isNumber }.map(String.init)
        // Tek kelimelik artıklar ("1.", "2.") cümle sayılmaz; pasaj listesini şişirir.
        if words.count >= 2 { result.append(Sentence(original: original, words: words)) }
    }
    var previousWasDigit = false
    for character in content {
        if !character.isNewline { fragment.append(character) }
        // "1." gibi numaralandırma işaretleri cümleyi bölmez.
        let endsSentence = character.isNewline || (".!?;".contains(character) && !(character == "." && previousWasDigit))
        if endsSentence {
            appendFragment()
            fragment.removeAll(keepingCapacity: true)
        }
        previousWasDigit = character.isNumber
    }
    appendFragment()
    return result
}

/// Pasaj eşleştirmesine girecek en kısa cümle. Kısa başlık/kapak satırları
/// ("Hazırlayan", "DOĞU AKDENİZ ÜNİVERSİTESİ") intihal kanıtı değildir; skoru şişirmemeli.
private let minimumSentenceWords = 8

private func shingles(_ words: [String], length: Int) -> Set<String> {
    guard words.count >= length else { return words.isEmpty ? [] : [words.joined(separator: " ")] }
    return Set((0...(words.count - length)).map { words[$0..<($0 + length)].joined(separator: " ") })
}

private func counts(_ words: [String]) -> [String: Int] {
    var result: [String: Int] = [:]
    for word in words { result[word, default: 0] += 1 }
    return result
}

private func unitVector(_ frequencies: [String: Int], idf: [String: Double]) -> [String: Double] {
    let weighted = frequencies.mapValues(Double.init).map { (word, count) in (word, count * idf[word, default: 1]) }
    let norm = weighted.reduce(0.0) { $0 + $1.1 * $1.1 }.squareRoot()
    guard norm > 0 else { return [:] }
    return Dictionary(uniqueKeysWithValues: weighted.map { ($0.0, $0.1 / norm) })
}

private func higherMatch(_ lhs: Match, _ rhs: Match) -> Bool {
    if lhs.skor != rhs.skor { return lhs.skor > rhs.skor }
    if lhs.kaynakKelimeSayisi != rhs.kaynakKelimeSayisi { return lhs.kaynakKelimeSayisi > rhs.kaynakKelimeSayisi }
    if lhs.kaynakCumleIndex != rhs.kaynakCumleIndex { return lhs.kaynakCumleIndex < rhs.kaynakCumleIndex }
    return lhs.hedefCumleIndex < rhs.hedefCumleIndex
}

/// Saf karşılaştırma: dosya sistemi, kullanıcı arayüzü veya global ayar kullanmaz.
///
/// Skor = **kopya kapsamı**: kaynak metnin, eşiği geçen cümle eşleşmelerine giren kelime oranı.
/// Konu benzerliği (TF-IDF kosinüs) ayrı raporlanır; intihal ölçütü değildir, çünkü aynı dersi
/// ve aynı sözlüğü paylaşan iki bağımsız ödev kosinüste %60-70 çıkar.
func compare(_ source: ExtractedDocument, to target: ExtractedDocument, options: AnalysisOptions) -> Comparison {
    let allA = sentences(source.text, excludeBibliography: options.excludeBibliography)
    let allB = sentences(target.text, excludeBibliography: options.excludeBibliography)
    let a = allA.filter { $0.words.count >= minimumSentenceWords }
    let b = allB.filter { $0.words.count >= minimumSentenceWords }
    let wordsA = a.flatMap(\.words), wordsB = b.flatMap(\.words)
    let n = min(8, max(3, options.shingle))
    let sa = shingles(wordsA, length: n), sb = shingles(wordsB, length: n)
    let intersection = sa.intersection(sb).count
    let union = sa.count + sb.count - intersection
    let jaccard = union == 0 ? 0 : Double(intersection) / Double(union)
    let aCounts = a.map { counts($0.words) }, bCounts = b.map { counts($0.words) }
    var df: [String: Int] = [:]
    for entry in aCounts + bCounts {
        for word in entry.keys { df[word, default: 0] += 1 }
    }
    let corpusCount = Double(a.count + b.count)
    let idf = df.mapValues { log((1 + corpusCount) / (1 + Double($0))) + 1 }
    let docA = unitVector(counts(wordsA), idf: idf), docB = unitVector(counts(wordsB), idf: idf)
    let cosine = docA.keys.sorted().reduce(0.0) { $0 + docA[$1, default: 0] * docB[$1, default: 0] }

    // Ters dizin yalnız ortak kelimesi olan çiftleri değerlendirir.
    var inverted: [String: [(Int, Double)]] = [:]
    for (index, entry) in bCounts.enumerated() {
        for (word, weight) in unitVector(entry, idf: idf) { inverted[word, default: []].append((index, weight)) }
    }
    var matches: [Match] = []
    var context: [Match] = []
    var usedTargets = Set<Int>()
    var matchedSourceWords = 0
    for (i, entry) in aCounts.enumerated() {
        var dots: [Int: Double] = [:]
        let vector = unitVector(entry, idf: idf)
        for word in vector.keys.sorted() {
            let weight = vector[word, default: 0]
            for (j, other) in inverted[word] ?? [] { dots[j, default: 0] += weight * other }
        }
        func row(_ j: Int, _ similarity: Double) -> Match {
            Match(kaynakCumle: a[i].original, hedefCumle: j >= 0 ? b[j].original : "", skor: min(1, similarity) * 100,
                kaynakCumleIndex: i, hedefCumleIndex: j, kaynakKelimeSayisi: a[i].words.count)
        }
        var bestIndex = -1, bestScore = 0.0
        for (j, similarity) in dots.sorted(by: { $0.key < $1.key }) {
            if similarity > bestScore { bestIndex = j; bestScore = similarity }
        }
        if bestIndex >= 0 { usedTargets.insert(bestIndex) }
        context.append(row(bestIndex, bestScore))
        // Her kaynak cümle için tek (en iyi) eşleşme sayılır; aynı cümlenin birçok hedefle
        // eşleşmesi pasaj sayısını ve kapsamı şişirmemeli.
        if bestScore >= options.threshold {
            matches.append(row(bestIndex, bestScore))
            matchedSourceWords += a[i].words.count
        }
    }
    for (j, sentence) in b.enumerated() where !usedTargets.contains(j) {
        context.append(Match(kaynakCumle: "", hedefCumle: sentence.original, skor: 0,
            kaynakCumleIndex: -1, hedefCumleIndex: j, kaynakKelimeSayisi: 0))
    }
    let sourceWords = max(1, wordsA.count)
    let score = min(100, max(0, Double(matchedSourceWords) / Double(sourceWords) * 100))
    return Comparison(id: target.url, hedef: target.fileName, skor: score,
        enUzunBlok: longestBlock(wordsA, wordsB), eslesmeler: Array(matches.sorted(by: higherMatch).prefix(200)),
        baglam: context, konuBenzerligi: min(1, max(0, cosine)) * 100,
        kelimeOrtusmesi: min(1, max(0, jaccard)) * 100)
}

/// Kelime tabanlı sonek otomatı: en uzun kesintisiz ortak blok, doğrusal bellek/zaman.
private func longestBlock(_ a: [String], _ b: [String]) -> Int {
    struct State {
        var length = 0
        var link = -1
        var edges: [String: Int] = [:]
    }
    var states = [State()]
    var last = 0
    for word in a {
        let current = states.count
        states.append(State(length: states[last].length + 1))
        var p = last
        while p >= 0 && states[p].edges[word] == nil {
            states[p].edges[word] = current
            p = states[p].link
        }
        if p < 0 { states[current].link = 0 }
        else if let q = states[p].edges[word] {
            if states[p].length + 1 == states[q].length { states[current].link = q }
            else {
                let clone = states.count
                var copy = states[q]
                copy.length = states[p].length + 1
                states.append(copy)
                while p >= 0 && states[p].edges[word] == q {
                    states[p].edges[word] = clone
                    p = states[p].link
                }
                states[q].link = clone
                states[current].link = clone
            }
        }
        last = current
    }
    var state = 0, length = 0, best = 0
    for word in b {
        while state != 0 && states[state].edges[word] == nil {
            state = states[state].link
            length = states[state].length
        }
        if let next = states[state].edges[word] {
            state = next
            length += 1
            best = max(best, length)
        } else { length = 0 }
    }
    return best
}
