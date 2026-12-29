# Padrões de organização do repositório

## 1. Estrutura de alto nível

```text
/
├── .github/
│   ├── workflows/             # CI e automações versionadas
│   └── PULL_REQUEST_TEMPLATE.md
├── apps/
│   └── mobile/
│       ├── lib/                # Código Dart da aplicação
│       ├── test/               # Testes automatizados
│       ├── assets/             # Imagens, fontes e mídia versionada
│       ├── android/            # Projeto nativo Android gerado/configurado
│       └── pubspec.yaml
├── docs/
│   ├── engineering/            # Padrões e processo de engenharia
│   ├── prompts/                # Prompts oficiais reutilizáveis
│   └── archived-migrations/    # SQL antigo arquivado; nunca aplicar automaticamente
├── scripts/                    # Checks locais/CI, sem efeitos remotos
├── supabase/
│   ├── functions/              # Edge Functions
│   └── migrations/             # Migrations SQL versionadas
├── ARCHITECTURE.md
├── CONTRIBUTING.md
├── INTEGRATIONS.md
├── README.md
└── ROADMAP.md
```

Não crie novas pastas de primeiro nível sem necessidade arquitetural clara e atualização deste documento.

## 2. Nomes
- Dart: `snake_case.dart`; classes em `UpperCamelCase`; métodos/variáveis em `lowerCamelCase`.
- Testes: `<feature>_test.dart`; manter testes próximos da área testada sob `apps/mobile/test/`.
- SQL: `YYYYMMDDHHMMSS_descricao_curta.sql (padrão atual); migrations históricas YYYYMMDDHHMM_descricao.sql são aceitas e não devem ser renomeadas após aplicação.`, minúsculo e com underscores.
- Edge Functions: uma pasta por função em `supabase/functions/<nome>/`.
- Documentação: Markdown em português claro; nomes em `UPPER_SNAKE_CASE.md` apenas para documentos de referência estáveis, demais em `kebab-case.md`.
- Scripts: nomes em `snake_case` ou `kebab-case`, com extensão explícita.

## 3. Organização do Flutter
- Widgets e páginas cuidam da apresentação e interação.
- Serviços/repositórios cuidam do acesso a Supabase e integrações.
- Regras de negócio puras devem ser isoladas e testáveis sem interface.
- Evite arquivos gigantes; extraia componentes quando houver responsabilidade distinta, sem fragmentar artificialmente.
- Não duplique modelos, RPC names, regras de autorização ou formatação.
- Preserve a navegação e os componentes visuais já aprovados.

## 4. Supabase e banco
- Cada mudança de esquema deve ter migration nova; não reescreva migrations já aplicadas.
- Nunca fabrique migration ausente para “reconstruir” histórico.
- Inspecione o esquema real antes de escrever SQL.
- Toda tabela em schema exposto deve ter RLS habilitado e políticas mínimas por operação.
- Teste acesso autorizado e negado para usuário comum, proprietário e administrador.
- Funções privilegiadas devem validar identidade/role no servidor, fixar `search_path` e restringir EXECUTE.
- O cliente nunca pode decidir saldo, pagamento, papel administrativo ou propriedade de itens.
- Não execute `db push`, `migration up`, `apply_migration` ou alterações remotas em produção por scripts genéricos.

## 5. Assets
- Use nomes descritivos e minúsculos.
- Preserve transparência de PNG e animação de GIF/WebP.
- Não substitua o arquivo original sem manter referência/backup e revisar os consumidores.
- Verifique dimensões, peso, formato, enquadramento e fallback.
- Não armazene mídia gerada temporária em `lib/`; use `assets/` ou Storage conforme a finalidade.

## 6. Segurança e configuração
- Nunca versionar service_role, secret keys, tokens, keystores, senhas ou arquivos de assinatura.
- Chaves publicáveis podem estar no cliente apenas quando projetadas para isso e protegidas por RLS.
- Segredos ficam em GitHub Secrets ou Supabase Secrets.
- Não registrar dados privados, tokens ou conteúdo sensível nos logs.
- Não relaxar RLS para fazer a interface funcionar.

## 7. Qualidade
- Uma mudança deve ter teste de regressão quando alterar regra de negócio.
- Atualize documentação/roadmap somente com estado comprovado.
- Corrija warnings introduzidos pela alteração; não esconda erros com suppressions amplas.
- O CI deve executar os mesmos checks locais sempre que possível.
- Não afirmar que um fluxo externo está funcional apenas porque compila.
