# Scripts do repositório

## Verificação estrutural
```bash
python3 scripts/verify_structure.py
```

Confere a estrutura mínima, nomes de migrations e ausência de arquivos locais de assinatura/segredos por nome.

## Quality gate Flutter
```bash
bash scripts/quality_gate.sh
```

Executa a verificação estrutural, `flutter analyze` e `flutter test` no app mobile. Não instala dependências, não compila release e não altera serviços remotos. Execute `flutter pub get` antes, quando necessário.
