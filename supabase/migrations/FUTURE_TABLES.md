# VAI E VEM — 10 tabelas futuras (NÃO criadas nesta migração)

Direção completa aprovada por Carlos: 41 tabelas. Esta primeira migração
prepara somente as **31 essenciais**. As 10 abaixo ficam para etapas
seguintes, cada uma com autorização própria. Nenhuma função futura deve
ser prometida na tela antes de a tabela existir.

| # | Tabela futura | Finalidade | Quando entra | Dependência |
|---|---|---|---|---|
| 6 | `endereco_favorito` | Endereços salvos por perfil | Refinamento do app | Perfis |
| 7 | `configuracao_notificacao` | Preferências de aviso | Com FCM | Perfis + push |
| 22 | `localizacao_historico` | Trajeto amostrado só em serviço | Antes de disputa depender de trajeto; retenção decidida | Presença + expurgo |
| 25 | `avaliacao` | Avaliação dos dois lados | **Antes do piloto com público** | Solicitação concluída |
| 26 | `ocorrencia` | Problema, evidência, defesa, decisão | **Antes do piloto com público** | Solicitação/eventos |
| 29 | `historico_antigo_importado` | Histórico antigo separado do saldo real | Etapa de migração autorizada | Backup + conferência |
| 31 | `dados_pix_profissional` | Preparar PIX futuro | Quando pagamento for autorizado/desenhado | Decisão de pagamento/comissão |
| 39 | `compartilhamento_viagem` | Link seguro expirável/revogável | GPS Etapa 2 maduro; validade decidida | Acompanhamento ao vivo |
| 40 | `dispositivo_push` | Aparelhos FCM | Integração FCM | Pacote definitivo |
| 41 | `notificacao` | Registro de avisos | Com FCM | Push |

Reservadas continuam fora de qualquer tabela nesta etapa: ida e volta,
equipe de profissionais, comissão/divisão financeira e split.
