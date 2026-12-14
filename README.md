# İntihal Analiz

macOS için **tamamen çevrimdışı** belge benzerliği (intihal) analiz uygulaması. SwiftUI arayüzü ve aynı ikilinin terminal modu (`--cli`) birlikte gelir. Hiçbir veri dışarı gitmez: ağ isteği yok, hesap yok, telemetri yok.

> İnternet intihali (metnin web'de olup olmadığı) değil, **belge–belge** ve **belge–havuz** benzerliği ölçer.

## İndirme (hazır uygulama)

### Uyarısız kurulum — tek satır (önerilen)

Terminali aç, şunu çalıştır:

```bash
curl -fsSL https://raw.githubusercontent.com/TayronMasterq/intihal-analiz/main/install.sh | bash
```

Son sürümü indirir, `/Applications`'a kurar ve çalıştırma komutunu yazar. Tarayıcı kullanılmadığı
için macOS "geliştirici doğrulanamadı" uyarısı **çıkmaz**. Farklı klasör için:
`INSTALL_DIR=~/Applications bash install.sh`

### Zip ile kurulum (tarayıcıdan)

[Releases → son sürüm](https://github.com/TayronMasterq/intihal-analiz/releases/latest) sayfasından
`IntihalAnaliz-1.1-macOS-arm64.zip` indir, çift tıkla, `IntihalAnaliz.app`'i **Applications**
klasörüne sürükle.

Tarayıcıdan indirilen dosyalara macOS **quarantine** bayrağı koyduğu için ilk açılışta
uyarı çıkar. Geçmek için **Sistem Ayarları → Gizlilik ve Güvenlik** → aşağı in →
"İntihalAnaliz engellendi" → **Yine de Aç** (şifre/Touch ID ister). Sonraki açılışlar normaldir.

Terminali tercih edersen bayrağı tek satırla kaldırabilirsin:

```bash
xattr -dr com.apple.quarantine /Applications/IntihalAnaliz.app
```

Bu uyarının tamamen kaybolması için Apple Developer Program (99 USD/yıl) ile
**notarization** gerekir; bu proje ücretsiz dağıtımı tercih ettiği için ad-hoc imzalıdır.

Intel Mac veya kaynaktan derlemek için aşağıdaki **Derleme** bölümüne bak.

## Ekran görüntüleri

| Karşılaştırma sonucu | Eşleşen cümleler |
|---|---|
| [![Karşılaştırma sonucu](docs/ekranlar/1-karsilastir.png)](docs/ekranlar/1-karsilastir.png) | [![Eşleşmeler](docs/ekranlar/2-eslesmeler.png)](docs/ekranlar/2-eslesmeler.png) |
| Toplam skor, risk etiketi, en uzun ortak blok ve pasaj tablosu | Eşleşen cümleler kaynak/hedef olarak yan yana, benzerlik yüzdesiyle |

Örnek çıktı (test belgeleriyle): **%73,3 benzerlik · Yüksek Benzerlik · 8 eşleşen pasaj · en uzun blok 22 kelime**.

## Özellikler

- **Belge formatları:** PDF (PDFKit), DOCX (unzip + XML), TXT/MD, RTF
- **3 katmanlı motor:** 5'li kelime shingle kümesi + Jaccard (kaba eleme) → cümle bazlı TF‑IDF kosinüs (ince skor) → eşik üstü cümle çiftlerinin pasaj çıkarımı
- **Arayüz:** Karşılaştır · Havuz · Eşleşmeler · Ayarlar sekmeleri, sürükle-bırak, yan yana vurgulu eşleşme görünümü
- **Ayarlanabilir:** benzerlik eşiği (0.40–0.90), shingle uzunluğu (3–8), kaynakça hariç tutma
- **Dışa aktarma:** JSON · CSV · PDF raporu
- **Türkçe duyarlı normalize:** İ/i, ı/I, ş, ğ katlama

## Gereksinimler

- macOS 13 (Ventura) veya üzeri
- Xcode Command Line Tools (`xcode-select --install`) — Swift 5.9+

Harici bağımlılık yoktur; tüm paketler Apple tarafından sağlanan framework'lerdir.

## Derleme

```bash
git clone https://github.com/TayronMasterq/intihal-analiz.git
cd intihal-analiz

# uygulamayı derle ve .app olarak paketle
./scripts/build_app.sh
# çıktı: ../dist/IntihalAnaliz.app

# veya sadece derle
swift build -c release
```

İmza ad-hoc yapılır. Dağıtım için noter onayı (notarization) gerekiyorsa kendi
geliştirici sertifikanla `scripts/build_app.sh` içindeki `codesign` satırını değiştir.

## Kullanım (uygulama)

1. `.app` dosyasını aç
2. **Karşılaştır** sekmesinde iki belgeyi sürükle-bırak
3. **Analiz Et** → toplam benzerlik yüzdesi, risk etiketi ve pasaj listesi
4. **Eşleşmeler** sekmesinde eşleşen cümleleri yan yana gör

## Kullanım (terminal)

```bash
IntihalAnaliz --cli kaynak.pdf hedef.pdf --json rapor.json
IntihalAnaliz --cli tez.pdf --threshold 0.55 --shingle 4
IntihalAnaliz --help
```

| Seçenek | Açıklama |
|---|---|
| `--cli` | Terminal modunda çalıştır (Hermes/otomasyon için) |
| `--threshold` | Pasaj benzerlik eşiği, 0.40–0.90 (varsayılan 0.65) |
| `--shingle` | Kelime dizisi uzunluğu, 3–8 (varsayılan 5) |
| `--no-bib` | Kaynakça ayıklamasını kapat |
| `--json` | Raporu belirtilen dosyaya JSON olarak yaz |

Çıkış kodları: `0` başarılı · `2` dosya/rapor hatası · `64` kullanım hatası.
Hedef belge verilmezse kaynak dosyanın bulunduğu klasördeki diğer belgeler taranır.

## Bilinen sınırlar

- Taranmış (görüntü) PDF'lerde **OCR yok** — metin katmanı bulunmayan PDF'ler okunamaz
- Eski ikili `.doc` formatı desteklenmez (`.docx` kullan)
- Performans hedefi: 100 sayfalık PDF × 20 belgelik havuz < 30 sn

## Gizlilik

Belgeler yalnızca cihazda işlenir; hiçbir içerik yüklenmez, kaydedilmez veya paylaşılmaz. Analiz çıktıları sadece senin belirttiğin dosyaya yazılır.

## Lisans

[MIT](LICENSE) © 2026 TayronMasterq — kopyalayabilir, değiştirebilir, ticari olarak
kullanabilir ve dağıtabilirsin; tek koşul telif bildirimini korumaktır.
