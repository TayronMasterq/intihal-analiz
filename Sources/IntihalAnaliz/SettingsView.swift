import SwiftUI

struct SettingsView: View {
    @Binding var threshold: Double
    @Binding var shingle: Int
    @Binding var excludeBibliography: Bool
    @Binding var onlyAbove: Bool
    let canExport: Bool
    let export: (Bool) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            PageHeading(title: "Ayarlar", subtitle: "Analiz seçeneklerini düzenleyin ve son raporu dışa aktarın.")
            Form {
                Section("Benzerlik analizi") {
                    Slider(value: $threshold, in: 0.40...0.90, step: 0.01) {
                        Text("Benzerlik eşiği: %\(Int((threshold * 100).rounded()))")
                    }.accessibilityValue("Yüzde \(Int((threshold * 100).rounded()))")
                    Stepper("Shingle uzunluğu: \(shingle) kelime", value: $shingle, in: 3...8)
                    Toggle("Kaynakça bölümünü hariç tut", isOn: $excludeBibliography)
                    Toggle("Yalnızca eşiği geçenleri göster", isOn: $onlyAbove)
                }
                Section("Dışa Aktar") {
                    HStack {
                        Button("JSON raporu kaydet") { export(true) }
                        Button("CSV kaydet") { export(false) }
                    }.disabled(!canExport)
                    if !canExport { Notice(text: "Rapor kaydetmek için önce analiz çalıştırın.") }
                }
            }.formStyle(.grouped).scrollContentBackground(.hidden)
        }.padding(.horizontal, 30).padding(.top, 26).padding(.bottom, 22)
    }
}
