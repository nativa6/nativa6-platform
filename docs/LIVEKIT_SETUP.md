# Configuração das salas de voz do Nativa6

O aplicativo usa o SDK Flutter oficial \`livekit_client\`. As salas e a lista de membros continuam no Supabase; o LiveKit transporta o áudio em tempo real.

## O que já está implementado nesta branch

- Botão de entrada na conversa por voz dentro do chat de cada sala.
- Conexão e publicação do microfone pelo SDK LiveKit.
- Controle para silenciar/reativar o microfone e sair da conversa.
- Edge Function \`livekit-token\` que autentica a sessão Supabase e confirma que o usuário está ativo em \`room_members\` antes de emitir um token de curta duração.
- A chave secreta do LiveKit fica exclusivamente no servidor; nunca no APK nem no Git.

## Configuração obrigatória do provedor

É necessário criar um projeto no LiveKit Cloud ou hospedar o servidor LiveKit open-source. O código do servidor é aberto, mas a hospedagem própria precisa de uma máquina/servidor e pode ter custo.

No Supabase Dashboard do projeto Nativa6, abra **Edge Functions → Secrets** e configure:

- \`LIVEKIT_URL\`: endereço WebSocket do projeto, normalmente começando com \`wss://\`.
- \`LIVEKIT_API_KEY\`: API key do projeto LiveKit.
- \`LIVEKIT_API_SECRET\`: API secret do projeto LiveKit.

Não coloque esses valores no Flutter, no GitHub, em arquivos públicos ou em mensagens. Não use a chave \`service_role\` no aplicativo.

A função usa as variáveis padrão \`SUPABASE_URL\` e \`SUPABASE_ANON_KEY\` do ambiente Edge Functions.

## Endpoint

Depois de publicar a função, o aplicativo chama:

\`https://gxjtqltkcfmuerngucba.supabase.co/functions/v1/livekit-token\`

A função exige JWT Supabase válido e participação ativa na sala. O token LiveKit expira em 10 minutos e concede entrada, publicação de áudio, assinatura de áudio e dados naquela sala específica.

## Teste ponta a ponta

1. Configure os três segredos LiveKit no Supabase.
2. Publique a Edge Function \`livekit-token\`.
3. Gere e instale o APK Android da branch com a integração.
4. Entre em uma sala com dois dispositivos/contas e teste áudio, silêncio, reconexão e saída.
5. Teste permissões de microfone em Android e iOS antes de liberar a versão pública.

A branch não altera tabelas nem executa migrações no banco existente.
