# VAI & VEM INTEGRADO v1.3.1 — Preparação detalhada de implantação da Etapa 2 (Supabase + FCM)

**Data:** 2026-12-15 · **Status:** somente preparação/planejamento detalhado. Carlos aprovou a **escolha dos provedores e a arquitetura**: **Supabase como banco de dados e plataforma principal** e **Firebase Cloud Messaging (FCM) exclusivamente para notificações push**, priorizando planos gratuitos.

> **Esta aprovação NÃO autoriza** contratação, cadastro de cartão, criação de infraestrutura/contas, implementação/programação, migração ou publicação. Cada etapa seguinte aguarda autorização expressa de Carlos (sequência com travas na §10). Nenhuma conta foi criada e nenhum código do protótipo/APKs foi alterado para produzir este documento.

**Referências:** `planejamento-gps-etapa2-firebase-vs-supabase.md`, `gps-etapa-2-tempo-real.md`, `plano-tecnico-v1.3.1-integrado.md`, `documento-principal-vai-e-vem.md`, `consolidacao-documentacao-v1.3.1.md`, `distribuicao-apk-sem-play-store.md`. Modos de operação aprovados ("Essa vai ser a nossa ver"), tarifas e regras preservadas; nenhuma regra nova é criada aqui.

**Regras vigentes que a implantação deve respeitar (resumo):**
- Um app, dois ambientes; cadastros independentes (passageiro por e-mail, profissional direto por WhatsApp), adicionar perfil nos dois sentidos, vinculação só com confirmação segura de identidade (nunca só nome/e-mail/telefone iguais), alternância só vinculado + profissional aprovado.
- Carteiras, históricos, avaliações e financeiro **separados por perfil**; histórico financeiro antigo separado do saldo real disponível (migrado é só registro, nunca saldo sacável).
- Tarifas preservadas; cliente vê só preço final, nome e placa; CNH/CRLV nunca exibidos ao cliente; recusar sem punição; aceite atômico; sem negociação de preço.
- Contrato Empresarial protegido: SOU EMPRESA sem contrato inalterado, verificação automática, 5 proteções, regra completa do limite de crédito, fechamento conforme cada contrato, sem autoaprovação de crédito. Fidelidade empresarial **sem desconto** até fórmula aprovada por Carlos.
- Deslocamento: 2 km grátis + R$ 0,50/km excedente proporcional, uma vez só; sem GPS real + servidor, R$ 0,00 — nunca inventar posição, distância ou preço.
- Espera: botão CHEGUEI mede; cobrança segue em conflito (R$ 10,00/30 min proporcional ao segundo × proporcional ao valor da solicitação) — medir sim, cobrar só após decisão. Taxa de cancelamento indefinida.
- Funcionalidades reservadas fora (ida e volta, equipe, comissão, financeiro avançado) sem autorização específica. Distribuição inicial por APK direto, PWA complementar, Play/AAB no futuro.
- Carlos é dono/administrador: contas, código-fonte, banco, servidor, painel e chave de assinatura sob controle dele.

> **Limites/preços:** números de planos gratuitos conferidos em 2026-12-15 no planejamento comparativo; planos mudam — **reverificar nas páginas oficiais antes de criar contas ou qualquer gasto**. Nenhum valor aqui autoriza contratação ou cadastro de cartão.

---

## 1. Estrutura das contas em nome de Carlos

### 1.1 Princípio
Tudo nasce em contas de Carlos, com ele como **proprietário (Owner)** desde o primeiro dia. Desenvolvedor entra como convidado com acesso limitado e revogável (§8). Nenhum serviço essencial fica na conta pessoal de desenvolvedor, agência ou terceiro. Nenhum cartão é cadastrado nesta fase; planos gratuitos primeiro.

### 1.2 Contas previstas (criar só com autorização, uma a uma)

| Conta | Dono | Uso | Plano inicial | Cartão? |
|---|---|---|---|---|
| E-mail principal do projeto (conta Google de Carlos ou e-mail dele) | Carlos | Identidade-mãe: recuperação, avisos de cota/pausa, proprietário das demais | Gratuito | Não |
| **Supabase** (organização `VAI E VEM` / Grupo Empresarial CJ, a confirmar) | Carlos (Owner) | Banco Postgres, Auth, Realtime, Edge Functions, Storage | Free (2 projetos ativos) | Não |
| **Firebase** (projeto só para FCM, ex.: `vai-e-vem-push`) | Carlos (Owner, mesma conta Google) | **Somente FCM** (push Android); sem RTDB/Firestore/Functions/Storage | Spark (gratuito) | Não |
| Repositório de código (ex.: GitHub) em conta/organização de Carlos | Carlos | Código-fonte, migrações SQL, documentação, backups de configuração | Gratuito | Não |
| Hospedagem estática gratuita (só se autorizada) | Carlos | PWA, página de compartilhamento, link do APK | Gratuito | Não |
| Google Play Console | Carlos | Publicação futura (US$ 25 adiado) | — | Só no futuro, com autorização |
| PIX/pagamentos, WhatsApp Business, domínio | Carlos | Futuro, item a item | A cotar | Só com autorização |

### 1.3 Organização Supabase
- Organização em nome do projeto/empresa de Carlos; ele como **Owner**; desenvolvedor como **Developer** (ou papel mínimo equivalente) convidado, removível a qualquer tempo.
- **Dois projetos no free = teste e produção** (ex.: `vai-e-vem-teste` e `vai-e-vem-producao`). Atenção: o free permite 2 projetos ativos — usar os dois assim consome a cota inteira; projeto extra exigiria pausar um ou plano pago (decisão futura, sem contratar agora).
- **Região:** escolher a mais próxima dos usuários (Guarulhos/SP) entre as oferecidas no momento da criação — avaliar **South America (São Paulo)** se disponível no free; se não, a região dos EUA mais próxima, registrando latência esperada. Região de projeto Supabase **não muda depois** sem criar projeto novo e migrar: decidir antes de criar produção, testar latência no projeto de teste.
- Nome, região e plano de cada projeto registrados na documentação do projeto (sem segredos).

### 1.4 Projeto Firebase (só FCM)
- Projeto separado, finalidade única: registrar o app Android e enviar push via FCM. **Sem** ativar Realtime Database, Firestore, Cloud Functions, Storage ou Analytics desnecessário — menos superfície, menos custo, menos dependência.
- Carlos como Owner na conta Google dele; desenvolvedor com papel mínimo para configurar FCM, revogável.
- **Sem Blaze, sem conta de faturamento, sem cartão.** Se um dia algo exigir Blaze, é decisão nova com custos item a item.

### 1.5 Identidade, 2FA e recuperação
- E-mail principal sob controle de Carlos, com **verificação em duas etapas (2FA)** ativada em Google, Supabase, repositório e demais contas.
- Códigos de recuperação e senhas guardados por Carlos fora de conversa/documento (gerenciador de senhas dele ou cofre físico); **nenhum segredo é registrado neste documento, no código ou no chat**.
- E-mail de recuperação e telefone de recuperação são de Carlos — nunca do desenvolvedor.
- Avisos de cota, pausa do Supabase free, segurança e faturamento chegam no e-mail de Carlos (ele vê primeiro, não depende de repasse).

### 1.6 Papéis e acesso
- **Carlos:** Owner de tudo + administrador do painel do VAI & VEM (aprova profissionais/contratos, limites, faturas, regras) com auditoria.
- **Desenvolvedor:** acesso técnico mínimo e temporário por serviço, sem propriedade, sem acesso a faturamento, revogável em minutos; acesso ao banco de produção só quando necessário e registrado.
- **Suporte futuro:** papel próprio no painel (permissões limitadas), nunca Owner de infraestrutura.
- Revisão periódica de quem tem acesso (checklist na §8).

### 1.7 Segredos e custódia (sem valores aqui)
- Chaves públicas do app (Supabase anon/publishable key, configuração do Firebase no Android) podem ir no APK — a proteção real é RLS/regras (§4), não esconder chave pública.
- Chaves secretas (Supabase `service_role`, credencial de envio FCM, segredos de Edge Functions) vivem **só** no servidor (variáveis de ambiente das Edge Functions / cofre do provedor), nunca no APK, nunca no repositório, nunca em conversa.
- Chave de assinatura definitiva do APK sob custódia de Carlos (cópias de segurança dele), conforme plano de distribuição; perder a chave = nunca mais atualizar o app instalado.
- Rotação prevista: se um acesso vazar ou um desenvolvedor sair, trocar segredos e revogar acessos seguindo runbook (§8).

---

## 2. Configuração necessária de cada serviço

### 2.1 Supabase — Postgres (banco principal)
- Extensões previstas: **PostGIS** (proximidade/localização), `pgcrypto` (UUIDs/hash de tokens), `pg_trgm` se busca por nome/endereço precisar; outras só com justificativa.
- Todas as tabelas com RLS ativado (§4); funções SQL para operações transacionais críticas (aceite, limite, fechamento) com `security definer` controlado e testado.
- Índices espaciais e de consulta desde o desenho (§3), sem otimização prematura além do necessário.
- Horário sempre do servidor (`timestamptz`, UTC no banco, exibição America/Sao_Paulo).

### 2.2 Supabase — Auth (contas e perfis)
- Passageiro: e-mail + senha (fluxo atual preservado), confirmação de e-mail conforme decisão (custo/limite de e-mail transacional a verificar no free).
- Profissional: cadastro direto por WhatsApp. **Ponto de atenção:** Supabase Auth não envia código por WhatsApp nativamente no free; opções a decidir com Carlos, sem inventar custo: (a) telefone + senha com verificação por código via provedor de SMS/WhatsApp (custo por mensagem, cotar); (b) e-mail interno derivado + senha + verificação do WhatsApp por código enviado pelo canal que Carlos autorizar; (c) na fase piloto, verificação manual pelo administrador. **Nada contratado sem autorização.**
- Vinculação de perfis: código temporário no canal correspondente, validade curta, limite de tentativas, registro de tentativas (anti-fraude); nunca juntar só por nome/e-mail/telefone iguais.
- Recuperação de senha pelo canal do cadastro; sessões com expiração e revogação; bloqueio de tentativas repetidas.
- Usuário do Auth ≠ perfil de negócio: uma pessoa pode ter perfil passageiro e/ou profissional (§3), com históricos/carteiras separados.

### 2.3 Supabase — Realtime
- Canais por solicitação para acompanhamento (Broadcast da posição/estados só para as partes) e Presence/heartbeat para online/offline (§5).
- Postgres Changes só onde fizer sentido (estados da solicitação), com RLS; evitar transmitir cada posição para muitos ouvintes (cota de mensagens, §6).
- Autorização de canal privado: só passageiro/empresa da solicitação, profissional designado e admin entram no canal dela.

### 2.4 Supabase — Edge Functions (servidor)
Funções previstas (código no repositório de Carlos, segredos em variáveis de ambiente):
- `despachar-solicitacao` — elegíveis por proximidade, ofertas com validade, push FCM.
- `aceitar-solicitacao` — aceite atômico + deslocamento real calculado no servidor (rota OSRM) na mesma transação.
- `cheguei` — carimbo de chegada do servidor, distância ao ponto, início da medição de espera (sem cobrar até decisão).
- `compartilhar-viagem` — criar/validar/revogar link expirável.
- `notificar` — envio FCM centralizado (tokens, canais, limpeza de token inválido).
- `fechamento-empresarial` — demonstrativo, fechamento por contrato, 5 proteções, atrasos (também pode ser função SQL agendada; desenho final na implementação autorizada).
- Webhooks/rotinas agendadas (expiração de ofertas, atraso de fatura, limpeza de localização antiga, backup) conforme recursos do free — verificar limites antes de prometer automação.
- `service_role` **somente** dentro das Edge Functions; app nunca recebe essa chave.

### 2.5 Supabase — Storage (documentos e comprovantes)
- Buckets privados separados: documentos de profissional (CNH/CRLV/foto), comprovantes de pagamento, prova de entrega (foto), anexos de ocorrência.
- Acesso por URL temporária assinada e política por dono/admin; **CNH/CRLV nunca retornados ao cliente** (write-only para verificação).
- Limites de tamanho/tipo de arquivo, compressão de foto no app para caber no free (1 GB) e economizar dados.
- Retenção e exclusão conforme LGPD e decisão de Carlos; documento sensível só coletado com finalidade e análise real.

### 2.6 FCM — push Android
- Registrar app Android no projeto Firebase com o **pacote definitivo** — decisão pendente: recomendado `com.vaievem.integrado` (protótipo `com.vaievem.integrado.prototipo` fica como teste). Trocar pacote depois quebra atualização/dados e exige novo registro; decidir **antes** de distribuir amplamente.
- Arquivo de configuração do Firebase (`google-services.json`) tratado como configuração do app (não é segredo), versionado conforme orientação do runbook; credencial de **envio** (service account) é secreta e fica só no servidor.
- Canais de notificação Android separados: solicitação nova (alerta sonoro próprio, prioridade alta), serviço em andamento, avisos gerais — com som próprio do VAI & VEM e respeito às permissões do Android 13+.
- Token FCM por aparelho + perfil, atualizado a cada abertura/login, removido no logout e quando o FCM indicar inválido; um aparelho pode trocar de conta sem vazar push para a conta anterior.
- Push é aviso, não fonte da verdade: ao abrir, o app sempre relê o estado no Supabase (push pode atrasar/cair; solicitação tem validade no servidor).

### 2.7 Photon / OSRM (endereço e rota, gratuitos)
- Continuam como hoje (busca de endereço Photon, rota real OSRM), respeitando limites de uso público: cache de endereços frequentes, debounce, sem Nominatim a cada tecla, `lang=pt` do Photon retorna zero (já conhecido).
- No servidor, rota do deslocamento/despacho também usa OSRM com cache curto por origem/destino arredondados; falha = aviso honesto, sem inventar distância/preço.
- Se o volume um dia exigir serviço de mapa pago ou OSRM próprio, é decisão item a item com autorização — não agora.

### 2.8 Ambientes: teste × produção no free
- Projeto Supabase de **teste** (dados fictícios, pode apagar) e de **produção** (dados reais, backup §7) — os 2 projetos do free.
- Firebase: um projeto pode atender teste e produção com apps/pacotes separados, ou dois projetos gratuitos se Carlos preferir isolamento total — decidir na criação autorizada, sem custo.
- APK de teste aponta para teste; APK de produção aponta para produção; nunca testar com dado real de cliente nem o contrário.
- Configurações (tarifas, dinâmica, raios, validades) versionadas e promovidas de teste para produção com registro de quem aprovou.

---

## 3. Modelo do banco de dados

Desenho lógico para a implementação autorizada depois. Nomes em português, chaves primárias UUID, `criado_em`/`atualizado_em` do servidor em tudo que importa, valores monetários em **centavos inteiros** (sem erro de ponto flutuante), distâncias em metros, coordenadas PostGIS `geography(Point,4326)`. Status sempre de vocabulário único e fechado (os dois apps atuais têm vocabulários incompatíveis — a unificação é aqui).

### 3.1 Pessoas, perfis e vinculação
- `pessoa` — identidade central (id, nome, criado_em). Não guarda carteira nem histórico: isso é do perfil.
- `perfil_passageiro` — pessoa_id, e-mail de login, telefone opcional, foto, fidelidade PF (contagem de concluídos), situação (ativo/bloqueado), avaliação média/contagem próprias.
- `perfil_profissional` — pessoa_id, WhatsApp de login, categoria (motoboy/motorista), situação de aprovação (em análise/aprovado/recusado/bloqueado + justificativa), online/offline, avaliação própria, meta diária opcional.
- `vinculo_perfis` — pessoa_id, perfil_passageiro_id, perfil_profissional_id, método de confirmação, confirmado_em; unicidade impede vincular o mesmo perfil a duas pessoas. Alternância só com vínculo + profissional aprovado (regra no servidor, não só na tela).
- `codigo_verificacao` — destino (e-mail/WhatsApp), finalidade (cadastro/vinculação/recuperação), hash do código (nunca código puro), expira_em, tentativas, usado_em.
- `endereco_favorito`, `configuracao_notificacao` — por perfil, separados.

### 3.2 Veículos e documentos
- `veiculo` — profissional_id, tipo (moto/carro), placa, modelo/cor, ativo. Cliente vê só nome + placa.
- `documento_profissional` — profissional_id, tipo (CNH/CRLV/foto/outro por categoria — lista é decisão de Carlos), caminho no Storage privado, situação da análise, analisado_por/em, validade. **Sem leitura para passageiro/empresa** (§4).

### 3.3 Empresas e contratos
- `empresa` — dados cadastrais, conta empresarial associada (perfil responsável), situação.
- `solicitacao_contrato` — empresa, dados/necessidades/volume estimado, situação (solicitado/em análise/aprovado/recusado), análise do admin.
- `contrato_empresarial` — empresa_id, situação (ativo/vencido/suspenso/não aprovado), modalidades autorizadas, valores/condições negociadas, **limite de crédito**, dia de fechamento, prazo/vencimento, condições próprias de cada contrato (observação vinculante 3). Histórico de alterações em `contrato_evento` (quem, quando, o quê — inclusive novo limite autorizado).
- `limite_uso` derivado transacionalmente das entregas faturáveis do período; aviso ao admin ao atingir registrado em `alerta_admin`.

### 3.4 Solicitações (corridas e entregas)
- `solicitacao` — tipo (corrida/entrega PF/entrega empresarial), modalidade (moto/carro; Econômica/Normal/Urgente), solicitante (perfil passageiro ou empresa + quem solicitou), origem/destino (endereço texto + coordenada), distância de rota (m), preço final (centavos) + versão da regra tarifária usada, fidelidade aplicada (PF), dinâmica aplicada (registro interno, cliente só vê final), deslocamento (distância/valor/posição usada/motivo se R$ 0,00), forma de pagamento prevista (individual/contrato), situação, valido_ate, profissional designado, carimbos (criada, aceita, chegou, coletou/embarcou, concluiu, cancelou + motivo).
  - Situações (vocabulário único): `criada → ofertada → aceita → a_caminho_retirada → chegou_retirada → em_andamento → concluida`, com `cancelada_solicitante`, `cancelada_profissional`, `expirada_sem_aceite`, `recusada` registrada por oferta (não encerra a solicitação).
  - Objeto (entrega): descrição, peso, dimensões, valor declarado — validação 20 kg e 40×40×35 cm no servidor; sem comida; 1 passageiro na moto.
  - Urgente negociado: valor fechado registrado, sem dinâmica, quem negociou.
- `parada` — solicitação_id, ordem, endereço/coordenada, situação; rota total recalculada, base única (sem base por parada).
- `oferta_despacho` — solicitação_id, profissional_id, distancia_retirada_m, ofertada_em, expira_em, resposta (aceita/recusada/expirada) — recusar sem punição e sem efeito em avaliação.
- `evento_solicitacao` — linha do tempo imutável (tipo, ator, horário do servidor, posição/precisão quando relevante, metadados) para suporte, disputa e direito de defesa.
- `prova_entrega` — foto no Storage, código de confirmação opcional (hash), quem recebeu, horário.

### 3.5 Localização e presença
- `presenca_profissional` — **uma linha por profissional**: posição atual (PostGIS), precisão, velocidade/rumo, online, em_servico, atualizado_em (servidor). É a fonte para proximidade e retomada de acompanhamento.
- `localizacao_historico` — trajeto amostrado **só em serviço** (ex.: a cada 30 s ou evento), com retenção curta e expurgo automático (prazo é decisão de Carlos; ver §6 para impacto no free). Não guardar trajeto de profissional offline/aguardando.
- Índices: GiST na posição atual; índice por situação/online; expurgo por data.

### 3.6 Chegada e espera
- `registro_chegada` — solicitação_id, profissional_id, horario_servidor, posição/precisão, distância ao ponto de retirada, dentro_da_tolerancia (raio a decidir). Toque repetido não reinicia.
- `medicao_espera` — início (CHEGUEI válido), fim (embarque/coleta/cancelamento), segundos medidos, minutos grátis aplicados, valor cobrado **nulo enquanto a regra estiver em conflito**; quando Carlos decidir, a regra versionada passa a calcular sem reescrever medições antigas.

### 3.7 Carteiras e financeiro (separados, auditáveis)
- `carteira` — uma por perfil (passageiro **ou** profissional), tipo, saldo_real_centavos derivado do livro-razão. Nunca misturar perfis.
- `movimentacao_financeira` — livro-razão imutável: carteira_id, tipo (crédito/débito), valor, origem (solicitação, pagamento, ajuste admin auditado), `chave_idempotencia` única, saldo após, criado_em. Correção só por lançamento de estorno, nunca editando linha antiga.
- `historico_antigo_importado` — registros migrados dos apps atuais (origem, data, valor, descrição), **separados do saldo real**, nunca sacáveis (observação vinculante 1).
- `solicitacao_pix` / dados PIX do profissional — preparado para integração futura; nenhum percentual/comissão inventado (comissão é funcionalidade reservada).
- Fidelidade: `fidelidade_contagem` por perfil/empresa (só concluídos); desconto PF aplicado; empresarial só contagem/exibição até fórmula aprovada.

### 3.8 Faturamento empresarial (5 proteções no modelo)
- `periodo_faturamento` — contrato_id, início/fim conforme o contrato, situação.
- `item_faturavel` — entrega concluída → período, com **unicidade por solicitação** (proteção anti-duplicidade: reprocessar não duplica), valor, entrou_em. Cancelada nunca entra; concluída permanece mesmo se contrato vencer/suspender depois.
- `fatura` — contrato/período, valor, vencimento, situação (`aberta/gerada/bloqueada/parcialmente_paga/paga/atrasada`), demonstrativo conferido antes de fechar (quem conferiu/quando), bloqueio contra alteração retroativa, histórico de operações.
- `pagamento_fatura` — data, valor, forma, comprovante no Storage, registrado_por; parcial atualiza saldo devedor; atraso automático mantém histórico.
- Entrega individual (sem contrato, limite atingido ou maior que o saldo restante) **não** gera item faturável e fica marcada na solicitação com o aviso literal exibido ao cliente.

### 3.9 Avaliações, ocorrências e defesa
- `avaliacao` — solicitação_id, avaliador (perfil), avaliado (perfil), nota, tags (ex.: Gostei, Bem educado, Bom atendimento), comentário; separada por perfil, uma por lado por solicitação.
- `ocorrencia` — solicitação, tipo (mecânico, segurança, emergência médica, via, passageiro, clima, outro), descrição, evidências no Storage, situação, defesa do profissional, decisão do admin com justificativa. Sem penalidade automática sem análise.
- Indicadores de aceitação/cancelamento derivados de eventos, com motivos excepcionais separados.

### 3.10 Administração, auditoria e configuração
- `admin_usuario` — pessoa, papel (administrador Carlos / suporte futuro), permissões.
- `auditoria` — ator, ação, entidade, antes/depois (resumo), horário, origem; toda ação administrativa e financeira relevante.
- `configuracao_sistema` versionada — tarifas, dinâmica vigente, raios/validades de despacho, tolerância do CHEGUEI etc.; mudança só pelo admin, com vigência e histórico. Grade nova de dinâmica entra **inativa** até percentuais decididos.
- `compartilhamento_viagem` — solicitação_id, hash do token, expira_em, revogado_em, criado_por, acessos registrados.
- `dispositivo_push` — perfil/pessoa, token FCM (hash + token cifrado conforme desenho final), plataforma, atualizado_em, ativo.
- `alerta_admin` — limite atingido, contrato vencendo, ocorrência grave, cota de infraestrutura, etc.

### 3.11 Integridade e idempotência
- Restrições únicas: item faturável por solicitação; movimentação por chave de idempotência; avaliação por lado; vínculo de perfis; oferta ativa por profissional/solicitação.
- Transações SQL: aceite (um vencedor), consumo de limite, fechamento de fatura, pagamento parcial, crédito de ganho.
- Chaves estrangeiras e `check` de status/valores; preço e deslocamento calculados/validados **no servidor** com versão da regra gravada.

---

## 4. Regras de segurança e permissões

Princípio: **menor acesso possível, regra no servidor** (RLS no Postgres + Edge Functions), nunca confiar só na tela do app. App adulterado não pode ler pedido alheio, aprovar a si mesmo, mudar preço, liberar crédito ou ver documento.

### 4.1 Matriz de acesso (resumo por papel)

| Recurso | Passageiro | Profissional | Empresa | Admin (Carlos) | Suporte futuro |
|---|---|---|---|---|---|
| Próprio perfil/carteira/histórico | Lê/edita o seu | Lê/edita o seu | Lê o seu | Lê tudo (auditado) | Leitura limitada |
| Solicitação própria | Cria, acompanha, cancela conforme regra, avalia | — | Cria/acompanha as dela | Vê todas | Vê para suporte |
| Solicitação ofertada a ele | — | Vê valor/distância/origem/destino; aceita/recusa | — | Vê todas | — |
| Solicitação de outro | **Não lê** | **Não lê** (só se ofertada/designada) | **Não lê** | Lê | Limitado |
| Posição ao vivo do profissional | Só do seu serviço ativo | A própria | Só das entregas dela ativas | Operação/auditoria | — |
| Documentos CNH/CRLV | **Nunca** | Envia e vê situação | **Nunca** | Analisa | Não |
| Contrato/faturas | — | — | Só os dela | Todos | Leitura limitada |
| Limite de crédito | — | — | Vê uso/saldo | **Só admin altera/libera** | Não |
| Tarifas/configuração | Vê preço final | Vê valor a receber | Vê preço final | **Só admin altera** | Não |
| Aprovação de profissional/contrato | Não | Não se autoaprova | Não se autoaprova | **Só admin** | Não |
| Carteira/movimentações | Só a sua | Só a sua | Só a dela | Auditoria/ajuste registrado | Não movimenta |
| Compartilhamento | Cria/revoga o seu | Vê que está compartilhado | Idem nas entregas | Auditoria | Não |

### 4.2 RLS e funções
- RLS ativado em **todas** as tabelas; política padrão é negar; cada tabela ganha políticas explícitas por papel usando o usuário autenticado e seus perfis.
- Visões (views) seguras para o cliente: ex. profissional para o passageiro expõe só nome, placa, foto se aprovada e avaliação — nunca WhatsApp, CNH, carteira ou posição fora de serviço.
- Operações críticas só por função SQL/Edge Function transacional: aceitar, despachar, CHEGUEI, fechar fatura, registrar pagamento, ajustar carteira, aprovar, alterar limite/configuração.
- `service_role` ignora RLS: uso restrito às Edge Functions, com validação própria de quem chamou; nunca no app/PWA.
- Testes automáticos de RLS tentando ler/alterar dado alheio fazem parte do plano (§6) — regra sem teste não é considerada pronta.

### 4.3 Documentos e Storage
- Buckets privados, política por dono e admin; URL assinada curta só para quem pode ver; listagem de bucket proibida para usuário comum.
- CNH/CRLV: profissional envia, admin analisa, cliente **nunca** recebe arquivo nem número. Foto de prova de entrega: cliente daquela entrega e admin.
- Validação de tipo/tamanho, nome de arquivo aleatório, sem dado sensível em nome de arquivo.

### 4.4 Anti-fraude e abuso
- Preço, dinâmica, fidelidade, deslocamento e limite calculados/conferidos no servidor; cliente envia endereços/escolhas, não valores.
- Posição: horário do servidor, precisão registrada, salto impossível/velocidade absurda sinalizados; deslocamento usa posição válida do aceite, senão R$ 0,00 registrado.
- Códigos de verificação com validade, limite de tentativas, espera progressiva e registro; vinculação nunca por igualdade de nome/e-mail/telefone.
- Limite de requisições por usuário/IP nas Edge Functions sensíveis; idempotência em aceite, pagamento, fechamento e movimentações.
- Aceite atômico com trava: segundo aceite recebe "já aceito", sem duplicar ganho nem cobrança.
- Auditoria de admin, financeiro e contrato; alerta para ação incomum (limite alterado, fatura reaberta — fatura bloqueada não reabre sem fluxo auditado definido por Carlos).

### 4.5 LGPD, privacidade e retenção
- Finalidades claras: localização só online/em serviço; documentos só para aprovação; trajeto com retenção mínima (prazo decisão de Carlos) e expurgo automático; acesso restrito e auditado.
- Consentimento e transparência no app (permissões com explicação, indicador de envio, política de privacidade antes de produção).
- Direitos do titular: acesso, correção e exclusão conforme lei, preservando registros financeiros/fiscais exigidos; processo manual pelo admin no início, registrado.
- Nenhuma venda/compartilhamento de localização; compartilhamento de viagem só pelo link criado pelo solicitante, expirável e revogável.
- Gravação/câmera, se um dia entrar, só com aviso, consentimento e base legal — fora desta preparação.

---

## 5. Arquitetura do GPS em tempo real

### 5.1 Profissional: coleta no Android (APK prioritário)
- Serviço em primeiro plano (foreground service) com notificação persistente visível **só** quando online ou em serviço; para ao ficar offline/concluir/revogar. É exigência do Android para localização em segundo plano/tela bloqueada e também transparência para o profissional.
- Permissão precisa com explicação antes de pedir; se negar ou der só aproximada, app explica a limitação e o profissional não entra como elegível para despacho por proximidade até regularizar (regra final de Carlos).
- Frequência adaptativa proposta para testar (decisão de Carlos):
  - **Em serviço** (a caminho da retirada, aguardando no ponto, em viagem/entrega): a cada **3–5 s ou 10–20 m**, o que vier primeiro.
  - **Online aguardando:** a cada **15–30 s ou 50 m**.
  - **Parado:** pausa de posição com heartbeat espaçado (ex.: 60 s) só para presença.
  - **Offline:** nada é enviado.
- Cada atualização: coordenada, precisão, velocidade/rumo quando houver, estado (aguardando/a caminho/chegou/em andamento), horário do aparelho **e** carimbo do servidor ao gravar.
- Fila local curta sem internet: guarda última posição e eventos importantes (CHEGUEI, conclusão) para reenviar com horário original registrado e horário de recebimento — sem inventar trajeto do período offline.

### 5.2 Transporte e presença no Supabase
- Atualização de posição vai direto para `presenca_profissional` (upsert da linha única) — **sem Edge Function por posição**, para não consumir cota de funções nem adicionar latência.
- Acompanhamento: canal Realtime privado por solicitação; servidor/app do profissional publica Broadcast da posição só para as partes daquele serviço; passageiro/empresa assinam só o canal do seu serviço. Assim, posição de quem está aguardando **não** vira mensagem para ninguém (só grava presença), economizando a cota de mensagens (§6).
- Presença online: heartbeat + `atualizado_em`; posição mais velha que o limite (ex.: 60–90 s aguardando, menos em serviço — calibrar em teste) = indisponível/offline para despacho, com aviso honesto. Queda de conexão não finge presença.
- Estados da solicitação por Postgres Changes/RLS ou Broadcast de evento; ao reconectar, app relê estado e última posição no banco (retomada sem depender de push).

### 5.3 Passageiro/empresa: acompanhamento
- Mapa ao vivo: profissional, retirada, destino/paradas e rota OSRM; estados claros (a caminho → chegou → em andamento → concluído); previsão de chegada pela rota real recalculada com debounce (não a cada posição).
- Posição velha/fraca: marcador com aviso e horário da última atualização, sem animar movimento inventado.
- Cliente vê só nome, placa e preço final; empresa vê o mesmo nas entregas dela. PWA acompanha bem; profissional usa APK.

### 5.4 Proximidade e despacho
- Solicitação criada → Edge Function/SQL busca elegíveis: aprovado, online, categoria/veículo compatível, posição recente e precisa o bastante, dentro do raio inicial (PostGIS, ordenado por distância à retirada).
- Oferta com validade no servidor (`valido_ate`); push FCM + alerta no app; aceitar/recusar sem punição; aceite atômico encerra ofertas dos demais.
- Sem aceite: expandir raio/reenviar em ondas conforme regra de Carlos (raio, expansão, validade e ordem — mais perto/titular/equilíbrio — são decisões pendentes; sem negociação de preço).
- Agrupada Econômica: despacho e deslocamento sem duplicar base/deslocamento; divisão entre profissionais segue decisão pendente já registrada.

### 5.5 Deslocamento real e CHEGUEI
- No aceite, servidor usa a posição válida mais recente do profissional, calcula rota OSRM até a retirada e grava distância, valor (2 km grátis + R$ 0,50/km excedente proporcional), posição e versão da regra. Sem posição válida ou rota falhou: R$ 0,00 com motivo registrado, sem estimativa.
- CHEGUEI: toque grava horário do servidor, posição/precisão e distância ao ponto; passageiro/empresa notificados; medição de espera começa; longe demais gera aviso/registro e pode exigir confirmação (tolerância é decisão de Carlos); repetir não reinicia.
- Coleta/embarque e conclusão também com carimbo do servidor e posição, para prova, espera medida e ocorrência.

### 5.6 Compartilhamento seguro
- Link com token aleatório longo, guardado como hash, validade limitada ao serviço (prazo decisão de Carlos), revogável, somente leitura: posição ao vivo, estados, nome/placa, previsão. Sem WhatsApp, documento, preço interno ou outros pedidos. Acessos registrados; link expirado/revogado não mostra nada.

### 5.7 Bateria, dados e falhas
- Metas de teste: turno de 8 h online/em serviço sem consumo abusivo (medir %/hora em aparelhos reais, §6), dados móveis modestos (posição é pacote pequeno; mapa/rota pesam mais — cache de mapa/rota quando possível).
- Precisão alta só em serviço; aguardando usa equilíbrio; parado pausa. Aviso no app se economia de bateria do aparelho estiver matando o serviço, com orientação honesta.
- GPS fraco/túnel/sem sinal: última posição com horário, estados preservados, eventos enfileirados; nunca completar trajeto inventado.
- Android de fabricantes diferentes tratam segundo plano de formas diferentes: testar nos aparelhos reais disponíveis e documentar ajustes por marca para o profissional.

---

## 6. Plano de testes com 10, 50 e 100 profissionais

Estimativas de ordem de grandeza para planejar (não são promessa): turno de 8 h, 22 dias/mês, mistura de **30% do tempo em serviço** (posição a cada 5 s) e **70% online aguardando** (a cada 30 s) — média de ~0,083 atualização/s por profissional. Broadcast de acompanhamento só em serviço, para 1 solicitante por serviço. Pedidos: 5 por profissional/dia. Reverificar limites do free ao criar contas: referência 2026-12-15 = **200 conexões Realtime simultâneas, 2 milhões de mensagens/mês, 500 mil Edge Functions/mês, 500 MB de banco, 1 GB de Storage, 5 GB de egress**.

### 6.1 Carga estimada por escala

| Métrica (pico/turno) | 10 profissionais | 50 profissionais | 100 profissionais | Limite free (ref.) |
|---|---:|---:|---:|---:|
| Escritas de posição/s (média da mistura) | ~0,8/s | ~4,2/s | ~8,3/s | Sem cota direta; pesa em banco/egress |
| Escritas de posição/s (todos em serviço, pior caso) | 2/s | 10/s | 20/s | Idem |
| Posições gravadas/dia (8 h, mistura) | ~24 mil | ~120 mil | ~240 mil | — |
| Mensagens de acompanhamento/mês (só em serviço) | ~0,38 milhão | ~1,9 milhão | ~3,8 milhões | **2 milhões/mês** |
| Conexões simultâneas típicas (prof. + acompanhando + admin) | ~15 | ~70 | ~135 | **200 de pico** |
| Pedidos/dia (5/prof.) e Edge Functions/mês (~5/pedido) | 50/dia · ~6 mil/mês | 250/dia · ~28 mil/mês | 500/dia · ~55 mil/mês | **500 mil/mês** |
| Histórico de trajeto se guardar tudo (mistura, ~300 bytes/linha com índices) | ~160 MB/mês | ~800 MB/mês | ~1,6 GB/mês | **500 MB de banco** |

**Leitura honesta:**
- **10 profissionais:** free atende com folga, mesmo guardando trajeto amostrado com retenção curta.
- **50 profissionais:** free fica **no limite** — mensagens de acompanhamento encostam nos 2 milhões/mês e histórico completo estoura o banco. Exige disciplina: Broadcast só em serviço, frequência adaptativa, trajeto amostrado (ex.: 30 s) com expurgo de 7–14 dias, presença sem histórico. Monitorar cota semanalmente.
- **100 profissionais:** nas premissas acima, **estoura o free** em mensagens (e banco, se guardar trajeto). Gatilho provável de plano pago (Supabase Pro, referência US$ 25/mês — reverificar) ou de redesenho de frequência (ex.: acompanhamento a cada 10 s em vez de 5 s corta mensagens pela metade, com mapa menos suave — decisão de Carlos). Conexões ainda caberiam, mas sem folga para picos com muitos passageiros/empresas/admin ao mesmo tempo.
- Edge Functions e pedidos não são o gargalo; **mensagens Realtime e retenção de trajeto** são. Por isso posição não passa por Edge Function e aguardando não gera Broadcast.

### 6.2 Como testar (antes de uso real em cada escala)
1. **Simulação de carga no projeto de teste:** robôs gerando posição/presença de 10 → 50 → 100 profissionais sintéticos nos ritmos acima, com passageiros sintéticos acompanhando; medir latência de acompanhamento, mensagens/conexões consumidas, tamanho do banco, erros e comportamento ao encostar na cota. Dado sintético nunca no projeto de produção.
2. **Piloto real escalonado:** Carlos sozinho → poucos conhecidos → 10 profissionais reais → só então avaliar 50. 100 profissionais é meta de planejamento, não salto direto.
3. **Funcional/segurança:** RLS lendo pedido alheio; aceite simultâneo de dois profissionais; recusar sem punição; expiração/expansão de raio; deslocamento conferido centavo a centavo (inclusive R$ 0,00 sem posição); CHEGUEI perto/longe/repetido; compartilhamento expirado/revogado; limite de crédito e 5 proteções sob concorrência (duas entregas ao mesmo tempo no limite); fatura/pagamento parcial/atraso; vinculação e códigos com tentativas erradas.
4. **Aparelho/bateria/rede:** Android real de Carlos + outro celular + marcas diferentes quando possível; turno de 8 h medindo bateria/dados; tela bloqueada, app em segundo plano, economia de bateria ligada; queda de internet no meio do serviço e retomada; GPS fraco/túnel; permissão negada de localização/notificação; push com app fechado.
5. **Falha e recuperação:** Supabase pausado/indisponível (simular no teste), FCM atrasado, OSRM fora do ar, relógio do aparelho errado, token push inválido, restauração de backup (§7) cronometrada.
6. **Critérios de aceite por escala:** acompanhamento sem atraso perceptível contínuo, nenhum aceite duplicado, nenhuma cobrança duplicada, nenhum vazamento entre contas, bateria aceitável no turno, cota projetada abaixo do limite com margem combinada. Relatório gerente técnico e aprovação de Carlos antes de subir de escala.

### 6.3 Quando o gratuito quebra (gatilhos de decisão, sem contratar)
- Mensagens Realtime ou conexões projetadas acima do free com margem; banco perto de 500 MB mesmo com expurgo; Storage de documentos/fotos perto de 1 GB; pausa por inatividade atrapalhando piloto; necessidade de backup automático/PITR; suporte/tempo de resposta. Cada gatilho vira proposta item a item (Pro, redesenho de frequência, retenção menor) para Carlos autorizar ou não.

---

## 7. Estratégia de backups e exportação

O free do Supabase **não tem backup automático** (referência 2026-12-15) — backup é rotina nossa, desde o primeiro dado real. Sem backup testado, não há produção.

- **O que copiar:** banco completo (dump SQL/Postgres), arquivos do Storage (documentos, comprovantes, provas), configuração (migrações SQL, políticas RLS, Edge Functions, variáveis — sem valores secretos no repositório), e registro de versões do APK/configuração tarifária.
- **Como (gratuito primeiro):** exportação agendada com ferramentas abertas (`pg_dump` e cópia do Storage) a partir de ambiente controlado, guardada em local de Carlos (ex.: conta de arquivos dele + cópia offline), cifrada quando houver dado pessoal/documento. Frequência proposta: diária no piloto com operação real, e sempre antes de migração/atualização importante; retenção de várias gerações (ex.: 7 diárias + 4 semanais — calibrar com Carlos).
- **Restauração testada:** restaurar periodicamente no projeto de teste (ou Postgres local) e conferir contagens/valores (pedidos, faturas, carteiras, contratos). Backup nunca testado é só esperança; registrar data e resultado de cada teste de restauração.
- **Formatos abertos:** SQL/CSV/JSON e arquivos originais — exportação completa em nome de Carlos, sem depender de ferramenta proprietária para ler os próprios dados.
- **Limites honestos:** sem PITR no free, perda máxima = tempo desde o último backup (por isso frequência importa); pausa do free não apaga dados, mas indisponibiliza até restaurar pelo painel (janela de restauração a reverificar); se isso virar risco operacional, Pro/backup automático é proposta item a item.
- **Segredos:** backup não inclui senhas/chaves em texto puro; custódia separada por Carlos (§1.7). Acesso ao backup é tão sensível quanto acesso ao banco: só Carlos e quem ele autorizar, com registro.

---

## 8. Plano para evitar dependência exclusiva do desenvolvedor

Objetivo: Carlos consegue trocar de desenvolvedor, de provedor ou assumir a operação sem perder app, dados ou contas.

- **Propriedade:** contas (Supabase, Firebase/FCM, repositório, hospedagem, Play futura, domínio, PIX, WhatsApp) em nome de Carlos, ele Owner; desenvolvedor convidado revogável (§1).
- **Código e infraestrutura como código:** app, Edge Functions, migrações SQL (tabelas, RLS, funções, índices), configuração de canais/buckets e scripts de backup versionados no repositório de Carlos. Recriar o ambiente de teste a partir do repositório deve ser procedimento documentado e testado.
- **Documentação viva:** este conjunto documental + runbooks curtos (criar ambiente, publicar APK, atualizar configuração tarifária, restaurar backup, trocar segredo, revogar acesso, responder a cota/pausa, aprovar profissional/contrato). Decisão sem registro não vale como regra.
- **Sem segredo preso:** nenhum segredo só na cabeça ou no computador do desenvolvedor; cofre/custódia de Carlos, acesso concedido por necessidade e revogado na saída, com rotação de chaves no desligamento.
- **Saída de provedor:** banco é Postgres padrão (dump restaura em outro Postgres/VPS ou Supabase self-hosted, com esforço de adaptar Auth/Realtime/Storage/Edge Functions); FCM é substituível como canal de push (outro provedor exigiria novo SDK no app, sem perder dados do negócio); Photon/OSRM substituíveis por serviço pago ou próprio. Plano de saída revisado a cada fase, com custo estimado antes de precisar.
- **Transferência de conhecimento:** cada entrega com relatório gerente técnico (o que foi feito, o que funciona, o que não, arquivos, testes, próxima etapa), demonstração para Carlos e atualização da documentação — conhecimento não fica só em conversa.
- **Checklist de saída de desenvolvedor:** revogar acessos, rotacionar segredos, conferir backups e restauração, transferir pendências/decisões, validar que Carlos entra em todas as contas com 2FA.
- **Revisão periódica:** quem tem acesso, cotas/custos, backups restaurados, segredos rotacionados, decisões pendentes — pauta fixa com Carlos.

---

## 9. Custos: gratuito × pago (separados, sem contratar)

### Gratuito primeiro (referências 2026-12-15, reverificar ao criar contas)
- **Supabase Free:** 2 projetos, 500 MB de banco/projeto, 50 mil usuários ativos/mês, 1 GB de Storage, 5 GB de egress (+5 GB cache), 500 mil Edge Functions/mês, Realtime 200 conexões de pico e 2 milhões de mensagens/mês. Pausa após ~1 semana de pouca atividade; sem backup automático.
- **Firebase Spark só para FCM:** push gratuito; sem Blaze, sem cartão, sem RTDB/Firestore/Functions/Storage.
- **Photon/OSRM:** gratuitos com limites de uso público; cache e debounce obrigatórios.
- **APK direto:** sem taxa de loja; link/hospedagem estática gratuita em conta de Carlos se autorizada.

### Pago só se necessário, item a item, com autorização expressa
- Supabase Pro (referência US$ 25/mês + excedentes, teto configurável): sem pausa, mais banco/Realtime/egress, backups — gatilhos na §6.3.
- Códigos de verificação por SMS/WhatsApp e e-mail transacional em volume: cotar por mensagem/volume antes.
- Domínio próprio, hospedagem paga, mapa/rota pagos ou OSRM próprio, se o gratuito não bastar.
- Google Play US$ 25 (adiado) e estratégia de assinatura antes de distribuir amplamente.
- WhatsApp Business/parceiro e PIX/pagamentos: decisões separadas, já registradas como pendentes.
- **Nenhum cartão cadastrado** sem autorização específica; estouro no free restringe/pausa em vez de cobrar (proteger o bolso, monitorar a operação).

---

## 10. Sequência de próximas autorizações (cada etapa com trava)

Nada abaixo está autorizado por este documento. Carlos autoriza **uma etapa por vez**, com relatório e avaliação entre elas:

1. **Autorizar criação das contas** em nome de Carlos (Supabase, Firebase só FCM, repositório) — ele cria/possui, 2FA ligado, sem cartão, região e nomes confirmados.
2. **Autorizar configurar o projeto de teste** (Supabase teste + FCM teste), sem dado real, sem tocar nos apps atuais.
3. **Autorizar criar o esquema** (migrações SQL, RLS, buckets, funções) no teste e revisar segurança com testes de vazamento.
4. **Autorizar integração de teste do app** (versão de teste apontando para o teste): contas/perfis/vinculação/aprovação, solicitação real entre aparelhos, GPS Etapa 2, CHEGUEI medindo, compartilhamento — modos aprovados preservados.
5. **Autorizar piloto controlado** (Carlos + conhecidos, depois até 10 profissionais), com backup rotina ativa e apps atuais em paralelo.
6. **Autorizar produção** (projeto Supabase de produção, pacote/chave definitiva, link oficial) somente após testes e aprovação.
7. **Migração assistida e substituição** dos apps atuais somente após testes completos + autorização específica posterior (como já registrado). Play Store, serviços pagos e funcionalidades reservadas seguem decisões separadas.

Em qualquer etapa: parar, corrigir ou voltar atrás é opção de Carlos; apps atuais permanecem intactos até o gate final.

---

## 11. Riscos principais e decisões pendentes

### Riscos
- **Pausa do Supabase free** em semana fraca derrubando piloto/produção; mitigação: atividade real, monitoramento, backup próprio e gatilho claro para avaliar Pro.
- **Cota de mensagens/banco** estourando em 50–100 profissionais sem disciplina de frequência/retenção (§6).
- **Sem backup automático no free:** rotina própria falhar = perda desde o último backup; restauração precisa ser testada.
- **Push/FCM:** permissão negada, token inválido, atraso do Android/fabricante, alerta não tocar com tela bloqueada — push nunca é fonte da verdade.
- **Segundo plano Android:** fabricante/economia de bateria matando foreground service; testar aparelhos reais e orientar profissional.
- **GPS falso/fraco e anti-fraude:** posição adulterada afetando despacho/deslocamento; servidor valida e registra, sem inventar.
- **Verificação por WhatsApp:** custo/canal de código ainda não definido; não prometer cadastro profissional real sem resolver.
- **Pacote/chave definitiva:** trocar depois quebra atualização, dados e registro FCM; decidir antes de distribuir amplamente.
- **Documento sensível e localização:** vazamento teria impacto LGPD e de confiança; RLS, buckets privados, retenção mínima e auditoria são obrigatórios, não opcionais.
- **Dependência de Photon/OSRM gratuitos** sem garantia em escala; cache, falha honesta e plano de troca.

### Decisões pendentes de Carlos (não inventar)
1. Autorizar (ou não) cada etapa da §10, começando pela criação das contas; nomes/organização e região dos projetos.
2. Pacote definitivo (`com.vaievem.integrado` recomendado) e custódia da chave de assinatura.
3. Verificação do profissional por WhatsApp: canal/custo do código ou verificação manual no piloto.
4. Frequência de localização por estado, retenção do trajeto e quem pode ver histórico.
5. Despacho: raio inicial, expansão, validade, ordem de oferta; divisão das Econômicas agrupadas.
6. Espera: resolver conflito da cobrança, tolerância do CHEGUEI; taxa de cancelamento.
7. Compartilhamento: validade do link e conteúdo exibido.
8. Deslocamento: frações definitivas e exibição; dinâmica nova, fidelidade empresarial, horários, documentos por categoria/titular, fechamento padrão, CJ — pendências já registradas.
9. Backup: frequência, retenção e onde Carlos guarda as cópias.
10. Orçamento futuro aceito quando o free não bastar (Pro, códigos, domínio, Play).

---

**Próximo passo:** avaliação de Carlos desta preparação. A primeira autorização necessária, se ele quiser avançar, é a **etapa 1 da §10 — criação das contas em nome dele** (sem cartão, planos gratuitos). Sem autorização expressa, nada de contratação, criação de infraestrutura, programação, migração ou publicação.
