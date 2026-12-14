import SwiftUI
import AppKit

enum WorkspaceTab: String, CaseIterable {
    case compare = "Karşılaştır", pool = "Havuz", matches = "Eşleşmeler", settings = "Ayarlar"
    var icon: String {
        switch self {
        case .compare: return "doc.on.doc"
        case .pool: return "folder"
        case .matches: return "text.magnifyingglass"
        case .settings: return "gearshape"
        }
    }
}

struct Sidebar: View {
    @Binding var tab: WorkspaceTab
    let selectedFiles: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 11) {
                AppMark()
                VStack(alignment: .leading, spacing: 2) {
                    Text("İntihal Analiz").font(.system(size: 14, weight: .semibold))
                    Text("v1.1").font(.system(size: 12)).foregroundStyle(Theme.muted)
                }
            }.padding(.horizontal, 7).padding(.bottom, 32)
            Text("Çalışma alanı").font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.muted).padding(.horizontal, 10).padding(.bottom, 7)
            VStack(spacing: 3) {
                ForEach(WorkspaceTab.allCases, id: \.self) { item in
                    Button { tab = item } label: {
                        HStack(spacing: 10) {
                            Image(systemName: item.icon).frame(width: 16).foregroundStyle(tab == item ? Theme.link : Theme.muted)
                            Text(item.rawValue).font(.system(size: 13, weight: tab == item ? .semibold : .regular))
                            Spacer(minLength: 0)
                        }
                        .foregroundStyle(tab == item ? Theme.link : Theme.text)
                        .padding(.horizontal, 10).frame(height: 34)
                        .background(tab == item ? Theme.blue.opacity(0.18) : .clear, in: RoundedRectangle(cornerRadius: 7))
                        .contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityAddTraits(tab == item ? .isSelected : [])
                }
            }
            Spacer()
            Rectangle().fill(Theme.line).frame(height: 1)
            VStack(alignment: .leading, spacing: 5) {
                Label("Yerel analiz · ağ yok", systemImage: "lock")
                if selectedFiles > 0 { Text("\(selectedFiles) dosya seçili").padding(.leading, 24) }
            }.font(.system(size: 12)).foregroundStyle(Theme.muted).padding(.horizontal, 7).padding(.top, 14)
        }
        .padding(.horizontal, 13).padding(.top, 23).padding(.bottom, 15)
        .frame(width: 230).background(Theme.chrome)
    }
}

/// Uygulama logosu: paket ikonu (AppIcon.icns) varsa onu, yoksa aynı çizimin
/// vektörel eşdeğerini gösterir (SwiftPM'den çalıştırıldığında ikon paketi yoktur).
struct AppMark: View {
    var body: some View {
        Group {
            if let icon = NSApp.applicationIconImage, icon.size.width > 32 {
                Image(nsImage: icon).resizable().interpolation(.high)
                    .aspectRatio(contentMode: .fit).frame(width: 34, height: 34)
            } else {
                AppMarkGlyph()
            }
        }
        .frame(width: 38, height: 38)
        .accessibilityHidden(true)
    }
}

private struct AppMarkGlyph: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10).fill(Theme.chrome).overlay(
                RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.line, lineWidth: 1))
            RoundedRectangle(cornerRadius: 2.5).fill(.white.opacity(0.92))
                .frame(width: 11, height: 15).offset(x: -3.5, y: -0.5)
            Circle().strokeBorder(Theme.link, lineWidth: 2.4)
                .frame(width: 9, height: 9).offset(x: 4.5, y: 3)
            Rectangle().fill(Theme.link).frame(width: 5, height: 2.2)
                .rotationEffect(.degrees(45)).offset(x: 9, y: 7.5)
        }
        .frame(width: 34, height: 34)
    }
}
