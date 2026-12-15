# Correção do preço dinâmico — teste servidor v6 (2026-12-15)

Somente ambiente de teste, gratuito, sem produção e sem dados reais.

## O caso do Carlos (v5, 19h19, moto, 10,8 km na tela)

- Tela mostrou **R$ 21,67** = só a base: 10,835 km × R$ 2,00 = R$ 21,67.
- Às 19h19 é horário de pico (17h–20h, +10%): o final certo é
  R$ 21,67 × 1,10 = **R$ 23,84** (2.384 centavos).
- Causa: a prévia da tela calculava localmente `km × tarifa`, sem pico,
  sem chuva e sem fidelidade. O servidor já aplicava o pico ao confirmar,
  então prévia ≠ confirmação.

## Correção

### Servidor — migração `122_dinamica_chuva_e_prever_preco.sql` (aplicada no teste)

- Estado da chuva manual na configuração `dinamica`
  (`vigente.chuva_manual_ativa`, desligada por padrão; v2 gravada).
- `calcular_preco_em(...)` interno (instante simulável p/ testes):
  pico 07h–09h/17h–20h America/Sao_Paulo +10%, chuva manual +15%,
  soma limitada ao teto de 25%; fidelidade PF do próprio perfil;
  Urgente empresarial **negociado** sem dinâmica (hoje não há caminho de
  preço negociado no cálculo, então o Urgente de tabela segue como antes).
- `calcular_preco` mantém assinatura/retorno e delega ao núcleo; deixou
  de ser chamável direto pelo app.
- `prever_preco(tipo, veiculo, modalidade, distancia_m)`: usuário logado,
  fidelidade da própria contagem, devolve **só o preço final** (+ versões
  de configuração). Cliente nunca vê a abertura do cálculo.
- `definir_chuva_manual(ativa)` e `estado_dinamica()`: só administrador
  (`eh_admin()`), nova versão da configuração copiando a vigente +
  registro em `auditoria`; repetir o mesmo estado não cria versão nova.

### App — teste-servidor-6 (versionCode 6, mesmo pacote/assinatura)

- Prévia de corrida, entrega e SOU EMPRESA (3 modalidades) vem de
  `prever_preco`, com debounce e cache por tipo/veículo/modalidade/distância.
- Carregando: “Calculando preço final…”. Sem login ou sem conexão:
  nenhum valor local é mostrado como final; a tela pede login/conexão.
- Confirmar só libera com prévia do servidor casando com os dados atuais.
  Ao confirmar, o app reconfere a prévia: se o preço mudou (pico/chuva),
  mostra o novo final e pede confirmar de novo.
- Painel de teste (recolhido por padrão, como na v5): botões
  **Ligar chuva / Desligar chuva / Estado da dinâmica** (só funcionam
  para o administrador; erro amigável para os demais).

## Testes simulados (base 10.835 m moto = 2.167 centavos)

| Caso | Resultado |
|---|---|
| Sem dinâmica (12h, chuva off) | 2.167 = R$ 21,67 |
| Pico 19h19, chuva off | 2.384 = R$ 23,84 |
| Chuva 12h, sem pico | 2.492 = R$ 24,92 |
| Pico + chuva (teto 25%) | 2.709 = R$ 27,09 |
| Pico manhã 08h | 2.384 |
| Fidelidade 20+ no pico | 2.145 |
| Urgente tabela 10 km pico+chuva | 4.375 |
| Urgente negociado 10 km | 3.500 (sem dinâmica) |
| Entrega PF mínima 1 km | 800 |

Também testado: prévia = confirmação (`criar_solicitacao`) em transação
com rollback; não-admin barrado em ligar/desligar e no estado; ligar a
chuva de verdade no teste (dinâmica v3 + auditoria, prévia no pico
R$ 27,09) e desligar (v4 + auditoria). **Chuva deixada DESLIGADA.**
Prévia real às 19h22 (pico, sem chuva): **R$ 23,84**.

SQL dos testes: `migracoes-supabase-teste/testes_122_dinamica.sql`.

## Como ligar/desligar a chuva

Abrir o app v6 → botão “Teste servidor” → entrar com a conta do
administrador → **Ligar chuva** quando começar a chover e
**Desligar chuva** quando parar. “Estado da dinâmica” mostra o estado
atual. Vale para as próximas prévias/confirmações, com teto de 25%
somando pico + chuva.
