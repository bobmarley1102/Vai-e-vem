# Conferência — Protótipo VAI E VEM Integrado × Documento Principal

Data: 2026-12-15
Referência principal: `documento-principal-vai-e-vem.md` (Documento Principal do Projeto, 25 seções, recebido de Carlos em 2026-12-15)
Objeto conferido: protótipo unificado `prototipo-vai-e-vem-integrado` (build atual; página estática, sem servidor/banco, estado só em memória, dados de exemplo que reiniciam ao reabrir)
Método: inspeção somente leitura do protótipo + reconciliação com tudo já registrado (v1.3.0, ideias reservadas, proteções do Contrato Empresarial, regra do limite de crédito, grade de dinâmica, conflito da espera, decisão do horário da Normal, Carlos dono = administrador).
**Nada foi alterado**: APKs atuais, código de produção e o próprio protótipo permanecem intactos. Nenhuma implementação definitiva está autorizada.

Conclusão geral: o protótipo representa bem a estrutura visual e os fluxos centrais já aprovados. As faltas são de três tipos: (1) o que o próprio Documento Principal reserva para a arquitetura com servidor; (2) regras ainda sem decisão do dono (dinâmica, espera, cancelamento etc.); (3) simplificações de demonstração herdadas dos protótipos anteriores, que precisam ser explicitamente descartadas no plano técnico para não virarem regra.

---

## 1. O que já está representado no protótipo

- **Identidade e tela inicial (§§2–4):** cores azul-petróleo, azul-turquesa, branco, cinza-claro, grafite, verde para online/confirmação e vermelho para alertas; logo VAI & VEM e slogan "Corridas e entregas, do seu jeito" (tela inicial aprovada visualmente como referência); Criar conta de Passageiro (e-mail), Criar conta de Profissional (direto por WhatsApp, sem obrigar a ser passageiro), Já tenho conta (e-mail ou WhatsApp) e vínculo das contas dos dois apps atuais.
- **Cadastros, vinculação e alternância (§4):** "Torne-se um motorista" no passageiro e "Adicionar perfil de passageiro" no profissional; vinculação exige códigos nos dois canais (demonstração: 123456), nunca só por nome/e-mail/telefone iguais; código errado não vincula; alternância só com perfis vinculados **e** profissional aprovado; pendente/recusado mantém o passageiro ativo; migração explicada sem apagar cadastros/históricos.
- **Ambiente passageiro (§§3, 5, 8–10):** corrida moto (1 passageiro) e carro, entrega PF (documentos/encomendas, sem comida, sem dinheiro/valores, 06h–23h59, parada adicional opcional), SOU EMPRESA, Contrato Empresarial como opção adicional, Meus pedidos, carteira, perfil/histórico/avaliações/fidelidade/suporte/configurações (estes últimos como itens de menu). Só preço final nas telas do app, sem R$/km nem fatores internos. Tarifas conferem com o documento e com a v1.3.0: corrida moto R$ 2,00/km, carro R$ 3,50/km; entrega PF moto R$ 2,50/km (mín. R$ 8,00), carro R$ 3,50/km (mín. R$ 10,00); empresarial Econômica 1,90/2,50, Normal 2,80/3,50, Urgente 3,50/4,20 por km (moto/carro), mínimo R$ 8,00. Ida e volta corretamente ausente (reservada); sem negociação de preço; Normal sem horário fixo 08h–17h.
- **Ambiente profissional (§§3, 6):** formulário (categoria CNH, placa, modelo, ano, cor, chave PIX), documentos simulados (CNH frente/verso, foto de identificação, CRLV, foto do veículo; enviar só com 4/4), análise pendente/aprovado/recusado com motivo e reenvio, online/offline, solicitação simulada com origem/destino/distância e mesmo preço final do cliente, aceitar/recusar sem punição, serviço em 4 etapas com mapa ilustrativo rotulado, conclusão creditando a carteira profissional, tags de avaliação do cliente (Gostei/Bem educado/Bom atendimento/Pontual), histórico com indicadores de exemplo, ganhos, carteira (disponível + pendente, saque PIX simulado), perfil e aviso de que o cliente vê só nome e placa.
- **SOU EMPRESA e verificação automática (§§10–11):** Econômica (agrupável), Normal (individual) e Urgente (prioridade), seletor moto/carro, preço final por modalidade antes de confirmar; os 5 estados — sem contrato (paga por entrega, como hoje), contrato ativo (faturamento liberado, com uso/saldo do limite), vencido, suspenso e em análise/não aprovado (faturamento não liberado, paga individual). Verificação antes da confirmação e frase literal: "Pagamento individual — esta entrega NÃO será pelo contrato."
- **Contrato Empresarial e painel da empresa (§11):** solicitação com aviso de que solicitar não é aprovação automática; fila no admin; painel da empresa com situação do contrato, acumulado do período, entregas aguardando fechamento, fatura aguardando/atrasada, limite contratado/usado/restante com barra, entregas do período com selos (concluída aguardando, cancelada não conta, faturada com nº da fatura, individual fora do contrato), demonstrativo detalhado, faturas, pagamentos e cartão "Meu contrato".
- **Limite de crédito completo (§§12, 14):** uso = faturas abertas (saldo) + acumulado do período; entrega que cabe entra mostrando uso após; entrega maior que o saldo restante sem atingir o limite é individual só ela, sem bloquear e sem aviso; ao atingir exatamente o limite, bloqueia o faturamento, avisa o administrador automaticamente (um aviso por episódio) e as anteriores permanecem no período; individual fora da fatura; só o administrador autoriza novo limite ou libera; a empresa nunca aumenta o próprio crédito; SOU EMPRESA sem contrato inalterado.
- **5 proteções (§13):** (1) anti-duplicidade por código do pedido + marca de fatura, com "Simular reprocessamento" ignorando já faturadas; (2) concluídas preservadas no período mesmo com suspensão posterior; (3) cancelada fora de todas as somas e demonstrativos; (4) pagamento com data, valor (parcial aceito, saldo atualizado), forma e comprovante, visível no admin e na empresa; (5) fatura gerada congelada com histórico de eventos, conferência antes do fechamento (voltar não gera nada) e atraso automático ao passar do vencimento mantendo histórico.
- **Painel administrativo unificado simulado (§15, parcial):** aprovação/recusa de profissional com justificativa, solicitações de contrato, avisos de limite, contratos com busca, conferir e fechar período, configurar fechamento/prazo/limite, suspender/reativar, criar contrato, faturas (atrasadas primeiro), registrar pagamento, totais e lista do que o painel real também controlará. Atalhos laterais e checklist como guia de avaliação, marcados como simulação.
- **Carteiras separadas (§18):** carteira do passageiro e carteira profissional com saldos/históricos independentes e avisos de não mistura; comissão futura sem percentual inventado. Estado 100% em memória, aprovações rotuladas como simuladas — coerente com protótipo não-produção (§§1, 22, 24).

## 2. O que ainda está faltando

- **Tarifa dinâmica (§16):** nenhuma grade, percentual, chuva manual, teto ou configuração administrativa no cálculo ou nas telas; preços do protótipo são sempre tarifa-base × km. A estrutura visual/configurável também não foi representada.
- **Espera e paradas reais (§17):** só "2 min grátis" na tela de corrida; sem cobrança proporcional ao valor, cronômetro, configuração ou aplicação a entregas/empresarial. Parada adicional é uma só, com fórmula de protótipo, sem recálculo por distância real.
- **Solicitações, notificações e operação real (§§5–7):** sem alerta sonoro próprio (só vibração), push/segundo plano/tela bloqueada, despacho a profissionais elegíveis, desaparecimento para os demais ao aceitar, validade real da solicitação, acompanhamento ao vivo, navegação real, rota/endereços calculados (campos fixos + slider de km de exemplo), nome/placa do profissional para o passageiro, código de confirmação/compartilhamento de viagem, prova de entrega com foto, peso/tamanho/valor do objeto e limites atuais de 20 kg e 40 × 40 × 35 cm.
- **Passageiro completo:** fidelidade só como aviso (sem faixas/desconto/aplicação no preço), avaliação do profissional pelo passageiro inexistente, suporte/configurações/pagamentos como avisos, sem editar perfil, recuperar senha, favoritos, acompanhar/cancelar solicitação ou status além de "Aguardando".
- **Profissional completo e segurança (§§19, 6):** cancelamento com motivos excepcionais/evidências/direito de defesa só como aviso; sem ocorrências, verificação periódica de identidade, avisos de gravação/câmera, exigências de documentos por categoria (moto × carro) além da CNH, vencimento/renovação de documentos, troca de veículo real, bloqueio de profissional pelo admin ou indicadores do passageiro.
- **Contrato/painéis completos (§§11, 15):** painel da empresa fixo numa empresa de exemplo (outras empresas e contratos recém-criados não têm painel nem identificação no SOU EMPRESA); contrato sem modalidades autorizadas, valores negociados, condições, formalização/assinatura, dados completos da empresa, múltiplos solicitantes identificados, data de vencimento do contrato e histórico de negociações/alterações com quem/quando. Admin sem listas reais de passageiros/profissionais/empresas, sem visualizar documentos, corridas/entregas/ocorrências, tarifas/dinâmica configuráveis, carteiras, suporte, indicadores nem níveis de permissão (itens estáticos).
- **Deslocamento do profissional** (regra vigente registrada: 2 km grátis + R$ 0,50/km excedente nas seis modalidades, sem duplicar em agrupadas, hoje R$ 0,00 sem GPS + servidor): não representado no protótipo.

## 3. Divergências em relação aos requisitos

**Divergências conhecidas (documento × estado atual):**

- **Espera:** Documento Principal §17 define 2 min grátis e depois cobrança **proporcional ao valor da solicitação**, configurável. A regra vigente registrada e implementada como função na v1.3.0 é 2 min grátis e depois **R$ 10,00/30 min (≈ R$ 0,33/min), proporcional ao segundo**, sem arredondar para cima (sem medição real ainda). Conflito aberto — resolver antes de implementar.
- **Horário da Normal empresarial:** no projeto geral/documento, a Normal **não exibe** horário fixo 08h–17h (protótipo já segue isso). A v1.3.0 atual ainda exibe 08h–17h (sem bloqueio). Divergência entre protótipo/documento e APK atual, a corrigir só numa próxima atualização autorizada.
- **Grade de dinâmica não implementada nos APKs:** a grade nova (22h–05h +15% a +25% variável; 05h–06h e 09h–15h30 e 20h–22h conforme demanda; 06h–09h e 15h30–20h programadas; chuva manual +15%; teto +25%) é solicitação para próxima atualização/arquitetura integrada. Nos APKs atuais vale: pico 07h–09h/17h–20h +10%, chuva manual +15%, teto +25%, nas seis modalidades, exceto Urgente negociado — e, sem área administrativa no Passageiro, ninguém consegue ligar nem a chuva manual pela interface.
- **Slogan:** Documento Principal define "Corridas e entregas do seu jeito" (tela inicial: "Corridas e entregas, do seu jeito"), aprovado visualmente como referência. Antes, "corridas e entregas" era o descritor de marketing e a marca oficial é somente VAI E VEM, com CJ discretamente como assinatura do Grupo Empresarial CJ. O slogan novo passa a ser a referência; a assinatura CJ não aparece no protótipo — decidir onde ela entra (se entra) na identidade do app único.
- **Tabela Express separada:** a tabela geral empresarial (Econômica/Normal/Urgente por veículo) não se mistura com a tabela específica do VAI & VEM Express (planilha regional com preços em branco e título ainda "EXPRESS", a corrigir antes de qualquer reuso). O protótipo usa só a tabela geral — correto. Marca principal continua somente VAI E VEM (Express fora da marca principal desde 2026-12-11).
- **Faturamento quinzenal × fechamento por contrato:** o documento fala em faturamento quinzenal seguindo as condições de cada contrato (fechamento/prazo/vencimento configuráveis). O protótipo só permite fechamento mensal por dia do mês, manual a qualquer momento, sem opção quinzenal nem calendário livre e sem fechamento automático na data.
- **Estados de fatura (§13):** documento exige aberta, gerada, bloqueada para edição, parcialmente paga, paga e atrasada. O protótipo reduz a aguardando/atrasada/paga + selo "Fechada · bloqueada", sem selo explícito de "parcialmente paga" nem "aberta".

**Divergências de simplificação do protótipo (não são decisões de produto):**

- Distância por slider e endereços fixos, em vez de cálculo automático por rota real.
- Parada adicional com +45% fixo e máximo de 1, em vez de recálculo pela distância total com tarifa única (v1.3.0 já tem até 5 destinos, reordenar e tarifa única).
- Solicitação pelo painel da empresa com preços fixos de exemplo e sempre moto, inconsistente com o cálculo por km do SOU EMPRESA.
- Confirmar entrega empresarial já a registra como concluída (simulação declarada), pulando aceite/execução do profissional — no real, só entrega concluída fatura.
- Painel da empresa fixo numa empresa de exemplo; demais contratos sem painel.
- Comprovante de pagamento opcional (aceita "sem comprovante anexado") — documento pede registro de comprovantes.
- Liberação do administrador sem mudar o limite vale só para a próxima solicitação (exceção única) — comportamento não descrito no documento.
- Justificativa de aprovação/recusa do profissional é digitada, mas não guardada nem exibida depois.
- Painel administrativo acessível por links/atalhos sem login (marcado como simulação; documento exige painel protegido por permissões); atalhos criam estados aprovados/vinculados sem passar pelos fluxos; login profissional sem cadastro cria profissional de exemplo já aprovado; senhas não validadas; vinculação de contas existentes não pede os dois logins reais nem mostra históricos migrados.
- Ajudas de avaliação (seletor de identificação da empresa, "Data de hoje (teste)", "Simular solicitação/reprocessamento", guia lateral com R$/km) não devem ir para a interface final: cliente só vê preço final e o SOU EMPRESA não ganha explicações/opções desnecessárias.
- Metadado do protótipo ainda descreve "conta única", anterior à decisão dos dois cadastros independentes.

## 4. Regras que ainda precisam de decisão de Carlos

1. **Dinâmica:** percentuais e critérios das faixas programadas (06h–09h, 15h30–20h) e das faixas conforme demanda (05h–06h, 09h–15h30, 20h–22h); critério de variação da madrugada entre +15% e +25%; composição com chuva manual (+15%) e com o pico atual sem duplicar; se o teto de +25% vale para tudo somado.
2. **Espera:** resolver o conflito — proporcional ao valor da solicitação (documento) × R$ 10,00/30 min proporcional ao segundo (regra atual). Definir fórmula/configuração e como aparece no preço final/detalhamento.
3. **Cancelamento:** taxa de cancelamento (segue a definir, não inventar) e regras de indicadores/defesa.
4. **Horários empresariais:** horário de Econômica e Urgente e o que acontece fora do horário permitido (hoje horários são só exibidos, sem bloqueio; Normal sem horário fixo no projeto geral).
5. **Agrupamento da Econômica:** 5 entregas Econômicas com um único profissional ou divididas entre vários; compatibilidade e aceite/recusa na prática.
6. **Deslocamento:** confirmação definitiva das frações (implementado proporcional à fração, sem arredondar para cima) e exibição (cliente só preço final).
7. **Comissão/equipe/financeiro (reservados):** fórmula definitiva da comissão variável com teto de 12%, divisão titular 100% × parceiro, controle financeiro e split — só após autorização.
8. **Aprovação profissional:** quem aprova (Carlos, dono/administrador) e como; o que confere por categoria (moto: CNH/categoria e CRLV da moto; carro: CNH/categoria e CRLV do carro; selfie/foto periódica?); prazo de análise; reprovação com correção/reenvio; **titular aprovado automaticamente** ou pelo mesmo fluxo.
9. **Contrato empresarial:** fechamento quinzenal × mensal por contrato; liberação excepcional de uma única solicitação ao atingir o limite (manter ou não); modalidades autorizadas/valores negociados/condições por contrato; múltiplos solicitantes por empresa identificados na fatura.
10. **Adicionais e negociado:** adicional empresarial só de caixa grande + pesado juntos (padrão R$ 0,00 hoje) e Urgente negociado no fluxo integrado; fidelidade (faixas PF/empresas) no app único.
11. **Identidade:** onde entra a assinatura CJ/Grupo Empresarial CJ no app único; foto de perfil única ou uma por ambiente.
12. **Infraestrutura e custos:** provedor de servidor/banco/autenticação, pagamentos/PIX, WhatsApp (coexistência/parceiro ainda pendente) e orçamento mensal — sem gastar sem autorização.

## 5. O que depende de infraestrutura real

- Autenticação segura e códigos temporários com validade, limite de tentativas e antifraude; conta/perfis vinculados no servidor; aprovação profissional real, não burlável no aparelho.
- Banco de dados real, sincronização entre aparelhos e migração segura das contas atuais (e-mail × WhatsApp) sem apagar cadastros, históricos ou dados financeiros.
- Comunicação em tempo real das solicitações, despacho a profissionais elegíveis, aceite que retira o pedido dos demais, validade da solicitação, alerta sonoro próprio, notificações push em segundo plano e com tela bloqueada.
- GPS/localização real do profissional, rotas e distâncias reais, deslocamento calculado, acompanhamento ao vivo e navegação.
- Armazenamento protegido de documentos (CNH, CRLV, fotos), verificação de identidade e proteção de dados (LGPD).
- Carteiras de passageiro e profissional com registros financeiros persistentes e auditáveis, pagamentos/PIX (e eventual split), contagem/faturas/limite de crédito transacionais com anti-duplicidade no servidor.
- Painel administrativo protegido, com permissões por nível, auditoria de aprovações/limites/pagamentos e indicadores.
- Backup, recuperação de dados, monitoramento, escalabilidade e processo de atualização sem apagar dados.
- Publicação Google Play em AAB assinado (ícone, descrição, política de privacidade, declarações de segurança, testes exigidos, análise) e estudo futuro de iOS — só após testes e autorização, sem gastar sem aprovação.

## 6. O que preparar para a arquitetura definitiva (plano técnico — Etapa 3 do documento)

Apresentar, antes de qualquer desenvolvimento, plano técnico completo cobrindo:

- **Tecnologia do aplicativo** (app único Android primeiro; reaproveitamento dos códigos atuais de Passageiro v1.3.0 e Profissional v1.3: telas, tarifas, regras, identidade visual) e caminho para AAB/Play Store e estudo de iOS.
- **Arquitetura de conta e perfis:** pessoa única com perfil passageiro (e-mail) e/ou perfil profissional (WhatsApp) independentes; dados compartilhados só quando necessário; documentos, veículo, status, históricos, avaliações, carteiras e movimentações estritamente separados.
- **Migração e vinculação:** vincular contas existentes dos dois APKs com confirmação segura de identidade (códigos nos dois canais), preservando cadastros, históricos e dados; nunca juntar só por nome/e-mail/telefone iguais; sem decidir troca de login sem apresentar a solução.
- **Servidor e banco de dados:** modelo de dados (pessoa, perfis, empresas, contratos, solicitações, entregas, faturas, pagamentos, carteiras, avaliações, ocorrências), máquinas de estado de solicitação, contrato e fatura (incl. os 6 estados), regras tarifárias versionadas e configuráveis só no admin, trilha de auditoria.
- **Autenticação e permissões:** login por e-mail e/ou WhatsApp, códigos temporários, recuperação de conta, níveis de permissão administrativa (Carlos é o dono e administrador; acesso total ao painel, podendo atuar como profissional titular com 100%, sem comissão).
- **Aprovação profissional:** envio e análise de documentos por categoria, aprovação/recusa com justificativa registrada, bloqueio/liberação, direito de defesa e ocorrências.
- **Solicitações reais:** tempo real, elegibilidade (aprovado, habilitado, online, categoria/veículo), alerta sonoro, push, validade, aceite atômico, acompanhamento, espera e paradas recalculadas por rota real.
- **Financeiro:** carteiras independentes, registros auditáveis, PIX/pagamentos, faturamento empresarial por contrato com limite transacional e as 5 proteções no servidor; estrutura para comissão futura sem percentuais inventados.
- **Painel administrativo unificado:** profissionais, empresas, contratos, financeiro, operação, tarifas/dinâmica, fidelidade, suporte, ocorrências, avaliações e indicadores.
- **Segurança e privacidade:** proteção de documentos e dados pessoais, consentimentos (câmera/gravação), LGPD, backup/recuperação e monitoramento.
- **Custos e dependências:** custos mensais, opções gratuitas primeiro (ex.: Firebase/Supabase) antes de opções pagas, dependências externas, escalabilidade, atualização segura e acesso do dono ao código-fonte e à documentação, sem depender exclusivamente de uma ferramenta.

### Ordem de execução (Documento Principal §23)

- ETAPA 1 — Finalizar os testes do protótipo.
- ETAPA 2 — Corrigir erros e revisar todas as telas e funcionalidades.
- ETAPA 3 — Apresentar o plano técnico da arquitetura definitiva.
- ETAPA 4 — Analisar custos, infraestrutura, segurança e migração.
- ETAPA 5 — Aguardar autorização expressa do proprietário do projeto.
- ETAPA 6 — Desenvolver o sistema real.
- ETAPA 7 — Testar integração, pagamentos, notificações e operação.
- ETAPA 8 — Preparar publicação na Google Play.

### Regras obrigatórias (resumo do §24)

Não apagar nem substituir os APKs atuais sem autorização; não alterar tarifas sem autorização; não misturar carteiras nem históricos; não liberar profissionais sem aprovação real; não liberar faturamento empresarial sem contrato aprovado; sem autoaprovação de crédito; não simular funcionamento real em produção; não implementar funcionalidades reservadas (ida e volta R$ 1,80/km, equipe, comissão, financeiro) antes da autorização; não remover funcionalidades existentes; não alterar o SOU EMPRESA de empresas sem contrato; não confundir a tabela geral empresarial com a tabela do VAI & VEM Express; testes do protótipo não são integração real; manter acesso ao código-fonte e à documentação; preservar todos os dados em qualquer migração; toda alteração apresentada e aprovada antes de afetar os aplicativos atuais.

---

**Próximo passo:** aguardar a avaliação e as decisões de Carlos (Etapas 1–2: finalizar testes do protótipo e corrigir/revisar telas, se ele autorizar ajustes só no protótipo). Nenhuma implementação definitiva sem aprovação expressa.

---

## Adendo 2026-12-15 — Decisão VAI & VEM INTEGRADO v1.3.1

Após esta conferência, Carlos aprovou a **v1.3.1 integrada como nova versão oficial** (app único substituindo Passageiro v1.3.0 + Profissional v1.3), registrada na §26 do Documento Principal. O protótipo unificado conferido aqui é a base visual/funcional de referência. Nesta etapa, só documentação e planejamento: plano técnico, estratégia de migração e matriz de testes em `plano-tecnico-v1.3.1-integrado.md`. APKs atuais intactos, funcionalidades reservadas não implementadas, desenvolvimento definitivo e substituição dependem de testes completos + autorização expressa (Etapa 5 pendente). As divergências e decisões pendentes listadas acima continuam válidas e foram incorporadas ao plano.


---

## Adendo 2026-12-15 — Planejamento aprovado e consolidação final

Após esta conferência e a verificação do plano técnico, Carlos aprovou os seis pontos **em nível de planejamento, com ressalvas**, e determinou a consolidação final da documentação v1.3.1 com cinco observações vinculantes (histórico antigo × saldo real separados; fidelidade empresarial não definitiva sem fórmula aprovada; fechamento conforme cada contrato; controle/acesso do dono a código, banco, servidor e contas; decisões pendentes registradas sem inventar regras). Registro no Documento Principal §27, plano técnico §14 e índice `consolidacao-documentacao-v1.3.1.md`. Fase segue de planejamento/revisão: sem desenvolvimento, alteração de APKs, migração, contratação paga ou substituição — desenvolvimento só após autorização expressa (Etapa 5).
