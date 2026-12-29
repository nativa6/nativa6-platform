# Engenharia e organização do Nativa6

Esta pasta é a fonte oficial das regras de desenvolvimento do repositório.

## Documentos
- [Padrões do repositório](REPOSITORY_STANDARDS.md): estrutura, nomes, arquitetura, segurança e organização.
- [Fluxo de mudanças](CHANGE_WORKFLOW.md): sequência obrigatória antes, durante e depois de implementar.
- [Prompt consolidado](../prompts/IMPLEMENTACAO_CONSOLIDADA.md): instrução reutilizável para planejar e executar mudanças com revisão prévia.

## Scripts
- `scripts/verify_structure.py`: verifica pastas essenciais, convenções de migrations e nomes de arquivos sensíveis.
- `scripts/quality_gate.sh`: executa a verificação estrutural, análise Dart e testes Flutter.

## Regra de precedência
Segurança e integridade de dados têm prioridade sobre velocidade. Se uma instrução de tarefa conflitar com estas regras, pare e explique o conflito antes de modificar o código.
