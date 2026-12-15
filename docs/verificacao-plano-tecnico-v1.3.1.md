# Verificação do Plano Técnico VAI & VEM INTEGRADO v1.3.1

Data: 2026-12-15
Pedido de Carlos (proprietário): antes de autorizar o desenvolvimento, conferir o plano técnico completo em 6 pontos. **Posição dele: revisão e planejamento podem avançar; desenvolvimento definitivo ainda NÃO está liberado.**
Documentos conferidos: `documento-principal-vai-e-vem.md` (25 seções + §26 decisão v1.3.1), `plano-tecnico-v1.3.1-integrado.md`, `conferencia-prototipo-documento-principal.md` e registros vigentes da v1.3.0 (memória do projeto).
**Nada foi desenvolvido nem alterado em APK/produção/protótipo.** Correções aplicadas foram só de documentação no plano (§13, esclarecimentos), sem mudar decisão nem tarifa.

## Veredito geral

O plano respeita o Documento Principal na estrutura, nas tarifas e nas travas. Estava **resumido demais** em três pontos — Contrato Empresarial (§§11–14), acesso/propriedade de Carlos (§§15, 20, 24) e custos grátis × pago (§§20–21) — e esses detalhes foram acrescentados ao plano como §13. Restam decisões de Carlos (listadas no fim) que nenhum documento pode inventar. **Desenvolvimento definitivo continua não liberado (Etapa 5 pendente).**

---

## 1. As 25 seções (+ §26) foram respeitadas?

| § | Tema | Veredito | Evidência no plano / observação |
|---|---|---|---|
| 1 | Objetivo, APKs intactos, protótipo ≠ produção | ✅ Respeitada | Cabeçalho e §12: não autoriza desenvolver/substituir |
| 2 | Identidade visual, slogan, tela inicial aprovada | ✅ Respeitada | §1. Assinatura CJ/Grupo CJ não definida no app único → decisão pendente (§11 do plano) |
| 3 | Um app, dois ambientes independentes | ✅ Respeitada | §1, ambientes e dados separados |
| 4 | Cadastros independentes, adicionar perfil, vinculação segura, migração | ✅ Respeitada | §2 e §9; nunca juntar só por nome/e-mail/telefone; código 123456 só teste |
| 5 | Ambiente passageiro, só preço final | ✅ Respeitada | §1, §6; sem percentuais/fatores internos |
| 6 | Ambiente profissional, aprovação real | ✅ Respeitada | §1, §5; ninguém trabalha antes da aprovação |
| 7 | Solicitações, alerta sonoro, push, validade, aceite some p/ demais | ✅ Respeitada | §6 e matriz de testes §10 |
| 8 | Corrida moto R$ 2,00/km; carro preservar atual | ✅ Respeitada | §7: moto 2,00 (mín. 8,00), carro 3,50 — confere com v1.3.0 |
| 9 | Entrega PF, sem comida, paradas, ida e volta reservada | ✅ Respeitada | §7: PF 2,50/3,50, mín. carro 10,00; ida e volta R$ 1,80/km fora sem aprovação |
| 10 | SOU EMPRESA sem contrato inalterado, tabela geral ≠ Express | ✅ Respeitada | §6, §7; tabela conferida no ponto 2 |
| 11 | Contrato Empresarial, 5 estados, painel da empresa, quinzenal | ⚠️ Parcial → corrigida | Plano citava sem detalhar; detalhamento acrescentado em §13.1 do plano. Quinzenal × mensal por contrato segue decisão de Carlos |
| 12 | Regra completa do limite de crédito | ⚠️ Parcial → corrigida | Faltavam aviso automático, registro de novo limite e entrega maior que saldo por extenso; §13.1 do plano |
| 13 | 5 proteções e estados de fatura | ⚠️ Parcial → corrigida | Plano dizia só "as 5 proteções"; enumeradas + 6 estados em §13.1 do plano |
| 14 | Limite atingido não impede uso; sem auto-crédito | ✅ Respeitada | §4, §6, §13.1 do plano |
| 15 | Painel administrativo unificado por permissões | ⚠️ Parcial → corrigida | Módulos listados em §13.2 do plano; Carlos dono/administrador total |
| 16 | Grade nova de dinâmica, teto 25%, chuva +15% | ✅ Respeitada como pendente | §7: grade nova não entra sem percentuais/critérios; vigente pico +10%/chuva +15%/teto +25% preservada. Percentuais = decisão de Carlos |
| 17 | Espera 2 min grátis + proporcional; paradas opcionais | ⚠️ Divergência conhecida | Conflito espera proporcional ao valor (§17) × regra atual R$ 10,00/30 min proporcional ao segundo — plano sinaliza e não implementa nenhum dos dois sem decisão |
| 18 | Carteiras separadas, PIX, comissão sem inventar | ✅ Respeitada | §3, §7, §8 |
| 19 | Segurança, avaliações, defesa, ocorrências | ⚠️ Parcial → corrigida | Motivos excepcionais/evidências/câmera detalhados em §13.3 do plano |
| 20 | Infraestrutura real, custos, acesso ao código, sem dependência exclusiva | ⚠️ Parcial → corrigida | §8 + §13.4 (propriedade/contas/exportação/saída) e §13.5 (custos separados) do plano |
| 21 | Google Play AAB, privacidade, iOS futuro | ✅ Respeitada | §1, §8; US$ 25 adiado por decisão de Carlos, sem publicar/gastar sem autorização |
| 22 | Estado atual: protótipo unificado, testes demonstrativos | ✅ Respeitada | Plano trata protótipo como referência, nunca produção |
| 23 | Ordem Etapas 1–8 | ✅ Respeitada | §12 do plano; Etapa 5 (autorização p/ desenvolver) pendente |
| 24 | 17 regras obrigatórias | ✅ Respeitada | Conferidas uma a uma: sem apagar/substituir APK, sem mudar tarifa, sem misturar carteira/histórico, sem aprovação local, sem faturamento sem contrato, sem auto-crédito, sem simular produção, reservadas fora, sem remover função, SOU EMPRESA intacto, Express separado, protótipo ≠ integração, código/documentação acessíveis, migração preservando dados, alteração só aprovada |
| 25 | Não implementar; conferência primeiro | ✅ Respeitada | Esta verificação + conferência anterior; nada implementado |
| 26 | Decisão v1.3.1, 7 regras, gate de substituição | ✅ Respeitada | Plano inteiro é a execução documental da §26; substituição só após testes completos + autorização expressa |

## 2. Tarifas atuais preservadas exatamente?

✅ **Sim — conferidas centavo a centavo contra a v1.3.0** (plano §7):

- Corrida moto **R$ 2,00/km, mín. R$ 8,00**; corrida carro **R$ 3,50/km**.
- Entrega PF modalidade única: moto **R$ 2,50/km, mín. R$ 8,00**; carro **R$ 3,50/km, mín. R$ 10,00**; sem comida; 20 kg e 40 × 40 × 35 cm; 1 passageiro na moto; sem teto de valor do objeto.
- Empresarial: Econômica **1,90/2,50**, Normal **2,80/3,50**, Urgente **3,50/4,20** (moto/carro por km), **mínimo R$ 8,00**; Econômica agrupamento opcional; Normal/Urgente individuais; Urgente negociado substitui cálculo e fica fora da dinâmica.
- Deslocamento: **2 km grátis + R$ 0,50/km** excedente proporcional, uma vez só, só com GPS real + servidor (nunca inventar; hoje R$ 0,00).
- Fidelidade: PF **0/5/7/10%** e empresarial **0/5/8/10/12%** por pedidos concluídos. ⚠️ Ressalva registrada: na v1.3.0 o desconto empresarial ainda não é aplicado no cálculo (contagem é controle/exibição); aplicação na arquitetura definitiva precisa da confirmação de Carlos.
- Dinâmica: vigente **pico 07h–09h/17h–20h +10%, chuva manual +15%, teto +25%**, seis modalidades, cliente só preço final, profissional recebe o valor final (exceto Urgente negociado). Grade nova (madrugada +15% a +25% etc.) **não implementada** e não entra sem percentuais/critérios definidos.
- Espera: conflito sinalizado, nenhum valor novo inventado. Taxa de cancelamento: segue a definir.
- Tabela geral empresarial **não misturada** com a tabela VAI & VEM Express; marca principal só VAI E VEM.

## 3. Contrato Empresarial protegido?

⚠️ **Estava resumido; agora detalhado no plano §13.1.** Conferido: verificação automática nos **5 estados** antes da confirmação, frase literal de pagamento individual, solicitação ≠ aprovação de crédito, painel da empresa completo, fechamento configurável por contrato **incl. quinzenal**, **5 proteções enumeradas** (anti-duplicidade, concluídas preservadas no período, cancelada fora, pagamentos/parciais com comprovante e saldo atualizado, fatura protegida com histórico e conferência antes de fechar, atraso automático), **6 estados de fatura**, **limite de crédito completo** (aviso automático ao admin, individual fora da fatura, anteriores preservadas, **entrega maior que o saldo é individual só ela sem bloquear nem avisar**, novo limite só pelo administrador com registro de autor/data/hora/saldo), **sem autoaprovação de crédito**. No servidor, limite e anti-duplicidade precisam ser transacionais (plano §4). Decisão restante: quinzenal × mensal como padrão por contrato e liberação excepcional de 1 solicitação (comportamento do protótipo não descrito no documento).

## 4. Migração sem perder históricos ou saldos?

✅ **Sim, com uma precisão importante acrescentada (plano §9 + §13.6):**

- Cadastros/históricos hoje vivem só no aparelho (localStorage, sandboxes separadas); plano exige backup/exportação antes, consentimento, código temporário no canal do cadastro, senha nova com hash forte (hash local antigo não vira credencial do servidor), importação com conferência de contagens/valores, idempotência (repetir não duplica), rollback para os APKs antigos intactos, implantação em etapas e migração opcional sem apagar dados antigos.
- Vinculação e-mail × WhatsApp só com confirmação segura nos canais; nunca por nome/e-mail/telefone iguais; aprovação local antiga não vira aprovação real.
- **Saldos:** os apps atuais **não têm saldo real em servidor** (Passageiro sem carteira real; Profissional com ganhos/histórico locais). Esses registros migram como **histórico migrado** conferido, sem virar saldo sacável novo automaticamente — nada se perde, nada se cria em duplicidade; virar saldo real um dia exige validação do administrador.
- Risco honesto registrado: trocar de aparelho/limpar dados antes de migrar apaga o que só existe localmente; comunicar e incentivar migração cedo.

## 5. Carlos terá acesso a código-fonte, banco e painel?

⚠️ **Estava só numa frase; agora explicitado no plano §13.4:** contas (servidor/Firebase/Supabase, Google/Play Console, domínio, pagamento/PIX, WhatsApp) **em nome de Carlos** como proprietário; repositório e cópias do código acessíveis, com documentação de instalação/atualização/recuperação; **chave de assinatura sob custódia dele**; banco com acesso administrativo, **exportação completa em formato aberto**, backup automático e restauração testada; painel administrativo com acesso total e auditoria; **plano de saída sem dependência exclusiva** (exportar código, banco, documentos e configurações). Ponto de atenção: isso só se concretiza se as contas forem criadas assim desde o início — registrar como requisito da Etapa 4/6, nunca conta só de terceiro.

## 6. Custos gratuitos e pagos claramente separados?

⚠️ **Estavam misturados em texto corrido; agora separados no plano §13.5:**

- **Grátis primeiro:** Firebase Spark (limites; sem Cloud Functions), Supabase free (pausa após ~1 semana sem uso), Photon/OSRM (sem garantia), testes locais/protótipo. Estourar limite grátis não pode gerar cobrança automática sem autorização.
- **Pago só se necessário, item a item, com autorização expressa:** Firebase Blaze (cartão, **sem teto de gasto**, só alerta) se push com app fechado/webhooks exigirem; Supabase Pro ou VPS (~US$ 4/mês já levantado); Play Store **US$ 25 adiado** por decisão de Carlos; parceiro WhatsApp oficial (levantado em 2026-12-11, de US$ 12/mês a centenas de reais/mês — nenhum escolhido/contratado); domínio/hospedagem, códigos SMS/e-mail, taxas PIX/pagamento e mapas pagos a cotar na Etapa 4, sem inventar valores.
- Regra mantida: **nenhuma contratação, cartão ou gasto sem autorização expressa**; antes de gastar, apresentar o que é grátis, o que vira pago e a partir de qual volume.

## Correções aplicadas (só documentação)

Plano técnico ganhou a **§13 Esclarecimentos da verificação de 2026-12-15** (§13.1 contrato, §13.2 módulos do admin, §13.3 segurança/defesa, §13.4 propriedade/acesso, §13.5 custos separados, §13.6 saldos na migração). Nenhuma decisão, tarifa ou regra foi mudada; APKs, produção e protótipo intactos.

## Decisões que continuam sendo de Carlos (não inventar)

1. Percentuais/critérios da grade nova de dinâmica e da madrugada (+15% a +25%), composição sem duplicar.
2. Conflito da espera (proporcional ao valor × R$ 10,00/30 min) e taxa de cancelamento.
3. Fidelidade empresarial aplicada no cálculo ou só controle; horários de Econômica/Urgente e fora de horário; divisão das 5 Econômicas agrupadas; frações definitivas do deslocamento.
4. Documentos por categoria, quem analisa, titular aprovado automaticamente ou pelo fluxo.
5. Contrato: quinzenal × mensal padrão; liberação excepcional de 1 solicitação no limite.
6. Assinatura CJ no app único; foto única ou por ambiente.
7. Provedor de servidor/PIX/WhatsApp e orçamento aceito — só depois, com custos na mesa.
8. **Autorização expressa para desenvolver (Etapa 5)** — ainda não dada.

## Próximo passo

Aguardar avaliação de Carlos deste relatório. Revisão/planejamento podem continuar (ex.: fechar as decisões acima uma a uma, cotar custos da Etapa 4 sem contratar); **desenvolvimento definitivo, contratação de servidor e substituição de APK seguem bloqueados até autorização expressa dele.**


---

## Avaliação de Carlos e consolidação (2026-12-15)

Carlos revisou este relatório: **avaliação positiva; os seis pontos aprovados em nível de planejamento, respeitando as ressalvas identificadas** (inclusive: fidelidade empresarial não definitiva sem fórmula aprovada; histórico antigo separado de saldo real; fechamento conforme cada contrato; controle/acesso do dono garantidos; decisões pendentes sem regras inventadas). As ressalvas ficam **aceitas e incorporadas** como observações vinculantes no Documento Principal §27, no plano técnico §14 e no índice `consolidacao-documentacao-v1.3.1.md`.

Continua valendo: fase de planejamento/revisão — sem desenvolvimento definitivo, sem alteração de APKs, sem migração, sem contratação paga e sem substituição de apps. Desenvolvimento somente após autorização expressa de Carlos (Etapa 5).
