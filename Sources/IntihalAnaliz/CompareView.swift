import SwiftUI
import UniformTypeIdentifiers

struct CompareView: View {
    let source: ExtractedDocument?
    let target: ExtractedDocument?
    @Binding var usePool: Bool
    let sourceLoading: Bool
    let targetLoading: Bool
    let poolReady: Bool
    let busy: Bool
    let progress: Double
    let phase: String
    let report: AnalysisReport?
    let choose: (Bool) -> Void
    let receive: (URL, Bool) -> Void
    let remove: (Bool) -> Void
    let invalidDrop: (String) -> Void
    let analyze: () -> Void
    let showMatches: (URL) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    PageHeading(title: "Belge karşılaştırma", subtitle: "İki belge arasındaki benzerliği bu Mac’te inceleyin.")
                    Spacer()
                    Picker("Karşılaştırma türü", selection: $usePool) {
                        Text("Belge – Belge").tag(false)
                        Text("Belge – Havuz").tag(true)
                    }.pickerStyle(.segmented).labelsHidden().fixedSize().disabled(busy)
                }.padding(.bottom, 23)
                HStack(alignment: .top, spacing: 14) {
                    slot(title: "Kaynak Belge", document: source, isSource: true, loading: sourceLoading)
                    if usePool {
                        VStack(alignment: .leading, spacing: 7) {
                            Text("Hedef Havuz").font(.system(size: 13, weight: .semibold))
                            Label(poolReady ? "Havuz belgeleri karşılaştırmaya hazır" : "Havuz sekmesinden bir klasör seçin", systemImage: "folder")
                                .font(.system(size: 13)).foregroundStyle(Theme.muted)
                                .frame(maxWidth: .infinity).frame(height: 94).card(Theme.empty)
                        }.frame(maxWidth: .infinity)
                    } else { slot(title: "Hedef Belge", document: target, isSource: false, loading: targetLoading) }
                }
                HStack(spacing: 12) {
                    if busy { AnalysisProgress(value: progress, phase: phase) }
                    else if target == nil || usePool { Notice(text: "Yalnızca kaynak belge, havuzdaki tüm belgelerle karşılaştırılır") }
                    else { Text("Belgeler cihazınızdan ayrılmaz.").font(.system(size: 12)).foregroundStyle(Theme.muted) }
                    Spacer(minLength: 0)
                    Button(action: analyze) { Label("Analiz Et", systemImage: "viewfinder") }
                        .buttonStyle(PrimaryButton())
                        .disabled(busy || sourceLoading || targetLoading || source == nil || ((target == nil || usePool) && !poolReady))
                }.padding(.top, 12).padding(.bottom, 20)
                if let report, let first = report.sonuclar.first {
                    ResultSummary(result: first, total: report.sonuclar.count, source: report.kaynak)
                    MatchPreview(result: first, action: { showMatches(first.id) }).padding(.top, 20)
                } else {
                    VStack(alignment: .leading, spacing: 9) {
                        Text("Son analiz sonucu").font(.system(size: 15, weight: .semibold))
                        Notice(text: "Henüz analiz yok. İki belge seçin veya bir belgeyi havuzla karşılaştırın.", icon: "doc.text.magnifyingglass")
                    }.padding(15).frame(maxWidth: .infinity, alignment: .leading).card()
                }
            }.padding(.horizontal, 30).padding(.top, 26).padding(.bottom, 22)
        }
    }

    private func slot(title: String, document: ExtractedDocument?, isSource: Bool, loading: Bool) -> some View {
        DocumentSlot(title: title, document: document, loading: loading, disabled: busy,
            choose: { choose(isSource) }, receive: { receive($0, isSource) }, remove: { remove(isSource) }, invalidDrop: invalidDrop)
    }
}

private struct DocumentSlot: View {
    let title: String
    let document: ExtractedDocument?
    let loading: Bool
    let disabled: Bool
    let choose: () -> Void
    let receive: (URL) -> Void
    let remove: () -> Void
    let invalidDrop: (String) -> Void
    @LocalState private var targeted = false

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title).font(.system(size: 13, weight: .semibold))
            HStack(spacing: 4) {
                Button(action: choose) {
                    HStack(spacing: 12) {
                        if loading { ProgressView().controlSize(.small).frame(width: 39, height: 39) }
                        else {
                            Image(systemName: document == nil ? "tray.and.arrow.down" : "doc.text")
                                .font(.system(size: 20)).foregroundStyle(document == nil ? Theme.link : Theme.muted)
                                .frame(width: 39, height: 39)
                                .background(document == nil ? .clear : Theme.icon, in: RoundedRectangle(cornerRadius: 9))
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            Text(loading ? "Metin çıkarılıyor…" : document?.fileName ?? "Dosyayı buraya bırakın veya tıklayın")
                                .font(.system(size: 13, weight: .semibold)).lineLimit(1).truncationMode(.middle)
                            if let document, !loading {
                                Text("\(document.url.pathExtension.uppercased()) · \(trNumber(document.pageCount)) sayfa · \(trNumber(document.wordCount)) kelime")
                                    .font(.system(size: 12)).foregroundStyle(Theme.muted).lineLimit(1)
                            } else if !loading {
                                Text("PDF, DOCX, DOC, TXT, MD veya RTF").font(.system(size: 12)).foregroundStyle(Theme.muted)
                            }
                        }
                    }.frame(maxWidth: .infinity, minHeight: 92, alignment: document == nil ? .center : .leading)
                        .contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityLabel("\(title) seç").help(document?.fileName ?? "\(title) seç")
                if document != nil && !loading {
                    Button(action: remove) { Image(systemName: "xmark").padding(8).contentShape(Rectangle()) }
                        .buttonStyle(.plain).foregroundStyle(Theme.muted).help("Belgeyi kaldır").accessibilityLabel("\(title) kaldır")
                }
            }
            .padding(.horizontal, 15).frame(maxWidth: .infinity).frame(height: 94)
            .background(document == nil ? Theme.empty : Theme.populated, in: RoundedRectangle(cornerRadius: 11))
            .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(targeted ? Theme.blue : document == nil ? Theme.dash : Theme.line,
                style: StrokeStyle(lineWidth: targeted || document == nil ? 1.5 : 1, dash: document == nil ? [6, 4] : []))
                .allowsHitTesting(false))
            .onDrop(of: [.fileURL], isTargeted: $targeted) { providers in
                guard !loading, !disabled, let provider = providers.first else { return false }
                _ = provider.loadObject(ofClass: URL.self) { url, _ in
                    DispatchQueue.main.async {
                        if let url { receive(url) } else { invalidDrop("Sürüklenen dosya okunamadı.") }
                    }
                }
                return true
            }
            .disabled(loading || disabled)
        }.frame(maxWidth: .infinity)
    }
}

struct AnalysisProgress: View {
    let value: Double
    let phase: String
    var body: some View {
        ProgressView(value: value) {
            Text("\(phase) %\(Int(value * 100))").font(.system(size: 12)).foregroundStyle(Theme.muted)
        }.frame(width: 210)
    }
}

private struct ResultSummary: View {
    let result: Comparison
    let total: Int
    let source: String

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Son analiz sonucu").font(.system(size: 15, weight: .semibold))
                Spacer()
                Label("\(source) ↔ \(result.hedef)", systemImage: "clock")
                    .lineLimit(1).truncationMode(.middle).font(.system(size: 11)).foregroundStyle(Theme.muted)
            }.padding(.horizontal, 15).padding(.top, 12)
            HStack(spacing: 14) {
                Text("\(trScore(result.skor))%").font(.system(size: 56, weight: .bold)).tracking(-1.6).monospacedDigit()
                    .foregroundStyle(Theme.risk(result.skor))
                Label(result.risk, systemImage: result.skor >= 25 ? "exclamationmark.triangle" : "checkmark.circle")
                    .font(.system(size: 11, weight: .bold)).foregroundStyle(Theme.risk(result.skor))
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(Theme.risk(result.skor).opacity(0.13), in: RoundedRectangle(cornerRadius: 6))
                Spacer(minLength: 8)
                Text("Kopya kapsamı · eşiği geçen cümlelerin kaynak kelimelere oranı")
                    .font(.system(size: 10)).foregroundStyle(Theme.muted).lineLimit(1)
            }.padding(.horizontal, 15).padding(.bottom, 8)
            Rectangle().fill(Theme.line).frame(height: 1)
            HStack(spacing: 0) {
                metric("Eşleşen pasaj", value: trNumber(result.eslesenPasaj))
                Rectangle().fill(Theme.line).frame(width: 1, height: 52)
                metric("En uzun ortak blok", value: "\(trNumber(result.enUzunBlok)) kelime")
                Rectangle().fill(Theme.line).frame(width: 1, height: 52)
                metric("Konu benzerliği", value: "%\(trScore(result.konuBenzerligi))")
            }.background(Theme.metric)
        }.card()
    }

    private func metric(_ title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 11)).foregroundStyle(Theme.muted)
            Text(value).font(.system(size: 17, weight: .semibold)).monospacedDigit()
        }.padding(.horizontal, 15).frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct MatchPreview: View {
    let result: Comparison
    let action: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text("Eşleşen pasajlar").font(.system(size: 15, weight: .semibold))
                Spacer()
                if !result.eslesmeler.isEmpty {
                    Button("Tümünü gör (\(result.eslesenPasaj))", action: action)
                        .buttonStyle(.link).font(.system(size: 12))
                }
            }
            if result.eslesmeler.isEmpty {
                Notice(text: "Analiz eşiğini geçen pasaj bulunamadı.").padding(13).frame(maxWidth: .infinity, alignment: .leading).card()
            } else {
                VStack(spacing: 0) {
                    row(first: "Kaynak cümle", second: "Hedef cümle") { Text("Benzerlik") }
                        .font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.muted).frame(height: 31).background(Theme.tableHead)
                    ForEach(Array(result.eslesmeler.prefix(8).enumerated()), id: \.element.id) { index, match in
                        Rectangle().fill(Theme.line).frame(height: 1)
                        row(first: match.kaynakCumle, second: match.hedefCumle) { ScoreBadge(score: match.skor) }
                            .font(.system(size: 12)).frame(height: 36).background(index.isMultiple(of: 2) ? Theme.base : Theme.zebra)
                    }
                }.card(Theme.base, radius: 10)
            }
        }
    }

    private func row<Badge: View>(first: String, second: String, @ViewBuilder badge: () -> Badge) -> some View {
        HStack(spacing: 12) {
            Text(first).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading).help(first)
            Text(second).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading).help(second)
            badge().frame(width: 84, alignment: .trailing)
        }.padding(.horizontal, 13)
    }
}
