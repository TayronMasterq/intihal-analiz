#!/bin/bash
# İntihal Analiz — tek satırlık kurulum
#
#   curl -fsSL https://raw.githubusercontent.com/TayronMasterq/intihal-analiz/main/install.sh | bash
#
# Ne yapar: son sürümü curl ile indirir (tarayıcı olmadığı için macOS quarantine
# bayrağı konmaz, Gatekeeper uyarısı çıkmaz), /Applications'a kurar.
#
# Farklı klasöre kurmak için:  INSTALL_DIR=~/Applications bash install.sh

set -euo pipefail

REPO="TayronMasterq/intihal-analiz"
APP_NAME="IntihalAnaliz.app"
INSTALL_DIR="${INSTALL_DIR:-/Applications}"

echo "→ Son sürüm sorgulanıyor…"
ZIP_URL=$(curl -fsSL "https://api.github.com/repos/${REPO}/releases/latest" \
  | grep -o '"browser_download_url": *"[^"]*macOS[^"]*\.zip"' \
  | head -1 | sed 's/.*"\(https[^"]*\)".*/\1/')

if [[ -z "${ZIP_URL}" ]]; then
  echo "✗ Sürüm bulunamadı. İnternet bağlantısını kontrol et veya doğrudan indir:" >&2
  echo "  https://github.com/${REPO}/releases/latest" >&2
  exit 1
fi

echo "→ İndiriliyor: $(basename "${ZIP_URL}")"
TMP=$(mktemp -d)
trap 'rm -rf "${TMP}"' EXIT
curl -fsSL "${ZIP_URL}" -o "${TMP}/app.zip"

echo "→ Açılıyor…"
ditto -x -k "${TMP}/app.zip" "${TMP}/x"

if [[ ! -d "${TMP}/x/${APP_NAME}" ]]; then
  echo "✗ Zip içinde ${APP_NAME} bulunamadı." >&2
  exit 1
fi

if pgrep -x "IntihalAnaliz" >/dev/null 2>&1; then
  echo "→ Açık olan uygulama kapatılıyor…"
  osascript -e 'tell application "IntihalAnaliz" to quit' 2>/dev/null || true
  sleep 1
fi

rm -rf "${INSTALL_DIR:?}/${APP_NAME}"
mkdir -p "${INSTALL_DIR}"
cp -R "${TMP}/x/${APP_NAME}" "${INSTALL_DIR}/"

# Tarayıcıdan indirilmiş eski bir kopya varsa quarantine izini temizle
xattr -dr com.apple.quarantine "${INSTALL_DIR}/${APP_NAME}" 2>/dev/null || true

echo "✓ Kuruldu: ${INSTALL_DIR}/${APP_NAME}"
echo "  Açmak için: open \"${INSTALL_DIR}/${APP_NAME}\""
echo
echo "Terminal modu:"
echo "  \"${INSTALL_DIR}/${APP_NAME}/Contents/MacOS/IntihalAnaliz\" --help"
