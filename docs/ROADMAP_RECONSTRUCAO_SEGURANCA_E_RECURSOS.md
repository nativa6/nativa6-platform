# Nativa6 — plano de reconstrução e requisitos abertos

Atualizado em 28/12/2026. Documento de trabalho; não significa que todos os recursos estejam implementados.

## Direção do produto
Construir uma rede social multiplataforma (Android, iOS e Web), com identidade visual própria do Nativa6, aproveitando padrões de arquitetura e componentes de projetos open source compatíveis com suas licenças. Não copiar código proprietário, marcas, assets, textos ou regras protegidas.

Como a plataforma precisa ser segura para usuários de diferentes idades, priorizar amizade, comunidade, privacidade e moderação. Não implementar recursos de namoro/matchmaking para menores.

## Segurança — prioridade máxima
- RLS por operação em todas as tabelas expostas; validar SELECT/INSERT/UPDATE/DELETE com cenários permitidos e negados.
- Menor privilégio em GRANTs; não conceder acesso de tabelas a anon quando o app exige login.
- Revisar individualmente todas as funções SECURITY DEFINER: auth.uid(), autorização por recurso, search_path vazio, validação de argumentos, limites e grants.
- Não colocar service_role, tokens de provedor, chaves privadas ou segredos em Flutter/Web.
- Separar configurações públicas de áudio de segredos do LiveKit; tokens emitidos somente no servidor após validar a participação na sala.
- Revisar Storage bucket por bucket: público somente quando a mídia for realmente pública; uploads limitados por usuário, MIME e tamanho; downloads privados por URL assinada quando necessário.
- Adicionar testes de autorização com duas contas e usuário não autenticado; incluir testes de acesso cruzado (IDOR/BOLA).
- Revisar Auth: proteção contra senhas vazadas, confirmação de e-mail, MFA para administradores, expiração de sessão e recuperação de conta.
- Revisar Realtime, views, RPCs, Edge Functions, logs, backups e configurações de rede antes do lançamento.
- Nunca usar metadados editáveis pelo usuário como fonte de autorização ou cargo administrativo.

## Recursos sociais a reconstruir e validar
- Cadastro/login, recuperação de conta, perfil e preferências de privacidade.
- Feed com paginação real, atualização, mídia, curtidas, comentários e denúncias.
- Descobrir pessoas com limites, bloqueio, denúncia e controle de quem pode enviar mensagens.
- Amizades e solicitações com prevenção de spam.
- Conversas privadas e em grupo, recibos/estados, anexos seguros e autorização de membros.
- Notificações com preferências e marcação de leitura.
- Salas de voz: criação, cadeiras, bloqueio, microfone, moderação, presença, rankings e token de áudio emitido no servidor.
- Presentes e mochila/inventário: catálogo, envio a outra pessoa e opção de comprar/adicionar um presente ao próprio inventário; toda alteração de moedas deve ocorrer no backend em transação atômica, com idempotência e histórico.
- Administração: conta ID 1 como administrador único somente se o vínculo for verificado no banco e não depender de username ou user_metadata; ações administrativas auditadas e protegidas por MFA.

## Jogos — somente quando estiverem realmente funcionais
Estado atual confirmado: Jogo da Velha solo contra bot e multiplayer; outros tipos ainda não liberados no backend.
Próximas opções recreativas para avaliar e implementar uma por vez:
- jogo de cartas original de descarte por cores/símbolos (sem copiar nome, arte ou elementos proprietários de UNO);
- Dominó;
- Damas;
- Xadrez;
- Ludo;
- Memória.
Cada jogo precisa de regras no servidor, estado validado, reconexão, limite de jogadores, bot funcional quando aplicável, testes de turno e anti-trapaça. Não exibir cadeado ou botão como se estivesse pronto.
Não implementar jogos de aposta, roleta, multiplicadores de dinheiro/moedas ou mecânicas de ganho aleatório.

## Referências open source para estudo (licença deve ser respeitada)
- Wave (Flutter social: feed, posts, chat, perfil): https://github.com/Wave-2024/Wave — declara AGPL-3.0; reutilização de código exige cumprir a licença e publicar modificações/obra derivada nos termos aplicáveis.
- Spark Social (Flutter/AT Protocol): https://tangled.org/sprk.so/client — declara MIT; revisar licença e dependências de cada componente antes de reutilizar.
- Fedi (cliente Flutter para Mastodon/Pleroma): https://github.com/Big-Fig/Fediverse.app — estudar arquitetura de cliente social e federação; confirmar a licença no repositório antes de copiar qualquer trecho.
Esses projetos são referências técnicas, não fontes para copiar identidade visual ou dados.

## Critério de conclusão
Um recurso só pode ser marcado como pronto depois de implementar frontend + backend + autorização + estados de erro/carregamento + testes automatizados e teste real em Android/iOS/Web. Recursos que dependam de credenciais externas ficam identificados como bloqueados até configuração segura.

## Presente para si mesmo — backend aplicado
- A RPC de presentes aceita compra para o próprio usuário e grava o item no inventário.
- Compras para si mesmo não geram diamantes, para impedir conversão circular de moedas.
- Presentes enviados dentro de salas continuam exigindo outro destinatário, para evitar inflar o ranking de contribuição com autoenvios.
- A interface da carteira oferece catálogo, quantidade e confirmação; o saldo é debitado exclusivamente pelo backend.

## Privacidade de perfil e mensagens — backend aplicado
- A leitura direta de perfis agora respeita visibilidade pública, somente amigos ou privada.
- Solicitações de amizade respeitam a preferência do destinatário.
- Conversas privadas novas respeitam a preferência de mensagens; o banco também bloqueia novas mensagens diretas quando o destinatário muda a preferência para amigos ou ninguém.
- Helpers de autorização ficam no schema privado, com `search_path` vazio e execução restrita a usuários autenticados.
