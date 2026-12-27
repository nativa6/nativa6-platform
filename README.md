# Nativa6 — base inicial

Aplicativo social com perfis, publicações, mensagens e salas de áudio.

## Referência
O projeto Hayaa, de MomenMassoud (https://github.com/MomenMassoud/Hayaa), foi consultado apenas como referência funcional. Este pacote não incorpora código-fonte do Hayaa. Reutilização de código original depende de licença aplicável ou autorização expressa do autor.

## Estrutura
- `apps/mobile`: aplicativo Flutter inicial.
- `supabase/migrations`: esquema inicial do banco e políticas RLS.
- `docs`: arquitetura e próximos passos.

## Requisitos
- Flutter stable (versão atual)
- Dart incluído no Flutter
- Projeto Supabase

## Executar
1. Instale o Flutter e execute `flutter doctor`.
2. Entre em `apps/mobile`.
3. Execute `flutter pub get`.
4. Configure `SUPABASE_URL` e `SUPABASE_ANON_KEY` no comando de execução:
   `flutter run --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...`

A chave `anon` é pública por definição, mas deve estar protegida por RLS. Nunca coloque `service_role`, tokens privados ou segredos no aplicativo.

## Estado
Esta é uma fundação de desenvolvimento, não um produto pronto para produção. Áudio em tempo real, pagamentos, carteira, presentes, moderação, notificações e painel administrativo ainda precisam de implementação e testes próprios.
