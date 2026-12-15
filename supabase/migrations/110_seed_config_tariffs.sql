-- 110: seed SOMENTE de configuração comercial aprovada (sem dados reais)
-- Valores em centavos. Grade nova de dinâmica INATIVA, percentuais nulos.
-- Fidelidade empresarial: somente contagem. Espera: cobrança desativada.
-- NÃO EXECUTAR sem autorização expressa após revisão. Somente teste.
begin;

insert into public.configuracao_sistema (chave, versao, valor, motivo) values
('tarifas', 1, '{
  "corrida_moto_centavos_km": 200, "corrida_moto_minimo_centavos": 800,
  "corrida_carro_centavos_km": 350,
  "entrega_pf_moto_centavos_km": 250, "entrega_pf_moto_minimo_centavos": 800,
  "entrega_pf_carro_centavos_km": 350, "entrega_pf_carro_minimo_centavos": 1000,
  "empresarial": {
    "economica": {"moto_centavos_km": 190, "carro_centavos_km": 250},
    "normal":    {"moto_centavos_km": 280, "carro_centavos_km": 350},
    "urgente":   {"moto_centavos_km": 350, "carro_centavos_km": 420},
    "minimo_centavos": 800
  },
  "observacao": "Tabela geral empresarial separada da tabela Express."
}'::jsonb, 'Tarifas vigentes aprovadas (v1.3.0 preservadas)'),
('dinamica', 1, '{
  "vigente": {
    "pico_horarios": [["07:00","09:00"],["17:00","20:00"]],
    "pico_percentual": 10,
    "chuva_manual_percentual": 15,
    "teto_percentual": 25,
    "modalidades": "seis",
    "excecao": "urgente_empresarial_negociado"
  },
  "grade_nova": {
    "ativa": false,
    "madrugada_22_05": {"minimo_percentual": 15, "maximo_percentual": 25, "criterio": null},
    "05_06": {"tipo": "demanda", "percentual": null},
    "06_09": {"tipo": "programada", "percentual": null},
    "09_1530": {"tipo": "demanda", "percentual": null},
    "1530_20": {"tipo": "programada", "percentual": null},
    "20_22": {"tipo": "demanda", "percentual": null}
  }
}'::jsonb, 'Dinâmica vigente; grade nova inativa até decisão de Carlos'),
('deslocamento', 1, '{
  "km_gratis": 2, "excedente_centavos_km": 50,
  "proporcional_fracao": true, "uma_vez_so": true,
  "sem_posicao_valida_centavos": 0
}'::jsonb, 'Deslocamento aprovado: 2 km grátis + R$ 0,50/km excedente'),
('fidelidade', 1, '{
  "pf": {"faixas_pedidos": [1,5,10,20], "percentuais": [0,5,7,10], "desconto_ativo": true},
  "empresarial": {"faixas_pedidos": [1,10,20,40,70], "percentuais": [0,5,8,10,12],
                  "desconto_ativo": false,
                  "observacao": "Somente contagem até Carlos aprovar a fórmula."}
}'::jsonb, 'Fidelidade PF ativa; empresarial somente contagem'),
('espera', 1, '{
  "minutos_gratis": null, "regra_definida": false,
  "cobranca_ativa": false, "medicao_ativa": true,
  "observacao": "Regra pendente de decisão de Carlos. Nenhum minuto gratis fixado; medir sem cobrar."
}'::jsonb, 'Espera somente medida, sem regra definitiva nem cobrança'),
('limites_entrega', 1, '{
  "peso_maximo_kg": 20, "dimensoes_maximas_cm": [40,40,35],
  "comida": false, "passageiros_moto": 1, "valor_maximo_objeto": null
}'::jsonb, 'Limites aprovados de entrega e corrida de moto'),
('despacho', 1, '{
  "raio_inicial_m": null, "expansao_m": null, "validade_oferta_s": null,
  "tolerancia_cheguei_m": null,
  "observacao": "Valores pendentes de decisão de Carlos; não inventar."
}'::jsonb, 'Despacho aguardando decisão de raio/validade/tolerância')
on conflict (chave, versao) do nothing;

commit;
