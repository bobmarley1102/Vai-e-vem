# VAI E VEM — Destaques para revisão das migrações (31 tabelas essenciais)

**Status:** somente disponibilização e revisão. Nada foi executado no
Supabase, nenhuma conexão foi feita com o projeto hospedado, nenhuma
tabela foi criada lá. O ZIP `migracoes-supabase-teste.zip` contém o
conteúdo integral dos arquivos SQL (15 arquivos `000`–`900`) mais
`README.md`, `MANIFEST.md`, `FUTURE_TABLES.md` e este documento.

Validação local já feita (2026-12-15, Postgres descartável, sem conectar
no Supabase): os 15 arquivos passaram na ordem, incluindo testes de
segurança (`130`, corrigido para registrar "negado (esperado)" sem
abortar) e rollback (`900`); 31 tabelas, RLS habilitado e forçado em
31/31, 39 políticas, anônimo negado. PostGIS real, `auth.uid()` do
Supabase e disponibilidade das extensões no plano gratuito só se provam
na aplicação autorizada no ambiente de teste.

Regra geral de acesso (arquivo `090_rls_policies.sql`):

- RLS **habilitado e forçado** nas 31 tabelas; **padrão negar** — sem
  política, sem acesso pelo app.
- Papel **anônimo**: `revoke all on all tables in schema public from anon`
  — nenhum acesso a nenhuma tabela.
- Papel **autenticado**: grants mínimos por tabela (ver coluna "Grant"
  abaixo); mesmo com grant, a política RLS filtra quais linhas aparecem.
- **Nenhuma política de DELETE** existe para o app em nenhuma tabela.
- Escrita financeira/crítica não tem política para o app: só função de
  servidor (Edge Function com `service_role` conferindo quem chamou, ou
  função transacional revisada). `service_role` ignora RLS no Supabase —
  por isso ele só pode existir dentro das funções de servidor, nunca no
  app, no repositório ou no chat.

---

## 1. As 39 políticas RLS, tabela por tabela

Todas as políticas são `to authenticated`. "Negado" abaixo significa:
sem política para aquela operação, o app não consegue fazê-la (mesmo
autenticado), salvo função de servidor.

| # | Tabela | Grant (authenticated) | Políticas (nome — operação — quem/condição) | Negado ao app |
|---|---|---|---|---|
| 1 | `pessoa` | select, update | `pessoa_select_propria_ou_admin` — SELECT — própria (`auth_user_id = auth.uid()`) ou admin; `pessoa_update_propria_ou_admin` — UPDATE — própria ou admin | insert, delete; ver/editar outra pessoa |
| 2 | `perfil_passageiro` | select, update | `perfil_passageiro_select` — SELECT — próprio ou admin; `perfil_passageiro_update` — UPDATE — próprio ou admin | insert, delete; perfil de outro |
| 3 | `perfil_profissional` | select, update | `perfil_profissional_select` — SELECT — próprio ou admin; `perfil_profissional_update` — UPDATE — próprio ou admin. **Cliente não lê esta tabela**: nome + placa vêm por função de servidor do serviço designado | insert, delete; cliente ver perfil completo |
| 4 | `vinculo_perfis` | select | `vinculo_select_proprio_ou_admin` — SELECT — vínculo da própria pessoa ou admin | insert/update/delete (criação só por função de servidor após códigos válidos) |
| 5 | `codigo_verificacao` | **nenhum grant** | **nenhuma política** — negado por completo ao app | tudo; só função de servidor lê/grava (código guardado como hash) |
| 6 | `veiculo` | select, insert, update | `veiculo_select` — SELECT — próprio ou admin; `veiculo_insert_proprio` — INSERT — só para o próprio perfil profissional; `veiculo_update_proprio_ou_admin` — UPDATE — próprio ou admin | delete; veículo de outro profissional |
| 7 | `documento_profissional` | select, insert | `documento_select` — SELECT — próprio profissional ou admin; `documento_insert_proprio` — INSERT — próprio, já nascendo `pendente` e sem analisador | update/delete; **passageiro/empresa nunca veem CNH/CRLV**; aprovar/recusar só função do admin |
| 8 | `analise_profissional` | select | `analise_select` — SELECT — próprio ou admin | insert/update/delete (sem autoaprovação; escrita só função do admin) |
| 9 | `empresa` | select, update | `empresa_select` — SELECT — empresa do responsável, admin ou suporte; `empresa_update_propria_ou_admin` — UPDATE — própria ou admin | insert, delete; empresa de outro responsável |
| 10 | `solicitacao_contrato` | select, insert | `solicitacao_contrato_select` — SELECT — própria empresa, admin ou suporte; `solicitacao_contrato_insert_propria` — INSERT — própria empresa, solicitante é a própria pessoa, nasce `solicitado` sem análise | update/delete; decidir (aprovar/recusar) só função do admin |
| 11 | `contrato_empresarial` | select | `contrato_select` — SELECT — própria empresa, admin ou suporte | insert/update/delete — **empresa nunca edita limite, condições ou situação** |
| 12 | `contrato_evento` | select | `contrato_evento_select` — SELECT — admin ou empresa dona do contrato | insert/update/delete (histórico só por função do admin) |
| 13 | `alerta_admin` | select, update | `alerta_admin_select` — SELECT — só admin; `alerta_admin_update_lido` — UPDATE — só admin (marcar lido) | insert/delete; qualquer não-admin nem vê |
| 14 | `solicitacao` | select | `solicitacao_select` — SELECT — passageiro solicitante, empresa solicitante, profissional designado, profissional com **oferta pendente e não expirada** daquela solicitação, admin ou suporte | insert/update/delete — criar, cancelar e transições só por função de servidor |
| 15 | `parada` | select | `parada_select` — SELECT — admin ou parte da solicitação (passageiro/empresa/profissional designado) | insert/update/delete |
| 16 | `oferta_despacho` | select | `oferta_select_propria_ou_admin` — SELECT — profissional ofertado ou admin | insert/update/delete — **aceitar/recusar só por função de servidor (aceite atômico)** |
| 17 | `evento_solicitacao` | select | `evento_select` — SELECT — admin, suporte ou parte da solicitação | insert/update/delete (eventos só pelo servidor) |
| 18 | `prova_entrega` | select | `prova_select` — SELECT — admin ou parte da solicitação | insert/update/delete (registro da prova só pelo servidor) |
| 19 | `presenca_profissional` | select | `presenca_select` — SELECT — próprio profissional, admin, ou passageiro/empresa **do serviço ativo designado** (`aceita`/`a_caminho_retirada`/`chegou_retirada`/`em_andamento`) | insert/update/delete — escrita da presença só por função que confere online/em serviço; localização nunca pública |
| 20 | `registro_chegada` | select | `chegada_select` — SELECT — admin, profissional ou solicitante da solicitação | insert/update/delete (CHEGUEI só pelo servidor) |
| 21 | `medicao_espera` | select | `espera_select` — SELECT — admin ou parte da solicitação | insert/update/delete; espera é **medida sem cobrar** até a regra ser decidida |
| 22 | `carteira` | select | `carteira_select_propria_ou_admin` — SELECT — dono do perfil (passageiro **ou** profissional, separados) ou admin | insert/update/delete — **saldo nunca é escrito pelo app** |
| 23 | `movimentacao_financeira` | select | `movimentacao_select` — SELECT — admin ou dono da carteira | insert/update/delete — livro-razão imutável para o app |
| 24 | `fidelidade_contagem` | select | `fidelidade_select` — SELECT — passageiro dono, empresa dona ou admin | insert/update/delete (contagem só pelo servidor; empresarial é só contagem até a fórmula ser aprovada) |
| 25 | `periodo_faturamento` | select | `periodo_select` — SELECT — admin, suporte ou empresa dona do contrato | insert/update/delete (fechamento só pelo servidor/admin) |
| 26 | `item_faturavel` | select | `item_faturavel_select` — SELECT — admin, suporte ou empresa dona do contrato | insert/update/delete |
| 27 | `fatura` | select | `fatura_select` — SELECT — admin, suporte ou empresa dona do contrato | insert/update/delete |
| 28 | `pagamento_fatura` | select | `pagamento_select` — SELECT — admin ou empresa dona do contrato da fatura | insert/update/delete — registro de pagamento só função do admin; envio de comprovante pela empresa é restritivo por padrão (decisão pendente) |
| 29 | `admin_usuario` | select (filtrado) | `admin_usuario_select_admin` — SELECT — só quem já é admin | insert/update/delete — **sem autopromoção**; bootstrap e alterações só pelo procedimento controlado de Carlos |
| 30 | `auditoria` | select (filtrado) | `auditoria_select_admin` — SELECT — só admin | insert/update/delete pelo app |
| 31 | `configuracao_sistema` | select (filtrado) | `configuracao_select_admin` — SELECT — só admin. App comum não lê regra interna: vê preço final / valor a receber | insert/update/delete — nova versão de tarifa só função do admin, auditada |

Contagem: 2+2+2+1+0+3+2+1+2+2+1+1+2+1+1+1+1+1+1+1+1+1+1+1+1+1+1+1+1+1+1
= **39 políticas**. Única tabela sem política e sem grant:
`codigo_verificacao` (intencional, padrão negar).

Ponto de atenção já marcado no arquivo `090`: as políticas de UPDATE de
`pessoa`, `perfil_passageiro`, `perfil_profissional`, `empresa` e
`veiculo` permitem atualizar a própria linha, mas ainda **não limitam
quais campos** podem mudar (ex.: `situacao`, `auth_user_id`,
`pessoa_id`, `situacao_aprovacao`). Sem uma trava adicional
(trigger/função) na integração, a escrita de perfil deve passar por
função de servidor. Isso está registrado como risco no item 5.

---

## 2. Funções auxiliares utilizadas pelas políticas

Definidas no início de `090_rls_policies.sql`. Todas são
`language sql stable security definer` com `search_path = public, pg_temp`
travado (proteção contra sequestro de schema), somente leitura da sessão.
Execução revogada de `public` e `anon`; concedida só a `authenticated`
(necessário para as políticas avaliarem).

| Função | Retorna | Como decide |
|---|---|---|
| `pessoa_atual_id()` | uuid ou null | `pessoa` com `auth_user_id = auth.uid()` e `situacao = 'ativa'` |
| `perfil_passageiro_atual_id()` | uuid ou null | perfil passageiro da pessoa da sessão, pessoa ativa e perfil `ativo` |
| `perfil_profissional_atual_id()` | uuid ou null | perfil profissional da pessoa da sessão, pessoa ativa (não exige aprovação — aprovação é conferida no despacho/online pela função de servidor) |
| `empresa_atual_id()` | uuid ou null | empresa ativa cujo `responsavel_perfil_id` é o perfil passageiro da sessão (`limit 1` — uma empresa por responsável nesta etapa; ver risco no item 5) |
| `eh_admin()` | boolean | existe linha ativa em `admin_usuario` com `auth_user_id = auth.uid()` e `papel = 'administrador'` |
| `eh_suporte()` | boolean | idem, `papel = 'suporte'` (suporte futuro; nenhuma conta nasce suporte) |

Observações de revisão:

- `security definer` faz a função ler as tabelas ignorando o RLS do
  chamador — é o que permite conferir identidade sem recursão de
  políticas. O risco é controlado porque as funções só leem a própria
  sessão (`auth.uid()`), não recebem parâmetros e têm `search_path`
  travado.
- Se a pessoa não existir, estiver bloqueada ou não tiver o perfil,
  as funções retornam `null`/`false` e as políticas negam — falha
  fechada.
- `auth.uid()` é fornecido pelo Supabase Auth; na validação local foi
  usado substituto. O comportamento real só se prova na aplicação
  autorizada no teste.

---

## 3. Restrições e índices que protegem contratos, ofertas e lançamentos

### Contratos empresariais (`030`, `040`, `070`)

- **Um contrato ativo por empresa**:
  `contrato_um_ativo_por_empresa_idx` — índice único parcial em
  `contrato_empresarial (empresa_id) where situacao = 'ativo'`.
- Situações fechadas: contrato só `ativo`/`vencido`/`suspenso`/
  `nao_aprovado`; solicitação de contrato só
  `solicitado`/`em_analise`/`aprovado`/`recusado`.
- `limite_credito_centavos >= 0`, `prazo_pagamento_dias >= 0`,
  `vigencia_fim >= vigencia_inicio`,
  `modalidades_autorizadas` só pode conter
  `economica`/`normal`/`urgente`.
- `empresa.documento_empresa` único; responsável obrigatório
  (`responsavel_perfil_id` FK `on delete restrict` — não apaga perfil
  com empresa).
- Na solicitação: `forma_pagamento = 'contrato'` **se e somente se**
  `contrato_id` preenchido; exatamente um solicitante (passageiro **ou**
  empresa); modalidade empresarial só em `entrega_empresarial`.
- Um período **aberto** por contrato:
  `periodo_um_aberto_por_contrato_idx`; `fim >= inicio`. Sobreposição
  de períodos do mesmo contrato é conferida na função de
  abertura/fechamento em transação (trava de exclusão exigiria
  `btree_gist` — ponto de revisão registrado no arquivo `070`).
- Histórico do contrato em `contrato_evento` (tipos fechados, incluindo
  `novo_limite`, `suspensao`, `reativacao`, `negociacao`) e
  `alerta_admin` com índice de não lidos — novo limite e alertas só por
  função do administrador; a empresa não tem escrita em nenhuma dessas
  tabelas (item 1).
- O que a estrutura **não** faz sozinha: conferir se o contrato está
  ativo/limite suficiente no ato do pedido e bloquear faturamento ao
  atingir o limite são regras da função de servidor (item 4); as
  tabelas garantem unicidade, estados válidos e histórico.

### Ofertas de despacho (`040`)

- **Um único vencedor por solicitação**:
  `oferta_aceita_unica_idx` — índice único parcial em
  `oferta_despacho (solicitacao_id) where resposta = 'aceita'`. Mesmo
  com dois aceites simultâneos, o banco aceita só um.
- **Uma oferta ativa por profissional na mesma solicitação**:
  `oferta_ativa_unica_idx` — único parcial
  `(solicitacao_id, profissional_id) where resposta = 'pendente'`.
- `expira_em > ofertada_em`; respostas só
  `pendente`/`aceita`/`recusada`/`expirada`/`substituida`;
  `distancia_retirada_m >= 0`; índice
  `oferta_profissional_idx (profissional_id, resposta, expira_em)` para
  listar ofertas vigentes do profissional.
- Paradas: `unique (solicitacao_id, ordem)`, `ordem >= 1`.
- Prova de entrega: `solicitacao_id` único (uma prova por solicitação).
- Limites do pedido no banco: peso `1–20000` g (20 kg), dimensões
  40×40×35 cm via check no jsonb, moto com exatamente 1 passageiro,
  distância/preço/desconto/deslocamento não negativos,
  `dinamica_percentual between 0 and 25`, Urgente negociado exige
  dinâmica 0, `regra_tarifaria_versao > 0` (preço congelado com a versão
  da regra).
- Índice geográfico `solicitacao_origem_gist_idx` (GiST sobre
  `origem_posicao`) e `presenca_posicao_gist_idx` para proximidade —
  dependem de PostGIS real no Supabase (risco no item 5).

### Lançamentos financeiros (`060`, `070`, `080`)

- Carteira com **exatamente um dono**: check XOR entre
  `perfil_passageiro_id` e `perfil_profissional_id`, tipo coerente com
  o dono, e cada perfil único (uma carteira de passageiro e uma de
  profissional por pessoa, separadas). Saldo em centavos
  (`saldo_centavos`), sem escrita pelo app.
- Livro-razão `movimentacao_financeira`: `valor_centavos > 0`, tipos só
  `credito`/`debito`/`estorno`, origem em lista fechada,
  **`chave_idempotencia` única** (reprocessar não duplica lançamento),
  estorno exige referenciar a movimentação original
  (`estorna_movimentacao_id`), `saldo_apos_centavos` registrado,
  FKs `on delete restrict` (não apaga carteira/movimentação com
  histórico). Imutabilidade para o app vem de não haver
  insert/update/delete (item 1); correção é novo lançamento de estorno
  pela função de servidor.
- Faturamento — proteções estruturais das 5 proteções:
  `item_faturavel.solicitacao_id` **único** (entrega concluída entra uma
  vez só, mesmo reprocessando); `fatura.periodo_id` único e
  `fatura.numero` único; estados de fatura fechados
  (`aberta`/`gerada`/`bloqueada`/`parcialmente_paga`/`paga`/`atrasada`);
  `pagamento_fatura.valor_centavos > 0`, forma em lista fechada,
  **`chave_idempotencia` única** (pagamento não duplica); valores nunca
  negativos. Conferência do demonstrativo
  (`demonstrativo_conferido_por/em`), geração e bloqueio têm campos
  próprios; quem grava é a função do administrador.
- Fidelidade: contagem única por passageiro/período e por
  empresa/período (índices únicos parciais), exatamente um dono,
  `concluidos_qtd >= 0`.
- Administração/configuração: `admin_usuario.auth_user_id` único,
  papel só `administrador`/`suporte`; `configuracao_sistema`
  `unique (chave, versao)` com `versao > 0` (tarifa versionada, nunca
  sobrescrita); índices de auditoria por entidade e data.
- Identidade: `pessoa.auth_user_id` único, `email_login` único com
  formato mínimo, `whatsapp_login` único, um perfil de cada tipo por
  pessoa (`pessoa_id` único em cada perfil), vínculo único nos dois
  lados, código de verificação só como hash com expiração posterior à
  criação e contador de tentativas.
- GPS/chegada: presença uma linha por profissional (PK), em serviço
  exige solicitação atual; um `registro_chegada` e uma `medicao_espera`
  por solicitação (únicos); espera sem minutos grátis fixados (nulo, regra pendente) e valor
  cobrado nulo até a regra ser decidida.

---

## 4. Pontos que ainda dependem de funções de servidor

As migrações criam tabelas, travas e leitura segura. **Nenhuma função de
servidor foi escrita ainda** — são a etapa seguinte, após revisão e
autorização. Sem elas, o app não cria pedido, não aceita oferta e não
movimenta dinheiro, porque essas escritas estão negadas ao app de
propósito. Cada função deverá: conferir quem chamou (sessão/perfil/
admin), validar estado atual, executar em transação quando houver
dinheiro/disputa, gravar evento/auditoria e usar chave de idempotência
onde houver lançamento.

| Função de servidor necessária | Por que o app não pode fazer direto |
|---|---|
| Cadastro de pessoa/perfis e vínculo seguro (códigos por e-mail/WhatsApp, validade, limite de tentativas) | `codigo_verificacao` é negada ao app; vincular por nome/e-mail/telefone iguais é proibido; criar perfil precisa amarrar `auth_user_id` sem duplicar pessoa |
| Visão segura do profissional designado (nome + placa) | Cliente não lê `perfil_profissional`/`veiculo` completos; CNH/CRLV nunca ao cliente |
| Aprovação/recusa/bloqueio de profissional e análise de documentos | Sem autoaprovação; escrita em `analise_profissional`/`documento_profissional` negada ao app |
| Cálculo de preço (tarifa, dinâmica, fidelidade PF, deslocamento, Urgente negociado) e criação da solicitação com preço congelado | Preço nunca vem do cliente; regra interna não é lida pelo app; distância/rota reais, nunca inventadas |
| Verificação de contrato/limite no pedido (ativo fatura; demais estados individual com aviso literal; maior que saldo individual só ela; limite atingido bloqueia faturamento e alerta admin) | Empresa não edita contrato/limite; conferência precisa ser atômica com a criação do pedido para não furar o limite em concorrência |
| Despacho por proximidade (elegíveis, raio/validade — valores aguardando decisão) e aceite/recusa atômicos | Um vencedor só; recusar sem punição; oferta expira; profissional só aceita oferta própria e vigente |
| Transições da solicitação (a caminho, chegou, coletou/embarcou, concluída, cancelada) e eventos | Estado não pode pular etapas nem ser forjado; cada transição grava evento com horário do servidor |
| Presença GPS (online/offline, posição só online/em serviço) e acompanhamento | Posição forjada ou fora de serviço quebra proximidade, deslocamento e privacidade |
| Botão CHEGUEI e medição de espera | Horário do servidor, distância do ponto e 2 min grátis; cobrança continua **sem cobrar** até Carlos decidir a regra em conflito |
| Deslocamento real (2 km grátis + R$ 0,50/km excedente; R$ 0,00 sem posição válida) | Calculado da posição real do profissional; cliente não informa nem altera |
| Prova de entrega (registro e link temporário da foto) | Foto em armazenamento privado; cliente lê só a do próprio pedido, por link curto |
| Carteiras: crédito/débito/estorno, saldo e conferência com livro-razão | Dinheiro só pelo servidor, idempotente, histórico antigo separado do saldo real |
| Contagem de fidelidade (PF aplicada; empresarial só contagem) | Contagem não pode ser inflada pelo app; fórmula empresarial pendente de aprovação |
| Fechamento por contrato, demonstrativo, geração/bloqueio de fatura, atraso automático, registro de pagamento parcial com comprovante | As 5 proteções e o fechamento conforme cada contrato exigem transação e conferência do administrador |
| Novo limite/suspensão/reativação de contrato e alertas ao admin | Só administrador; empresa nunca aumenta o próprio crédito |
| Nova versão de tarifa/dinâmica/configuração | Só administrador, versionada e auditada; grade nova de dinâmica segue inativa até percentuais serem decididos |
| Auditoria de operações críticas | App não escreve auditoria (não pode apagar o próprio rastro) |
| Futuro, fora desta migração: compartilhamento de viagem, push FCM, PIX | Tabelas futuras (10) não criadas; dependem de decisões e autorizações próprias |

---

## 5. Riscos conhecidos — integração de perfis e armazenamento de documentos

### Integração de perfis (identidade)

1. **Duas portas de entrada, uma pessoa só.** Passageiro entra por
   e-mail e profissional direto por WhatsApp, mas `pessoa` é única e
   cada perfil é único por pessoa. O risco é a mesma pessoa criar duas
   contas (uma por canal) e depois precisar vincular. A estrutura
   suporta vínculo (`vinculo_perfis` único nos dois lados), mas a
   **fusão de contas duplicadas ainda não está desenhada**: históricos,
   carteiras e avaliações de contas duplicadas não podem ser misturados
   sem regra aprovada. Vincular exige confirmação segura nos dois
   canais — nunca só nome/e-mail/telefone iguais.
2. **Canal WhatsApp ainda sem decisão/custo.** Verificação real por
   WhatsApp/SMS pode custar por mensagem e precisa de cotação;
   automação não oficial é proibida (risco de bloqueio do número).
   Piloto com conferência manual do administrador (R$ 0) é a
   recomendação registrada. Sem canal definido, o cadastro profissional
   real não fecha — no teste, códigos são fictícios.
3. **Campos editáveis de perfil sem trava de coluna.** As políticas de
   UPDATE da própria linha (item 1) não impedem, por si sós, alterar
   campos sensíveis (`situacao`, `auth_user_id`, `pessoa_id`,
   `situacao_aprovacao`, `responsavel_perfil_id`). Antes de liberar
   escrita direta do app, é preciso trigger/função limitando campos
   seguros — ou manter toda escrita de perfil por função de servidor.
   Este é o risco de segurança mais importante desta revisão.
4. **`empresa_atual_id()` assume uma empresa por responsável**
   (`limit 1`). Se um responsável tiver duas empresas, o app enxerga só
   uma. Múltiplas empresas por responsável exigem redesenho da função e
   das políticas que a usam.
5. **Migração dos cadastros atuais ainda não autorizada nem desenhada
   em detalhe.** Contas locais dos APKs (senha só como resumo local)
   não viram credencial do servidor; histórico antigo entra separado do
   saldo real (tabela futura `historico_antigo_importado`). Nada disso
   está nestas migrações.
6. **Bootstrap do administrador.** Nenhuma conta nasce admin; Carlos
   cria a própria conta, ativa 2FA e cadastra o próprio
   `auth_user_id` em `admin_usuario` pelo roteiro conferido. Se esse
   passo for feito errado (conta errada), o acesso administrativo fica
   com a conta errada — conferir antes de qualquer dado real. Recuperação
   em perda de celular/2FA depende de códigos de reserva fora do celular
   (documento de revisão das 41 tabelas); não há porta dos fundos do
   desenvolvedor.
7. **Suporte futuro já tem leitura ampla** em empresa/contrato/
   solicitação/evento/faturamento pelas políticas `eh_suporte()`.
   Nenhuma conta suporte existe hoje; antes de criar uma, Carlos deve
   aprovar exatamente o que suporte pode ver.

### Armazenamento de documentos

1. **Buckets ainda não existem.** `100_storage_policies.sql` está
   **totalmente comentado e com trava**: nenhum bucket privado
   (`documentos-profissional`, `provas-entrega`, `comprovantes-fatura`,
   `fotos-perfil`) é criado por estas migrações. Sem essa etapa separada
   e autorizada, documento/foto/comprovante não têm onde ficar — as
   tabelas guardam só caminho/situação.
2. **CNH/CRLV são dados sensíveis (LGPD).** As políticas da tabela já
   negam leitura a passageiro/empresa, mas a proteção real do arquivo
   depende das políticas de `storage.objects` espelhando o dono pelo
   primeiro segmento do caminho, bucket privado, nome aleatório e link
   temporário curto só para quem deve ver. Essas políticas ainda serão
   escritas e testadas (permitido × negado) em etapa separada.
3. **Upload sem validação desenhada ainda.** Tipo de arquivo, tamanho,
   imagem válida e antivírus não estão nas migrações; a função de
   servidor de upload precisará validar antes de aceitar, senão o
   armazenamento vira depósito de arquivo arbitrário.
4. **Prova de entrega e comprovante têm donos diferentes.** Foto da prova
   é lida pelo cliente do pedido; comprovante de fatura é do
   administrador (envio pela empresa é decisão pendente). Misturar
   pastas/permissões vazaria documento de um para outro — pastas
   separadas por finalidade já estão previstas no arquivo `100`.
5. **Retenção/exclusão de arquivos** segue a política proposta no
   documento de revisão (documento só enquanto necessário, financeiro
   preservado) e ainda depende de decisão de Carlos; apagar a linha da
   tabela não apaga o arquivo sozinho — o expurgo precisa cobrir os dois.
6. **Backup de arquivos é separado do banco.** Dump SQL não inclui os
   arquivos privados; a rotina de backup precisa copiar o armazenamento
   com hashes e testar restauração (plano já documentado; gratuito sem
   backup automático).

### Riscos restantes gerais

- **PostGIS/extensões no plano gratuito** e `auth.uid()` real só se
  provam na aplicação autorizada no teste; se `000_extensions.sql`
  falhar lá, parar e reportar antes de seguir.
- **Sobreposição de períodos de faturamento** é conferida na função de
  servidor, não por trava do banco (item 3) — a função precisa ser
  transacional e testada sob concorrência.
- **Estorno financeiro** tem estrutura (referência ao original +
  idempotência), mas o desenho final (quem autoriza, prazos, saldo
  negativo) é da função financeira, ainda não escrita.
- **Pausa do Supabase gratuito** em semana de pouca atividade e limites
  de mensagens/banco em escala (50 no limite, 100 estoura nas premissas)
  continuam valendo para o teste/piloto.

---

## Próxima trava

Revisão de Carlos sobre este pacote. Aplicar qualquer arquivo no
Supabase de teste continua exigindo **autorização expressa separada**,
pelo acesso dele, arquivo por arquivo na ordem do README, parando no
primeiro erro, com backup prévio e testes de segurança. Funções de
servidor, buckets de documentos, integração do app, piloto, produção,
migração de cadastros e serviços pagos são etapas próprias, cada uma com
autorização própria.


---

## Revisão de segurança de Carlos — 7 pontos tratados (nova revisão)

Esta seção prevalece sobre qualquer afirmação anterior deste documento
que apontava os itens abaixo como pendentes.

1. **Campos protegidos corrigidos.** Grants do app viraram **por coluna**
   em `090`: pessoa só `nome`; passageiro só `telefone`/`foto_caminho`;
   profissional só `meta_diaria_centavos`; veículo só `modelo`/`cor`
   (cadastro nasce `ativo=false`); empresa só `nome_fantasia`; alerta só
   `lido_em`. Novo `095` adiciona triggers que rejeitam, para
   `authenticated`, qualquer mudança em situação, aprovação,
   `auth_user_id`, e-mail/WhatsApp de login, categoria, online,
   contadores, avaliações, placa/tipo/ativo, responsável/documento da
   empresa e demais campos protegidos — mesmo se um grant amplo for
   concedido por engano. Escrita crítica (vínculo, código, análise,
   contrato, solicitação/oferta/evento/prova, presença/chegada/espera,
   carteira/livro-razão, fidelidade, faturamento, auditoria) é rejeitada
   para o app por trigger; só função de servidor grava. Políticas RLS
   continuam **39**; a proteção nova é grant por coluna + trigger.
   Testes em `130` provam campo seguro permitido e protegido negado.
2. **Funções de servidor detalhadas** em `FUNCOES_SERVIDOR.md`: ordem
   obrigatória de validação (auth.uid, resolução de perfil, papel,
   propriedade, estado, regra recalculada, transação/trava,
   idempotência, auditoria, resposta mínima, falha fechada) e tabela
   função a função. Nenhuma função foi escrita nesta etapa.
3. **Espera sem regra definitiva.** `medicao_espera.minutos_gratis`
   agora é **nulo** por padrão, seed `espera` traz
   `minutos_gratis: null` e `regra_definida: false`, e trava de banco
   exige `valor_cobrado_centavos` e `regra_versao` nulos nesta etapa.
   CHEGUEI preserva apenas medição bruta, sem cobrança, até Carlos
   decidir. Nenhum "2 minutos" está fixado como regra comercial.
4. **Uma empresa por responsável: limitação do teste, revisável.**
   Não é necessidade comercial definitiva. Para o MVP de teste ela é
   mantida e agora explícita com índice único em
   `empresa.responsavel_perfil_id`, para `empresa_atual_id()` nunca
   escolher uma empresa arbitrária. Se Carlos quiser várias empresas
   por pessoa, migração futura cria `empresa_membro`
   (pessoa/empresa/papel), remove o índice único e troca a função por
   conferência de associação em cada política/função. Decisão dele:
   manter 1:1 no piloto ou já desenhar associação múltipla.
5. **Documentos/arquivos detalhados** em `100` (continua comentado e
   travado): buckets privados `documentos-profissional`,
   `comprovantes-pagamento`, `provas-entrega` e `fotos-perfil`, caminho
   por dono com nome aleatório, quem insere/lê por bucket, link
   temporário curto emitido só pelo servidor, validação de
   tipo/tamanho/assinatura do arquivo, retenção/expurgo, backup de
   arquivos separado com hash e auditoria de acesso a CNH/CRLV.
6. **Concorrência preparada:** `140_concurrency_tests.sql` prova as
   travas únicas (um vencedor de oferta, item faturável único, fatura
   única por período, pagamento e lançamento idempotentes, livro-razão
   imutável) com dados fictícios e rollback; `CONCORRENCIA.md` traz o
   roteiro de sessões paralelas para aceite, limite empresarial,
   pagamento duplicado e saldo quando as funções existirem, com
   critérios de aceite (zero duplicidade/estouro/aceite duplo).
7. **Sem autopromoção, saldo indevido ou tarifa retroativa:**
   `admin_usuario` sem escrita pelo app e com trigger anti-autopromoção;
   saldo/livro-razão sem escrita pelo app, livro-razão/auditoria/
   configuração imutáveis por `UPDATE`/`DELETE` para qualquer papel;
   nova configuração só por servidor/admin, versão maior e vigência
   não retroativa, com snapshot de preço/versão em cada solicitação.

Restam decisões de Carlos: manter 1 empresa por responsável no piloto
ou associação múltipla futura; regra da espera; envio de comprovante
pela empresa; exposição de foto de perfil; retenções; e aprovação
desta nova revisão antes de qualquer execução no teste.
