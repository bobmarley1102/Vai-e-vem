# VAI E VEM — Análise do repositório e plano de integração com Supabase (+ FCM futuro)

Data: 2026-12-15. Status: **somente análise e plano — nada alterado, instalado, criado, migrado ou publicado.** Aguardando aprovação de Carlos antes de começar.

Nome do app: somente **VAI E VEM** (correção de Carlos em 2026-12-15).

## Identificadores informados por Carlos (não secretos)

- Repositório oficial: https://github.com/bobmarley1102/Vai-e-vem
- Projeto Supabase de teste criado por Carlos: nome padrão baseado no e-mail dele ("carlosjonathan1102@gmail.com's Project"), ref `ydsgfbxcoyswlaijspjb`, URL https://ydsgfbxcoyswlaijspjb.supabase.co
- Nenhuma conexão foi feita ao banco hospedado nesta análise; nenhuma chave foi pedida ou usada.

## 1. Diagnóstico do repositório

Inspeção somente leitura (clone raso em área temporária, sem push, sem executar código do repositório):

- **Conteúdo: 1 único arquivo** — `README.md` com duas linhas ("# Vai-e-vem / App de entrega vai e vem").
- **Histórico:** 1 commit ("Initial commit"), branch única `main`, sem tags, sem outras branches.
- **Não há código do aplicativo no repositório:** nenhuma tecnologia/framework, nenhum `package.json`, HTML, AndroidManifest, telas, fluxos, armazenamento local, chamadas de API, GPS, WhatsApp, build, testes, CI, licença ou `.gitignore`.
- **Segredos:** nenhum arquivo de configuração/chave encontrado (só o README) — nada exposto a rotacionar com base nesta inspeção.
- **Divergência principal:** o repositório **não contém** o protótipo aprovado nem os apps atuais. O código real hoje vive no workspace: protótipo aprovado em `vai-e-vem-integrado-prototipo-fonte/` (HTML único + WebView Android, modos aprovados "Essa vai ser a nossa ver", GPS Etapa 1), teste v1.3.1 em `vai-e-vem-integrado-fonte/`, Passageiro v1.3.0 e Profissional v1.3 em suas fontes, PWA em `vai-e-vem-pwa/`. A primeira decisão de execução é **importar esse código aprovado para o repositório** (com autorização), tornando o GitHub a fonte da verdade — sem isso, integrar Supabase "no repositório" não tem onde encaixar.
- **Visibilidade:** o clone público funcionou sem autenticação, indicando repositório **público**. Confirmar com Carlos se é intencional: código público é aceitável se nenhum segredo entrar nele, mas documentos comerciais/tarifas internas e qualquer chave ficariam expostos. Recomendação: repositório **privado** (gratuito no GitHub) antes de subir o código, decisão dele.

Tecnologia atual do app (workspace, para o plano): HTML/CSS/JS único em WebView Android (APK direto, sem Play Store no início), Photon/OSRM gratuitos para endereço/rota, encaminhamento WhatsApp via wa.me, dados locais no aparelho, sem servidor. Isso encaixa com Supabase via cliente JS (REST/Realtime/Auth) sem trocar de framework.

## 2. O que já existe × o que falta para conectar ao Supabase

**Já existe (fora do repositório):** telas/fluxos/modos aprovados, motor de tarifas e regras (contrato, limite, 5 proteções em demonstração local), GPS Etapa 1, documentação completa (Documento Principal, plano técnico, preparação Etapa 2 com modelo de banco/RLS/GPS/testes, distribuição, PWA).

**Falta tudo da camada de servidor, no código e no projeto:**
- Código no repositório (importação inicial) e estrutura de pastas
- Cliente Supabase no app (biblioteca JS ou chamadas REST diretas — decidir: biblioteca oficial via CDN/bundle × fetch puro, pesando tamanho/offline)
- Configuração de ambiente (URL + chave pública anon/publishable no app; segredos só no servidor)
- Autenticação real (passageiro e-mail; profissional WhatsApp — canal/custo de código a decidir)
- Esquema do banco (tabelas/PostGIS), políticas RLS, Storage privado (documentos/comprovantes)
- Edge Functions (despacho, aceite atômico, deslocamento, CHEGUEI, compartilhamento, fechamento, push)
- Realtime (presença, acompanhamento, ofertas), tokens FCM e projeto Firebase (só push, etapa futura)
- Migrações SQL versionadas no repositório, dados de teste (seed sem dados reais), testes automatizados, CI simples, runbook/backup

## 3. Arquivos a preparar (plano — nenhum criado nesta etapa)

Estrutura proposta no repositório, após autorização e importação do código aprovado:

- `README.md` — nome VAI E VEM, visão, como rodar/testar, links da documentação
- `.gitignore` — `.env*`, chaves, keystore, builds, `google-services.json` se decidido fora do repo
- `app/` — código do aplicativo (HTML/JS do protótipo aprovado evoluído, cliente Supabase em módulo próprio ex. `app/js/supabase-client.js`, configuração pública ex. `app/js/config.js` só com URL + chave anon)
- `android/` — WebView/APK (manifest, MainActivity, build), pacote definitivo pendente de confirmação
- `supabase/migrations/` — SQL versionado do esquema + RLS + PostGIS (fonte da verdade do banco)
- `supabase/functions/` — Edge Functions (despacho, aceite, deslocamento, chegada, compartilhamento, fechamento, push)
- `supabase/seed.sql` — dados de teste fictícios (empresas de exemplo, sem dados reais)
- `.env.example` — nomes das variáveis, sem valores
- `docs/` — Documento Principal, plano técnico, preparação Etapa 2, runbook de backup/restauração, registro de decisões
- `tests/` — testes de tarifas/regras, RLS, concorrência de limite/fatura, carga simulada

## 4. Proteção de chaves e dados

- **Chave anon/publishable:** pode ir no app (é pública por desenho); a proteção real é o **RLS** em todas as tabelas — sem RLS correto, chave pública vira porta aberta.
- **service_role e senha do banco:** nunca no app, nunca no repositório, nunca no chat; só em segredos das Edge Functions e sob custódia de Carlos. Se um dia vazar, rotacionar imediatamente.
- **Auth + RLS por papel:** passageiro/profissional/empresa/admin só acessam o próprio escopo; localização só entre partes do serviço ativo e admin; CNH/CRLV gravados para verificação e **nunca devolvidos ao cliente**; Storage privado com políticas por dono.
- **Preço, deslocamento, limite e fatura calculados no servidor** (Edge Functions/transações), nunca confiando no aparelho; aceite atômico; idempotência anti-duplicidade (5 proteções).
- **LGPD:** coleta mínima, retenção curta de localização, consentimento, auditoria, exportação/exclusão; sem dados reais no projeto de teste.
- **GitHub:** privado recomendado; 2FA na conta de Carlos; desenvolvedor convidado com acesso mínimo e revogável; nenhum segredo commitado (revisar antes de cada push).

## 5. Preservação do que já existe

- **APKs atuais intactos** (Passageiro v1.3.0, Profissional v1.3, protótipo, teste v1.3.1): integração nasce em ambiente de teste separado, instala ao lado, sem substituir nem migrar nada sem autorização específica.
- **Cadastros/históricos atuais:** migração é etapa futura própria, com backup/exportação, confirmação segura de identidade (nunca só nome/e-mail/telefone iguais), histórico antigo separado do saldo real, sem perda e com volta atrás.
- **Regras aprovadas preservadas no servidor:** tarifas das seis modalidades, cliente só vê preço final, SOU EMPRESA sem contrato inalterado, Contrato Empresarial + limite + 5 proteções, carteiras/históricos separados, recusar sem punição, deslocamento 2 km grátis + R$ 0,50/km (R$ 0,00 sem GPS+servidor), fidelidade PF aplicada e empresarial **não** até a fórmula ser aprovada, espera medida pelo CHEGUEI sem cobrar até resolver o conflito, grade nova de dinâmica não ativada, funcionalidades reservadas fora.
- **Continuidade de atualização:** mesmo pacote + mesma chave definitiva (decisão pendente) para atualizar sem perder dados; chave debug atual não serve para distribuição ampla.

## 6. Organização da integração Supabase + FCM (fases, cada uma com autorização)

0. **Aprovação deste plano** + decisões: repositório privado?, importar código aprovado?, confirmar região/plano Free/sem cartão do projeto Supabase e renomear projeto para algo como `vai-e-vem-teste` (nome atual é o padrão do e-mail).
1. **Repositório como fonte da verdade:** importar código aprovado + documentação, `.gitignore`, estrutura de pastas. Sem tocar no banco.
2. **Esquema de teste:** migrações SQL (tabelas/PostGIS/RLS) aplicadas **só no projeto de teste**, seed fictício, testes de RLS. Sem dados reais.
3. **Cliente conectado em teste:** Auth, leitura/escrita com RLS, Realtime de presença/ofertas, Storage privado — versão de teste ao lado dos APKs atuais.
4. **Servidor de regras:** Edge Functions (despacho por proximidade, aceite atômico, deslocamento, CHEGUEI, compartilhamento expirável, fechamento/limite/5 proteções transacionais).
5. **FCM (push):** projeto Firebase em nome de Carlos, Spark gratuito sem cartão, registro do app Android após pacote definitivo, tokens no Supabase, push disparado pelas Edge Functions, alerta sonoro/canais.
6. **Testes 10/50/100 profissionais** simulados + piloto real escalonado; limites free monitorados (10 folga, 50 no limite, 100 estoura mensagens nas premissas — gatilho de decisão dele).
7. **Backup/exportação** próprios desde o primeiro dado real (free sem backup automático), restauração testada, formatos abertos, custódia de Carlos.
8. **Produção e migração** somente com autorizações específicas posteriores; Play Store futura preservada.

Custos: planos gratuitos primeiro, sem cartão; qualquer gasto item a item com autorização expressa. Contas em nome de Carlos, acesso do desenvolvedor mínimo/revogável, código/migrações/runbooks no repositório dele — sem dependência exclusiva do desenvolvedor, banco Postgres portável e FCM substituível.

## Divergências e confirmações necessárias

- Projeto Supabase com nome padrão de e-mail (não `vai-e-vem-teste`): renomear é cosmético, mas ajuda a organizar teste × produção futura.
- **Região do projeto desconhecida** (não muda depois sem migrar): Carlos confirmar região, plano Free e ausência de cartão.
- Repositório aparentemente público e vazio de código: confirmar visibilidade desejada e autorização para importar o código aprovado.
- Firebase/FCM ainda não criado (correto nesta etapa); pacote definitivo e chave de assinatura seguem pendentes.

## Confirmação desta etapa

Nenhum arquivo do repositório alterado, nenhuma dependência instalada, nenhuma tabela/usuário criado, nenhuma migração executada, banco hospedado não acessado nem alterado, nada publicado, nenhum APK gerado. Clone de leitura feito apenas em área temporária.
