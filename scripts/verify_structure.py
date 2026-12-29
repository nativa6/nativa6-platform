#!/usr/bin/env python3
"""Read-only repository structure checks for Nativa6."""

from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

REQUIRED_PATHS = (
    "apps/mobile/lib",
    "apps/mobile/test",
    "apps/mobile/assets",
    "supabase/functions",
    "supabase/migrations",
    "docs/engineering",
    "docs/prompts",
    "scripts",
    ".github/workflows",
)

FORBIDDEN_EXACT_NAMES = {
    "key.properties",
    "upload-keystore.jks",
    "release-key.jks",
    "id_rsa",
    "id_ed25519",
}

MIGRATION_PATTERN = re.compile(r"^\\d{12}(?:\\d{2})?_[a-z0-9_]+\\.sql$")


def main() -> int:
    errors: list[str] = []
    for relative in REQUIRED_PATHS:
        if not (ROOT / relative).is_dir():
            errors.append(f"Pasta obrigatória ausente: {relative}")

    pubspec = ROOT / "apps/mobile/pubspec.yaml"
    if not pubspec.is_file():
        errors.append("apps/mobile/pubspec.yaml ausente")

    migrations_dir = ROOT / "supabase/migrations"
    if migrations_dir.is_dir():
        seen_versions: dict[str, str] = {}
        for migration in sorted(migrations_dir.glob("*.sql")):
            match = MIGRATION_PATTERN.fullmatch(migration.name)
            if not match:
                errors.append(
                    f"Nome de migration fora do padrão YYYYMMDDHHMMSS_descricao.sql: {migration}"
                )
                continue
            version = migration.name[:14]
            previous = seen_versions.get(version)
            if previous:
                errors.append(
                    f"Versão de migration duplicada {version}: {previous} e {migration.name}"
                )
            seen_versions[version] = migration.name

    for path in ROOT.rglob("*"):
        if not path.is_file():
            continue
        if any(part in {".git", ".dart_tool", "build", ".idea"} for part in path.parts):
            continue
        if path.name in FORBIDDEN_EXACT_NAMES:
            errors.append(f"Arquivo local de assinatura/chave não deve ser versionado: {path.relative_to(ROOT)}")
        if path.suffix.lower() in {".pem", ".p12", ".pfx", ".keystore"}:
            errors.append(f"Possível material privado versionado: {path.relative_to(ROOT)}")

    if errors:
        print("FALHA — verificação estrutural:")
        for error in errors:
            print(f"- {error}")
        return 1

    print("OK — estrutura mínima, migrations e nomes de arquivos verificados.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
