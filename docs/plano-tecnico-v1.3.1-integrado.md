# VAI & VEM INTEGRADO v1.3.1 — Plano Técnico, Migração e Testes

**Status:** planejamento aprovado para documentação (decisão do proprietário, Carlos, em 2026-12-15). **Não autoriza** desenvolver a versão definitiva, nem apagar/modificar/substituir os APKs atuais (Passageiro v1.3.0 e Profissional v1.3). A substituição só acontece depois de testes completos + autorização expressa de Carlos (Etapa 5 do Documento Principal continua pendente para o desenvolvimento real).

**Referências:** `documento-principal-vai-e-vem.md` (referência principal, §26 = decisão v1.3.1) e `conferencia-prototipo-documento-principal.md` (conferência protótipo × documento).

---

## 1. Arquitetura do aplicativo único (dois ambientes)

- **Um único app Android instalado** (v1.3.1), com tela inicial aprovada como referência visual: logo VAI & VEM, "Corridas e entregas do seu jeito", **Criar conta de Passageiro**, **Criar conta de Profissional** e **Já tenho conta**. Identidade: azul-petróleo, azul-turquesa, branco, cinza-claro, grafite; verde = confirmação/online; vermelho = alertas.
- **Ambiente Passageiro:** corridas moto/carro, entregas PF, SOU EMPRESA (+ Contrato Empresarial como opção adicional), Meus pedidos, histórico, carteira do passageiro, fidelidade, avaliações, perfil, suporte, "Torne-se um motorista".
- **Ambiente Profissional:** cadastro direto, documentos, veículo (moto/carro por categoria), status de aprovação, online/offline, solicitações com alerta, aceitar/recusar (recusar sem punição), serviço em andamento, ganhos, carteira profissional, PIX (conforme integração), histórico, avaliações, perfil, suporte, "Adicionar perfil de passageiro".
- Ambientes **independentes** na experiência e nos dados, sobre a **mesma infraestrutura** (servidor, banco, autenticação, painel admin). Nenhum ambiente enxerga carteira/histórico/avaliação do outro.
- **Tecnologia:** reaproveitar a base atual (HTML/JS empacotado em WebView Android, como nos APKs v1.3.0/v1.3) para a interface, ligando a um backend real; preparar caminho para AAB/Play Store (assinatura, ícone, política de privacidade, declarações) e estudar iOS depois — sem publicar nem gastar sem autorização. Decisão final de tecnologia entra na Etapa 4 (custos/infra) com opções gratuitas primeiro.
- **Código-fonte e documentação** acessíveis ao dono, sem depender exclusivamente de uma ferramenta.

## 2. Modelo de conta e perfis

- **Pessoa** (identidade única no servidor) pode ter **perfil passageiro** (cadastro por e-mail, fluxo atual do Passageiro), **perfil profissional** (cadastro direto por WhatsApp, fluxo atual do Profissional) ou os dois. Ninguém é obrigado a criar conta de passageiro para ser profissional, nem o contrário.
- **Adicionar perfil nos dois sentidos:** passageiro → "Torne-se um motorista" cria perfil profissional pendente de aprovação; profissional → "Adicionar perfil de passageiro" cria perfil passageiro. Dados compartilhados só quando necessário e com consentimento; documentos, veículo, status, históricos, avaliações, carteiras e movimentações ficam **estritamente separados por perfil**.
- **Vinculação segura de identidade:** vincular dois cadastros existentes exige confirmação segura (códigos temporários enviados aos canais correspondentes — e-mail e WhatsApp — com validade curta, limite de tentativas e proteção antifraude). **Nunca** juntar contas só por nome, e-mail ou telefone iguais. O código de demonstração do protótipo (123456) é só teste e não vai para produção.
- **Alternância de ambiente:** só liberada quando (a) perfis corretamente vinculados à mesma pessoa **e** (b) perfil profissional **aprovado**. Profissional pendente/bloqueado continua usando o perfil passageiro normalmente, sem acesso ao ambiente profissional de trabalho.
- **Login "Já tenho conta":** por e-mail ou WhatsApp, conforme o cadastro existente; recuperação de conta real (hoje impossível sem servidor) entra com o backend.

## 3. Separação financeira e de históricos

- **Carteira passageiro:** saldo, créditos, débitos, histórico, pagamentos, PIX conforme integração.
- **Carteira profissional:** ganhos, créditos, débitos, histórico de serviços, PIX conforme integração; estrutura preparada para comissão futura **sem percentuais inventados** (fórmula é funcionalidade reservada — §7).
- Carteiras, históricos, avaliações e informações financeiras **nunca misturados**; registros financeiros persistentes e auditáveis no servidor (toda movimentação com origem, valor, data/hora e referência à solicitação/fatura).
- Avaliações separadas por perfil (passageiro avalia profissional; profissional avalia passageiro), com tags e histórico próprio; taxa de aceitação/cancelamento e direito de defesa do profissional conforme Documento Principal §19.

## 4. Servidor, banco de dados, autenticação e permissões

- **Backend real** é pré-requisito da v1.3.1 definitiva: banco de dados, autenticação segura, comunicação em tempo real, notificações push, armazenamento protegido de documentos, painel administrativo e trilha de auditoria. Sem servidor não há aprovação real, despacho real nem migração segura — fusão só local está descartada.
- **Modelo de dados (proposta):** pessoa, perfil_passageiro, perfil_profissional, veículo, documento, empresa, contrato, solicitação (corrida/entrega), parada, fatura, pagamento, carteira, movimentação, avaliação, ocorrência, configuração tarifária versionada, registro de auditoria.
- **Autenticação:** e-mail+senha (passageiro) e WhatsApp+código/senha (profissional), sessões com expiração, códigos temporários antifraude, recuperação de conta. Senhas nunca em texto puro (hash forte no servidor; os hashes locais atuais são tratados na migração — §9).
- **Permissões:** papéis passageiro, profissional, empresa e **administrador**. **Carlos é o dono e o administrador** (acesso total: aprovar/recusar profissionais e contratos, limites de crédito, faturas, tarifas/dinâmica, bloqueios, indicadores), podendo também atuar como profissional titular recebendo 100%, sem comissão. Níveis menores de admin só se Carlos definir depois. Nenhum usuário se autoaprova, aumenta o próprio crédito ou altera a própria tarifa.
- **Regras no servidor:** preço calculado/validado no servidor (cliente vê só o preço final), aceite atômico (um profissional por solicitação), limite de crédito transacional, anti-duplicidade de faturamento, configurações tarifárias versionadas e alteráveis só pelo admin.

## 5. Aprovação profissional real

- Profissional envia documentos por categoria (moto/carro: CNH, CRLV, foto etc. — lista final a definir por Carlos) para armazenamento protegido; status **pendente → aprovado/recusado/bloqueado**, com justificativa registrada em recusa/bloqueio e direito de defesa.
- **Aprovação só no aparelho não vale:** status vive no servidor; alterar dados locais não libera ninguém. Sem aprovação real, profissional não fica online nem recebe solicitações.
- Cliente confirma o profissional só por **nome + placa** (foto de perfil permitida); WhatsApp do profissional não é exibido; CNH/CRLV são write-only para verificação, nunca devolvidos/exibidos ao cliente.

## 6. Fluxo real de solicitações

1. Passageiro/empresa solicita (corrida, entrega PF, empresarial); app calcula rota real (Photon + OSRM hoje; nunca inventar distância/preço se a rota falhar) e mostra **só o preço final** antes de confirmar.
2. Servidor registra a solicitação, verifica contrato/limite quando empresarial (ativo = faturamento; sem contrato/vencido/suspenso/não aprovado = pagamento por entrega, com aviso claro "Pagamento individual — esta entrega NÃO será pelo contrato." quando aplicável) e despacha aos profissionais **elegíveis** (aprovado, online, categoria/veículo compatível).
3. Profissional recebe na tela com **alerta sonoro próprio**, push em segundo plano/tela bloqueada (respeitando permissões do Android), validade da solicitação, origem/destino, distância, valor a receber e dados da entrega (peso/tamanho/descrição) antes de aceitar; pode **recusar sem punição**.
4. Aceite é atômico: some para os demais, passageiro recebe confirmação (nome + placa), acompanhamento em tempo real, código de confirmação opcional, compartilhamento de viagem.
5. Execução: chegada (inicia espera), coleta/embarque, paradas extras de entrega com recálculo por rota real, conclusão com prova de entrega (foto) quando aplicável, avaliação dos dois lados, registro financeiro nas carteiras separadas e, se empresarial contratado, entrada única no faturamento do período.
- WhatsApp continua canal complementar (pedido/atendimento) conforme regras aprovadas; integração automática só pela API oficial, sem automações não oficiais.

## 7. Reaproveitamento e regras preservadas; o que fica fora

**Reaproveitar dos apps atuais:** telas e identidade visual, fluxos de cadastro/login, busca de endereços (Photon) e rota real (OSRM), motor de preços e regras já validadas, SOU EMPRESA atual, prova de entrega, mural/alerta do profissional, configurações e textos aprovados. Corrigir no caminho os defeitos conhecidos (ex.: ganhos do dia sem reset por data e rótulo antigo "Entrega Rápida" no Profissional) sem remover funcionalidades.

**Tarifas/regras preservadas (não alterar sem autorização):**
- Corrida moto R$ 2,00/km (mín. R$ 8,00); corrida carro R$ 3,50/km.
- Entrega PF modalidade única: moto R$ 2,50/km (mín. R$ 8,00); carro R$ 3,50/km (mín. R$ 10,00); sem comida; limites 20 kg e 40 × 40 × 35 cm; 1 passageiro na moto; sem teto de valor do objeto.
- Empresarial por veículo: Econômica moto R$ 1,90/carro R$ 2,50; Normal moto R$ 2,80/carro R$ 3,50; Urgente moto R$ 3,50/carro R$ 4,20 por km; mínimo R$ 8,00; Econômica com agrupamento opcional; Normal/Urgente individuais; Urgente negociado substitui o cálculo e fica fora da dinâmica. Não confundir com a tabela VAI & VEM Express.
- Fidelidade PF 0/5/7/10% por pedidos concluídos. Fidelidade empresarial: faixas 0/5/8/10/12% registradas, mas **não considerada implementada** — desconto não aplicado no cálculo até Carlos aprovar a fórmula (observação vinculante 2, §14).
- Dinâmica vigente nos APKs (pico +10%, chuva manual +15%, teto +25%) até Carlos definir a grade nova (madrugada +15% a +25% variável etc.) — grade nova **não** entra sem percentuais/critérios definidos e aprovação; cliente só vê preço final; profissional recebe o valor final (exceto Urgente negociado).
- Deslocamento: 2 km grátis + R$ 0,50/km excedente proporcional, uma vez só; só cobra com GPS real do profissional + servidor (nunca inventar).
- Espera: conflito pendente de decisão — regra atual 2 min grátis + R$ 10,00/30 min proporcional ao segundo × Documento Principal (proporcional ao valor da solicitação, configurável). Resolver antes de implementar; taxa de cancelamento segue a definir, sem inventar.
- Contrato Empresarial: solicitação → análise → negociação → aprovação/formalização → faturamento; fechamento/vencimento/limite por contrato; só entregas concluídas faturam; as 5 proteções e a regra completa do limite de crédito (Documento Principal §§11–14).

**Fora da v1.3.1 sem aprovação específica (reservado/pendente):** entrega ida e volta R$ 1,80/km; Equipe de Profissionais; divisão titular/parceiro e fórmula de comissão variável até 12%; controle financeiro avançado/split; percentuais novos de dinâmica; qualquer funcionalidade não solicitada. Estrutura pode ser preparada (campos/tabelas) sem ativar nem oferecer ao cliente.

## 8. Infraestrutura: opções gratuitas primeiro, custos, segurança

- **Gratuito primeiro (ordem de avaliação):** Firebase Spark (Firestore, Auth, FCM push — atenção: sem Cloud Functions no plano gratuito; push com app fechado e webhooks podem exigir Blaze pago por uso, com cartão e sem teto de gasto, só alerta) e Supabase free (Postgres + Auth + realtime; atenção: projeto pausa após ~1 semana sem uso). Comparar limites reais (leituras/escritas/dia, armazenamento, usuários) com o volume esperado antes de escolher.
- **Pago só depois, se necessário:** Firebase Blaze, Supabase Pro, ou VPS (ex.: faixa de US$ 4/mês já levantada) — apresentar custos mensais, dependências e riscos antes de qualquer contratação; nada é contratado sem autorização de Carlos. Play Store (US$ 25 + teste fechado) continua para depois, por decisão dele.
- **Segurança/LGPD:** minimização de dados, consentimentos (localização, câmera/gravação com aviso claro), documentos criptografados em repouso e em trânsito, acesso por permissão com auditoria, retenção/exclusão conforme lei, política de privacidade, backup automático e recuperação testada, monitoramento de erros e de custo.
- **Documentos:** bucket/armazenamento protegido, URLs temporárias, acesso só do admin autorizado, nunca exibidos ao cliente; não coletar documento sensível sem finalidade, armazenamento seguro e análise real.
- **Pagamentos/PIX:** preparar estrutura (carteiras, movimentações, comprovantes, pagamentos parciais de fatura) sem inventar percentuais/taxas; integração com provedor de pagamento/PIX e eventual split só após análise de custos/regras e aprovação específica. Até lá, pagamento como hoje (direto/registrado), sem simular cobrança real.

## 9. Estratégia de migração segura (sem perda de dados)

**Situação atual:** cadastros e históricos vivem **só no aparelho** (localStorage) de cada APK, em sandboxes separadas: Passageiro (conta por e-mail, senha como hash SHA-256 + salt, pedidos, contagem de fidelidade, favoritos, configurações) e Profissional (conta por WhatsApp, hash SHA-256, placa/veículo, foto, ganhos/histórico locais, meta diária; CNH não é salva, só flag de cadastro). Limpar dados/desinstalar apaga tudo — por isso a migração precisa ser assistida e verificável.

**Princípios:** preservar todos os cadastros e históricos; nunca apagar o app antigo nem seus dados durante a migração; nada é juntado sem confirmação segura; migração é opcional e reversível até a autorização de substituição; APKs antigos continuam funcionando até o gate final.

**Fluxo proposto:**
1. **Backup antes de tudo:** manter cópias dos APKs e fontes atuais (como já feito nas pastas `backup-*`) e, na migração de cada usuário, gerar pacote de exportação local (JSON) dos dados do app antigo antes de qualquer envio.
2. **Primeiro acesso na v1.3.1:** usuário escolhe "Já tenho conta" e informa e-mail (passageiro) ou WhatsApp (profissional). App explica a migração em linguagem simples e pede consentimento.
3. **Confirmação segura:** código temporário enviado ao canal do cadastro (e-mail/WhatsApp) + senha atual conferida contra o hash exportado quando aplicável. Hash local SHA-256 **não** é reaproveitado como credencial do servidor: após confirmar identidade, usuário define/confirma senha nova, gravada com hash forte no servidor. Sem acesso ao canal, caminho de recuperação assistida pelo administrador, registrado em auditoria.
4. **Importação:** servidor cria pessoa + perfil correspondente e importa pedidos/históricos, contagem de fidelidade, favoritos, veículo/placa/foto e ganhos locais como **histórico migrado** (marcado com origem e data, sem virar saldo financeiro novo nem duplicar faturamento). Conferência automática de contagens/valores antes/depois; divergência bloqueia a conclusão e avisa o administrador.
5. **Segundo perfil/vinculação:** quem tinha os dois apps repete a confirmação no outro canal e vincula os perfis à mesma pessoa; alternância libera só com vínculo + profissional aprovado (aprovação antiga local "em análise" não vira aprovação real: profissional migrado entra como pendente de análise documental, salvo decisão expressa de Carlos para o titular/equipe conhecida).
6. **Sem migrar:** quem instalar a v1.3.1 e não migrar pode criar conta nova do zero; dados antigos permanecem no app antigo, sem perda, e a migração continua disponível depois. Nenhum dado antigo é apagado pelo app novo.
7. **Rollback:** se algo falhar, usuário volta a usar os APKs antigos (intactos); importação é idempotente (repetir não duplica pedidos/fidelidade) e pode ser desfeita pelo administrador antes do gate de substituição.
8. **Implantação em etapas:** (a) testes internos com contas de teste migradas dos dois apps; (b) piloto com Carlos e poucos usuários conhecidos, apps antigos em paralelo; (c) abertura gradual com comunicação clara; (d) substituição oficial só após testes completos + autorização expressa. Link público e canais atuais só mudam quando Carlos pedir.

**Riscos tratados:** troca de aparelho sem backup (dados locais irrecuperáveis — comunicar e incentivar migração cedo), e-mail/WhatsApp trocados, contas duplicadas, hashes fracos antigos, pedidos com modelos incompatíveis entre os apps (normalizar na importação sem inventar valores), e contagens de fidelidade/faturamento sem duplicidade.

## 10. Testes necessários antes da substituição

Matriz mínima (cada item com resultado registrado; nenhum teste de protótipo conta como integração real):

| Área | Casos obrigatórios |
|---|---|
| Cadastro/login | Passageiro por e-mail; profissional direto por WhatsApp sem conta de passageiro; "Já tenho conta" nos dois canais; recuperação de conta; senha fraca recusada |
| Perfis/vínculo | Adicionar perfil nos dois sentidos; vínculo só com confirmação segura; tentativa de juntar só por nome/e-mail/telefone iguais **bloqueada**; código expirado/excesso de tentativas |
| Alternância | Liberada só vinculado + aprovado; bloqueada sem vínculo; bloqueada com profissional pendente/recusado/bloqueado; passageiro continua funcionando com profissional pendente |
| Aprovação | Envio de documentos; aprovação/recusa com justificativa; bloqueio/liberação; alterar dado local não aprova; sem aprovação não fica online nem recebe pedido |
| Carteiras/históricos | Saldos, movimentações, históricos e avaliações separados por perfil; nenhuma mistura após vínculo; registros auditáveis |
| Tarifas | Corrida moto/carro; entrega PF moto/carro com mínimos; empresarial Econômica/Normal/Urgente × moto/carro com mínimo; preço ao vivo ao trocar veículo; só preço final para o cliente; rota falha = sem preço inventado |
| Dinâmica/fidelidade | Pico/chuva/teto vigentes sem duplicar; Urgente negociado fora da dinâmica; fidelidade PF por faixa só com concluídos; deslocamento só com GPS real |
| SOU EMPRESA/contrato | Sem contrato paga por entrega como hoje; solicitação/aprovação de contrato; verificação automática nos 5 estados; limite atingido (aviso admin, individual fora da fatura, liberação só pelo admin); entrega maior que saldo individual sem bloquear; 5 proteções; fatura parcial/atrasada |
| Solicitação real | Despacho só a elegíveis; alerta sonoro + push app aberto/segundo plano/tela bloqueada; aceite atômico some para os demais; recusar sem punição; validade/expiração; acompanhamento; prova de entrega; avaliação dos dois lados |
| Migração | Migrar conta passageiro e conta profissional reais de teste; históricos/fidelidade/veículo preservados e conferidos; repetir migração sem duplicar; instalar sem migrar; rollback para apps antigos; aparelho trocado/sem dados locais |
| Aparelho real | Android real de Carlos + **outro celular**; tamanhos de tela diferentes; câmera/galeria; GPS/permissões negadas; offline/sem rede no meio do fluxo; app fechado recebendo push; bateria/segundo plano |
| Segurança/admin | Permissões por papel; admin total só Carlos; documentos inacessíveis ao cliente; auditoria de aprovações/limites/pagamentos; backup e restauração testados |

**Critérios de aceite:** matriz completa aprovada sem falha crítica aberta; tarifas conferidas centavo a centavo contra a v1.3.0/v1.3; migração conferida sem perda nem duplicidade; validação em Android real + outro celular; relatório no formato gerente técnico (o que foi feito, o que funciona, o que não funciona, arquivos, testes, próxima etapa).

**Gate final:** mesmo com testes aprovados, os APKs antigos só são substituídos após **autorização expressa de Carlos** para substituir. Sem essa autorização, v1.3.1 permanece em teste/piloto e os apps atuais seguem oficiais em uso.

## 11. Decisões ainda pendentes de Carlos (não inventar)

Percentuais/critérios da grade nova de dinâmica e da madrugada; conflito da espera; taxa de cancelamento; horários de Econômica/Urgente e comportamento fora de horário; divisão de entregas Econômicas agrupadas; frações definitivas do deslocamento; documentos exigidos por categoria e quem analisa; aprovação do titular; fechamento quinzenal × mensal por contrato; provedor de servidor/PIX/WhatsApp e custos aceitos; assinatura Grupo Empresarial CJ no app único. Cada uma entra só com decisão registrada.

## 12. Próximo passo

Aguardar avaliação de Carlos deste plano (Etapas 3–4). Nada de desenvolvimento definitivo, contratação de servidor ou substituição de APK sem autorização expressa (Etapa 5).

---

## 13. Esclarecimentos da verificação de 2026-12-15 (documentação, sem mudar decisões/tarifas)

> Adicionados na revisão pedida por Carlos antes de qualquer autorização de desenvolvimento. Apenas detalham o que o Documento Principal já manda; nenhuma tarifa, regra ou funcionalidade nova. Relatório: `verificacao-plano-tecnico-v1.3.1.md`.

### 13.1 Contrato Empresarial — detalhamento obrigatório (§§11–14)

- **Verificação automática nos 5 estados**, antes da confirmação, sem tela diferente para pedir: contrato ativo libera faturamento; sem contrato, não aprovado/em análise, vencido ou suspenso pagam por entrega. Entrega individual mostra literalmente: "Pagamento individual — esta entrega NÃO será pelo contrato." Regras administrativas internas não aparecem para a empresa.
- **Fluxo:** solicitação → admin recebe/analisa → negociação de condições → aprovação e formalização → faturamento liberado. Solicitar não é aprovação automática de crédito; só contrato aprovado e ativo fatura. Empresa nunca aumenta o próprio crédito nem se autoaprova.
- **Painel da empresa:** dados e situação do contrato, limite contratado/usado/saldo disponível, entregas realizadas e histórico, demonstrativos, faturas, vencimentos, pagamentos e pagamentos parciais, comprovantes. Configurável por contrato: data de fechamento (incl. opção **quinzenal**), prazo de pagamento, vencimento, limite, modalidades autorizadas e condições/valores negociados.
- **As 5 proteções, enumeradas:** (1) anti-duplicidade — cada entrega tem identificação própria e entra uma vez só, mesmo em reprocessamento; (2) entregas concluídas preservadas no período correspondente, mesmo se o contrato vencer/for suspenso depois; (3) canceladas nunca cobradas como concluídas; (4) pagamentos e comprovantes registrados, inclusive parciais, com saldo devedor atualizado; (5) faturas geradas protegidas contra alteração/reprocessamento indevido, com histórico de operações e conferência do demonstrativo antes de confirmar o fechamento. Fatura vencida e não paga vira atrasada automaticamente, mantendo histórico.
- **Estados de fatura:** aberta, gerada, bloqueada para edição, parcialmente paga, paga, atrasada. Toda operação financeira com registro e rastreabilidade (quem, quando, valor, origem).
- **Limite de crédito completo:** ao atingir, sistema avisa o administrador automaticamente, novas solicitações saem do faturamento contratual, empresa continua com pagamento individual avisada antes de confirmar, anteriores permanecem no período, individuais ficam fora da fatura, só o administrador autoriza novo limite/libera (registrando alteração, autor, data/hora e novo saldo). Entrega maior que o saldo restante, sem limite atingido, é individual só ela: não bloqueia o contrato nem gera aviso de limite atingido.

### 13.2 Painel administrativo — módulos (§15)

Profissionais (cadastro, documentos, aprovação, recusa com justificativa, bloqueio, situação, histórico, avaliações, ocorrências); Empresas (cadastro, solicitações de contrato, análise, aprovação, suspensão, vencimento, histórico); Contratos (criar, editar condições conforme autorização, limite, fechamento, vencimento, utilização, aumentar limite, suspender/reativar, registrar negociações); Financeiro (faturas, pagamentos/parciais, comprovantes, pendentes, vencidos, histórico de alterações); Operação (corridas, entregas, tarifas, dinâmica, profissionais online, ocorrências, suporte, indicadores). Acesso protegido por permissões; atalhos organizados e funcionais.

### 13.3 Segurança, avaliações e defesa (§19)

Verificação de identidade, proteção de documentos, controle de aprovação, avaliações separadas por perfil, taxa de aceitação e de cancelamento, direito de defesa do profissional, motivos de cancelamento registrados (problema mecânico, segurança, emergência médica, problema na via, problema com passageiro, clima perigoso, outro), anexos de evidências, histórico de ocorrências com serviço/horário/localização conforme permissões e lei. Câmera/gravação só com aviso claro, consentimento quando necessário e respeito à legislação.

### 13.4 Propriedade e acesso de Carlos (dono/administrador) (§§15, 20, 24)

- **Contas em nome de Carlos:** projeto Firebase/Supabase (ou servidor), conta Google/Play Console, domínio, provedor de pagamento/PIX e WhatsApp Business/coexistência devem ser criados/registrados em nome dele, com ele como proprietário/administrador principal — nunca só em conta de terceiro/ferramenta.
- **Código-fonte:** repositório e cópias completas acessíveis a Carlos, com documentação de instalação, atualização e recuperação; chave de assinatura do app sob custódia dele (perda da chave impede atualizar o app na Play Store).
- **Banco de dados:** acesso administrativo, exportação completa (backup) em formato aberto, backup automático e restauração testada; nenhum dado preso sem exportação.
- **Painel administrativo:** acesso total de Carlos, com auditoria; níveis menores só se ele definir.
- **Sem dependência exclusiva:** plano de saída documentado (exportar código, banco, documentos e configurações e reinstalar em outro provedor), dependências externas listadas com custo e alternativa.

### 13.5 Custos — gratuito × pago, separados (§§20–21)

**Gratuito (começar por aqui, sem gastar):** Firebase Spark (Firestore/Auth/FCM dentro dos limites; sem Cloud Functions), Supabase free (com pausa após ~1 semana sem uso), Photon/OSRM (gratuitos, sem garantia de serviço), desenvolvimento/testes locais e protótipo. Limites reais devem ser comparados ao volume antes de escolher; estourar limite gratuito não pode gerar cobrança automática sem autorização.

**Pago — só se necessário e só com autorização expressa de Carlos, um item por vez:**
- Firebase Blaze (pago por uso, exige cartão, **sem teto de gasto** — só alerta de orçamento) se Cloud Functions/push com app fechado/webhooks forem indispensáveis; ou Supabase Pro; ou VPS (faixa já levantada ~US$ 4/mês).
- Google Play Console: US$ 25 (taxa única) + teste fechado — **adiado por decisão de Carlos**, fora do orçamento atual.
- WhatsApp oficial/coexistência via parceiro autorizado: preços levantados em 2026-12-11 variam (ex.: US$ 12/mês só roteamento até centenas de reais/mês com IA/inbox); nenhum parceiro escolhido, nada contratado.
- Domínio/hospedagem do painel, envio de códigos (SMS/e-mail transacional), provedor de pagamento/PIX (taxas por transação a levantar) e mapas pagos se Photon/OSRM não bastarem — valores a cotar na Etapa 4, sem inventar.
- Nenhuma contratação, cartão cadastrado ou gasto sem autorização expressa; custos mensais apresentados antes, com o que é grátis, o que vira pago e a partir de qual volume.

### 13.6 Migração — saldos e registros financeiros

Os apps atuais **não têm saldo real em servidor**: Passageiro não tem carteira real (só aviso de funcionalidade futura) e o Profissional guarda ganhos/histórico locais e chave PIX. Na migração, esses registros são importados como **histórico migrado** (origem e data marcadas, conferência de contagens/valores, sem duplicidade) e **não viram saldo sacável novo automaticamente**; qualquer valor que um dia deva virar saldo real exige validação/registro do administrador. Assim nada se perde e nada é criado em duplicidade. Também migram: contagem de fidelidade (PF e empresarial), favoritos, configurações, veículo/placa/foto e status — aprovação local antiga não vira aprovação real (§9, item 5).


---

## 14. Consolidação final do planejamento (2026-12-15) — observações vinculantes

Carlos aprovou os seis pontos da verificação **em nível de planejamento, com as ressalvas**. As cinco observações abaixo são regras vinculantes deste plano e prevalecem sobre qualquer leitura anterior em contrário:

1. **Histórico financeiro antigo × saldo real disponível — separados.** Registros migrados dos apps atuais (ganhos/históricos locais, contagens) são apenas histórico, com origem e data marcadas; nunca viram saldo sacável/disponível. Saldo real só nasce de operações registradas no servidor após o lançamento da v1.3.1 (ou de validação/registro expresso do administrador, auditado).
2. **Fidelidade empresarial não é definitiva.** As faixas 0/5/8/10/12% estão registradas e a contagem é controle/exibição; o desconto empresarial **não** entra no cálculo e a funcionalidade não é considerada implementada enquanto Carlos não aprovar a fórmula.
3. **Fechamento empresarial por contrato.** Data de fechamento, vencimento, prazo de pagamento, limite de crédito, modalidades autorizadas e condições/valores negociados são os de **cada contrato** — nenhuma regra única/fixa vale para todas as empresas. Quinzenal × mensal é configuração/padrão a decidir, nunca imposição sobre contrato já negociado.
4. **Controle e acesso de Carlos garantidos.** Código-fonte, banco de dados, servidor e demais contas do projeto (Google/Play, domínio, PIX/pagamentos, WhatsApp) em nome dele, como proprietário/administrador principal; chave de assinatura sob custódia dele; exportação completa/backup com restauração testada; painel administrativo com acesso total e auditoria; plano de saída sem dependência exclusiva de ferramenta/provedor.
5. **Decisões pendentes registradas, sem inventar regras.** Nenhum percentual, taxa, horário, fórmula ou condição pendente é presumido, ativado ou oferecido ao cliente; cada um só entra com decisão registrada de Carlos.

**Aplicação neste plano:** observação 1 reforça §3/§9/§13.6 (histórico migrado ≠ saldo; saldo real só de operações do servidor pós-lançamento); observação 2 ajusta §7 (fidelidade empresarial fora do cálculo até fórmula aprovada); observação 3 reforça §7/§13.1 (fechamento/vencimento/prazo/limite/condições por contrato); observação 4 reforça §13.4 (contas, código, banco, servidor, chave e painel sob controle de Carlos, com plano de saída); observação 5 consolida o registro abaixo.

### 14.1 Registro consolidado de decisões pendentes (não inventar)

1. Percentuais e critérios da grade nova de tarifa dinâmica (faixas programadas e conforme demanda) e critério de variação da madrugada (+15% a +25%), com composição sem duplicar (pico/chuva/madrugada).
2. Conflito da espera: proporcional ao valor da solicitação (Documento Principal §17) × regra atual 2 min grátis + R$ 10,00/30 min proporcional ao segundo; e taxa de cancelamento (a definir).
3. Fórmula da fidelidade empresarial (faixas 0/5/8/10/12% registradas; desconto **não** aplicado no cálculo até aprovação da fórmula).
4. Horários de Econômica/Urgente empresarial e comportamento fora do horário permitido.
5. Divisão das 5 entregas Econômicas agrupadas entre um ou vários profissionais; frações definitivas do deslocamento (implementado proporcional).
6. Documentos exigidos por categoria (moto/carro), quem analisa/aprova, e se o titular (Carlos) é aprovado automaticamente ou pelo fluxo.
7. Fechamento empresarial padrão (quinzenal × mensal) — sempre respeitando as condições de cada contrato; liberação excepcional de 1 solicitação no limite.
8. Assinatura Grupo Empresarial CJ no app único; foto única ou por ambiente.
9. Provedor de servidor, PIX/pagamentos e WhatsApp, e orçamento aceito (gratuito × pago, item a item).
10. Funcionalidades reservadas: ida e volta R$ 1,80/km, Equipe de Profissionais, fórmula da comissão variável (teto 12%), divisão titular/parceiro e controle financeiro avançado/split.
11. **Autorização expressa para desenvolver (Etapa 5)** — ainda não dada; e, depois, autorização específica para substituir os APKs após testes completos.

### 14.2 Trava de fase

Fase atual: **planejamento e revisão**. Não desenvolver o app definitivo, não alterar APKs atuais, não migrar dados, não contratar serviços pagos, não substituir os apps atuais. Próximo passo: avaliação de Carlos desta consolidação; desenvolvimento somente após autorização expressa (Etapa 5).
