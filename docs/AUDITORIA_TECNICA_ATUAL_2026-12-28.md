# Auditoria técnica do Nativa6 — 28/12/2026

## Escopo e preservação

Auditoria do repositório `nativa6/nativa6-platform`, branch `main`, e do projeto Supabase `gxjtqltkcfmuerngucba`. O trabalho preserva a interface preta/roxa, a tela de login com o personagem anônimo, os dados existentes e os recursos já aprovados. A branch antiga `feature/livekit-voice-rooms` está divergente de `main`; não foi feito merge automático. Foram integrados seletivamente os módulos de jogo, funções de servidor e migrações que já correspondem ao banco ativo.

## Recursos identificados no código principal

- Autenticação e cadastro Supabase.
- Feed com texto, foto, curtidas, comentários e exclusão da própria publicação.
- Perfil, descoberta, amizades, conversas privadas e notificações internas.
- Salas, chat, áudio LiveKit, presença, cadeiras, bloqueios, seguidores, moderação e rankings.
- Bolsa de acessórios, catálogo cosmético e ativação/desativação por usuário.
- Moldura ADM animada no cliente, com controle de ativação no perfil e na sala.
- Verificação de versão Android consultando `app_settings.android_update`.
- Jogo da Velha multiplayer validado no servidor e modo solo contra bot.

## Integrações do servidor verificadas

- Supabase ativo, PostgreSQL 17, região São Paulo.
- 35 migrações registradas no histórico remoto na consulta desta auditoria.
- As tabelas públicas verificadas estavam com RLS habilitado.
- Buckets existentes: `avatars`, `profile-photos`, `post-media` e `room-covers`.
- Edge Function `livekit-token`: ativa, versão 6, JWT obrigatório.
- Edge Function `room-moderation`: ativa, versão 1, JWT obrigatório.
- Código-fonte das duas Edge Functions e migrações de voz/jogos/privacidade foi sincronizado para o repositório.
- A configuração pública `android_update` foi criada no Supabase e seu acesso de leitura foi limitado a essa chave.

## Correções integradas nesta rodada

- Moldura ADM não é mais recortada pela máscara circular das cadeiras.
- O estado de ativação da moldura é respeitado no perfil e na sala.
- Toque no avatar/nome da cadeira abre o perfil da pessoa.
- O menu da sala de voz abre jogos e o novo painel de chat em folhas sobrepostas, mantendo a conexão de áudio da sala ativa.
- O chat da sala carrega mensagens em tempo real e permite enviar presentes a participantes por meio da RPC validada `send_virtual_gift`.
- A conversa privada recebeu balões com alinhamento, avatar, nome e horário, com atualização em tempo real.
- A moldura ADM em PNG recebeu animação sutil de brilho/pulsação; a conta de ID público 1 foi equipada com essa moldura no Supabase.
- O workflow Android define o nome exibido como `Nativa6` e valida o application ID `com.nativa6.mobile`.
- A inicialização Firebase fica restrita ao Android configurado; a Web não tenta iniciar Firebase sem opções Web.
- CI Android agora executa `flutter test` antes do APK.
- CI Web gera e testa uma versão Web e publica o artefato de preview.
- Testes unitários para regras do Jogo da Velha solo foram incluídos.

## Pendências reais — não declarar produção pronta

1. **Moldura ADM:** o registro de catálogo está ativo, mas `asset_url` continua vazio. A moldura atual é desenhada pelo Flutter; ainda falta carregar o arquivo gráfico definitivo e validar a semelhança com a referência original. O renderizador já aceita PNG/GIF remoto sem reinstalar o APK.
2. **Publicação de cosméticos pelo servidor:** foi criado o bucket público `cosmetics`, upload restrito ao ADM oficial, RPC `publish_cosmetic`, distribuição automática aos usuários e renderizadores de moldura, banner e efeito de entrada. A publicação pelo painel administrativo do app depende de validar o fluxo em aparelho com a conta ADM.
3. **Atualização Android:** a consulta de versão está implementada, porém `download_url` e `store_url` estão vazios. O APK ainda precisa de distribuição/assinatura estável. APK instalado fora da Play Store exige confirmação do Android; instalação silenciosa não é permitida.
4. **Pagamentos:** a carteira e as RPCs de presentes existem, mas a integração real de recarga/Mercado Pago, webhook autenticado, idempotência e reconciliação ainda não foi validada.
5. **Push:** há notificações internas no banco; FCM/APNs e entrega push não estão implementados/validados de ponta a ponta.
6. **Plataformas:** Android e Web têm workflows; iOS ainda precisa de configuração nativa, permissões, Firebase/APNs e validação em dispositivo Apple.
7. **Jogos:** Jogo da Velha é o modo implementado. UNO, Ludo, Dominó, Damas, Xadrez e Memória não devem aparecer como jogáveis até terem regras, servidor, cliente e testes completos.
8. **Segurança:** as políticas SELECT de `app_settings`, `cosmetic_catalog` e `user_equipped_cosmetics` foram consolidadas sem remover as regras de autorização de administrador/usuário. O Advisor não aponta mais políticas permissivas duplicadas após esta consolidação. Permanecem 26 alertas de funções `SECURITY DEFINER` executáveis por usuários autenticados (RPCs intencionais, com validações internas e `search_path` vazio) e a proteção contra senhas vazadas desativada. Não revogar funções em massa sem testar, pois são chamadas pelo aplicativo. Ativar a proteção de senhas vazadas no painel Auth do Supabase.

## Critério de conclusão

Um recurso só é marcado como pronto depois de análise estática, testes automatizados, build da plataforma, teste real autenticado e verificação das permissões no servidor. Builds verdes confirmam compilação, não substituem testes de áudio entre aparelhos, pagamentos reais, push, atualização instalada ou validação visual da moldura.


## Reconciliação do histórico de migrações

O histórico remoto contém 35 versões. As migrações de cosméticos e consolidação de RLS foram renomeadas no repositório para corresponder às versões registradas no Supabase (`20261228224012` e `20261228224201`). A migração `20261228230000_room_followers_and_voice_seats.sql` não consta no histórico remoto e redefine RPCs de cadeiras; foi movida para `docs/archived-migrations` para impedir aplicação acidental. Três versões antigas registradas no banco (`20261227220827`, `20261228125452` e `20261228125608`) ainda precisam ter seus arquivos-fonte originais recuperados; não foram recriadas por suposição. A migração `20261228224626` também consolidou as políticas SELECT de amizades, fotos de perfil e convites de sala.


## Revisão adicional — 29/12/2026
- Repositório: 66 arquivos rastreados na branch `main`; 13 módulos Dart principais foram inspecionados, além de configurações, workflows, recursos e estrutura do banco.
- Supabase: consulta de auditoria encontrou todas as tabelas públicas verificadas com RLS habilitado e nenhuma duplicidade de políticas permissivas por tabela/ação.
- Cosméticos: 7 objetos de mídia registrados no bucket público `cosmetics` (PNG/GIF); os metadados de armazenamento foram verificados. A validação visual das dimensões, transparência e animação em aparelho real ainda não foi concluída.
- Moldura ADM: item exclusivo do ID público 1 ativado e equipado; animação de brilho/pulsação implementada no cliente.
- Identidade Android: nome de launcher `Nativa6`; package name `com.nativa6.mobile`, correspondente ao Firebase Android.
- Assinatura: não existe keystore de lançamento no repositório. A CI gera somente APK debug; ainda não há build AAB release assinado.
- Atualização remota: `download_url` e `store_url` continuam nulos e o registro informa build 3; a atualização automática ainda não está pronta.
- Validação de CI para o commit de revisão mais recente: Android e Web em execução no momento desta atualização. O commit imediatamente anterior teve análise, testes e builds Android/Web aprovados.
- Limites: a análise estática e os testes automatizados não substituem testes ponta a ponta em dois aparelhos, validação real de LiveKit, pagamentos, push e inspeção visual de todas as mídias.
