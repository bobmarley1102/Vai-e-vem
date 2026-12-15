<!--
Documento Principal do Projeto VAI & VEM
Recebido de Carlos em 2026-12-15.
Referência principal para organizar o desenvolvimento do VAI & VEM.
Este documento NÃO autoriza implementação definitiva nem alteração/substituição dos APKs atuais.
Texto abaixo transcrito fielmente como Carlos enviou (25 seções).
Atualização 2026-12-15: decisão aprovada pelo proprietário — VAI & VEM INTEGRADO v1.3.1 como novo aplicativo oficial (seção 26 ao final). Nesta etapa, só documentação e planejamento técnico; APKs atuais intactos, sem implementação definitiva.
-->

VAI & VEM — DOCUMENTO PRINCIPAL DO PROJETO

1. OBJETIVO DO PROJETO

Desenvolver o VAI & VEM como um aplicativo profissional de corridas e entregas, com funcionamento real, integrado a um servidor, banco de dados e painel administrativo.

O aplicativo deverá reunir Passageiro e Profissional dentro de um único aplicativo, com ambientes, funcionalidades, carteiras e históricos independentes.

O objetivo é oferecer uma experiência simples, organizada, segura e confiável, inspirada na facilidade de utilização de aplicativos como 99, sem copiar sua identidade visual.

IMPORTANTE:

- O projeto atualmente possui APKs separados de Passageiro e Profissional.
- Estamos avaliando um protótipo unificado.
- Os APKs atuais devem permanecer intactos até autorização expressa.
- O protótipo não representa um sistema de produção.
- Nenhuma implementação definitiva está autorizada neste documento.

---

2. IDENTIDADE VISUAL

Nome: VAI & VEM.

Slogan: Corridas e entregas do seu jeito.

Identidade visual:

- Azul-petróleo.
- Azul-turquesa.
- Branco.
- Cinza-claro.
- Grafite.
- Verde para confirmação e status online.
- Vermelho para alertas.

A tela inicial apresentada no protótipo foi aprovada visualmente como referência.

Ela deverá apresentar:

- Logo VAI & VEM.
- Texto "Corridas e entregas, do seu jeito".
- Criar conta de Passageiro.
- Criar conta de Profissional.
- Já tenho conta.

Manter a aparência simples, moderna, organizada e confortável em celulares de diferentes tamanhos.

---

3. UM ÚNICO APLICATIVO COM DOIS AMBIENTES

O objetivo final é ter um único aplicativo instalado no celular.

Dentro dele existirão dois ambientes:

A) PASSAGEIRO

- Corridas.
- Entregas.
- SOU EMPRESA.
- Meus pedidos.
- Histórico.
- Carteira.
- Perfil.
- Suporte.
- Fidelidade.

B) PROFISSIONAL

- Cadastro profissional.
- Documentos.
- Veículo.
- Aprovação.
- Online e offline.
- Recebimento de solicitações.
- Aceitar ou recusar.
- Serviços em andamento.
- Histórico.
- Ganhos.
- Carteira.
- PIX.
- Avaliações.
- Perfil e suporte.

Os dois ambientes devem permanecer independentes, embora utilizem a mesma infraestrutura.

---

4. CADASTRO E LOGIN

Na tela inicial devem existir três opções:

1. CRIAR CONTA DE PASSAGEIRO
   Cadastro por e-mail, mantendo o fluxo atual do Passageiro.

2. CRIAR CONTA DE PROFISSIONAL
   Cadastro direto por WhatsApp, mantendo o fluxo atual do Profissional.

Não obrigar o profissional a criar primeiro uma conta de passageiro.

3. JÁ TENHO CONTA
   Permitir acesso com e-mail ou WhatsApp, conforme o cadastro existente.

Também devem existir estas possibilidades:

- Dentro do ambiente Passageiro: opção "Torne-se um motorista".
- Dentro do ambiente Profissional: opção "Adicionar perfil de passageiro".
- Passageiro pode adicionar perfil profissional.
- Profissional pode adicionar perfil de passageiro.
- Quem possuir os dois perfis poderá alternar entre os ambientes.

A alternância somente será liberada quando os perfis estiverem vinculados e o perfil profissional estiver aprovado.

Vinculação segura

A vinculação deve exigir confirmação segura de identidade.

Não juntar contas somente porque possuem:

- Mesmo nome.
- Mesmo e-mail.
- Mesmo telefone.

A demonstração atual utiliza o código 123456. Isso é exclusivamente para testes.

Na versão real, implementar códigos temporários enviados pelos canais correspondentes, com validade, limite de tentativas e proteção contra fraudes.

Migração

Preservar as contas atuais dos dois aplicativos.

O Passageiro utiliza e-mail e o Profissional utiliza WhatsApp.

Apresentar plano de migração e vinculação segura, sem apagar históricos, documentos ou dados existentes.

---

5. AMBIENTE PASSAGEIRO

O passageiro deverá conseguir:

- Solicitar corrida de carro.
- Solicitar corrida de moto.
- Solicitar entrega.
- Solicitar entrega empresarial.
- Acompanhar solicitações.
- Consultar Meus pedidos.
- Consultar histórico.
- Consultar carteira.
- Consultar pagamentos.
- Avaliar profissionais.
- Acessar suporte.
- Adicionar perfil profissional.

O passageiro deve visualizar somente o preço final antes de confirmar a solicitação.

Não mostrar percentuais, fatores internos ou regras da tarifa dinâmica.

---

6. AMBIENTE PROFISSIONAL

O profissional deverá conseguir:

- Criar conta diretamente.
- Cadastrar-se como motorista ou motoboy.
- Enviar documentos.
- Informar veículo.
- Aguardar análise administrativa.
- Consultar situação da aprovação.
- Ficar online ou offline.
- Receber solicitações.
- Aceitar ou recusar.
- Visualizar origem e destino.
- Acompanhar serviço.
- Finalizar serviço.
- Consultar ganhos.
- Consultar carteira.
- Solicitar PIX, conforme integração.
- Consultar histórico.
- Consultar avaliações.
- Acessar suporte.

Nenhum profissional poderá trabalhar antes da aprovação real.

---

7. SOLICITAÇÕES E NOTIFICAÇÕES

Quando um passageiro solicitar uma corrida ou entrega:

- A solicitação deverá chegar aos profissionais elegíveis.
- O pedido deverá aparecer na tela do profissional.
- Deve tocar um alerta sonoro próprio do VAI & VEM.
- Deve funcionar com o aplicativo aberto.
- Deve gerar notificação em segundo plano.
- Deve funcionar com a tela bloqueada, respeitando as permissões do sistema.
- O profissional poderá aceitar ou recusar.
- O pedido deverá desaparecer para os demais quando outro profissional aceitar.
- Deve existir controle de validade da solicitação.

Na versão real, utilizar comunicação em tempo real e notificações integradas ao servidor.

---

8. TARIFAS DE CORRIDAS

Corrida de moto:
R$ 2,00 por quilômetro.

Corrida de carro:
Preservar a tarifa atualmente configurada no aplicativo. Não alterar sem autorização.

O preço apresentado ao passageiro deverá ser o valor final.

---

9. ENTREGAS PARA PESSOA FÍSICA

Tarifas:

Moto:
R$ 2,50 por quilômetro.

Carro:
R$ 3,50 por quilômetro.

Valor mínimo para entrega de carro:
R$ 10,00.

Não alterar essas tarifas sem autorização.

As entregas não incluem alimentos.

Permitir paradas extras opcionais.

Ida e volta

Funcionalidade reservada para uma atualização futura.

Regra definida:
R$ 1,80 por quilômetro sobre a distância total de ida e volta.

Aplica-se a:

- Moto.
- Carro.
- Pessoa física.
- Empresarial.

Não implementar antecipadamente.

---

10. SOU EMPRESA — EMPRESAS SEM CONTRATO

O funcionamento atual deverá ser preservado exatamente como já existe.

Empresas sem contrato continuam entrando em SOU EMPRESA e solicitando normalmente.

Tabela:

Modalidade| Moto| Carro
Econômica| R$ 1,90/km| R$ 2,50/km
Normal| R$ 2,80/km| R$ 3,50/km
Urgente| R$ 3,50/km| R$ 4,20/km

Valor mínimo: R$ 8,00.

Características:

- Econômica: possibilidade de agrupamento.
- Normal: entrega individual.
- Urgente: entrega individual prioritária.

Não acrescentar explicações ou opções de pagamento desnecessárias ao fluxo atual.

Não confundir essa tabela com a tabela específica do VAI & VEM Express.

---

11. CONTRATO EMPRESARIAL

Criar uma opção separada para empresas que desejam solicitar um contrato de entregas.

O funcionamento deverá ser:

1. Empresa solicita o contrato.
2. Administrador recebe a solicitação.
3. Administrador analisa os dados.
4. Administrador negocia condições.
5. Contrato é aprovado e formalizado.
6. Sistema libera o faturamento conforme as condições aprovadas.

Somente empresas com contrato aprovado e ativo poderão utilizar o faturamento contratual.

Experiência da empresa

A empresa deverá continuar entrando normalmente em SOU EMPRESA.

Não deverá existir uma tela diferente para pedir entregas contratadas.

O sistema identificará automaticamente a conta empresarial e verificará a situação do contrato.

- Contrato ativo: libera faturamento.
- Sem contrato: pagamento por entrega.
- Contrato não aprovado: pagamento por entrega.
- Contrato vencido: pagamento por entrega.
- Contrato suspenso: pagamento por entrega.

A verificação deverá acontecer antes da confirmação da solicitação.

Quando a entrega for individual, informar claramente:

"Pagamento individual — esta entrega NÃO será pelo contrato."

Não mostrar regras administrativas internas.

Painel empresarial

A empresa contratada deverá conseguir consultar:

- Dados do contrato.
- Situação do contrato.
- Limite contratado.
- Limite utilizado.
- Saldo disponível.
- Entregas realizadas.
- Histórico das entregas.
- Demonstrativos.
- Faturas.
- Vencimentos.
- Pagamentos.
- Pagamentos parciais.
- Comprovantes.

Faturamento quinzenal

O fechamento deverá seguir as condições estabelecidas em cada contrato.

Permitir configurar:

- Data de fechamento.
- Prazo de pagamento.
- Data de vencimento.
- Limite de crédito.
- Condições negociadas.

Somente entregas concluídas entram no faturamento.

Entregas canceladas não entram como entregas concluídas.

Cada entrega deverá possuir identificação própria para evitar duplicidade.

---

12. REGRA COMPLETA DO LIMITE DE CRÉDITO

Quando o limite for atingido:

1. Sistema identifica o limite atingido.
2. Administrador recebe aviso automático no painel.
3. Novas solicitações deixam de entrar no faturamento contratual.
4. A empresa poderá continuar solicitando entregas com pagamento individual.
5. O aplicativo informa antes da confirmação que aquela entrega será paga individualmente.
6. Entregas anteriores permanecem no período de faturamento.
7. Entregas individuais não entram na fatura contratual.
8. Somente o administrador poderá autorizar novo limite ou liberar novamente o faturamento.

Entrega maior que o saldo restante

Se uma entrega possuir valor superior ao saldo restante, mas ainda não tiver sido atingido o limite:

- Somente aquela entrega será individual.
- Ela ficará fora da fatura contratual.
- Não bloquear o contrato inteiro.
- Não gerar aviso de limite atingido antes de o uso efetivamente atingir o limite.

O bloqueio e o aviso geral devem acontecer quando o limite for efetivamente atingido.

Novo limite

Quando o administrador autorizar novo limite:

- Registrar a alteração.
- Registrar quem autorizou.
- Registrar data e horário.
- Atualizar o saldo.
- Liberar novamente o faturamento, conforme a situação do contrato.

---

13. AS CINCO PROTEÇÕES DO CONTRATO

Implementar as proteções financeiras:

1. Evitar cobrança duplicada de uma mesma entrega.
2. Preservar entregas concluídas no período correspondente, mesmo que o contrato vença ou seja suspenso depois.
3. Não cobrar como concluídas as entregas canceladas.
4. Registrar pagamentos e comprovantes, incluindo pagamentos parciais, com atualização correta do saldo devedor.
5. Proteger faturas geradas contra alterações ou reprocessamentos indevidos, mantendo histórico de operações.

Faturas devem possuir estados claros:

- Aberta.
- Gerada.
- Bloqueada para edição.
- Parcialmente paga.
- Paga.
- Atrasada.

Toda operação financeira deve ter registro e rastreabilidade.

---

14. LIMITE ATINGIDO — COMPORTAMENTO EMPRESARIAL

A empresa não deve ficar impedida de utilizar o aplicativo.

Quando o limite contratual acabar:

- Faturamento contratual bloqueado para novas solicitações.
- Pagamento individual continua disponível.
- Aviso administrativo automático.
- Empresa informada antes da confirmação.
- Administrador controla a liberação.

O administrador poderá negociar novo limite.

Não permitir que a própria empresa aumente seu crédito.

---

15. PAINEL ADMINISTRATIVO UNIFICADO

Criar painel administrativo protegido, com acesso por permissões.

Profissionais

- Cadastro.
- Documentos.
- Aprovação.
- Recusa.
- Bloqueio.
- Situação profissional.
- Histórico.
- Avaliações.
- Ocorrências.

Empresas

- Cadastro.
- Solicitações de contrato.
- Análise.
- Aprovação.
- Suspensão.
- Vencimento.
- Histórico.

Contratos

- Criar contrato.
- Editar condições conforme autorização.
- Definir limite.
- Definir fechamento.
- Definir vencimento.
- Consultar utilização.
- Aumentar limite.
- Suspender ou reativar.
- Registrar negociações.

Financeiro

- Faturas.
- Pagamentos.
- Pagamentos parciais.
- Comprovantes.
- Valores pendentes.
- Valores vencidos.
- Histórico de alterações.

Operação

- Corridas.
- Entregas.
- Tarifas.
- Tarifa dinâmica.
- Profissionais online.
- Ocorrências.
- Suporte.
- Indicadores.

Os atalhos do painel lateral do protótipo deverão estar organizados e funcionar corretamente.

---

16. TARIFA DINÂMICA

A nova grade solicitada para atualização:

Horário| Funcionamento
22h–05h| Acréscimo variável de 15% a 25%
05h–06h| Conforme demanda
06h–09h| Faixa programada
09h–15h30| Conforme demanda
15h30–20h| Faixa programada
20h–22h| Conforme demanda

Outras condições:

- Chuva manual: +15%.
- Teto acumulado: 25%.
- Madrugada: variação entre +15% e +25%, conforme demanda e nível definido pelo sistema.
- Aplicação nas modalidades previstas: corridas de carro e moto, entregas comuns e modalidades empresariais aplicáveis.
- Entrega urgente empresarial negociada fica fora da dinâmica.

Os percentuais das demais faixas programadas e os critérios completos de demanda ainda precisam ser definidos.

O passageiro visualiza somente o preço final.

O profissional recebe o preço final da solicitação.

Detalhes internos da dinâmica ficam disponíveis apenas para administração.

IMPORTANTE: essa nova grade é uma solicitação de atualização e não deve ser considerada implementada nos APKs atuais.

---

17. ESPERA E PARADAS

Espera:

- Dois minutos gratuitos no embarque ou retirada.
- Depois, cobrança proporcional ao valor da solicitação.
- Regra configurável.
- Aplicação a corridas de passageiros, entregas comuns e empresariais.

Paradas extras:

- Opcionais nas entregas.
- O cliente pode pedir uma entrega simples ou incluir destinos adicionais.

Ida e volta permanece reservada para atualização futura.

---

18. CARTEIRAS E FINANCEIRO DOS PERFIS

Carteira de passageiro:

- Saldo.
- Créditos.
- Débitos.
- Histórico.
- Pagamentos.
- PIX, conforme integração.

Carteira profissional:

- Ganhos.
- Créditos.
- Débitos.
- Histórico de serviços.
- Taxas e comissões quando definidas.
- PIX, conforme integração.

As carteiras nunca devem ser misturadas.

Preparar estrutura para comissões futuras, sem inventar percentuais.

Na versão real, utilizar registros financeiros persistentes e auditáveis.

---

19. SEGURANÇA, AVALIAÇÕES E DIREITO DE DEFESA

Implementar:

- Verificação de identidade.
- Proteção dos documentos.
- Controle de aprovação.
- Avaliações separadas por perfil.
- Taxa de aceitação.
- Taxa de cancelamento.
- Direito de defesa do profissional.
- Registro de motivos de cancelamento.
- Anexos de evidências.
- Histórico de ocorrências.

Motivos excepcionais:

- Problema mecânico.
- Segurança.
- Emergência médica.
- Problema na via.
- Problema com passageiro.
- Clima perigoso.
- Outro.

Registrar automaticamente informações da ocorrência, como serviço, horário e localização, conforme permissões e legislação.

Gravação e uso de câmera devem possuir avisos claros, consentimento quando necessário e respeito à legislação.

---

20. INFRAESTRUTURA REAL

Antes da implementação, apresentar plano técnico completo.

Precisamos definir:

- Tecnologia do aplicativo.
- Arquitetura do servidor.
- Banco de dados.
- Autenticação.
- Integração dos perfis.
- Comunicação em tempo real.
- Notificações.
- Armazenamento de documentos.
- Proteção de dados.
- Integração de pagamentos e PIX.
- Painel administrativo.
- Backup.
- Recuperação de dados.
- Monitoramento.
- Custos mensais.
- Dependências externas.
- Escalabilidade.
- Processo de atualização.

O usuário deverá ter acesso ao código-fonte, à documentação e aos recursos necessários para administrar o projeto.

Não depender exclusivamente de uma ferramenta para manter o aplicativo.

---

21. PUBLICAÇÃO NA GOOGLE PLAY

Após o desenvolvimento e os testes reais:

- Preparar versão Android.
- Gerar AAB assinado.
- Configurar assinatura.
- Criar ícone e imagens.
- Preparar descrição.
- Criar política de privacidade.
- Preencher declarações de segurança.
- Configurar Google Play Console.
- Realizar testes exigidos.
- Enviar para análise.
- Publicar.

Avaliar iOS futuramente.

---

22. ESTADO ATUAL DO PROJETO

O Muse reuniu em um protótipo unificado:

- Tela inicial com os dois cadastros.
- Login e vinculação demonstrativos.
- Alternância de ambientes.
- Carteiras e históricos separados.
- SOU EMPRESA.
- Contrato Empresarial.
- Painel da empresa.
- Painel administrativo.
- Limite de crédito.
- Faturamento quinzenal.
- Faturas e pagamentos.
- Cinco proteções financeiras.

Testes demonstrativos já realizados:

- Limite atingido.
- Bloqueio do faturamento.
- Aviso administrativo.
- Entrega individual fora da fatura.
- Liberação após novo limite.
- Fatura gerada e bloqueada.
- Reprocessamento sem duplicidade.
- Pagamento parcial com comprovante.
- Fatura atrasada após avanço da data.

A tela inicial apresentada foi aprovada visualmente como referência.

Os testes do restante do protótipo continuam.

---

23. ORDEM DE EXECUÇÃO

ETAPA 1 — Finalizar os testes do protótipo.

ETAPA 2 — Corrigir erros e revisar todas as telas e funcionalidades.

ETAPA 3 — Apresentar o plano técnico da arquitetura definitiva.

ETAPA 4 — Analisar custos, infraestrutura, segurança e migração.

ETAPA 5 — Aguardar autorização expressa do proprietário do projeto.

ETAPA 6 — Desenvolver o sistema real.

ETAPA 7 — Testar integração, pagamentos, notificações e operação.

ETAPA 8 — Preparar publicação na Google Play.

---

24. REGRAS OBRIGATÓRIAS PARA O MUSE

1. Não apagar os APKs atuais.
2. Não substituir os aplicativos sem autorização.
3. Não alterar tarifas sem autorização.
4. Não misturar carteiras.
5. Não misturar históricos.
6. Não liberar profissionais sem aprovação real.
7. Não liberar faturamento empresarial sem contrato aprovado.
8. Não permitir autoaprovação de crédito.
9. Não simular funcionamento real na versão de produção.
10. Não implementar funcionalidades reservadas para atualizações futuras antes da autorização.
11. Não remover funcionalidades já existentes.
12. Não alterar o SOU EMPRESA atual para empresas sem contrato.
13. Não confundir a tabela geral empresarial com a tabela do VAI & VEM Express.
14. Não considerar testes do protótipo como integração real.
15. Manter acesso ao código-fonte e documentação.
16. Preservar todos os dados existentes durante qualquer migração.
17. Toda alteração deverá ser apresentada e aprovada antes de afetar os aplicativos atuais.

---

25. SOLICITAÇÃO ATUAL AO MUSE

Muse, este documento reúne as decisões e os requisitos consolidados do projeto VAI & VEM.

Quero que você utilize este documento como referência principal para organizar o desenvolvimento.

Neste momento:

- Não iniciar a implementação definitiva.
- Não alterar os APKs atuais.
- Não substituir arquivos de produção.
- Não remover funcionalidades.
- Não presumir que as funcionalidades demonstradas no protótipo já funcionam em produção.

Primeiro, faça uma conferência geral do protótipo atual em relação a este documento.

Apresente:

1. O que já está representado no protótipo.
2. O que ainda está faltando.
3. O que apresenta divergências em relação aos requisitos.
4. Quais regras ainda precisam de decisão.
5. Quais funcionalidades dependerão de infraestrutura real.
6. O que precisa ser preparado para a futura arquitetura definitiva.

Depois, apresente um relatório de conferência completo.

O objetivo é construir o VAI & VEM com qualidade, segurança, controle administrativo e funcionamento real.

Não avançar para implementação sem aprovação expressa.

Junta tudo com q já temos

---

## 26. DECISÃO APROVADA — VAI & VEM INTEGRADO v1.3.1 (2026-12-15)

> Seção adicionada em 2026-12-15 por decisão aprovada do proprietário do projeto, Carlos. As 25 seções acima permanecem como referência; esta seção registra a decisão e ajusta o status do projeto de forma consistente, sem apagar o conteúdo anterior.

### Nova versão oficial

**VAI & VEM INTEGRADO v1.3.1** passa a ser o novo aplicativo oficial planejado do projeto: um único aplicativo que reunirá os dois ambientes hoje separados:

- VAI & VEM Passageiro v1.3.0
- VAI & VEM Profissional v1.3

O protótipo unificado atual (`prototipo-vai-e-vem-integrado`, com SOU EMPRESA, Contrato Empresarial, limite de crédito, as 5 proteções e painel administrativo simulado) é a **base visual e funcional de referência** para a v1.3.1. Protótipo não é sistema de produção: dados de exemplo, aprovação simulada e testes demonstrativos não são integração real.

### Regras obrigatórias da v1.3.1

1. Manter cadastro independente de passageiro e profissional.
2. Permitir que uma pessoa crie diretamente uma conta profissional, sem precisar criar uma conta de passageiro.
3. Permitir adicionar um perfil profissional dentro da conta de passageiro e vice-versa ("Torne-se um motorista" / "Adicionar perfil de passageiro").
4. Permitir alternância entre os ambientes somente quando os perfis estiverem corretamente vinculados **e** o profissional estiver aprovado.
5. Manter carteiras, históricos, avaliações e informações financeiras separados.
6. Preservar todos os cadastros e históricos dos aplicativos anteriores.
7. Planejar uma migração segura, sem perda de dados.

Complementos já aprovados neste documento e mantidos: vinculação somente com confirmação segura de identidade (nunca juntar contas só por nome, e-mail ou telefone iguais — §4); nenhum profissional trabalha antes de aprovação real (§6); cliente vê só o preço final (§5); tarifas atuais preservadas sem alteração sem autorização (§§8–10); SOU EMPRESA de empresas sem contrato inalterado (§10); Contrato Empresarial e limite de crédito conforme §§11–14; Carlos é o dono e o administrador do sistema (§15); funcionalidades reservadas/pendentes (ida e volta §9, equipe, fórmula de comissão, financeiro avançado) **não** são implementadas sem aprovação específica.

### Orientação de execução desta etapa

- **Nesta etapa:** atualizar documentação e planejamento técnico para considerar a v1.3.1 como o novo aplicativo oficial. Plano técnico, estratégia de migração e testes necessários em `plano-tecnico-v1.3.1-integrado.md` (mesma pasta).
- **Não apagar, modificar ou substituir os APKs atuais nesta etapa.** Passageiro v1.3.0 e Profissional v1.3 permanecem intactos e em uso.
- **Não desenvolver a versão definitiva ainda** e não implementar funcionalidades pendentes ou reservadas sem aprovação específica.
- Antes de desenvolver a versão definitiva: apresentar plano técnico, estratégia de migração e testes necessários (feito no arquivo do plano; aguardando avaliação de Carlos).
- **A substituição dos dois aplicativos antigos pela v1.3.1 acontecerá somente depois dos testes completos e da autorização expressa de Carlos.** Essa é a trava final (gate) do projeto.

### Ajuste de status em relação às Etapas 1–8 (§23)

Esta decisão **avança o planejamento**: a Etapa 3 (plano técnico) e a Etapa 4 (custos, infraestrutura, segurança e migração) ganham o documento `plano-tecnico-v1.3.1-integrado.md` como proposta para avaliação. Não muda as travas: Etapa 5 (autorização expressa do proprietário para desenvolver o sistema real) **continua pendente**; Etapas 6–8 (desenvolver, testar, publicar) só após essa autorização; e a substituição dos APKs antigos exige, além disso, testes completos aprovados + autorização expressa específica para substituir.

Objetivo registrado por Carlos: ter um único VAI & VEM, completo, integrado, seguro e preparado para crescer.


---

## 27. PLANEJAMENTO APROVADO E CONSOLIDAÇÃO DA DOCUMENTAÇÃO v1.3.1 (2026-12-15)

Carlos revisou o relatório de verificação do plano técnico (`verificacao-plano-tecnico-v1.3.1.md`): **avaliação positiva; os seis pontos estão aprovados em nível de planejamento, respeitando as ressalvas identificadas** — (1) 25 seções + §26 respeitadas, (2) tarifas atuais preservadas, (3) Contrato Empresarial protegido, (4) migração sem perda de históricos/saldos, (5) acesso do dono/administrador a código-fonte, banco e painel, (6) custos gratuitos e pagos separados.

### Observações vinculantes de Carlos (regras de planejamento)

1. **Histórico financeiro antigo × saldo real disponível — separados.** Registros migrados dos apps atuais (ganhos/históricos locais, contagens) são apenas histórico, com origem e data marcadas; nunca viram saldo sacável/disponível. Saldo real só nasce de operações registradas no servidor após o lançamento da v1.3.1 (ou de validação/registro expresso do administrador, auditado).
2. **Fidelidade empresarial não é definitiva.** As faixas 0/5/8/10/12% estão registradas e a contagem é controle/exibição; o desconto empresarial **não** entra no cálculo e a funcionalidade não é considerada implementada enquanto Carlos não aprovar a fórmula.
3. **Fechamento empresarial por contrato.** Data de fechamento, vencimento, prazo de pagamento, limite de crédito, modalidades autorizadas e condições/valores negociados são os de **cada contrato** — nenhuma regra única/fixa vale para todas as empresas. Quinzenal × mensal é configuração/padrão a decidir, nunca imposição sobre contrato já negociado.
4. **Controle e acesso de Carlos garantidos.** Código-fonte, banco de dados, servidor e demais contas do projeto (Google/Play, domínio, PIX/pagamentos, WhatsApp) em nome dele, como proprietário/administrador principal; chave de assinatura sob custódia dele; exportação completa/backup com restauração testada; painel administrativo com acesso total e auditoria; plano de saída sem dependência exclusiva de ferramenta/provedor.
5. **Decisões pendentes registradas, sem inventar regras.** Nenhum percentual, taxa, horário, fórmula ou condição pendente é presumido, ativado ou oferecido ao cliente; cada um só entra com decisão registrada de Carlos.

### Estado e trava

- **Continuamos na fase de planejamento e revisão.** A documentação da v1.3.1 está consolidada em `consolidacao-documentacao-v1.3.1.md` (índice do conjunto, status de cada documento, pontos aprovados, observações vinculantes e registro de decisões pendentes).
- **Não desenvolver** o aplicativo definitivo, **não alterar** os APKs atuais (Passageiro v1.3.0 e Profissional v1.3 intactos), **não realizar migração** de dados, **não contratar** serviços pagos e **não substituir** os aplicativos atuais nesta fase.
- **Etapa 5 continua pendente:** o desenvolvimento só avança após **autorização expressa** de Carlos; a substituição dos APKs antigos, somente após testes completos + autorização expressa específica.
