# VAI E VEM — Validação obrigatória das funções de servidor

**Status:** desenho para revisão de Carlos. Nenhuma função foi escrita,
nenhuma migração foi executada e o Supabase não foi conectado/alterado.

## Regra geral antes de usar `service_role`

`service_role` ignora RLS. Por isso, nenhuma função pode recebê-lo como
atalho: primeiro ela valida, nesta ordem, e só depois grava.

1. **Autenticação:** token válido; `auth.uid()` presente; sessão não
   expirada/revogada; usuário não bloqueado. Sem `auth.uid()`, nega.
   Nunca aceitar `pessoa_id`, `perfil_id`, `empresa_id`, preço, saldo,
   situação ou papel vindos do corpo da requisição como verdade.
2. **Resolução de identidade no banco:** localizar `pessoa` por
   `auth_user_id = auth.uid()` e o perfil correspondente à operação
   (passageiro, profissional, responsável por empresa ou administrador
   em `admin_usuario` ativo). Perfil de outro ambiente não autoriza.
3. **Autorização/papel:** passageiro só age no próprio pedido/perfil;
   profissional só se aprovado e, quando aplicável, online/elegível;
   empresa só pelo responsável/associação vigente; administrador só se
   `eh_admin()`; suporte nunca aprova, altera dinheiro, limite ou tarifa.
4. **Propriedade e vínculo com o objeto:** reler a linha alvo no banco e
   conferir dono/designado/empresa/contrato. ID inexistente e ID alheio
   retornam a mesma negação genérica, sem vazar existência.
5. **Estado e transição permitida:** conferir situação atual e máquina
   de estados (ex.: aceitar só oferta pendente e não expirada; fechar só
   período aberto/em conferência; pagar só fatura aberta/gerada/
   parcialmente paga/atrasada). Transição inválida não grava nada.
6. **Entrada e regra comercial no servidor:** validar tipos, tamanhos,
   coordenadas, peso/dimensões, modalidade, veículo e horários; buscar
   tarifa/dinâmica/fidelidade/deslocamento na configuração vigente;
   recalcular distância/preço/limite. Valor enviado pelo app é ignorado
   ou, se divergir do calculado, a operação é recusada.
7. **Transação e concorrência:** operações compostas em uma transação,
   com `SELECT ... FOR UPDATE` na linha que serializa a disputa
   (solicitação/oferta, contrato, carteira, fatura/período) e índices
   únicos como última trava. Ver `140_concurrency_tests.sql`.
8. **Idempotência:** chave do cliente + finalidade + dono conferidos;
   repetição com a mesma chave devolve o resultado original sem duplicar
   pedido, aceite, lançamento, item faturável ou pagamento. Mesma chave
   com conteúdo diferente é recusada.
9. **Auditoria/evento:** gravar evento/auditoria na mesma transação,
   com ator resolvido no servidor, antes/depois resumidos sem segredo,
   motivo/justificativa quando exigida e horário do servidor.
10. **Resposta mínima:** devolver só o necessário (cliente vê preço
    final e nome/placa do designado; nunca CNH, regra interna, saldo
    alheio, localização fora do serviço ou chave/segredo).
11. **Falha fechada:** qualquer dúvida de identidade, propriedade,
    estado, preço, limite ou posição válida nega ou mantém valor
    honesto (ex.: deslocamento R$ 0,00 sem posição válida), sem inventar.

Funções transacionais em SQL (`security definer`) seguem a mesma lista,
com `search_path` travado, `EXECUTE` revogado de `anon`/`public` e
concedido só ao papel necessário. Edge Function guarda `service_role`
somente em segredo do servidor, nunca no app, repositório ou chat.

## Funções previstas e validações específicas

| Função | Quem chama | Validações específicas antes de gravar |
|---|---|---|
| Criar/completar cadastro passageiro | usuário autenticado por e-mail | `auth.uid()` sem pessoa duplicada; e-mail confere com Auth; cria pessoa+perfil+carteira em transação; situação inicial definida no servidor |
| Criar/completar cadastro profissional | usuário autenticado; canal WhatsApp a decidir | WhatsApp único; categoria válida; situação nasce `em_analise`; veículo nasce inativo; documento pendente; sem autoaprovação |
| Enviar/conferir código e vincular perfis | dono dos dois canais | código com hash, finalidade, destino, validade, tentativas e uso único; prova dos dois canais; perfis ainda não vinculados a outra pessoa; nunca fundir só por nome/e-mail/telefone iguais |
| Atualizar campos seguros de perfil | próprio usuário | somente nome/telefone/foto/meta/nome fantasia/modelo/cor conforme grants; qualquer campo protegido no payload é recusado, não ignorado silenciosamente |
| Visão nome + placa | solicitante do serviço ativo | pedido pertence ao chamador/empresa; profissional é o designado; retorna só nome, placa, veículo e foto permitida; nunca CNH/CRLV/WhatsApp |
| Analisar documento e aprovar/recusar/bloquear profissional | administrador | `eh_admin()`; documento pertence ao profissional; justificativa obrigatória em recusa/bloqueio; registra `analise_profissional` e auditoria; veículo só ativa se aprovado e conferido |
| Cadastrar/analisar empresa e solicitação de contrato | responsável / administrador | empresa do chamador; solicitação nasce `solicitado`; decisão só admin; contrato não nasce ativo sem aprovação formal registrada |
| Criar/editar contrato, suspender/reativar, novo limite | administrador | `eh_admin()`; um ativo por empresa; limite/modalidades/fechamento válidos; evento com autorizado, data/hora e detalhe; empresa nunca chama esta função |
| Cotar e criar solicitação | passageiro ou empresa | perfil/empresa do chamador; endereços/coordenadas e rota reais; tarifa/dinâmica/fidelidade/deslocamento recalculados; limites de peso/tamanho/passageiro; SOU EMPRESA e contrato conferidos no ato; oversize/limite geram individual com aviso literal; snapshot de preço e versão da regra |
| Despachar ofertas por proximidade | sistema/servidor | solicitação ofertável; profissional aprovado, online, veículo ativo e posição fresca; raio/expansão/validade da configuração decidida; uma oferta ativa por profissional/solicitação |
| Aceitar oferta | profissional ofertado | oferta é dele, pendente e não expirada; trava solicitação+ofertas; um vencedor; demais ofertas substituídas/expiradas; evento e presença em serviço na mesma transação |
| Recusar oferta | profissional ofertado | só a própria oferta pendente; sem punição, sem baixar avaliação e sem bloquear; pedido continua para outros |
| Transições do serviço | designado, solicitante ou admin conforme transição | estado anterior permitido; ator é parte do serviço; horários do servidor; cancelamento com motivo/ator; taxa de cancelamento não aplicada enquanto pendente de decisão |
| Atualizar presença GPS | profissional aprovado | posição/precisão/horário plausíveis; online/em serviço coerentes; só grava posição atual nesta etapa; offline limpa/expõe posição velha como velha, nunca inventa |
| Botão CHEGUEI e medição de espera | profissional designado | serviço em estado de chegada; posição e distância ao ponto registradas; horário do servidor; espera apenas medida, `minutos_gratis` nulo e valor cobrado nulo até Carlos decidir a regra |
| Calcular deslocamento | servidor na cotação/aceite | posição válida e fresca do profissional; 2 km grátis + R$ 0,50/km excedente proporcional, uma vez só; sem posição válida, R$ 0,00 com motivo registrado |
| Registrar prova de entrega | profissional designado | serviço em andamento/conclusão permitida; arquivo validado e caminho pertencente à solicitação; código de confirmação, se usado, conferido por hash; cliente lê só a própria prova |
| Movimentar carteira / estornar | servidor; ajuste só admin | carteira e dono conferidos; valor positivo em centavos; origem válida; idempotência única; trava da carteira; saldo após calculado no servidor; estorno é novo lançamento referenciando o original; livro-razão nunca editado |
| Contar/aplicar fidelidade | servidor na conclusão/cotação | só pedido concluído; PF conforme faixas aprovadas; empresarial somente contagem, desconto zero até fórmula aprovada; sem dupla contagem por solicitação |
| Fechar período, gerar/bloquear fatura | administrador | contrato/período e condições próprias; só entregas concluídas e faturáveis; demonstrativo conferido; item único por solicitação; fatura única por período; reprocessamento não duplica; fatura bloqueada não muda retroativamente |
| Registrar pagamento de fatura | administrador; comprovante da empresa a decidir | fatura da empresa/contrato; valor positivo; forma/data/comprovante validados; idempotência; trava da fatura; parcial atualiza situação sem apagar histórico; atraso automático preserva registros |
| Publicar nova tarifa/configuração | administrador | `eh_admin()` + 2FA no acesso administrativo; nova versão maior, vigência futura/não retroativa, motivo obrigatório; versão anterior imutável; pedidos antigos mantêm snapshot |
| Bootstrap e gestão de administrador | Carlos pelo procedimento controlado | somente conta dele, 2FA e recuperação guardados por ele; nenhuma função do app cria/promove admin; suporte não vira admin; alterações auditadas e revogáveis |
| Compartilhamento e push (futuros) | parte do serviço / servidor | tabelas futuras ainda não criadas; quando existirem, token expirável/revogável, dispositivo do próprio usuário e conteúdo mínimo |

## Garantias pedidas por Carlos

- **Sem autopromoção:** app não tem grant/política de escrita em
  `admin_usuario`; trigger rejeita escrita por `authenticated` e
  autopromoção explícita. Bootstrap é procedimento do proprietário.
- **Sem saldo indevido:** app não escreve em `carteira` nem em
  `movimentacao_financeira`; trigger bloqueia escrita crítica do app;
  livro-razão é imutável; saldo só muda com lançamento idempotente em
  transação e trava da carteira.
- **Sem tarifa retroativa:** `configuracao_sistema` é imutável por
  `UPDATE`/`DELETE`; nova versão exige servidor/admin, versão maior e
  vigência não retroativa; cada solicitação guarda preço final e versão.
