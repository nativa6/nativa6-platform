# Nativa6 — status das integrações

Estado verificado em 28/12/2026. Dependência instalada ou função publicada não equivale, por si só, a teste ponta a ponta.

## Backend e banco
- Projeto Supabase ativo: `gxjtqltkcfmuerngucba`.
- Banco contém perfis, feed, curtidas, comentários, amizades, conversas privadas, salas, membros, mensagens, carteira, presentes, inventário, cosméticos, notificações e auditoria administrativa.
- RLS está habilitado nas tabelas públicas verificadas.
- Funções e migrações recentes implementam controles de acesso, salas, assentos, jogos, presentes e mensagens privadas.
- A tabela `audio_provider_config` ainda está com `provider=unconfigured`, `enabled=false` e endpoint vazio.
- O histórico remoto contém migrações que ainda não estão representadas individualmente na pasta `supabase/migrations` deste repositório. Não reaplicar migrações antigas sem reconciliar o histórico.

## Áudio em tempo real — LiveKit
- Dependência Flutter `livekit_client` instalada e inicialização no app.
- A tela `voice_room_page.dart` solicita token à Edge Function `livekit-token` e chama `Room.connect(server_url, participant_token)`.
- A Edge Function `livekit-token` está publicada e ativa (versão 6), exige JWT, valida usuário e participação ativa na sala e emite token curto com permissão de publicação condicionada ao silenciamento.
- O projeto LiveKit já foi criado anteriormente. Não criar outro projeto nem repetir cadastro.
- Ainda falta confirmar se os secrets `LIVEKIT_URL`, `LIVEKIT_API_KEY` e `LIVEKIT_API_SECRET` estão presentes e corretos no ambiente da Edge Function. Não expor seus valores. O registro `audio_provider_config` também precisa ser alinhado depois da validação. Conexão real ainda não foi comprovada.

## Firebase e notificações push
- Firebase Android cadastrado; `google-services.json` está em `apps/mobile/android/app/`.
- `firebase_core` instalado e inicializado.
- `firebase_messaging` ainda não está nas dependências; recebimento de push FCM/APNs não está implementado.
- Notificações internas continuam no banco pela tabela `notifications`.

## Pagamentos — Mercado Pago
- Checkout, webhook validado e crédito transacional de moedas ainda não estão implementados.
- Access tokens e segredos devem ficar somente no servidor. Nunca incluir credenciais no app ou no Git.

## Segurança e pendências
- O advisor aponta proteção contra senhas vazadas desabilitada e funções `SECURITY DEFINER` expostas a usuários autenticados. Revisar cada função individualmente; não revogar em lote, pois algumas são operações legítimas do app.
- A migração `20261228212144_index_uncovered_foreign_keys` adiciona índices às colunas de chaves estrangeiras que estavam sem cobertura.
- O advisor aponta políticas RLS permissivas duplicadas em cinco tabelas; revisar/combinar sem ampliar acesso.
- A proteção contra senhas vazadas deve ser habilitada nas configurações de Auth do painel Supabase, após revisar impacto sobre novas senhas.
- Push, pagamentos e LiveKit precisam de testes ponta a ponta antes de considerar o app pronto para lançamento.
