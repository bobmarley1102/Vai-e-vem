# VAI & VEM INTEGRADO v1.3.1 — GPS Etapa 2: planejamento técnico Firebase Realtime Database × Supabase

**Data:** 2026-12-15 · **Status:** somente planejamento técnico. GPS Etapa 1 já recebida e aprovada por Carlos (não repetida aqui). **Nenhuma programação, contratação, migração ou publicação autorizada nesta etapa** — tudo aguarda autorização expressa do proprietário.

**Referências:** `gps-etapa-2-tempo-real.md`, `plano-tecnico-v1.3.1-integrado.md`, `documento-principal-vai-e-vem.md`, `consolidacao-documentacao-v1.3.1.md`, `distribuicao-apk-sem-play-store.md`. Modos de operação aprovados ("Essa vai ser a nossa ver") e tarifas preservadas; nenhuma regra nova é criada neste documento.

**Regras vigentes que a Etapa 2 deve respeitar:**
- Deslocamento: **2 km grátis + R$ 0,50/km excedente proporcional à fração**, uma vez só, sem duplicar em agrupadas, nas seis modalidades; sem GPS real do profissional + servidor, deslocamento segue **R$ 0,00** — nunca inventar posição, distância ou preço.
- Espera: botão **CHEGUEI** mede a chegada; a cobrança segue **em conflito** (atual: 2 min grátis + R$ 10,00/30 min proporcional ao segundo × Documento Principal: proporcional ao valor da solicitação, configurável). Medir sim, cobrar só depois da decisão de Carlos.
- Recusar pedido **sem punição**; aceite atômico (some para os demais); cliente vê só nome + placa e preço final; CNH/CRLV nunca exibidos; histórico financeiro antigo separado do saldo real; fidelidade empresarial sem desconto até fórmula aprovada; fechamento empresarial conforme cada contrato; funcionalidades reservadas fora.
- Distribuição inicial por **APK direto** (sem Play Store), PWA complementar, Play/AAB no futuro; contas e infraestrutura **em nome de Carlos**, dono/administrador, com acesso a código, banco, servidor e painel.

> **Aviso sobre limites/preços:** os números de planos gratuitos abaixo foram conferidos em 2026-12-15 em fontes públicas recentes que citam as páginas oficiais de preços (Firebase/Supabase) e batem com o já registrado no projeto. Planos mudam: **reverificar na página oficial no momento de contratar/ativar**, antes de qualquer decisão de gasto. Nenhum valor aqui autoriza contratação.

---

## 1. Resumo executivo e recomendação

| Critério | Firebase Realtime Database (RTDB) | Supabase (Postgres + Realtime) |
|---|---|---|
| Tempo real de localização | Excelente: listeners leves, presença nativa (`onDisconnect`), baixa latência | Bom: Realtime (Broadcast/Postgres Changes/Presence), um pouco mais de peças |
| Banco principal do negócio (contas, pedidos, contrato, faturas, carteiras) | Fraco sozinho: JSON em árvore, consultas limitadas, transação financeira difícil de auditar | **Forte: Postgres relacional**, transações reais, SQL, relatórios |
| Proximidade (geo) | Geohash manual (estilo GeoFire), consultas por faixa de geohash + filtro no cliente/servidor | **PostGIS**: raio, distância e ordenação no banco, índices espaciais |
| Aceite atômico / limite de crédito / anti-duplicidade | Transação em um nó; regras complexas ficam frágeis | **Transação SQL** com travas e restrições únicas — o desenho certo para dinheiro |
| Push/alerta | **FCM nativo e gratuito**; disparo pelo servidor exige Cloud Functions (Blaze) ou serviço próprio | Precisa chamar FCM de fora (Edge Function/webhook) — Edge Functions existem no free |
| Funções de servidor no gratuito | **Não** (Cloud Functions só no Blaze) | **Sim**: Edge Functions no free (cota mensal) |
| Pausa por inatividade | Não pausa | **Pausa após ~1 semana de pouca atividade** (risco operacional) |
| Backup/exportação | Export JSON; restauração manual | Dump Postgres/SQL, formato aberto, migração mais fácil |
| Aprisionamento (lock-in) | Maior (regras, FCM, Auth, estrutura JSON proprietária) | Menor no banco (Postgres padrão); Realtime/Auth/Storage são do Supabase |
| Custo ao crescer | Blaze por uso, cartão, **sem teto de gasto** (só alerta) | Pro com preço mensal previsível + excedentes; teto de gasto configurável |

**Recomendação (gratuito primeiro): Supabase como base principal** (banco, contas/perfis, pedidos, contrato/faturas/carteiras, proximidade com PostGIS, regras com RLS, Edge Functions no free para despacho/FCM), **usando o FCM gratuito do Firebase só como canal de push** (conta Google de Carlos, sem Blaze no início). Motivos: o VAI & VEM é um sistema de dinheiro e regras (limite de crédito, 5 proteções, carteiras separadas, aceite atômico) — isso pede banco relacional transacional; o GPS em tempo real funciona bem nos dois, mas só o Supabase entrega funções de servidor no gratuito para despachar pedido, calcular deslocamento no servidor e disparar push sem pagar. O RTDB puro obrigaria a inventar no cliente regras que precisam viver no servidor, ou a pagar Blaze cedo.

**Ressalvas da recomendação:** (1) a pausa do Supabase free por inatividade é o maior risco — mitigar com atividade real diária e, quando houver operação diária de verdade, ela tende a não disparar; se disparar em piloto, é sinal de avaliar Pro com autorização. (2) Se Carlos preferir tudo num provedor só e aceitar Blaze quando o push com app fechado for indispensável, Firebase (Firestore + RTDB para presença/localização + Functions) é caminho válido — decisão dele, com custos apresentados item a item. (3) Em qualquer opção, **nada é contratado/ativado sem autorização expressa**.

---

## 2. GPS do profissional em tempo real

**Comum aos dois:** profissional aprovado, online ou em serviço, com permissão precisa e explicação clara; envio só online/em serviço; para ao ficar offline, concluir ou revogar. Posição com latitude/longitude, precisão, velocidade/rumo quando houver e **horário do servidor** (não confiar só no relógio do aparelho). Posição velha/fraca marcada como tal, nunca como exata. Android: localização em segundo plano/tela bloqueada exige serviço em primeiro plano (foreground service) com notificação persistente e permissões corretas — isso é do APK, igual nos dois provedores; na PWA, localização em segundo plano é limitada (mais um motivo do APK prioritário para o profissional).

- **Firebase RTDB:** nó `presenca/{profissionalId}` com `online`, `lat/lng`, `precisao`, `atualizadoEm`; `onDisconnect()` marca offline automaticamente se a conexão cair — presença é o ponto mais forte do RTDB. Escrita a cada poucos segundos é barata (só conta download/armazenamento, sem custo por escrita no modelo RTDB). Guardar **só a última posição** no nó de presença; trajeto histórico, se for guardado, em nó separado com retenção curta.
- **Supabase:** tabela `presenca_profissional` (última posição, PostGIS `geography`) atualizada por upsert; Realtime Presence/Broadcast para estado online e Postgres Changes para quem acompanha. Sem `onDisconnect` nativo equivalente: presença por heartbeat (atualização periódica) + expiração por tempo (posição mais velha que X segundos = offline/indisponível). Funciona, mas exige esse desenho explícito.
- **Frequência (decisão de Carlos, proposta para testar):** em serviço, a cada 3–5 s ou 10–20 m, o que vier primeiro; online aguardando, a cada 15–30 s ou 50 m; parado, pausa com heartbeat espaçado. Frequência maior = mapa mais suave, mais bateria/dados/mensagens. Nunca enviar offline.

## 3. Acompanhamento pelo passageiro

- **Comum:** mapa ao vivo (profissional, origem, destino, rota OSRM), estados (a caminho da retirada → chegou → em viagem/entrega → concluído), previsão de chegada pela rota real recalculada com debounce, aviso honesto se a posição envelhecer ("localização temporariamente indisponível", última posição com horário). Cliente vê só preço final, nome e placa.
- **Firebase RTDB:** passageiro escuta só o nó da sua solicitação/profissional designado (regra de segurança limita a leitura); atualização chega em tempo real com pouco código.
- **Supabase:** canal Realtime por solicitação (Broadcast da posição ou Postgres Changes filtrado por `solicitacao_id`), com RLS garantindo que só passageiro/empresa daquela solicitação e o profissional designado leem. Broadcast evita gravar cada posição no banco (economiza escrita e mensagens de Postgres Changes); a última posição fica na tabela de presença para retomada.

## 4. Cálculo real do deslocamento

- **Regra preservada:** distância de rota do profissional até a retirada **no momento do aceite**; 2 km grátis + R$ 0,50/km excedente proporcional; uma vez só; sem duplicar em agrupadas. Sem posição válida no aceite → deslocamento **R$ 0,00** e registro do motivo, nunca estimativa inventada.
- **Onde calcular:** no servidor, nunca só no aparelho do profissional (anti-fraude: posição falsa, relógio adulterado, preço adulterado). Servidor guarda posição usada, distância de rota, valor e versão da regra — auditável e contestável.
- **Firebase:** sem Cloud Functions no Spark, o cálculo confiável no servidor **não existe no gratuito** — teria de ser no cliente (frágil) ou com Blaze. Este é um dos pontos que mais pesam contra RTDB puro no free.
- **Supabase:** função SQL/Edge Function calcula e grava na transação do aceite (posição → rota OSRM → distância → valor), com registro completo. Rota continua Photon/OSRM gratuitos, respeitando limites de uso; falha de rota = sem inventar, deslocamento R$ 0,00 com aviso/registro conforme decisão de Carlos.

## 5. Distribuição de pedidos por proximidade

- **Fluxo comum:** solicitação criada → servidor seleciona elegíveis (aprovado, online, categoria/veículo compatível, posição recente) por proximidade da retirada → alerta com validade → aceite atômico → some para os demais → recusar sem punição e sem baixar avaliação → se ninguém aceitar, expandir raio/reenviar conforme regra de Carlos (raio inicial, expansão e validade são decisões pendentes).
- **Firebase RTDB:** proximidade por geohash (guardar geohash da posição, consultar faixas vizinhas e filtrar distância exata depois). Aceite atômico por transação no nó da solicitação. Elegibilidade e ordenação fina tendem a vazar para o cliente sem Functions.
- **Supabase/PostGIS:** consulta espacial direta (profissionais dentro do raio, ordenados por distância de rota estimada/linha reta para triagem + rota real para os primeiros), aceite em transação SQL com trava na solicitação (um vencedor, demais recebem "já aceito"), expiração por `valido_ate` no servidor. Desenho mais simples de auditar e de evoluir (ex.: priorizar titular, equilibrar distribuição — só com regra aprovada).

## 6. Notificações e alertas

- **Necessidade:** alerta sonoro próprio, tela de solicitação com app aberto, push em segundo plano e tela bloqueada, avisos de aceite/chegada/cancelamento/conclusão. Push no Android passa pelo **FCM** nos dois caminhos (gratuito). O que muda é **quem dispara** o push no servidor.
- **Firebase:** FCM nativo; mas disparar push a partir de evento no banco pede Cloud Functions (**Blaze pago**, cartão, sem teto) ou um disparador próprio. No Spark puro, push confiável com app fechado fica incompleto.
- **Supabase:** Edge Function (free, com cota) ou webhook do banco chama a API do FCM com a credencial do projeto Firebase de Carlos. Sem Blaze no início. Guardar tokens FCM por aparelho/perfil, tratar token inválido e permissão de notificação negada com aviso honesto no app.
- **APK × PWA:** alerta sonoro persistente, tela bloqueada e foreground service de localização são recursos do APK Android; PWA serve bem passageiro/empresa, mas não substitui o profissional. Distribuição direta do APK não impede FCM (funciona fora da Play Store, com o projeto Firebase configurado); Play futura usa o mesmo FCM.

## 7. Botão CHEGUEI

- **Comum:** profissional toca CHEGUEI na retirada; servidor grava **horário do servidor**, posição no toque e distância até o ponto de retirada; passageiro/empresa são avisados; espera passa a ser **medida** (2 min grátis e contagem a partir daí). Cobrança só quando Carlos resolver o conflito da regra — até lá, medir e exibir/registrar sem cobrar, ou nem exibir valor, conforme ele decidir.
- **Proteções:** CHEGUEI longe demais do ponto gera aviso/registro (raio de tolerância é decisão de Carlos); toque repetido não reinicia a contagem; disputa usa registro (horário, posição, precisão) com direito de defesa; atraso do profissional não gera cobrança (regra vigente).
- **Firebase × Supabase:** nos dois é um registro de evento; no Supabase, a medição entra na mesma transação/linha do tempo da solicitação e conversa com financeiro/fatura; no RTDB, fica em nó de eventos, com a mesma ressalva de cálculo confiável sem Functions.

## 8. Compartilhamento seguro da viagem

- **Comum:** link temporário para pessoa de confiança, válido só durante o serviço (expiração decidida por Carlos), revogável pelo passageiro, mostrando só o necessário: posição ao vivo, estados, nome e placa do profissional, previsão de chegada. Nunca WhatsApp, documentos, preço interno ou dados de outros pedidos. Código de confirmação continua opcional.
- **Desenho seguro:** token aleatório longo (não sequencial), guardado como resumo (hash) no servidor, com expiração e revogação; página de acompanhamento somente leitura; acesso registrado.
- **Firebase:** nó de compartilhamento com regra de leitura por token é trabalhoso nas regras do RTDB; sem Functions, validar token/expiração com segurança é frágil.
- **Supabase:** Edge Function valida token/expiração/revogação e entrega só os dados do serviço (ou RLS com função de verificação). Encaixa melhor no gratuito.

## 9. Segurança, privacidade e bateria

- **Autenticação e perfis:** passageiro por e-mail, profissional direto por WhatsApp, adicionar perfil nos dois sentidos, vinculação só com confirmação segura (códigos temporários com validade e limite de tentativas; nunca juntar só por nome/e-mail/telefone iguais), alternância só vinculado + profissional aprovado. Firebase Auth e Supabase Auth atendem; envio de código por WhatsApp/e-mail transacional pode ter custo/limite próprio a cotar (não inventar).
- **Autorização:** RTDB usa regras de segurança JSON por caminho; Supabase usa **RLS (Row Level Security)** por linha + papéis. Nos dois, princípio do menor acesso: cada um lê só o seu; empresa só o contrato dela; admin total só Carlos, com auditoria. Documentos em armazenamento protegido, URL temporária, nunca ao cliente (no Firebase, Storage hoje exige Blaze segundo fontes recentes — reverificar; no Supabase, Storage entra no free com cota).
- **Privacidade/LGPD:** localização só online/em serviço, com consentimento e indicador visível; retenção mínima do trajeto (prazo é decisão de Carlos), acesso restrito e auditado, exclusão/anonimização ao fim do prazo, política de privacidade, nenhum rastreamento fora de serviço. Posição do profissional nunca vira produto nem é vendida/compartilhada além do serviço.
- **Bateria/dados:** frequência adaptativa (§2), filtro por distância, pausa parado/offline, precisão alta só em serviço, aviso de consumo, funcionamento degradado honesto sem GPS. Foreground service só quando online/em serviço, com notificação visível — transparência e exigência do Android.

## 10. Custos e limites dos planos gratuitos (conferidos em 2026-12-15; reverificar ao contratar)

### Firebase (Spark, gratuito, sem cartão)
- Realtime Database: **100 conexões simultâneas**, **1 GB armazenado**, **10 GB/mês de download** (≈360 MB/dia), 1 banco por projeto.
- Firestore (se usado junto): 1 GiB, 50 mil leituras/dia, 20 mil escritas/dia, 20 mil exclusões/dia.
- Auth: até 50 mil usuários ativos/mês (autenticação por telefone pode exigir plano pago — reverificar). FCM: gratuito. Hosting: 10 GB e 360 MB/dia de transferência.
- **Sem Cloud Functions no Spark**; Cloud Storage, segundo fontes recentes, também passou a exigir Blaze — reverificar. Estourar limite no Spark **para o serviço** (não cobra), o que protege o bolso mas pode derrubar a operação.
- Blaze (pago por uso): exige cartão/conta de faturamento, **sem teto de gasto** (só alerta de orçamento); RTDB além do incluso ≈ US$ 5/GB armazenado e US$ 1/GB baixado (valores de referência recentes — reverificar). Risco de conta surpresa se houver abuso/loop — exige alertas e limites próprios.

### Supabase (Free, gratuito, sem cartão)
- **2 projetos ativos**, banco **500 MB por projeto**, 50 mil usuários ativos/mês, **1 GB** de arquivos, **5 GB** de egress (+5 GB em cache), **500 mil** invocações de Edge Functions/mês.
- Realtime: **200 conexões simultâneas de pico**, **2 milhões de mensagens/mês**, até 100 mensagens/s (referência recente — reverificar).
- **Pausa após ~1 semana de pouca atividade** (com aviso por e-mail; restauração pelo painel em até 1 ano). Sem backup automático no free (backup manual/exportação por nossa rotina), logs curtos.
- Estourar cota no free **restringe/pausa** em vez de cobrar (política de uso justo) — protege o bolso, exige monitoramento.
- Pro (pago): referência recente **US$ 25/mês** com créditos de computação, sem pausa, mais banco/realtime/egress e backups; excedentes por uso com teto de gasto configurável — reverificar e só com autorização.

### Estimativa para a escala de Carlos (ordem de grandeza, para planejar — não é promessa)
- **Só Carlos (titular) + clientes:** 1 profissional online, dezenas de pedidos/dia. Localização em serviço a cada 5 s por ~8 h = ~5.760 atualizações/dia; mesmo com passageiro acompanhando, mensagens/downloads ficam muito abaixo dos limites gratuitos dos dois. Banco de pedidos/faturas cresce devagar (texto). **Free atende com folga.**
- **Equipe pequena (ex.: 5–20 profissionais online, 100–300 pedidos/dia):** conexões simultâneas (profissionais + passageiros acompanhando + painel) podem encostar nas **100 do RTDB Spark** em pico; no Supabase, 200 conexões e 2 milhões de mensagens/mês pedem frequência bem desenhada (Broadcast só para quem acompanha, presença espaçada aguardando). Banco de 500 MB exige retenção curta de trajeto/logs. Ainda pode caber no free com disciplina; o gatilho de pago tende a ser **pausa/backup/suporte (Supabase)** ou **Functions/Storage/conexões (Firebase)**, não o GPS em si.
- **Quando pago vira necessário (item a item, só com autorização):** push disparado por servidor sem gambiarra no caminho Firebase (Blaze); documentos/fotos em volume; backup automático e não-pausar (Supabase Pro); domínio próprio; códigos por SMS/WhatsApp; mapas pagos se Photon/OSRM não bastarem; Play Store US$ 25 (adiado). Nenhum cartão cadastrado sem autorização expressa.

## 11. Controle do proprietário, saída e aprisionamento

- **Contas em nome de Carlos** nos dois caminhos: Google/Firebase (e Play futura), Supabase, domínio, PIX/pagamentos e WhatsApp — ele como proprietário/administrador principal, com acesso a código-fonte, banco, servidor e painel, e chave de assinatura do APK sob custódia dele.
- **Exportação/backup:** Supabase = dump SQL/Postgres em formato aberto, restauração em outro Postgres (inclusive VPS futura) com esforço moderado; Firebase = export JSON do RTDB/Firestore, restauração e migração para outro banco exigem transformar estrutura e regras — saída mais trabalhosa.
- **Lock-in:** Firebase concentra Auth, regras, FCM e estrutura JSON (sair custa reescrever regras/consultas); Supabase concentra Realtime/Auth/Storage/Edge Functions, mas o coração (tabelas, SQL, PostGIS) é Postgres padrão e portável. FCM é do Google nos dois caminhos (push Android), sem custo no uso previsto.
- **Rotina de proteção (qualquer escolha):** backup/exportação periódica guardada por Carlos, restauração testada, segredos fora do código e fora de conversa/documento, auditoria de ações administrativas, alertas de cota/custo.

## 12. Encaixe com APK direto, PWA e Play futura

- **APK direto (prioridade):** os dois backends funcionam com APK fora da Play Store; atualizações sem perder dados dependem de mesmo pacote + mesma chave (plano de distribuição), não do provedor. Foreground service, alerta sonoro e push são do APK.
- **PWA complementar:** passageiro/empresa acompanham e pedem pelo link; profissional na PWA tem limite de segundo plano/localização — não é o canal principal dele. Hospedagem estática gratuita em conta de Carlos pode servir PWA e página de compartilhamento (só com autorização para criar conta/serviço).
- **Play/AAB futuro:** mesmo backend, mesmo FCM; decidir Play App Signing × chave própria antes de distribuir amplamente (já registrado). iOS futuro: Supabase/Firebase atendem; push iOS tem regras próprias a estudar depois.

## 13. Modelo de dados e migração (esboço, sem implementar)

- **Entidades:** pessoa, perfil_passageiro, perfil_profissional, veículo, documento, empresa, contrato, solicitação, parada, presença/localização, evento da solicitação (aceite, CHEGUEI, coleta, conclusão, cancelamento), compartilhamento, carteira, movimentação, fatura, pagamento, avaliação, ocorrência, configuração tarifária versionada, auditoria.
- **Separação:** carteiras/históricos/avaliações por perfil, nunca misturados; histórico migrado marcado (origem/data) e separado de saldo real; saldo real só de operações do servidor pós-lançamento ou validação expressa auditada.
- **Contrato/limite transacional:** no Supabase, verificação de contrato, consumo de limite, entrada única no faturamento e 5 proteções em transações SQL com restrições (idempotência por entrega, fatura bloqueada, pagamento parcial com saldo). No RTDB, essas garantias exigiriam desenho cuidadoso de nós/transações e, para ficar confiável, Functions (Blaze) — outro ponto a favor do Supabase como base.
- **Migração:** conforme plano técnico §9 (backup/exportação local, confirmação no canal, senha nova com hash forte, importação conferida e idempotente, rollback, apps antigos intactos até gate final). **Migração definitiva não está autorizada**; este esboço não a inicia.

## 14. Plano faseado proposto (só após autorização expressa)

1. **Fase A — contas e base:** criar contas em nome de Carlos (provedor escolhido + Firebase só para FCM, se for o caminho), ambiente de teste separado de produção, autenticação/perfis/vinculação/aprovação real, painel admin mínimo. Sem tocar nos apps atuais.
2. **Fase B — solicitação real sem GPS ao vivo:** despacho a elegíveis, aceite atômico, validade, recusar sem punição, push/alerta, estados e prova de entrega; tarifas validadas no servidor.
3. **Fase C — GPS Etapa 2:** presença/localização do profissional, acompanhamento do passageiro, deslocamento real no aceite, proximidade, CHEGUEI medindo espera (sem cobrar até decisão), compartilhamento seguro.
4. **Fase D — financeiro/contrato no servidor:** carteiras separadas, contrato/limite/5 proteções transacionais, faturas/pagamentos; fidelidade empresarial só com fórmula aprovada.
5. **Fase E — piloto e migração assistida:** Carlos + poucos conhecidos, apps antigos em paralelo, migração conferida, relatório gerente técnico; substituição só após testes completos + autorização específica.

Cada fase com versão de teste para avaliação de Carlos e parada obrigatória para aprovação antes da seguinte.

## 15. Testes necessários (antes de qualquer uso real)

Presença online/offline e queda de conexão; precisão/fraqueza de GPS e posição velha; bateria/dados em turno real; acompanhamento com app aberto/segundo plano/tela bloqueada; push e alerta sonoro; aceite atômico com dois profissionais ao mesmo tempo; recusar sem punição; expiração e expansão de raio; deslocamento calculado no servidor conferido centavo a centavo (inclusive R$ 0,00 sem posição válida); CHEGUEI longe/perto/repetido e medição de espera; compartilhamento expirado/revogado e vazamento de dados; RLS/regras tentando ler pedido alheio; limite de crédito e 5 proteções sob concorrência; backup e restauração; estouro de cota gratuita simulado; Android real de Carlos + outro celular; offline no meio do serviço e retomada.

## 16. Decisões pendentes de Carlos (não inventar)

1. **Provedor:** Supabase (recomendado) × Firebase completo × outro; e orçamento aceito quando o gratuito não bastar.
2. **Frequência/precisão** de localização em serviço e aguardando; retenção do trajeto e quem pode ver.
3. **Proximidade:** raio inicial, expansão, validade da solicitação, ordem de despacho (mais perto, titular primeiro, equilíbrio) — sem negociação de preço.
4. **Espera:** resolver o conflito da cobrança; raio de tolerância do CHEGUEI; taxa de cancelamento.
5. **Compartilhamento:** validade do link, o que mostra, revogação.
6. **Deslocamento:** frações definitivas e como exibir ao cliente/profissional.
7. **Contas/segredos:** quem guarda acessos e chave de assinatura; rotina de backup.
8. Demais pendências já registradas (dinâmica nova, fidelidade empresarial, horários, documentos por categoria, fechamento padrão, CJ, pacote/chave definitiva, link do piloto, prazo de Play).

## 17. Riscos principais

Pausa do Supabase free em semana fraca; estouro de conexões/mensagens com frequência mal desenhada; Blaze sem teto se o caminho Firebase for escolhido sem alertas; GPS falso/anti-fraude insuficiente; bateria do profissional; permissão negada de localização/notificação; Photon/OSRM gratuitos sem garantia em escala; link de compartilhamento vazado; documento sensível mal protegido; dependência de um provedor sem backup testado. Todos mitigáveis com o desenho acima, monitoramento de cota e fases com aprovação — nenhum exige contratar pago agora.

---

**Próximo passo:** avaliação de Carlos deste planejamento e decisão do provedor. Sem autorização expressa, nada de programação, contratação, migração ou publicação.
