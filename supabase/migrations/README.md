# VAI E VEM — Migrações Supabase de teste (31 tabelas essenciais)

**Status:** arquivos preparados para **revisão de Carlos**. Nada foi
executado, nenhuma conexão foi feita com o projeto Supabase, nenhuma
tabela foi criada e nenhum dado real, senha ou chave secreta está aqui.
Aplicar no ambiente de teste exige **autorização expressa separada**
depois da revisão.

Base: `documento-tecnico-banco-supabase-teste.md` +
`revisao-41-tabelas-banco-teste.md` (41 tabelas aprovadas como direção
completa; 31 essenciais primeiro; 10 futuras em `FUTURE_TABLES.md`).

## Arquivos e ordem de execução (futura, autorizada)

| Ordem | Arquivo | Conteúdo |
|---|---|---|
| 1 | `000_extensions.sql` | `pgcrypto` + PostGIS (confirmar disponibilidade no free) |
| 2 | `010_identity_profiles.sql` | pessoa, perfis, vínculo, códigos (5) |
| 3 | `020_professional.sql` | veículo, documentos, análise (3) |
| 4 | `030_companies_contracts.sql` | empresa, solicitação/contrato, eventos, alertas (5) |
| 5 | `040_requests_dispatch.sql` | solicitação, paradas, ofertas, eventos, prova (5) |
| 6 | `050_gps_arrival.sql` | presença, CHEGUEI, espera medida (3) |
| 7 | `060_wallets_fidelity.sql` | carteiras, livro-razão, fidelidade (3) |
| 8 | `070_billing.sql` | período, itens, fatura, pagamentos (4) |
| 9 | `080_admin_config_audit.sql` | admin, auditoria, configuração + FKs (3) |
| 10 | `090_rls_policies.sql` | funções auxiliares, RLS forçado, grants por coluna, 39 políticas |
| 10b | `095_campos_protegidos_e_imutabilidade.sql` | triggers de campos protegidos, escrita crítica só servidor, imutabilidade |
| 11 | `100_storage_policies.sql` | armazenamento privado — **comentado, não executar** |
| 12 | `110_seed_config_tariffs.sql` | só configuração comercial aprovada, sem dados reais |
| 13 | `120_verification_queries.sql` | conferências somente leitura |
| 14 | `130_security_tests.sql` | testes RLS/campos protegidos com seed fictício e rollback |
| 15 | `140_concurrency_tests.sql` | travas de aceite/limite/fatura/pagamento/livro-razão, fictício e rollback |
| — | `900_rollback_test_only.sql` | apagar tudo no teste, só com autorização |
| — | `FUTURE_TABLES.md` | as 10 futuras, não criadas |
| — | `MANIFEST.md` | lista, contagem e hashes dos arquivos |
| — | `DESTAQUES_REVISAO.md` | 39 políticas RLS, funções auxiliares, travas, riscos e revisão dos 7 pontos |
| — | `FUNCOES_SERVIDOR.md` | validação obrigatória de cada função antes de `service_role` |
| — | `CONCORRENCIA.md` | roteiro paralelo de aceite, limite, pagamento e saldo |

Total: **31 `CREATE TABLE`** nos arquivos 010–080. As 10 futuras não
têm `CREATE TABLE` em nenhum arquivo.

**Validação local (2026-12-15, sem conectar no Supabase):** os arquivos então existentes foram executados em Postgres descartável local, na ordem,
com substitutos locais apenas para o que o Supabase fornece
(`auth.uid()`, papéis `anon`/`authenticated`/`service_role`) e para as
extensões ausentes no ambiente local (`pgcrypto`, PostGIS/`geography`
e índices GiST). Resultado: todos passaram, incluindo `130` e o
rollback `900`; 31 tabelas criadas, RLS habilitado e forçado em
31/31, 39 políticas, anônimo e `codigo_verificacao` negados como
esperado. Isso prova sintaxe e consistência do esquema; PostGIS real,
`auth.uid()` do Supabase e disponibilidade das extensões no plano
gratuito só se provam na aplicação autorizada no teste. Na validação
foi corrigido o `130`: as consultas sem grant agora capturam o erro
de permissão esperado e reportam "negado (esperado)" sem abortar o
restante do teste.

**Segunda validação local (2026-12-15, após a revisão de segurança,
sem conectar no Supabase):** o pacote atualizado inteiro (`000`–`140`,
incluindo `095` e `140`, e o rollback `900`) foi executado em Postgres
descartável local com PostGIS real, na ordem, parando no primeiro erro.
Resultado: todos passaram, sem nenhuma FALHA nos testes `130`/`140`
(campos protegidos, autoaprovação, autopromoção, saldo/tarifa diretos,
aceite duplo, fatura/pagamento/lançamento duplicados e livro-razão
imutável negados como esperado); 31 tabelas, RLS forçado em 31/31,
39 políticas, 40 triggers de guarda, 7 configurações e espera com
`minutos_gratis` nulo e cobrança inativa. Nessa prova o `120` contava
32 tabelas porque incluía a `spatial_ref_sys` interna do PostGIS;
a consulta foi corrigida para excluí-la e voltar ao esperado de 31.
Continua só se provando no Supabase, na aplicação autorizada no teste:
`auth.uid()` real, disponibilidade das extensões no plano gratuito e
o schema em que o PostGIS será instalado.

## Como revisar

1. Conferir a lista de tabelas contra o catálogo das 41.
2. Conferir travas: dinheiro em centavos, exatamente-um-dono/solicitante,
   moto com 1 passageiro, 20 kg e 40×40×35 cm, um contrato ativo por
   empresa, um vencedor de oferta, item faturável único, idempotência.
3. Conferir `090`: RLS habilitado **e forçado** nas 31, padrão negar,
   anônimo sem acesso, escrita financeira/crítica sem política para o app.
4. Conferir `110`: tarifas exatas, dinâmica vigente, grade nova inativa
   com percentuais nulos, fidelidade empresarial só contagem, espera sem
   cobrança, despacho com valores nulos aguardando decisão.
5. Revisão de segurança de Carlos tratada: grants por coluna + triggers
   (`095`) impedem o app de alterar situação/aprovação/identidade/
   vínculos e qualquer escrita crítica; espera sem minutos grátis
   fixados e sem cobrança; uma empresa por responsável é limitação
   explícita do teste, revisável com `empresa_membro` futura;
   documentos/arquivos detalhados em `100`; concorrência em `140` +
   `CONCORRENCIA.md`; sem autopromoção, saldo indevido ou tarifa
   retroativa. Pontos restantes: sobreposição de períodos e desenho
   final das funções de servidor/estorno na integração; buckets são
   etapa separada (`100` comentado).

## Como será aplicado depois (somente com autorização)

1. Carlos confirma: projeto é o de **teste**, plano gratuito, sem cartão,
   região conferida e backup/exportação do estado anterior feito.
2. Aplicação pelo acesso autorizado de Carlos — SQL Editor do Supabase
   ou Supabase CLI na conta dele — um arquivo por vez, na ordem acima,
   parando no primeiro erro. **Nunca** enviar senha do banco ou
   `service_role` pelo chat; desenvolvedor não recebe segredo.
3. Bootstrap do administrador: Carlos cria a própria conta, ativa 2FA e
   cadastra o próprio `auth_user_id` em `admin_usuario` pelo roteiro
   conferido. Nenhuma outra conta nasce administradora.
4. Rodar `120_verification_queries.sql` e conferir: 31 tabelas, RLS
   ligado/forçado em todas, futuras ausentes, 7 configurações v1.
5. `130_security_tests.sql` e `140_concurrency_tests.sql` com seed fictício:
   permitido × negado por papel, escrita financeira negada, sem
   autopromoção de administrador.
6. Relatório de testes para Carlos. Integração do app, piloto, produção,
   migração de cadastros e serviços pagos seguem autorizações próprias.

## Operações somente pelo servidor

O app nunca grava direto: preço/dinâmica/deslocamento, criação e
transições de solicitação, aceite/recusa de oferta, presença GPS,
CHEGUEI/espera, aprovação de profissional, contrato/limite, saldo e
lançamentos, fidelidade, fechamento/fatura/pagamento, tarifa/configuração,
auditoria, códigos de verificação e vínculo de perfis. Tudo por Edge
Function (service_role só dentro dela, conferindo quem chamou) ou função
transacional revisada, com auditoria/evento e idempotência no dinheiro.
Funções de servidor ainda **não** foram escritas: são a etapa seguinte,
após revisão e autorização.

## Regras comerciais preservadas

Tarifas das seis modalidades e mínimos exatos; cliente vê só preço final;
SOU EMPRESA sem contrato inalterado; contrato ativo fatura e demais
estados pagam individual com aviso literal; limite completo e 5
proteções; deslocamento 2 km grátis + R$ 0,50/km (R$ 0,00 sem posição
válida); recusar sem punição; carteiras/históricos separados; histórico
antigo fora do saldo real; fidelidade empresarial só contagem; espera
medida sem cobrar; dinâmica nova inativa; reservadas fora (ida e volta,
equipe, comissão/divisão).

## Rollback

`900_rollback_test_only.sql` apaga as 31 tabelas e funções auxiliares no
teste, com autorização expressa e backup prévio. Nunca em produção.
