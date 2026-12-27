# Nativa6 — integrações externas pendentes

A estrutura interna está preparada para receber provedores, mas nenhum serviço externo é considerado ativo até existir credencial real e teste ponta a ponta.

## Pagamentos / Mercado Pago
- O app não deve receber nem armazenar access tokens.
- Criar Edge Function autenticada para criar preferência/checkout.
- Validar webhook pela assinatura oficial do Mercado Pago.
- Confirmar status diretamente na API do provedor antes de creditar saldo.
- Registrar evento com chave de idempotência e referência única.
- Creditar moedas somente no servidor, dentro de transação SQL.
- A função SQL `create_wallet_credit` está bloqueada para clientes; não deve ser liberada. Implementar a concessão em Edge Function com segredo no ambiente e rotina privada de banco.
- Configurações de ambiente previstas: `MERCADO_PAGO_ACCESS_TOKEN`, `MERCADO_PAGO_WEBHOOK_SECRET`, `MERCADO_PAGO_PUBLIC_KEY` (somente se realmente usada no checkout).

## Áudio em tempo real
- A tabela `audio_provider_config` está em `unconfigured` por padrão.
- Escolher LiveKit ou Agora.
- Configurar endpoint e credenciais somente em Edge Functions / secrets do servidor.
- Emitir tokens de sala de curta duração após validar autenticação, associação à sala e permissões.
- O cliente Flutter ainda não possui engine WebRTC conectada; salas atuais são salas de texto com lista de membros.

## Push
- A tabela `notifications` já registra avisos internos.
- Conectar FCM/APNs via Edge Function e guardar tokens de dispositivo em tabela própria com RLS de proprietário.
- O push é um canal externo; notificações internas continuam no banco.

## Deep link de confirmação
- URI usada no app: `nativa6://login-callback/`.
- Adicionar a URI à lista Additional Redirect URLs do Supabase Auth.
- O domínio/URI também precisa estar incluído na configuração de redirect da plataforma iOS quando o app iOS for preparado.

## Segurança
- Nunca incluir `service_role`, access token, webhook secret ou credencial LiveKit/Agora no APK ou no Git.
- Leaked Password Protection continua precisando ser habilitada no painel Supabase Auth.
