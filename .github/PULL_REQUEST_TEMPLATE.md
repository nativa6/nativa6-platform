## Objetivo
<!-- Qual problema ou necessidade esta alteração resolve? -->

## Escopo
- [ ] Correção
- [ ] Funcionalidade
- [ ] Interface/experiência
- [ ] Banco/RLS/RPC
- [ ] Infraestrutura/CI
- [ ] Documentação

## Preservação
- [ ] Funcionalidades existentes foram preservadas.
- [ ] Não há alteração visual fora do escopo aprovado.
- [ ] Não há contratos de API/RPC quebrados sem migração coordenada.

## Segurança e dados
- [ ] Autorização validada no servidor/RLS.
- [ ] Nenhum segredo foi adicionado ao Git ou ao cliente.
- [ ] Migrações são seguras, versionadas e revisadas.
- [ ] Não há exclusão de dados sem necessidade e autorização.

## Validação
- [ ] `python3 scripts/verify_structure.py`
- [ ] `bash scripts/quality_gate.sh`
- [ ] Testes específicos da funcionalidade.
- [ ] Diff revisado; sem arquivos temporários.

## Evidências e limitações
<!-- Informe resultados reais, links de CI e o que ainda não foi validado. -->
