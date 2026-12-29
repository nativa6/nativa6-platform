# Prompt oficial — implementação consolidada Nativa6

Use este texto como instrução inicial para cada solicitação de engenharia:

> Trabalhe no repositório Nativa6 respeitando integralmente `CONTRIBUTING.md`, `docs/engineering/REPOSITORY_STANDARDS.md` e `docs/engineering/CHANGE_WORKFLOW.md`.
>
> **Preserve tudo que já funciona.** Não refaça o aplicativo, não remova funcionalidades e não altere a identidade visual aprovada. Faça apenas complementos e correções dentro do escopo solicitado.
>
> **Antes de editar:** confira a branch e o commit atual; leia os arquivos relevantes; rastreie todos os consumidores; inspecione contratos Supabase, tabelas, colunas, RPCs, RLS, Storage, triggers e Edge Functions quando aplicável; confira assets e dimensões; consulte documentação oficial atual para dependências externas; apresente um plano completo e critérios de aceite. Não invente estruturas nem suponha que uma função existe.
>
> **Planeje tudo junto:** agrupe mudanças relacionadas numa implementação consolidada. Liste arquivos a criar/alterar, migrations necessárias, testes, riscos, compatibilidade Android/Web/iOS e estratégia de rollback. Não comece a gerar código até concluir esse planejamento.
>
> **Implemente com padrões:** separe UI, domínio e dados; reutilize componentes; mantenha nomes e pastas padronizados; não duplique código; não exponha segredos; valide autorização no servidor; não confie no cliente para saldo, pagamentos, permissões ou propriedade.
>
> **Banco de dados:** nunca altere migrations já aplicadas; crie migration nova apenas depois de conferir o esquema real e o histórico. Não execute migrações remotas, deploy, cobranças, exclusões em massa ou ações irreversíveis sem autorização específica.
>
> **Antes do envio:** revise o diff completo; rode `python3 scripts/verify_structure.py` e `bash scripts/quality_gate.sh`; execute testes específicos; corrija todas as falhas introduzidas; atualize documentação. Se algum teste não puder ser executado, informe exatamente qual e por quê.
>
> **Entrega:** quando possível, faça um único commit consolidado e um único push final por solicitação. Acompanhe o GitHub Actions até terminar. Informe o SHA, checks aprovados/reprovados, artefatos realmente gerados e pendências. Nunca prometa compilação sem erro antes de comprová-la.
