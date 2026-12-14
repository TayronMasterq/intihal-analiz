import SwiftUI

struct MatchesView: View {
    let report: AnalysisReport?
    @Binding var selection: URL?
    let onlyAbove: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            PageHeading(title: "Eşleşmeler", subtitle: "Kaynak ve hedef belgedeki cümleleri yan yana inceleyin.")
            if let report, let first = report.sonuclar.first {
                let result = report.sonuclar.first { $0.id == selection } ?? first
                let selectedPair = Binding(get: { result.id }, set: { selection = $0 })
                Picker("Belge çifti", selection: selectedPair) {
                    ForEach(report.sonuclar) { item in Text("\(report.kaynak) ↔ \(item.hedef)").tag(item.id) }
                }.frame(maxWidth: 560, alignment: .leading)
                panes(result: result, threshold: report.ayarlar.threshold)
            } else {
                Notice(text: "Eşleşmeleri görmek için önce bir analiz çalıştırın.", icon: "text.magnifyingglass")
                    .frame(maxWidth: .infinity, minHeight: 150).card()
                Spacer()
            }
        }.padding(.horizontal, 30).padding(.top, 26).padding(.bottom, 22)
    }

    private func panes(result: Comparison, threshold: Double) -> some View {
        let rows = onlyAbove ? result.eslesmeler : result.baglam
        return VStack(spacing: 0) {
            HStack(spacing: 10) {
                columnTitle("Kaynak cümleler", symbol: "doc.text")
                Text("Skor").frame(width: 66).foregroundStyle(Theme.muted)
                columnTitle("Hedef cümleler", symbol: "doc.text")
            }.font(.system(size: 12, weight: .semibold)).padding(12).background(Theme.tableHead)
            Rectangle().fill(Theme.line).frame(height: 1)
            if rows.isEmpty {
                Notice(text: "Eşiği geçen pasaj yok. Tüm cümleleri görmek için Ayarlar’dan filtreyi kapatın.")
                    .frame(maxWidth: .infinity, maxHeight: .infinity).padding()
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(rows) { row in
                            let highlighted = row.skor >= threshold * 100
                            HStack(alignment: .top, spacing: 10) {
                                sentence(row.kaynakCumle, index: row.kaynakCumleIndex, highlighted: highlighted)
                                Group {
                                    if row.kaynakCumleIndex >= 0 && row.hedefCumleIndex >= 0 { ScoreBadge(score: row.skor) }
                                    else { Text("—").foregroundStyle(Theme.muted) }
                                }.frame(width: 66).padding(.top, 10)
                                sentence(row.hedefCumle, index: row.hedefCumleIndex, highlighted: highlighted)
                            }
                        }
                    }.padding(12)
                }.id(result.id)
            }
        }.card()
    }

    private func columnTitle(_ title: String, symbol: String) -> some View {
        Label(title, systemImage: symbol).frame(maxWidth: .infinity, alignment: .leading)
    }

    private func sentence(_ value: String, index: Int, highlighted: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if index >= 0 { Text("Cümle \(trNumber(index + 1))").foregroundStyle(Theme.muted).font(.system(size: 11)) }
            Text(value.isEmpty ? "—" : value).font(.system(size: 13)).textSelection(.enabled)
        }.padding(.horizontal, 12).padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(highlighted ? Theme.blue.opacity(0.18) : Theme.panel, in: RoundedRectangle(cornerRadius: 7))
            .overlay(alignment: .leading) {
                if highlighted { RoundedRectangle(cornerRadius: 1).fill(Theme.blue).frame(width: 2).padding(.vertical, 4) }
            }
    }
}
