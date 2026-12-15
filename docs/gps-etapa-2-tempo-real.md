# VAI & VEM — GPS ETAPA 2 (tempo real) — documentado para desenvolvimento posterior

> Status em 2026-12-15: **somente documentado, NÃO implementado.** A Etapa 1 (permissão precisa com explicação, botão "Usar minha localização atual", preenchimento automático do endereço, mapa com origem/destino/rota antes da confirmação, recálculo sem travar, aviso de GPS indisponível/fraco, nunca inventar distância/rota/preço) foi aprovada por Carlos para o protótipo v1.3.1. A Etapa 2 depende de servidor/banco reais, contas em nome de Carlos (dono/administrador) e autorização expressa posterior. Serviços gratuitos primeiro, respeitando limites dos planos gratuitos; nenhum serviço pago sem autorização.

## Objetivo

GPS profissional em tempo real com acompanhamento pelo passageiro, deslocamento real, distribuição por proximidade, notificações e compartilhamento da viagem — sem rastreamento fora de serviço e sem inventar posição, distância ou preço.

## Escopo planejado

### 1. GPS profissional em tempo real
- Profissional aprovado, online ou em serviço, envia localização ao servidor com permissão explícita (precisa), explicação clara e indicador visível de envio ativo.
- Envio só enquanto online/em serviço; para ao ficar offline, finalizar o serviço ou revogar a permissão.
- Frequência adaptativa: a cada poucos segundos ou por distância mínima percorrida, o que vier primeiro, para economizar bateria e dados; pausa com aparelho parado.
- Precisão registrada junto da posição; posição fraca/antiga marcada como tal, nunca apresentada como exata.
- Funcionamento em segundo plano e com tela bloqueada respeitando permissões do Android (serviço em primeiro plano com notificação persistente quando exigido pelo sistema).

### 2. Acompanhamento pelo passageiro
- Mapa ao vivo com profissional, origem, destino e rota; previsão de chegada calculada da rota real (OSRM/serviço gratuito), recalculada sem travar a tela.
- Estados claros: profissional a caminho da retirada, chegou, em viagem/entrega, concluído.
- Se a posição ficar velha ou o GPS falhar: aviso honesto ("localização temporariamente indisponível"), última posição com horário, sem inventar movimento.
- Cliente continua vendo só o preço final; detalhes internos ficam na administração.

### 3. Deslocamento real
- Distância real do profissional até a retirada no aceite, pela rota (nunca linha reta inventada como rota).
- Regra vigente preservada: **2 km grátis + R$ 0,50/km excedente proporcional à fração**, uma vez só, sem duplicar em agrupadas, nas seis modalidades.
- Sem GPS real do profissional + servidor, deslocamento permanece **R$ 0,00** — nada inventado (como hoje).
- Frações do deslocamento: confirmação definitiva ainda é decisão pendente de Carlos.

### 4. Distribuição por proximidade
- Solicitação chega aos profissionais elegíveis (aprovados, online, categoria/veículo compatível) priorizando proximidade da retirada.
- Aceite atômico no servidor: quando um aceita, o pedido some para os demais; recusar sem punição (não baixa avaliação nem bloqueia).
- Controle de validade da solicitação e reenvio/expansão de raio se ninguém aceitar, com regras definidas por Carlos antes de ativar.
- Sem negociação de preço tipo inDrive.

### 5. Notificações
- Alerta sonoro próprio do VAI & VEM, push em segundo plano e com tela bloqueada, respeitando permissões.
- Notificações de chegada, aceite, cancelamento e conclusão para passageiro/empresa e profissional.
- Push com app fechado pode exigir plano com funções de servidor (ex.: Firebase Blaze) — custo só com autorização expressa; no gratuito, avaliar limites reais antes de prometer.

### 6. Compartilhamento da viagem
- Link de acompanhamento para pessoa de confiança, com validade limitada ao serviço e revogável.
- Mostra só o necessário (posição aproximada/ao vivo, nome e placa do profissional), sem WhatsApp e sem documentos.
- Código de confirmação continua opcional, conforme decisão vigente.

### 7. Espera medida (relacionada, regra ainda em conflito)
- Botão "cheguei" do profissional + posição para medir espera de verdade.
- Cobrança de espera **não** entra sem resolver o conflito: regra atual (2 min grátis, depois R$ 10,00/30 min proporcional ao segundo) × projeto geral (proporcional ao valor da solicitação, configurável). Decisão de Carlos.

## Bateria, dados e privacidade
- Localização coletada só com finalidade (serviço/distribuição), consentimento e transparência; retenção mínima do trajeto, acesso restrito e auditado (LGPD).
- Documentos (CNH/CRLV) nunca exibidos ao cliente; cliente vê só nome e placa.
- Controles: pausar envio ao ficar offline, precisão/frequência adaptativas, aviso de consumo, funcionamento degradado honesto sem GPS.
- Carlos, dono/administrador, com acesso ao código-fonte, banco, servidor, painel e contas em seu nome; exportação/backup e plano de saída sem dependência exclusiva.

## Infraestrutura (gratuito primeiro)
- Opções gratuitas a avaliar nos limites reais: Firebase Spark (Firestore/Auth/FCM; sem Cloud Functions no Spark) e Supabase free (pausa após inatividade), Photon/OSRM gratuitos para endereço/rota.
- Tempo real, push com app fechado, webhook de WhatsApp e mapas em escala podem exigir plano pago — item a item, só com autorização expressa de Carlos, custos gratuitos e pagos sempre separados.
- Arquitetura preparada para Play Store/AAB no futuro e distribuição inicial por APK direto, atualizações sem perder cadastros/históricos/dados.

## Decisões necessárias de Carlos antes de implementar
1. Provedor do servidor e orçamento (gratuito primeiro).
2. Frequência/precisão do envio de localização e retenção do trajeto.
3. Raio inicial e expansão da distribuição por proximidade; tempo de validade da solicitação.
4. Frações definitivas do deslocamento e exibição ao cliente/profissional.
5. Resolução do conflito da taxa de espera e taxa de cancelamento (ainda indefinida).
6. Compartilhamento: validade do link e o que ele mostra.
7. Percentuais/critérios da dinâmica nova (grade não ativada) e composição sem duplicar.
8. Chave de assinatura definitiva e pacote final antes da distribuição ampla.

## Fora desta etapa até autorização específica
Funcionalidades reservadas (ida e volta R$ 1,80/km, Equipe de Profissionais, comissão variável até 12%, controle financeiro/repasses), migração definitiva de dados, publicação na Google Play, contratação de serviços pagos e substituição dos apps atuais.
