# Fluxo obrigatório de mudanças

## Fase 0 — Preparação
1. Confirmar branch e commit-base.
2. Ler README, arquitetura, integrações e padrões aplicáveis.
3. Mapear os arquivos e dependências envolvidos.
4. Verificar estado do banco, migrations, RPCs, RLS, Storage e Edge Functions quando aplicável.
5. Identificar assets, dimensões, versões e consumidores.
6. Verificar documentação oficial atual para APIs externas e breaking changes.
7. Registrar objetivo, escopo, fora de escopo, riscos e critérios de aceite.

**Não editar enquanto o mapa e o plano estiverem incompletos.**

## Fase 1 — Projeto
1. Dividir a entrega em camadas: interface, domínio, dados, backend, testes e documentação.
2. Definir contratos e compatibilidade antes de codificar.
3. Definir estratégia de rollback para alterações de dados.
4. Escolher testes unitários, widget, integração e autorização.
5. Agrupar arquivos relacionados num único pacote de trabalho.

## Fase 2 — Implementação
1. Fazer alterações pequenas e coerentes.
2. Preservar APIs e comportamento fora do escopo.
3. Não introduzir dependências sem justificar e fixar versão.
4. Não executar ações externas irreversíveis ou pagas sem autorização.
5. Não executar migrações no Supabase remoto automaticamente.

## Fase 3 — Revisão
1. Revisar diff arquivo por arquivo.
2. Verificar imports, nomes, null-safety, estados de loading/erro/vazio e lifecycle.
3. Verificar permissões, RLS, validação no servidor e exposição de segredos.
4. Verificar responsividade, acessibilidade, dimensões e fallback de assets.
5. Executar scripts e testes.
6. Corrigir falhas e repetir o conjunto relevante.

## Fase 4 — Entrega
1. Atualizar documentação e checklist.
2. Criar um commit consolidado por solicitação quando tecnicamente possível.
3. Fazer um push final, sem amend/force push desnecessário.
4. Acompanhar todos os workflows acionados.
5. Informar SHA, resultados reais e pendências.
6. Nunca declarar “pronto” enquanto build/testes ainda estiverem em execução.

## Condições de parada
Parar antes de alterar se houver:
- Esquema real diferente do esperado.
- Migration histórica ausente ou drift não compreendido.
- Permissão insuficiente para validar.
- Necessidade de apagar dados, alterar cobrança ou executar ação externa irreversível.
- Segredo exposto ou dúvida sobre sua validade.
- Referência visual insuficiente para uma alteração que dependa de medidas exatas.
