# Arquitetura inicial

- Mobile: Flutter.
- Identidade e dados: Supabase Auth + PostgreSQL.
- Arquivos: Supabase Storage, com buckets privados quando necessário.
- Segurança: Row Level Security (RLS) em todas as tabelas expostas.
- Operações financeiras: somente backend confiável/Edge Functions; nunca confiar em saldo calculado pelo cliente.
- Áudio: integração futura com provedor de WebRTC (LiveKit ou Agora), com tokens gerados no servidor.

## Princípios
1. O cliente nunca decide o próprio saldo.
2. Pagamentos devem ser confirmados por webhook validado no servidor.
3. Segredos nunca entram no app ou no Git.
4. Moderadores e administradores usam permissões verificadas no servidor.
5. Toda funcionalidade sensível precisa de testes de autorização.
