# Contribuindo com o Nativa6

## Regra principal
Preserve o comportamento existente. Toda mudança deve ser incremental, pequena o suficiente para ser revisada e agrupada por objetivo. Não reescreva módulos inteiros para corrigir um defeito localizado.

## Antes de editar
1. Leia os documentos em `docs/engineering/`.
2. Inspecione os arquivos, chamadas, modelos, rotas, políticas RLS, RPCs e migrations envolvidos.
3. Confirme a origem dos dados e o comportamento atual.
4. Registre riscos, dependências, impacto em Android/Web/iOS e plano de testes.
5. Não invente tabelas, colunas, RPCs, variáveis de ambiente ou arquivos que não foram conferidos.

## Durante a implementação
- Reutilize padrões e componentes existentes.
- Mantenha UI, lógica de domínio e acesso a dados separados.
- Não coloque segredos no cliente, no Git ou em logs.
- Não altere contratos de RPC/API sem atualizar todos os consumidores e testes.
- Mudanças de banco devem ter migration versionada, revisão de RLS e teste de autorização.
- Nunca execute migrações remotas automaticamente neste fluxo.

## Antes de enviar
Execute `python3 scripts/verify_structure.py` e `bash scripts/quality_gate.sh`.
Revise o diff completo, confirme que não há arquivos temporários e atualize a documentação.
Agrupe alterações relacionadas em um único commit e faça um único push final por solicitação, quando possível.
Não declare sucesso enquanto os checks não terminarem.
