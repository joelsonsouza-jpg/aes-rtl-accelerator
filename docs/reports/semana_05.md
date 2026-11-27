# Relatório da Semana 5 — SPI Front-End e PLL Mock

**Projeto:** MiniSoC AES-128 — Residência em Microeletrônica / Design Verification
**Ferramenta:** Synopsys VCS X-2025.06-SP2_Full64
**Comando de regressão:** `make test_w05`

## 1. Objetivo

Implementar e validar o front-end SPI, o banco de registradores de configuração/status e o modelo RTL de PLL, conforme as seções 4.1, 5 e 6 do *Block Guide MiniSoC AES v1.0.0*. O escopo desta semana é a comunicação e o controle, sem integração do engine AES e da memória compartilhada.

## 2. Implementação realizada

- **SPI (`rtl/minisoc_spi/minisoc_spi.sv`):** protocolo Mode 0 (CPOL = 0, CPHA = 0), transmissão MSB-first e frames de 40 bits `{RWb, ADDR[5:0], RSV, DATA[31:0]}`; MOSI amostrado na subida de `spi_sclk` e MISO atualizado na descida. Escrita em uma transação e leitura em duas, com NOP `0x3F` na fase de retorno. O testbench utiliza `spi_sclk` de 25 MHz.
- **Banco de registradores (`rtl/minisoc_spi/minisoc_spi_regs.sv`):** KEY0–KEY3, IV0–IV3, COUNTER_HI/LO, NUM_BLOCKS, AES_CONTROL, AES_STATUS, VERSION, SYSTEM_CONTROL e SYSTEM_STATUS. O START é um pulso de escrita; os registradores somente leitura ignoram escritas.
- **Passagem entre domínios (CDC):** recepção do frame em `spi_sclk` e transferência do evento de conclusão para o domínio always-on `clk` por sincronização de toggle. O banco de registradores opera com o clock de referência de 2 GHz.
- **PLL mock (`rtl/minisoc_pll/minisoc_pll_mock.sv`):** modelo RTL com referência de 2 GHz, habilitação por `PLL_ENABLE`, seleção /1, /2, /4 ou /8 por `PLL_DIV_SEL`, retardo pseudoaleatório para `PLL_LOCKED` e bloqueio da saída enquanto desabilitado.

## 3. Testes e resultados

Foram executados `tb/tb_minisoc_spi_regs.sv` e `tb/tb_minisoc_pll_mock.sv`, automatizados pelo alvo `make test_w05`.

| Verificação | Resultado |
| --- | --- |
| Escrita e leitura SPI de KEY0–KEY3, IV0–IV3, COUNTER_HI/LO e NUM_BLOCKS | PASS |
| Leitura de AES_CONTROL e pulso único START | PASS |
| Proteção contra escrita em AES_STATUS, VERSION e SYSTEM_STATUS | PASS |
| Configuração de SYSTEM_CONTROL e consulta de PLL_LOCKED via SPI | PASS |
| PLL /1: período 0,500 ns (2 GHz) | PASS |
| PLL /2: período 1,000 ns (1 GHz) | PASS |
| PLL /4: período 2,000 ns (500 MHz) | PASS |
| PLL /8: período 4,000 ns (250 MHz) | PASS |
| Bloqueio do clock ao desabilitar o PLL, nos quatro divisores | PASS |
| Regressão completa `make test_w05` | PASS |

As leituras SPI foram feitas em duas transações e conferidas pelo MISO. Na integração, a habilitação e desabilitação do PLL foram comandadas por `SYSTEM_CONTROL`, com leitura do status em `SYSTEM_STATUS`.

## 4. Lint e problemas encontrados

A compilação com `vlogan -full64 -sverilog -kdb +lint=all` foi concluída **sem erros**. Na regressão integrada SPI + PLL não foram emitidos avisos. Na compilação do testbench isolado do PLL foram emitidos **oito avisos `Lint-[NS] Null statement`**, nas linhas 36, 40, 52, 66, 70, 87, 89 e 104 de `tb/tb_minisoc_pll_mock.sv`. Todos correspondem a controles de tempo/espera (`@(...)`, `repeat (...) @(...);` ou `#...;`) usados apenas no testbench. Não indicam defeitos do RTL. Durante a edição do testbench integrado ocorreu ainda um erro de sintaxe por trecho final duplicado, corrigido antes da regressão final.

**Limite da validação:** os testes exercitam funcionalmente a passagem de frames entre `spi_sclk` e `clk`, mas não comprovam ausência de metastabilidade nem substituem uma análise estrutural de CDC. A análise completa entre domínios pertence à integração posterior do top-level.

## 5. Conclusão e próximos passos

Os testes funcionais da Semana 5 passaram: escrita/leitura dos registradores, proteção dos registradores R, pulso START, controle e leitura de status do PLL via SPI, quatro divisores e bloqueio de clock. O critério de aceite de lint foi atendido com **zero erros** e os avisos de testbench justificados.

Na Semana 6, o desenvolvimento prossegue com o engine AES e a memória compartilhada, conforme o cronograma. Os logs de compilação/simulação e este relatório devem acompanhar os arquivos RTL e os testbenches no repositório.

**Referências:** *Block Guide — MiniSoC AES*, v1.0.0, seções 4.1, 5 e 6; *Cronograma do projeto*, revisão de 27/10/2026, Semana 5.
