# Nativa6

Aplicativo social Nativa6 em desenvolvimento e validação privada, preparado para testes antes de qualquer publicação na Play Store.

## Plataforma
- Aplicativo Flutter.
- Supabase Auth e PostgreSQL.
- Supabase Storage para mídia.
- Identidade visual oficial Nativa6.

## Recursos presentes no código
- Cadastro e login por e-mail e senha.
- Perfil, dados complementares e foto de perfil.
- Feed com publicações, curtidas e comentários.
- Criação e entrada em salas com capa e mensagens de texto.
- Descoberta de pessoas, solicitações de amizade e conversas privadas.
- Notificações internas, carteira em consulta e inventário/presentes no backend.

A presença de código ou tabelas não significa que todos esses fluxos estejam validados ponta a ponta. Chamadas de áudio/vídeo, notificações push, pagamentos/recargas e outras integrações externas ainda exigem configuração de provedores, credenciais no servidor e testes reais.

## Configuração
Na primeira abertura, informe a publishable key do projeto Supabase (Project Settings → API Keys). Nunca use service_role ou qualquer chave secreta no aplicativo.

O app usa o projeto Supabase gxjtqltkcfmuerngucba. Não execute migrações antigas manualmente no projeto ativo sem revisar a compatibilidade com o esquema atual.

## Build de testes Android
O workflow Nativa6 Android - build de testes executa quando arquivos do app são alterados na branch main ou manualmente em Actions. Ele executa análise Dart e gera um APK debug para instalação e validação.

O APK debug não é o pacote final de publicação da Play Store. A preparação de lançamento exige build AAB release assinado, identificação definitiva do app, ícones/splash, políticas e testes em dispositivos reais.

## Integrações externas pendentes
Consulte INTEGRATIONS.md para LiveKit/Agora, Mercado Pago, push e deep links. Segredos devem permanecer exclusivamente no ambiente seguro do servidor.

## Estado de lançamento
O aplicativo ainda está em validação privada. Não publicar nem distribuir como versão final até concluir auditoria de segurança, testes ponta a ponta, acessibilidade, desempenho e preparação das versões Android e iOS.


## Padrões de engenharia e scripts

As regras oficiais de organização, arquitetura, segurança, nomes, revisão e fluxo de implementação estão em [docs/engineering/README.md](docs/engineering/README.md).

Antes de considerar uma alteração pronta, execute:

```bash
python3 scripts/verify_structure.py
bash scripts/quality_gate.sh
```

O roteiro obrigatório para mudanças assistidas por IA está em [docs/prompts/IMPLEMENTACAO_CONSOLIDADA.md](docs/prompts/IMPLEMENTACAO_CONSOLIDADA.md). Nenhum script deste repositório deve aplicar migrações ou alterar o projeto Supabase de produção automaticamente.
