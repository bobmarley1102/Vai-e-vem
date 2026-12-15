# VAI E VEM — Manifesto das migrações de teste (31 tabelas essenciais)

**Status:** aprovado por Carlos após a revisão de segurança; aplicação no Supabase de teste continua autorização separada. Nada executado no Supabase, projeto não conectado nem alterado. Pacote validado em Postgres descartável local com PostGIS real (000–140 e rollback 900, sem FALHA).

- `CREATE TABLE` nos arquivos 010–080: **31** (5+3+5+5+3+3+4+3).
- Tabelas futuras com `CREATE TABLE`: **0** (ver `FUTURE_TABLES.md`).
- RLS `ENABLE` + `FORCE`: **31/31** tabelas em `090_rls_policies.sql`; **39 políticas**; grants de escrita do app por coluna (só campos seguros); `codigo_verificacao` sem política/grant para o app.
- `095_campos_protegidos_e_imutabilidade.sql`: triggers de campos protegidos, escrita crítica só servidor, imutabilidade de livro-razão/auditoria/configuração, anti-autopromoção e anti-tarifa-retroativa.
- Espera sem regra definitiva: `minutos_gratis` nulo, cobrança travada em nulo, somente medição.
- Uma empresa por responsável é limitação explícita do teste (índice único), revisável com `empresa_membro` futura.
- Seed: somente configuração comercial aprovada; sem dados reais, senhas ou chaves secretas.
- `DESTAQUES_REVISAO.md`, `FUNCOES_SERVIDOR.md` e `CONCORRENCIA.md`: políticas, validação das funções, documentos/arquivos, concorrência e os 7 pontos da revisão.

| Arquivo | Bytes | SHA-256 |
|---|---:|---|
| `000_extensions.sql` | 587 | `538302f2d8b95d7d1c963b6cf1b36f2ce93be6279632f0a9e8ae9dc47fad93c7` |
| `010_identity_profiles.sql` | 3298 | `51656417688972395a9b5b52f113c1262d2bc7d4c640a0494ea33e1ab119ed6f` |
| `020_professional.sql` | 2048 | `f13ce130630438542f4edd69af73ead754cd5e6961217bdf672b2487b9c27f52` |
| `030_companies_contracts.sql` | 3741 | `2b0454be75d1a0c36909fa7893e13bc5a68b6b4e8d2deb700de7981bc97319ef` |
| `040_requests_dispatch.sql` | 7121 | `8d454590cf20f4d2a358dc1abc7fe0cc2fc7670c3b726bc2f54e5bf71e271580` |
| `050_gps_arrival.sql` | 2526 | `d30680afd61805799cca7cf0c78029f13299a5c1677f3876b61364831c1e09a2` |
| `060_wallets_fidelity.sql` | 2532 | `bedcd489df7dbc89bf191769104c2f897cb1d4d9e23d34c1cd428edb9d471099` |
| `070_billing.sql` | 3217 | `8eb1854e1c965cddb4b48dd2b203b88a3132fe10628769339df4b62373225d4a` |
| `080_admin_config_audit.sql` | 2906 | `9a984fa6199edb677df9e4d5bf38464085afb9224a33af99c69cfb33b00ba7e2` |
| `090_rls_policies.sql` | 22228 | `c48ed89f3fc35785d45e7f3470744c2ac1670720e813f5047be8abf497800063` |
| `095_campos_protegidos_e_imutabilidade.sql` | 13628 | `10ebd576646633e37cafec8a97d75b4765f10a4ef218e134f43f2c28b724552f` |
| `100_storage_policies.sql` | 6336 | `8b4f62c57d848bc9bff72599643040753089deb844d06e9d916e095506ab6eaf` |
| `110_seed_config_tariffs.sql` | 3270 | `0a4fdc5f05c3a4df583214e540b39174d614c65230c9ff145907e12636cb351b` |
| `120_verification_queries.sql` | 3223 | `489218e4277f36d9f9ce101af01583709002af14558991fcca0b5bf258335e3f` |
| `130_security_tests.sql` | 9972 | `568619a1798b6e2d8d2971c593b549b6b2649d5fad6bf006bc542bf94e685f88` |
| `140_concurrency_tests.sql` | 8744 | `cafe8d513afc29aa6221011ccf3cdcdd5d9b53e6e258bb418d12293a67dd346d` |
| `900_rollback_test_only.sql` | 2779 | `dfb07ddb98644847b1fa22898369579ebb47a668ba8da154e60839574c5b9ef1` |
| `CONCORRENCIA.md` | 4802 | `88a0b469d96c7793cfd4f844e47d6bca1d050970bd326cf5ea6cbb72ca3eed41` |
| `DESTAQUES_REVISAO.md` | 31809 | `632c0c0689ca946791a5a1f90e3505e48c477df9e17d920434e60c6573eb1888` |
| `FUNCOES_SERVIDOR.md` | 10234 | `55e86bbd8319df01b7467599f9a3df58771a822f25cca1e675e04781c13f0d38` |
| `FUTURE_TABLES.md` | 1676 | `5a6b43fa693fecf20c725ac2142a8c94428c5122c057cfdb2b00866d79483cc8` |
| `README.md` | 8528 | `07920b6a7846cce7fa31e8ebcfb6a13006b2d209f25bf5584141f4c3e8823b0a` |

`MANIFEST.md` não inclui o próprio hash.
