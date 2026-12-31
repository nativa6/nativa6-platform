#!/usr/bin/env bash
set -Eeuo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_DIR="$ROOT_DIR/apps/mobile"

command -v python3 >/dev/null 2>&1 || {
  echo "ERRO: python3 não está instalado." >&2
  exit 127
}
command -v flutter >/dev/null 2>&1 || {
  echo "ERRO: Flutter não está instalado ou não está no PATH." >&2
  exit 127
}

echo "== Nativa6: verificação estrutural =="
python3 "$ROOT_DIR/scripts/verify_structure.py"

echo "== Nativa6: análise Dart =="
(
  cd "$APP_DIR"
  flutter analyze --no-fatal-infos
)

echo "== Nativa6: testes Flutter =="
(
  cd "$APP_DIR"
  flutter test
)

echo "== Nativa6: quality gate aprovado =="
