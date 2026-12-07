#!/bin/bash
# Instala ou atualiza o Liland com a última versão publicada no GitHub:
#   curl -fsSL https://raw.githubusercontent.com/sacis/Liland/main/scripts/install.sh | bash
#
# Confere o SHA-256 do zip com o que o GitHub publica antes de instalar. Baixado
# pelo curl, o app não fica em quarentena, então o macOS não mostra o aviso de
# app não verificado, nem pro Liland nem pro NowPlayingHelper.
set -euo pipefail

# Tudo dentro de main, chamada só na última linha: com "curl | bash", um
# download cortado no meio não roda pela metade.
main() {
  local repo=sacis/Liland
  local app=/Applications/Liland.app

  [[ "$(uname)" == Darwin ]] || fail "o Liland é só pra macOS."
  local major
  major=$(sw_vers -productVersion | cut -d. -f1)
  ((major >= 14)) || fail "o Liland precisa do macOS 14 (Sonoma) ou mais novo."

  tmp=$(mktemp -d)
  trap 'rm -rf "$tmp"' EXIT

  echo "→ procurando a última versão…"
  curl -fsSL "https://api.github.com/repos/$repo/releases/latest" -o "$tmp/release.json" \
    || fail "não deu pra falar com o GitHub. confira a internet e tente de novo."

  # O macOS não vem com jq; o JavaScript do osascript lê o JSON.
  local tag url digest
  read -r tag url digest <<<"$(osascript -l JavaScript -e '
    function run(argv) {
      const release = JSON.parse(argv[0]);
      const zip = (release.assets || []).find(asset => asset.name === "Liland.zip");
      return zip ? [release.tag_name, zip.browser_download_url, zip.digest || ""].join(" ") : "";
    }' "$(cat "$tmp/release.json")")"
  [[ -n "${url:-}" ]] || fail "a última versão não tem o Liland.zip."
  [[ "${digest:-}" == sha256:* ]] || fail "a versão $tag não traz o SHA-256 pra conferir. baixe pelo link do readme."

  echo "→ baixando o Liland ${tag}…"
  curl -fL --progress-bar "$url" -o "$tmp/Liland.zip" || fail "o download falhou. tente de novo."

  local actual
  actual=$(shasum -a 256 "$tmp/Liland.zip" | cut -d' ' -f1)
  [[ "sha256:$actual" == "$digest" ]] \
    || fail "o arquivo baixado não confere com o publicado no GitHub. nada foi instalado."

  ditto -x -k "$tmp/Liland.zip" "$tmp/unzipped"
  [[ -d "$tmp/unzipped/Liland.app" ]] || fail "o zip não tem o Liland.app."
  codesign --verify --deep --strict "$tmp/unzipped/Liland.app" 2>/dev/null \
    || fail "a assinatura do app não confere. nada foi instalado."

  [[ -w /Applications ]] || fail "sem permissão pra gravar na pasta aplicativos."
  pkill -x Liland 2>/dev/null || true
  for _ in {1..50}; do pgrep -x Liland >/dev/null || break; sleep 0.1; done
  rm -rf "$app"
  ditto "$tmp/unzipped/Liland.app" "$app"
  open "$app"
  echo "✓ Liland $tag instalado em $app"
}

fail() {
  echo "✗ $*" >&2
  exit 1
}

main "$@"
