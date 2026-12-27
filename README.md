# Nativa6 — versão beta

Aplicativo Flutter beta conectado ao projeto Supabase `gxjtqltkcfmuerngucba`.

## Recursos desta versão
- Cadastro e login por e-mail e senha.
- Perfil com nome, usuário e biografia editáveis.
- Feed para criar e consultar publicações.
- Criação e entrada em salas com mensagens de texto (sem áudio ou chamadas).
- Consulta do saldo de teste em modo somente leitura.

## Ainda não implementado
Áudio ao vivo/WebRTC e chamadas ainda não foram integrados. Também não estão disponíveis fotos e armazenamento de mídia, notificações, mensagens privadas, pagamentos, recargas, presentes ou painel administrativo.

## Configuração
Na primeira abertura, informe a **publishable key** do projeto Supabase (Project Settings → API Keys). Nunca use `service_role` ou qualquer chave secreta no aplicativo.

O aplicativo usa as tabelas existentes: `profiles`, `posts`, `rooms`, `messages` e `wallets`. O saldo é exibido apenas para consulta; o aplicativo não altera carteira nem processa pagamentos.

## Gerar o APK Android
O workflow **Nativa6 beta Android build** executa automaticamente quando os arquivos do app são alterados na branch `main`. Também pode ser iniciado manualmente na aba **Actions** → **Android test build** → **Run workflow**.

Quando a execução terminar com sucesso:
1. Abra a execução mais recente do workflow.
2. Vá até **Artifacts**.
3. Baixe `nativa6-beta-android`.
4. Extraia o ZIP e instale `app-debug.apk` no Android.

Se a compilação falhar, abra a execução e consulte a etapa marcada em vermelho.

## Banco de dados
O arquivo antigo `supabase/migrations/202612270001_initial_schema.sql` não corresponde ao esquema atualmente ativo. **Não execute essa migração no projeto ativo.** O aplicativo desta versão utiliza o esquema já existente no Supabase.

Este projeto é uma versão beta de desenvolvimento; não deve ser considerado pronto para produção antes de revisão de segurança e testes completos.
