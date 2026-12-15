# VAI E VEM — Testes de concorrência (desenho e roteiro)

**Status:** para revisão. Nada executado no Supabase. O arquivo
`140_concurrency_tests.sql` prova as travas únicas em uma sessão com
dados fictícios e rollback. A corrida real exige sessões paralelas
chamando as **funções de servidor** quando elas existirem e forem
autorizadas; o app nunca grava direto nessas tabelas.

## Padrão obrigatório nas funções

Toda operação disputada roda em **uma transação**, relê e trava a linha
que serializa a disputa com `SELECT ... FOR UPDATE`, revalida estado e
regra depois da trava, grava evento/auditoria junto e usa índice único
+ chave de idempotência como última defesa. Erro de unicidade/idempotência
vira resposta controlada ("já aceito", "já registrado"), nunca duplicidade
nem erro cru para o usuário.

## 1. Aceite de corrida/entrega por dois profissionais

Cenário: solicitação ofertada aos profissionais fictícios P1 e P2;
os dois chamam `aceitar_oferta` ao mesmo tempo, repetindo 50 vezes com
solicitações novas.

Função deve: autenticar e resolver o profissional; travar a
solicitação; reler oferta dele (pendente, não expirada) e situação da
solicitação; marcar uma oferta `aceita`, as demais
`substituida`/`expirada`; gravar profissional/veículo e evento.
Índice `oferta_aceita_unica_idx` garante um vencedor mesmo se a trava
for esquecida em código futuro.

Esperado: exatamente 1 sucesso e 1 resposta "já aceito por outro" por
rodada; 1 linha `aceita`; profissional designado é o vencedor; perdedor
não é punido; nenhum ganho/lançamento duplicado na conclusão.

## 2. Limite empresarial sob pedidos paralelos

Cenário: contrato ativo fictício com limite R$ 100,00 e uso R$ 60,00;
duas entregas empresariais de R$ 30,00 chegam ao mesmo tempo. Só uma
pode entrar no faturamento (uso R$ 90,00); a outra deve ser oferecida
como **pagamento individual** com o aviso literal, fora da fatura, sem
bloquear o contrato inteiro. Repetir com entrega maior que o saldo
restante e com uso atingindo exatamente o limite (alerta ao admin,
novas solicitações individuais até novo limite autorizado).

Função deve: autenticar empresa/responsável; travar a linha do
contrato; somar itens faturáveis do período aberto + pedidos aceitos
ainda não faturados conforme desenho final; decidir contrato ×
individual; criar solicitação e reserva/item na mesma transação;
registrar alerta/evento quando o limite for atingido. Sem trava do
contrato, duas leituras simultâneas estouram o limite — esse é o teste
que reprova a implementação.

Esperado: uso nunca passa do limite; nenhuma entrega individual entra
em `item_faturavel`; nenhuma entrega contratual fica sem item/reserva;
alerta de limite uma única vez por atingimento; novo limite só pelo
administrador, com evento auditado.

## 3. Pagamento duplicado e reprocessamento de fatura

Cenário: administrador registra o mesmo pagamento duas vezes em
paralelo, com a mesma chave de idempotência; depois o fechamento do
período é reprocessado duas vezes em paralelo.

Função deve: autenticar administrador; travar a fatura; conferir
situação e saldo devedor; inserir pagamento com chave única; atualizar
situação (parcial/paga/atrasada) e auditoria na mesma transação.
Fechamento trava contrato/período, confere demonstrativo, gera uma
fatura por período e item único por solicitação.

Esperado: 1 pagamento gravado e a repetição devolve o original; soma
paga nunca duplica; 1 fatura por período; item faturável único por
entrega; fatura bloqueada não muda valor/itens retroativamente;
pagamento parcial preserva histórico e saldo devedor correto.

## 4. Saldo e lançamento duplicado

Cenário: conclusão da mesma solicitação é reenviada em paralelo e um
estorno é tentado duas vezes.

Função deve: travar a carteira; chave de idempotência por
solicitação/finalidade; saldo após calculado no servidor; estorno é
novo lançamento referenciando o original, também idempotente.
`movimentacao_financeira` não aceita `UPDATE`/`DELETE` de ninguém.

Esperado: 1 crédito por conclusão; saldo igual à soma do livro-razão;
estorno único; nenhuma edição de lançamento antigo.

## Como rodar depois (somente teste autorizado)

1. Aplicar migrações no teste somente com autorização expressa e
   rodar `120`, `130` e `140` com dados fictícios.
2. Com as funções de servidor escritas e revisadas, rodar os cenários
   acima com 2+ sessões simultâneas e repetições, registrando sucesso/
   negação por rodada e conferindo as invariantes no banco.
3. Critério de aceite: zero duplicidade, zero estouro de limite, zero
   aceite duplo, zero saldo divergente do livro-razão. Qualquer falha
   bloqueia piloto até correção e novo teste.
