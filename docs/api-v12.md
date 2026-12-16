# VAI E VEM — API do servidor v12 (Supabase de TESTE)

Contrato para o frontend v12. Migração aplicada **somente no projeto de
teste**: `migracoes-supabase-teste/129_v12_despacho_fidelidade_empresa_favoritos.sql`
(idempotente; reaplicada 3× sem erro). Testes fictícios com rollback:
`testes_129.sql` (aprovado). Valores em **centavos** (`*_centavos`). RPCs
`security definer`, usuário autenticado, retorno `jsonb`, erros como exceção
com código literal. Assinaturas v11 continuam funcionando e ganharam campos;
use as `_v12` nas telas novas. Sem produção/dinheiro real/custo.

## Causa do pedido preso em "Procurando profissional" (diagnóstico real)

Leitura do banco de teste em 2026-12-16: 1 profissional aprovado, online,
preferência `ambos`, moto ativa, a 178 m da retirada, pedido do próprio
Carlos — a oferta **foi** criada (self-order nunca foi bloqueado). Travou por:
presença/GPS com 397 s (limite 180 s), oferta válida só 60 s já vencida,
re-despacho pelo profissional limitado a pedidos das últimas 2 h, só um
veículo podia ficar `ativo` (carro salvo inativo nunca recebia), flags
online duplicadas e `em_servico` podendo ficar preso.

Correção v12: despacho em níveis (abaixo), validade da oferta 180 s,
janela de re-despacho 24 h, heartbeat ao listar ofertas, qualquer veículo
salvo do tipo com documentos aprovados recebe (troca simples), flags
sincronizadas, `em_servico` só bloqueia com serviço ativo de verdade.
Defaults novos são **assumptions de teste configuráveis pelo admin**
(`atualizar_config_despacho`): `presenca_maxima_s=1800`,
`raio_ampliado_m=15000`, `permitir_oferta_sem_posicao_fresca=true`,
`despacho_ampliado_imediato=true`, `janela_redespacho_horas=24`,
`validade_oferta_s=180` (era 60). Raio 5 km / presença fresca 180 s mantidos.

## Despacho automático v12

Compatível = aprovado + online + livre + preferência compatível + veículo
salvo do tipo pedido com `documentos_situacao='aprovado'` e validade em dia
(ativo ou não). Níveis da oferta (`nivel_despacho`):
`fresco_raio` (posição ≤180 s e ≤5 km) → `ampliado` (posição ≤1800 s e
≤15 km) → `online_sem_posicao_fresca` (online aprovado compatível sem
posição fresca; `distancia_conhecida=false`, `distancia_retirada_m=null`).
Todos os compatíveis recebem oferta ao mesmo tempo; quem recusou não recebe
de novo; aceite atômico (um vencedor, demais `substituida`, somem da lista).
**Self-order permitido** (Carlos cliente+profissional no teste), sinalizado
com `mesmo_dono_teste=true` na oferta/detalhe. Re-despacho é disparado por:
criar pedido, ficar online, atualizar localização, `listar_ofertas_profissional`
(heartbeat: renova presença), `presenca_profissional_v12`,
`acompanhamento_solicitacao`/`detalhe_pedido_v12` (polling do cliente) e
`despachar_automatico_solicitacao`.

| RPC | Parâmetros | Retorno / observações |
|---|---|---|
| `presenca_profissional_v12` | `p_lat?, p_lng?, p_precisao_m?` | heartbeat online (com ou sem GPS novo) → `{online, atualizado_em, ofertas_despachadas}`. Chamar a cada ~15–20 s com profissional online (app aberto e serviço Android). |
| `listar_ofertas_profissional` | — | v11 + `valor_profissional_centavos` (**valor que o profissional recebe, cheio** — mostrar este), `solicitante_nome`, `empresa_nome`, `mesmo_dono_teste`, `nivel_despacho`, `distancia_conhecida`, `passageiros_qtd`, `criada_em`. `preco_final_centavos` continua sendo o que o cliente paga. |
| `diagnostico_despacho_v12` | `p_solicitacao_id uuid` (dono/profissional/admin) | re-despacha e explica: `{situacao, despacho, config{raio_m, raio_ampliado_m, presenca_fresca_s, presenca_maxima_s, validade_oferta_s, permitir_oferta_sem_posicao_fresca}, resumo_motivos{oferta_pendente, offline, nao_aprovado, incompativel_preferencia_veiculo_ou_em_servico, recusou_sem_punicao, elegivel_sem_oferta}, profissionais[] (só admin: aprovado, online_perfil/presenca, em_servico, preferência, veículos+documentos, tem_posicao, presenca_idade_s, distancia_retirada_m, mesmo_dono, compativel, oferta, motivo), detalhe_somente_admin}` |
| `responder_oferta` / `definir_online_profissional` / `atualizar_localizacao_profissional` / `definir_preferencia_servico` | iguais à v11 | localização agora aceita perfil online mesmo se a presença divergia e sincroniza as flags. |

## Fidelidade: desconto só do cliente, profissional recebe o cheio

Preço normal cheio = base × (1+dinâmica). Cliente paga
`preco_final_centavos` (com desconto de fidelidade e de indicação);
profissional recebe `valor_profissional_centavos` = preço sem fidelidade
(+ espera). A diferença é registrada na conclusão em
`subsidio_plataforma_ledger` (tipos `fidelidade`/`indicacao`, idempotente) —
a plataforma cobre. Negociação Econômica acordada: vale o preço acordado
para os dois, sem subsídio de fidelidade empilhado. PF 0/5/7/10% e
empresarial 0/5/8% (teto 8%) preservados.

| RPC | Retorno novo |
|---|---|
| `prever_preco_v12(p_tipo,p_veiculo,p_modalidade,p_distancia_m,p_ida_volta?,p_retirada_lat?,p_retirada_lng?)` | `preco_final_centavos`, `preco_original_centavos`/`preco_sem_fidelidade_centavos`, `fidelidade_desconto_centavos`, `economia_fidelidade_centavos`/`fidelidade_subsidio_centavos`, `desconto_so_do_cliente:true` (cliente vê original, desconto, economia e final, como aprovado) |
| `criar_solicitacao_v12(...)` / `criar_solicitacao_empresa_v12(...)` | mesmos parâmetros das `_v11`; retorno + `valor_profissional_centavos`, `fidelidade_desconto_centavos`, `fidelidade_subsidio_centavos`, `versao_rpc:'v12'` |
| `transicao_solicitacao(id,'concluir')` | + `subsidio_plataforma_centavos`; crédito do profissional já é o valor cheio, idempotente |

## Empresa: perfil, créditos e limite

| RPC | Parâmetros | Retorno |
|---|---|---|
| `minha_empresa_v12` | `p_empresa_id uuid?` (padrão: empresa do usuário) | `{tem_empresa, empresa{empresa_id, razao_social, nome_fantasia, documento_empresa, situacao, criada_em}, contrato{...limite_credito_centavos, modalidades_autorizadas, vigencia...}\|null, credito{tem_contrato_ativo, limite_centavos, comprometido_centavos, disponivel_centavos, sem_contrato_paga_individual}, fidelidade{pedidos_concluidos, desconto_percentual_atual, teto_percentual:8}, solicitacao_contrato, faturas_abertas[], pedidos_recentes[]}` — sem empresa: `tem_empresa:false` (tela oferece cadastrar; após `criar_empresa_teste`, chamar esta para abrir o perfil) |
| `atualizar_minha_empresa_v12` | `p_razao_social?, p_nome_fantasia?, p_documento_empresa?` | mesmo retorno de `minha_empresa_v12`. Erros: `empresa_necessaria`, `documento_empresa_invalido` |

Comprometido = pedidos no contrato não cancelados/expirados (mesma conta da
criação). Sem contrato ativo: `disponivel_centavos=null` e paga individual.

## Favoritos (endereço e profissional)

| RPC | Parâmetros | Retorno |
|---|---|---|
| `salvar_favorito_endereco_v12` | `p_rotulo, p_endereco_texto, p_lat?, p_lng?` | upsert por rótulo (ex.: Casa/Trabalho) → `{favorito_id, rotulo, endereco_texto, lat, lng}` |
| `listar_favoritos_v12` | — | `{enderecos:[{favorito_id, rotulo, endereco_texto, lat, lng}], profissionais:[{profissional_id, profissional_nome, profissional_placa, avaliacao_media, online, favoritado_em}]}` |
| `remover_favorito_endereco_v12` | `p_favorito_id uuid` | `{removido}` |
| `definir_favorito_profissional_v12` | `p_profissional_id? , p_solicitacao_id?, p_favorito=true` | favoritar direto ou a partir de um pedido do cliente → `{profissional_id, favorito}` |

## Veículos salvos, documentos e troca simples

| RPC | Parâmetros | Retorno / observações |
|---|---|---|
| `listar_veiculos_v12` | — | `{veiculos:[{veiculo_id, tipo, placa, modelo, cor, ano, ativo, documentos_situacao, documentos_validade, documentos_em_dia, recebe_ofertas}]}` |
| `cadastrar_veiculo_v12` | iguais a `cadastrar_veiculo` | + `documentos_situacao` (novo nasce `pendente`), `recebe_ofertas`, `aviso:'documentos_pendentes_de_analise_admin'` |
| `ativar_veiculo_v12` | `p_veiculo_id uuid` | troca simples do ativo + re-despacha pendentes se online → `{veiculo_id, tipo, placa, ativo, documentos_situacao, ofertas_despachadas}` |
| `admin_definir_documentos_veiculo_v12` | `p_veiculo_id, p_situacao ∈ pendente/aprovado/recusado/vencido, p_validade date?` (admin, auditado) | aprovar/recusar documentos; só aprovado em dia recebe ofertas |

Ao aceitar, o veículo compatível usado vira o ativo automaticamente e a
placa exibida ao cliente é a desse veículo. Veículo que já estava ativo
antes da v12 foi marcado `aprovado` (backfill de teste); os demais salvos
estão `pendente` até o admin aprovar — **inclui o carro salvo do Carlos**.

## Detalhe do pedido, tracking, cancelar, serviço em andamento

| RPC | Parâmetros | Retorno |
|---|---|---|
| `detalhe_pedido_v12` | `p_solicitacao_id uuid` (dono/empresa/profissional designado/admin) | tudo do `acompanhamento_solicitacao` (dados **reais** do pedido: origem/destino/paradas/objeto/preços/espera/negociação) + `contrapropostas[]` (dono/admin), `eventos[]`, `tracking{profissional_lat/lng, profissional_posicao_em, profissional_posicao_idade_s, distancia_profissional_retirada_m, profissional_nome, profissional_placa}`, `procurando_profissional`, `ofertas_pendentes`, `pode_cancelar`, `taxa_se_cancelar_agora_centavos`, `favorito_profissional`, `mesmo_dono_teste`. Polling nesta RPC também re-despacha. |
| `cancelar_solicitacao_v12` | `p_solicitacao_id, p_motivo?` | `{situacao, taxa_cancelamento_centavos, repetida}` — regras v11 (grátis antes do deslocamento; R$ 5,00 depois; profissional cancela sem taxa) |
| `meu_servico_atual_v12` | — (profissional) | `{tem_servico, servico: detalhe real do serviço aceito/em andamento + solicitante_nome, empresa_nome, valor_profissional_centavos, espera_relogio{espera_tipo, inicio_em, minutos_gratis, gratis_ate, segundos_decorridos, segundos_gratis_restantes, segundos_excedentes, centavos_por_minuto, valor_espera_agora_centavos, regra_texto}}` — tela "Serviço em andamento" deve usar isto (sem exemplo do protótipo) |
| `acompanhamento_solicitacao` | igual à v11 | + placa do veículo usado, `profissional_posicao_idade_s`, `empresa_id`, objeto, `fidelidade_desconto_centavos`, `preco_sem_fidelidade_centavos`, `ofertas_pendentes`, `procurando_profissional`, `pode_cancelar`, `taxa_se_cancelar_agora_centavos`, `favorito_profissional` |

## Carteira (só dados reais) e estado geral

| RPC | Parâmetros | Retorno |
|---|---|---|
| `minha_carteira_v12` | `p_limite int=50` | `{somente_dados_reais:true, profissional:{saldo/disponível/pendente/repasse segunda/resgate antecipado (resumo v11)}, passageiro_saldo_centavos, movimentacoes[] (reais, mais recentes primeiro), resgates[], subsidios_plataforma[]}` — nenhum lançamento de exemplo é criado pelo servidor |
| `meu_estado_v12` | — | `meu_estado_v11` + `presenca{online, em_servico, tem_posicao, atualizado_em, idade_s}`, `veiculos[]`, `empresa` (minha_empresa_v12), `favoritos` |

## Pendências / assumptions para confirmar com Carlos

1. Defaults de teste do despacho (validade 180 s, presença máxima 1800 s,
   raio ampliado 15 km, oferta sem posição fresca, janela 24 h) —
   configuráveis no painel admin; confirmar valores.
2. Documentos de veículo: novo/salvo não ativo nasce `pendente` e só recebe
   ofertas após aprovação do admin (o carro salvo do Carlos está pendente).
3. `testes_126.sql` (v11) não passa mais inteiro: insere veículos direto no
   banco sem `documentos_situacao='aprovado'` — regra nova da v12, não
   regressão de fluxo do app. `testes_129.sql` cobre o fluxo novo.
4. Push FCM e Pix real seguem pendentes (Firebase/contrato do Carlos);
   polling + heartbeat são o caminho atual.
