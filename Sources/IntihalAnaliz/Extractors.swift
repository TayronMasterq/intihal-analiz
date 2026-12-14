import Foundation
import PDFKit
import AppKit

let supportedExtensions = ["pdf", "docx", "doc", "txt", "md", "rtf"]

struct DocumentError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

func extractText(from url: URL) throws -> ExtractedDocument {
    let failed = DocumentError(message: "“\(url.lastPathComponent)” okunamadı.")
    let text: String
    var pages: [PagePosition] = []
    do {
        switch url.pathExtension.lowercased() {
        case "pdf":
            guard let pdf = PDFDocument(url: url), !pdf.isLocked, pdf.pageCount > 0 else { throw failed }
            var fragments: [String] = []
            var offset = 0
            for index in 0..<pdf.pageCount {
                let content = pdf.page(at: index)?.string ?? ""
                pages.append(PagePosition(page: index + 1, range: NSRange(location: offset, length: content.utf16.count)))
                fragments.append(content)
                offset += content.utf16.count + 1
            }
            text = fragments.joined(separator: "\n")
        case "docx", "doc":
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
            // Mutlak yol, '-' ile başlayan adların komut seçeneği sayılmasını önler.
            process.arguments = ["-p", url.absoluteURL.path, "word/document.xml"]
            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = FileHandle.nullDevice
            try process.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            guard process.terminationStatus == 0 else {
                throw DocumentError(message: "“\(url.lastPathComponent)” bir Word XML belgesi olarak okunamadı. Eski DOC dosyalarını önce DOCX olarak kaydedin.")
            }
            let reader = WordReader()
            let parser = XMLParser(data: data)
            parser.shouldProcessNamespaces = true
            parser.shouldResolveExternalEntities = false
            parser.delegate = reader
            guard parser.parse() else { throw failed }
            text = reader.paragraphs.joined(separator: "\n")
        case "rtf":
            let data = try Data(contentsOf: url)
            text = try NSAttributedString(data: data, options: [.documentType: NSAttributedString.DocumentType.rtf], documentAttributes: nil).string
        case "txt", "md":
            let data = try Data(contentsOf: url)
            if let utf8 = String(data: data, encoding: .utf8), !utf8.contains("\0") { text = utf8 }
            else if let latin = String(data: data, encoding: .isoLatin1), !latin.contains("\0") { text = latin }
            else {
                var encoding = String.Encoding.utf8
                text = try String(contentsOf: url, usedEncoding: &encoding)
            }
        default:
            throw DocumentError(message: "Desteklenmeyen dosya: “\(url.lastPathComponent)”.")
        }
    } catch let error as DocumentError { throw error }
    catch { throw failed }
    let count = text.split { !$0.isLetter && !$0.isNumber }.count
    guard count > 0 else {
        throw DocumentError(message: "“\(url.lastPathComponent)” metin içermiyor. Taranmış PDF’ler için önce OCR uygulayın.")
    }
    if pages.isEmpty { pages = [PagePosition(page: 1, range: NSRange(location: 0, length: text.utf16.count))] }
    return ExtractedDocument(url: url, text: text, pages: pages, wordCount: count)
}

private final class WordReader: NSObject, XMLParserDelegate {
    private static let namespaces: Set<String> = ["http://schemas.openxmlformats.org/wordprocessingml/2006/main", "http://purl.oclc.org/ooxml/wordprocessingml/main"]
    var paragraphs: [String] = []
    private var stack: [String] = []
    private var reading = false

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?, attributes attributeDict: [String: String]) {
        guard let namespaceURI, Self.namespaces.contains(namespaceURI) else { return }
        if elementName == "p" { stack.append("") }
        if elementName == "t" { reading = true }
        if ["tab", "br", "cr"].contains(elementName), !stack.isEmpty {
            stack[stack.count - 1] += elementName == "tab" ? "\t" : "\n"
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if reading, !stack.isEmpty { stack[stack.count - 1] += string }
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        guard let namespaceURI, Self.namespaces.contains(namespaceURI) else { return }
        if elementName == "t" { reading = false }
        if elementName == "p", let paragraph = stack.popLast() { paragraphs.append(paragraph) }
    }
}

func documentURLs(in folder: URL) throws -> [URL] {
    try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles])
        .filter { supportedExtensions.contains($0.pathExtension.lowercased()) && (try? $0.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true }
        .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
}

func documentIdentity(_ url: URL) -> URL { url.standardizedFileURL.resolvingSymlinksInPath() }
