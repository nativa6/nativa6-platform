# Nativa6 Pro — Auditoria técnica inicial
**Data:** 2026-12-28  
**Repositório:** `nativa6/nativa6-platform`  
**Branch auditada:** `feature/livekit-voice-rooms`  
**Supabase ativo:** `gxjtqltkcfmuerngucba` (sa-east-1, PostgreSQL 17)

## 1. Escopo verificado
- Árvores Git recursivas de `main` e `feature/livekit-voice-rooms`.
- README, arquitetura, integrações, roadmap e workflows.
- Código Flutter: `main.dart`, `profile_page.dart`, `social_pages.dart`, `social_services.dart`, `voice_room_page.dart`, `room_games_panel.dart`.
- Edge Functions ativas `livekit-token` e `room-moderation`.
- Esquema público ativo, colunas, chaves estrangeiras, RLS, políticas, histórico de migrações, extensões e verificações de segurança/desempenho do Supabase.
- Histórico do GitHub Actions e PR #1.

## 2. Estado real do repositório
- O README ainda descreve a versão como beta.
- A branch de trabalho contém 52 commits à frente e 2 atrás de `main`; está divergente e possui PR #1 aberto em rascunho. Não fazer merge automático antes de revisar a divergência.
- A branch de trabalho adiciona salas/LiveKit, cadeiras, rankings, painel de jogos e migrações associadas.
- A compilação Flutter Web passou no workflow anterior, mas o deploy falhou na ativação do GitHub Pages por falta de permissão da integração.
- O workflow Android existente e o Web Preview precisam de validação em execução recente após as próximas alterações.

## 3. Aplicativo Flutter
- Dependências principais: Flutter, `supabase_flutter 2.18.6`, `shared_preferences 2.5.6`, `image_picker 1.2.1`, `livekit_client 2.16.0`.
- O código está concentrado em seis arquivos Dart principais, com `main.dart` contendo autenticação, feed, salas e chat; a separação por módulos ainda é limitada.
- O login atual não carrega o recurso visual aprovado do personagem anônimo fazendo sinal de silêncio.
- Feed implementa texto/foto, curtidas, comentários e exclusão, mas não foi identificada paginação no carregamento atual.
- Perfil contém leitura/edição básica e consulta a detalhes; ainda não comprova capa, galeria completa, molduras, paredes, conquistas ou histórico social completo.
- Social inclui descoberta, amizades, conversas, notificações e carteira, mas a existência de telas/serviços não comprova todas as integrações.
- Salas incluem UI de cadeiras, presença, moderação, ranking de tempo/contribuição e tentativa de conexão LiveKit.
- O painel de jogos efetivamente implementa somente Jogo da Velha multiplayer. UNO, Ludo, Dominó, Damas, Xadrez e Memória aparecem bloqueados/como futuros; não há modo solo/bot implementado no painel auditado.

## 4. Supabase — esquema ativo
- Projeto ativo saudável, região São Paulo, PostgreSQL 17.
- Foram encontradas 28 tabelas em `public`; RLS está habilitado em todas.
- Tabelas relevantes já existentes: profiles, follows, posts, post_likes, post_comments, rooms, room_members, messages, conversations, conversation_members, conversation_messages, wallets, wallet_transactions, gift_catalog, gift_transfers, user_inventory, notifications, reports, room_visit_sessions, room_contributions, room_games e room_game_players.
- Há 21 migrações registradas no histórico remoto. O arquivo antigo `202612270001_initial_schema.sql` não deve ser executado no projeto ativo, conforme README e instrução do projeto.
- Duas Edge Functions estão ativas: `livekit-token` (versão 6) e `room-moderation` (versão 1).
- A função de token LiveKit exige `LIVEKIT_URL`, `LIVEKIT_API_KEY` e `LIVEKIT_API_SECRET`; sem elas retorna 503. Não foi possível confirmar presença/validade dos secrets via ferramentas disponíveis.
- O código de token valida usuário e participação ativa na sala e emite token com validade de 10 minutos.

## 5. Correção de segurança executada
Foi encontrada uma falha nas políticas RLS de `conversation_messages`: o predicado comparava `cm.conversation_id = cm.conversation_id`, não vinculando a associação à conversa da mensagem. Isso podia ampliar leitura e envio para conversas indevidas.
- Corrigida no Supabase ativo, sem alterar ou excluir mensagens.
- SELECT agora exige associação do usuário à mesma conversa da linha.
- INSERT agora exige remetente autenticado e associação à mesma conversa.
- Verificação posterior confirmou os dois predicados correlacionados corretamente.
- Migração versionada adicionada à branch: `supabase/migrations/20261228080000_fix_conversation_message_membership_rls.sql`.

## 6. Alertas e riscos ainda abertos
- Supabase Security Advisor: proteção contra senhas vazadas desativada.
- Advisor sinaliza 22 funções SECURITY DEFINER executáveis por authenticated. Isso não significa que todas sejam exploráveis; cada função precisa de revisão de autorização, search_path, grants e escopo antes de alterar permissões.
- Advisor também sinaliza políticas permissivas duplicadas em friendships, profile_photos e room_invites, além de índices ausentes em algumas chaves estrangeiras e índices sem uso.
- A política de `conversation_messages` foi corrigida; outras políticas e funções ainda precisam de revisão individual.
- Integração LiveKit permanece dependente dos secrets do provedor e teste real entre usuários/dispositivos.
- Push FCM/APNs, pagamento real, upload de vídeo, administração completa, experiência Web/iOS e jogos adicionais não estão comprovados como concluídos.

## 7. Classificação inicial
| Área | Situação |
|---|---|
| Login/cadastro Supabase | Parcialmente implementado; visual aprovado pendente |
| Feed texto/foto | Parcialmente implementado; paginação e testes pendentes |
| Perfil | Parcialmente implementado |
| Salas e cadeiras | Parcialmente implementado; testes multiusuário pendentes |
| Áudio LiveKit | Implementação no código/servidor; bloqueada por secrets e validação real |
| Jogos | Jogo da Velha multiplayer parcial; demais bloqueados/não implementados |
| Chat privado | Parcial; política RLS corrigida, testes funcionais pendentes |
| Notificações push | Não comprovadas |
| Mochila/presentes | Estruturas existentes; experiência e fluxos incompletos |
| Pagamentos | Não implementados/validados para produção |
| Android/iOS/Web | Build Android/Web parcial; validação funcional por plataforma pendente |
| Painel administrativo | Não comprovado |

## 8. Próximas etapas
1. Corrigir e testar o fluxo de chat privado e a camada de serviços.
2. Executar análise estática/testes Flutter e corrigir falhas encontradas.
3. Revisar individualmente funções privilegiadas e políticas RLS.
4. Corrigir feed (paginação, atualização e linha indesejada) e reconstruir perfil sem remover funcionalidades.
5. Separar jogos realmente disponíveis de itens futuros; implementar primeiro modo solo do Jogo da Velha com bot e testes.
6. Validar LiveKit com credenciais configuradas e dispositivos reais.
7. Avançar para os demais módulos em entregas pequenas e verificadas.

**Limitação desta auditoria:** a inspeção remota permite analisar código, esquema e configurações expostas, mas não substitui testes manuais em aparelhos físicos, testes de carga, revisão integral de todas as funções SQL nem inspeção de secrets privados.


## 9. Iteração inicial de implementação (28/12/2026)
- Corrigida a RLS de mensagens privadas e registrada no histórico remoto como `20261228102403_fix_conversation_message_membership_rls`; arquivo correspondente versionado na branch.
- Implementado modo solo do Jogo da Velha dentro do painel de jogos da sala, contra bot local, com níveis fácil, médio e difícil (minimax no nível difícil).
- Estatísticas de vitórias/derrotas/empates são salvas localmente no aparelho via SharedPreferences; ainda não são sincronizadas entre dispositivos nem gravadas no Supabase.
- Removidos os chips com cadeado de jogos ainda não implementados. A interface agora identifica claramente o Jogo da Velha solo e o multiplayer como os modos disponíveis.
- Endurecida a RPC `create_room_game`: só aceita `tic_tac_toe` até que outros jogos tenham regras e clientes completos. Partidas antigas não foram apagadas.
- Adicionados testes unitários para resultado de partida, jogada vencedora, bloqueio de vitória imediata e jogada legal do bot.
- Workflow Android atualizado para executar `flutter test` além de `flutter analyze` e build APK.
- GitHub Actions: análise Dart e testes unitários passaram na execução `52275521870`; compilação APK ainda estava em andamento no momento deste registro.
- Web Preview continua bloqueado na etapa de configuração/publicação do GitHub Pages por permissão administrativa da integração; não declarar site publicado.

 
## Atualização de segurança e recursos — 28/12/2026

- Removidos todos os privilégios de tabela e sequência do papel `anon` no schema `public`; verificação confirmou zero concessões restantes.
- Confirmado que as 28 tabelas públicas têm RLS habilitado e políticas associadas.
- Corrigido `leave_room_game`: só um participante real pode sair/abandonar uma partida; os quatro RPCs de jogo usam `search_path` vazio.
- Perfil respeita visibilidade pública/amigos/privada na leitura direta; solicitações de amizade e mensagens privadas respeitam as preferências do destinatário.
- Compras de presente para si mesmo adicionam itens ao inventário, debitam moedas no servidor e não geram diamantes; autoenvio em sala não conta para ranking.
- Permanecem alertas do Advisor para 22 RPCs `SECURITY DEFINER` executáveis por usuários autenticados. São endpoints usados pelo app; devem continuar com verificações internas de identidade e autorização. Não foram bloqueados em massa para não quebrar recursos.
- Permanece desativada a proteção do Supabase Auth contra senhas vazadas; a conexão disponível não oferece uma ação segura para alterar essa configuração. Ativar em Authentication > Settings > Password Security.
- A autorização foi revisada estruturalmente; testes de ponta a ponta com duas contas reais e sessão autenticada ainda são necessários.
