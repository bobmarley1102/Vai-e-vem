# VAI E VEM — API do servidor v11 (Supabase de TESTE)

Contrato para integração do app. Migrações aplicadas **somente no projeto de
teste**: `migracoes-supabase-teste/126_v11_despacho_negociacao_regras.sql` e
`127_v11_config_vigencia_igual.sql` (patch já incluído no fim da 126 para
replay limpo). Testes fictícios com rollback: `testes_126.sql` (aprovado).
Valores monetários sempre em **centavos** (`*_centavos`). Todas as RPCs são
`security definer`, exigem usuário autenticado e devolvem `jsonb`. Erros são
exceções com o código literal citado (o app mostra mensagem amigável).
Assinaturas da v10 continuam funcionando; campos novos só foram acrescentados
ao JSON. Para as regras novas o app deve usar as RPCs `_v11` abaixo.

## Fluxo resumido

1. Profissional: `definir_preferencia_servico` + `definir_online_profissional(true)`
   + `atualizar_localizacao_profissional(...)` periódico (posição fresca é
   requisito do despacho). `listar_ofertas_profissional()` também dispara o
   despacho de pendentes compatíveis.
2. Cliente/empresa: `prever_preco_v11` → `criar_solicitacao_v11` /
   `criar_solicitacao_empresa_v11` (já despacha automaticamente).
3. Profissional aceita/recusa com `responder_oferta`; na negociação pode
   `contrapropor_negociacao`. Cliente acompanha com
   `acompanhamento_solicitacao` / `listar_contrapropostas` e decide com
   `aceitar_contraproposta` / `recusar_contraproposta`.
4. Serviço: `iniciar_deslocamento` → `registrar_cheguei` →
   `retomar_apos_espera` → `transicao_solicitacao(..., 'concluir')`.
   Cancelar: `transicao_solicitacao(..., 'cancelar', motivo)`.

## Despacho automático

Elegível = aprovado + online + livre (não em serviço) + preferência de
serviço compatível + veículo **ativo** do tipo pedido + posição fresca
(≤ 180 s) dentro do raio (padrão de teste 5.000 m, admin ajusta). Oferta
válida por 60 s (padrão de teste). Quem recusou não recebe de novo a mesma
solicitação. Aceite é atômico (trava da solicitação): um vencedor, as demais
ofertas viram `substituida` e somem da lista dos outros. Sem profissional
elegível a solicitação fica `criada` e é re-despachada quando um profissional
fica online/atualiza posição/lista ofertas, ou via
`despachar_automatico_solicitacao`.

| RPC | Parâmetros | Retorno |
|---|---|---|
| `definir_preferencia_servico` | `p_preferencia text` ∈ `entregas`/`passageiros`/`ambos` | `{perfil_profissional_id, preferencia_servico}` |
| `meu_estado_v11` | — | campos do `meu_estado_v10` + `preferencia_servico`, `repasse_semanal_dia` |
| `definir_online_profissional` | `p_online boolean` | `{perfil_profissional_id, online, ofertas_despachadas}` |
| `atualizar_localizacao_profissional` | `p_lat, p_lng double, p_precisao_m int?, p_velocidade numeric?, p_rumo numeric?, p_registrado_em timestamptz?` | `{perfil_profissional_id, lat, lng, precisao_m, atualizado_em, ofertas_despachadas}` |
| `listar_ofertas_profissional` | — | `{ofertas:[{oferta_id, solicitacao_id, tipo, veiculo, modalidade_empresarial, origem_texto, destino_texto, origem_lat/lng, destino_lat/lng, passageiro_lat/lng/precisao_m, ida_volta, paradas, objeto_descricao, objeto_peso_g, distancia_rota_m, distancia_retirada_m, distancia_profissional_retirada_m, preco_final_centavos, negociacao_ativa, negociacao_situacao, oferta_cliente_centavos, preco_referencia_centavos, valores_rapidos_contraproposta[], negociacao_expira_em, espera_tipo, expira_em}]}` |
| `responder_oferta` | `p_oferta_id uuid, p_aceitar boolean` | aceite `{resposta:'aceita', solicitacao_id, preco_final_centavos}`; recusa `{resposta:'recusada', punicao:false}`; repetição idempotente com `repetida:true`. Erros: `oferta_nao_encontrada`, `oferta_nao_pendente`, `oferta_expirada`, `negociacao_expirada`, `profissional_nao_elegivel`, `solicitacao_indisponivel` |
| `despachar_automatico_solicitacao` | `p_solicitacao_id uuid` (dono ou admin) | `{solicitacao_id, situacao, ofertas_criadas, ofertas_pendentes, raio_m, validade_oferta_s}` |

## Criação e preço

`prever_preco_v11(p_tipo, p_veiculo, p_modalidade, p_distancia_m,
p_ida_volta=false, p_retirada_lat=null, p_retirada_lng=null)` →
`{preco_final_centavos, fidelidade_desconto_centavos, regra_tarifaria_versao,
dinamica_versao, ida_volta}`. Cliente vê só o preço final (e o desconto de
fidelidade, como já aprovado).

Dinâmica por falta na região da retirada (demanda/online, proporcional):
09:00–11:30 até 10%, 11:30–13:30 até 15%, 13:30–15:30 até 10%,
20:00–22:00 até 15%; pico 07–09/17–20 +10% com falta; madrugada 22–05
15–25%; chuva manual +15%; teto acumulado 25%; Urgente empresarial negociado
sem dinâmica. Fidelidade PF 0/5/7/10% preservada; empresarial 0/5/8% com
teto 8% (padrão: 10–19 concluídos da empresa = 5%, 20+ = 8% — **assumption
sinalizada**, limiares configuráveis pelo admin).

`criar_solicitacao_v11(p_tipo, p_veiculo, p_modalidade, p_origem_texto,
p_destino_texto, p_origem_lat, p_origem_lng, p_destino_lat, p_destino_lng,
p_distancia_rota_m, p_chave_idempotencia, p_objeto_descricao=null,
p_objeto_peso_g=null, p_passageiros_qtd=null, p_ida_volta=false,
p_paradas='[]', p_passageiro_lat=null, p_passageiro_lng=null,
p_passageiro_precisao_m=null, p_negociacao_oferta_centavos=null,
p_espera_tipo=null)` → `{solicitacao_id, preco_final_centavos,
preco_referencia_centavos, situacao, negociacao_ativa, negociacao_situacao,
oferta_cliente_centavos, negociacao_expira_em, desconto_indicacao_centavos,
espera_tipo, ida_volta, paradas, despacho, repetida}`.
`p_espera_tipo` ∈ `passageiro`/`entrega`/`presencial_banco_cartorio`
(presencial só em entrega; padrão deriva do tipo).

`criar_solicitacao_empresa_v11(p_modalidade, p_veiculo, p_origem_texto,
p_destino_texto, p_origem_lat, p_origem_lng, p_destino_lat, p_destino_lng,
p_distancia_rota_m, p_chave_idempotencia, p_objeto_descricao=null,
p_objeto_peso_g=null, p_ida_volta=false, p_paradas='[]', p_empresa_id=null,
p_espera_tipo=null)` → igual à v10 + `fidelidade_desconto_centavos`,
`espera_tipo`, `despacho`, `repetida`. Contrato/limite/aviso preservados.

## Negociação Econômica opcional (somente corrida)

Cliente informa `p_negociacao_oferta_centavos` (≤ preço de referência) na
criação; o preço fechado continua existindo sem esse parâmetro. Validade
padrão de teste 120 s. Profissional pode aceitar a oferta do cliente
(`responder_oferta(true)`), recusar sem punição ou contrapropor — valores
rápidos em `valores_rapidos_contraproposta` = oferta+100, oferta+200,
referência+100 (ex.: oferta R$ 20, normal R$ 23 → 21/22/24). Contraproposta
precisa superar a oferta do cliente e respeita o teto de 110% da referência
(configurável). Preço acordado vira `preco_final_centavos` dos dois lados.
Expirada sem acordo → solicitação `expirada_sem_aceite`.

| RPC | Parâmetros | Retorno |
|---|---|---|
| `contrapropor_negociacao` | `p_oferta_id uuid, p_valor_centavos bigint, p_chave_idempotencia text` (obrigatória) | `{negociacao_id, solicitacao_id, valor_centavos, situacao:'pendente', expira_em, repetida}`. Erros: `negociacao_nao_ativa`, `oferta_nao_pendente`, `negociacao_expirada`, `contraproposta_deve_superar_oferta_cliente`, `contraproposta_acima_teto` |
| `listar_contrapropostas` | `p_solicitacao_id uuid` (dono/admin) | `{solicitacao_id, situacao, negociacao_situacao, oferta_cliente_centavos, preco_referencia_centavos, negociacao_expira_em, contrapropostas:[{negociacao_id, valor_centavos, situacao, expira_em, profissional_nome, profissional_placa}]}` |
| `aceitar_contraproposta` | `p_negociacao_id uuid, p_chave_idempotencia text?` | `{negociacao_id, solicitacao_id, situacao:'aceita', preco_final_centavos, repetida}`. Erros: `contraproposta_nao_pendente`, `contraproposta_expirada`, `sem_permissao` |
| `recusar_contraproposta` | `p_negociacao_id uuid` | `{negociacao_id, situacao:'recusada', repetida, punicao:false}` (oferta do profissional continua pendente) |
| `encerrar_negociacao` | `p_solicitacao_id uuid` (dono/admin) | volta ao preço de referência e re-despacha: `{solicitacao_id, negociacao_situacao:'encerrada_sem_acordo', preco_final_centavos, despacho}` |

## Espera, deslocamento e cancelamento

Espera do CHEGUEI até retomar/concluir: passageiro 2 min grátis, entrega
2 min, presencial banco/cartório 5 min; depois R$ 0,50/min proporcional ao
segundo, somado ao preço final e ao valor do profissional (uma vez só).

| RPC | Parâmetros | Retorno |
|---|---|---|
| `iniciar_deslocamento` | `p_solicitacao_id uuid` (designado) | `{solicitacao_id, situacao:'a_caminho_retirada', deslocamento_iniciado_em, repetida}` |
| `registrar_cheguei` | `p_solicitacao_id uuid, p_lat?, p_lng?, p_precisao_m?` | `{solicitacao_id, registrado_em, distancia_ponto_m, espera_tipo, minutos_gratis, gratis_ate, centavos_por_minuto}` |
| `retomar_apos_espera` | `p_solicitacao_id uuid` (designado) | `{solicitacao_id, situacao:'em_andamento', espera:{espera_valor_centavos, segundos_medidos, segundos_excedentes, minutos_gratis, centavos_por_minuto, repetida}, preco_final_centavos, repetida}` |
| `transicao_solicitacao` | `p_solicitacao_id uuid, p_acao text, p_motivo text?` — ações `concluir`, `cancelar`, `retomar`, `iniciar_deslocamento` | concluir: `{situacao:'concluida', preco_final_centavos, valor_profissional_centavos, espera, indicacao, repetida}`; cancelar: `{situacao, taxa_cancelamento_centavos, repetida}` |

Cancelamento: antes do aceite e antes do deslocamento iniciado, grátis.
Cliente após deslocamento iniciado: taxa de R$ 5,00 debitada da carteira do
cliente (pode ficar negativa = a pagar) e creditada ao profissional como
compensação (**assumption sinalizada**); empresa: taxa registrada na
solicitação/evento. Profissional cancela sem taxa ao cliente. Repetir o
cancelamento não cobra de novo. **Atenção ao app:** chamar
`iniciar_deslocamento` quando o profissional sair para a retirada — é esse
marco que separa cancelamento grátis de cancelamento com taxa (CHEGUEI também
marca o deslocamento).

`acompanhamento_solicitacao(p_solicitacao_id)` ganhou: `preco_referencia_centavos`,
`valor_profissional_centavos` (só profissional/admin), campos de negociação,
`contrapropostas_pendentes`, `espera_tipo/valor/inicio/minutos_gratis/gratis_ate`,
`taxa_cancelamento_centavos`, `desconto_indicacao_centavos`,
`deslocamento_iniciado_em`. `minhas_solicitacoes()` ganhou campos de
negociação/espera/taxa.

## Indicação R$ 3 + R$ 3

`minha_indicacao()` → código/link/texto + `beneficio_definido:true`,
`credito_indicador_centavos:300`, `desconto_indicado_centavos:300`,
`minha_indicacao_situacao`, `meu_desconto_disponivel_centavos`.
`registrar_indicacao(p_codigo)` → `{registrada, repetida, situacao, motivo,
credito_indicador_centavos, desconto_indicado_centavos}`; situações
`registrada`, `beneficio_liberado`, `desconto_utilizado`, `inelegivel`.
Liberação somente após a **primeira solicitação paga e concluída** do
indicado: crédito de R$ 3,00 na carteira de quem indicou e desconto de
R$ 3,00 aplicado automaticamente no próximo pedido (sem negociação) de quem
foi indicado — a plataforma subsidia, o profissional recebe o valor sem o
desconto. Antifraude: autoindicação bloqueada; indicação registrada depois da
primeira conclusão paga é `inelegivel`; se quem indicou executar o primeiro
pedido, não libera. Tudo idempotente. Pagamento: conclusão individual/contrato
conta como paga, salvo se houver cobrança Pix simulada pendente — nesse caso
libera quando o Pix for confirmado (simulação).

## Carteira, repasse segunda-feira e resgate antecipado

`minha_carteira_resumo()` → campos anteriores + `repasse_semanal_dia:
'segunda-feira'`, `proximo_repasse_em` (data), `resgate_antecipado_disponivel:true`.
`solicitar_resgate(p_valor_centavos, p_chave_idempotencia)` (existente) →
+ `tipo_resgate` (`semanal_segunda` se pedido na segunda, senão `antecipado`)
e `proximo_repasse_em`. Fluxo admin existente `admin_listar_resgates` →
`aprovar_resgate` → `pagar_resgate` preservado.
`admin_gerar_repasses_semanais(p_simulacao=false)` (admin) gera, na segunda,
resgates semanais já aprovados com o saldo disponível de cada profissional
(idempotente por profissional+segunda); fora da segunda só com
`p_simulacao=true` (teste). Retorno `{segunda_feira, simulacao, gerados:[...]}`.

## Pix — somente homologação/simulação

Nenhuma credencial, nenhum dinheiro real; ambiente travado em `homologacao`
no banco. `criar_cobranca_pix_simulada(p_solicitacao_id,
p_chave_idempotencia)` (dono/admin) → `{pix_transacao_id, solicitacao_id,
valor_centavos, ambiente:'homologacao', situacao:'criada_simulada', txid,
copia_cola_simulado:'SIMULACAO-HOMOLOGACAO-NAO-PAGAR:...', dinheiro_real:false,
repetida}`. `simular_confirmacao_pix(p_pix_transacao_id, p_aprovado=true)`
(admin) → `{pix_transacao_id, situacao:'paga_simulada'|'recusada_simulada',
dinheiro_real:false, indicacao, repetida}`. `estado_pix_homologacao()` e
`admin_configurar_pix_homologacao(p_provedor=null, p_simulacao_ativa=true)`
(admin; não aceita credencial).

## Push FCM (preparado, envio pendente do Firebase)

`registrar_dispositivo_push(p_plataforma, p_token_fcm)` existente (121).
Eventos de despacho/negociação/aceite/indicação entram em
`fila_notificacao_push` (`pendente_fcm` se há dispositivo ativo,
`sem_dispositivo` caso contrário). `admin_listar_fila_push(p_limite=50)` →
`{fila_push:[...], push_ativo:false, observacao}`. O app deve continuar
buscando ofertas por polling até o FCM real existir.

## Administração (somente admin, versionado + auditoria)

| RPC | Parâmetros |
|---|---|
| `estado_dinamica()` / `atualizar_config_dinamica(p_config jsonb)` | existente + faixas `demanda.demanda_09_1130_max_percentual`, `demanda_1130_1330_max_percentual`, `demanda_1330_1530_max_percentual`, `demanda_20_22_max_percentual` (0–25) |
| `estado_despacho()` / `atualizar_config_despacho(p_config jsonb)` | `raio_m` (500–50000), `validade_oferta_s` (10–3600), `presenca_fresca_s` (30–3600), `negociacao_validade_s` (10–3600), `negociacao_contraproposta_max_percentual_referencia` (100–200) |
| `estado_fidelidade_empresarial()` (autenticado) / `atualizar_config_fidelidade_empresarial(p_config jsonb)` (admin) | `{faixas_pedidos:[...], percentuais:[...]}` crescentes, percentual ≤ 8 |
| `atualizar_config_espera_cancelamento(p_config jsonb)` | `centavos_por_minuto`, `minutos_gratis:{passageiro,entrega,presencial_banco_cartorio}`, `taxa_cancelamento_apos_deslocamento_centavos` |
| `estado_regras_v11()` (autenticado) | regras públicas p/ tela: espera/cancelamento, indicação, repasse, negociação |

## Assumptions sinalizadas (confirmar com Carlos)

1. Raio 5.000 m, validade da oferta 60 s, presença fresca 180 s e validade da
   negociação 120 s são padrões de teste configuráveis (não havia número
   definido).
2. Faixas de demanda proporcionais à falta até o máximo da faixa (como a
   madrugada), não valor cheio ao primeiro sinal de falta.
3. Fidelidade empresarial: 10–19 concluídos = 5%, 20+ = 8% (mapeado das
   faixas anteriores), contando concluídas da empresa; limiares do admin.
4. Taxa de cancelamento de R$ 5,00 compensa o profissional; desconto de
   indicação é subsidiado pela plataforma; contraproposta até 110% da
   referência; oferta do cliente até o preço de referência.
5. Profissional sem veículo ativo compatível não recebe despacho automático;
   profissional que cancela encerra a solicitação (sem re-despacho automático
   para outro profissional nesta versão).
