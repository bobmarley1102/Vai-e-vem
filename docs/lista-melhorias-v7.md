# Lista de melhorias — VAI E VEM v7 (teste servidor)

Atualizado em 2026-12-15 (noite). App `teste-servidor-7` (versionCode 7,
pacote `com.vaievem.teste.servidor`, mesma assinatura da v6, atualiza por
cima). Somente teste/gratuito; APKs atuais intactos.

| # | Melhoria pedida | Status na v7 |
|---|---|---|
| 1 | Formulário escuro tipo Passageiro v1.3.0 (Onde retirar? / Usar minha localização / Onde entregar? / + Adicionar outra entrega, até 5, subir/descer, rota OSRM total, preço final do servidor) | Feito — telas corrida/entrega/SOU EMPRESA escuras (petróleo), até 5 destinos com ↑/↓/remover, rota real pelo trajeto inteiro, só preço final |
| 2 | Econômica agrupável com mais destinos | Feito — mesmo multi-destino na Econômica; Normal/Urgente mantêm 1 destino (individual) |
| 3 | Nova tentativa automática quando a rede falhar | Feito — 3 tentativas (0,8/1,6/3,2 s) só em leitura ou operação com chave de idempotência/idempotente; mesma chave reaproveitada, sem duplicar pedido/resgate; mensagem clara em pt-BR |
| 4 | GPS exato do passageiro | Feito — localização precisa contínua enquanto a tela de pedido está aberta, precisão (± m) na tela, ponto enviado no pedido, ajuste manual do ponto (10 m N/S/L/O); profissional vê distância até a retirada e precisão do cliente |
| 5 | Motorista muda a ordem das entregas | Feito — após aceitar, lista de entregas com ↑/↓ chamando `reordenar_paradas`; preço não muda (avisado na tela) |
| 6 | Navegação no serviço (abrir no Maps) | Feito — botão "Navegar até…" abre Google Maps (retirada antes do CHEGUEI; próxima entrega depois), com fallback `geo:`; Android abre fora do app |
| 7 | Ida e volta | Feito (regra de teste) — interruptor só em entregas PF e empresariais, prévia/criação via RPCs v7; não vale para corrida |
| 8 | Cadastro de contrato com dados completos | Feito — contratante e contratado completos (nome/razão social, nacionalidade/estado civil se PF, CPF/CNPJ com máscara e dígito verificador, rua/número/bairro/cidade/UF/CEP, representante se PJ), sem profissão; envia para o servidor de teste |
| 9 | Carteira/resgate do profissional | Feito — saldo, pendente reservado e disponível do servidor, solicitar resgate, lista de resgates; admin aprova/recusa/paga (teste) no painel |
| 10 | Entrega de empresa de verdade | Feito — confirma via `criar_solicitacao_empresa_v7` + despacho; aviso claro de pagamento individual quando sem contrato/modalidade/limite; demonstração do contrato separada e rotulada, nunca conclui entrega sozinha |

Não implementado (aguardando decisão): Econômica de carro compartilhada e
indicação com código/link.

## Decisões pendentes de Carlos

- Ida e volta: vale também para entrega empresarial e de carro? (Na v7 de
  teste entrou nos dois, até decisão.)
- Repasse semanal: qual dia da semana? (Resgate antecipado já funciona no
  teste; o dia do repasse automático está em aberto.)

## Como testar no celular

1. Instalar a v7 por cima da v6 (mesmo pacote/assinatura; sessão e veículo
   preservados). Painel "Teste servidor" continua recolhido.
2. Entrega: conferir tela escura, adicionar entregas (até 5), subir/descer,
   ligar ida e volta e ver o preço final mudar pelo servidor.
3. "Usar minha localização atual": conferir precisão (± m) e ajustar o ponto.
4. Confirmar a entrega, ficar online como profissional, aceitar: ver
   distância até a retirada, precisão do cliente, botão de navegação e
   reordenar as entregas (preço igual).
5. SOU EMPRESA: informar a razão social, escolher Econômica, adicionar
   destinos, confirmar e conferir o aviso de pagamento individual (sem
   contrato) — o pedido fica aguardando profissional, não conclui sozinho.
6. Contrato Empresarial: preencher contratante/contratado e enviar;
   conferir no painel (admin) em "Solicitações de contrato".
7. Ganhos (profissional): ver carteira do servidor, solicitar resgate e,
   no painel como admin, aprovar e marcar como pago.
8. Rede: ligar o modo avião por alguns segundos ao confirmar — o app tenta
   de novo sozinho e não duplica o pedido.
