# Semana 08 – Síntese Lógica e Baseline de PPA

**Projeto:** MiniSoC AES RTL Accelerator  
**Data:** 11/12/2026  
**Ferramenta:** Synopsys Design Compiler X-2025.06-SP2

## 1. Objetivo

Realizar a síntese lógica do MiniSoC AES integrado na Semana 07, estabelecer as restrições temporais do sistema e obter uma baseline de área, desempenho e potência (PPA).

## 2. Atividades desenvolvidas

- Adequação do módulo SPI para compatibilidade com a ferramenta de síntese.
- Revalidação funcional da integração RTL utilizando Synopsys VCS.
- Elaboração do arquivo de restrições temporais SDC.
- Desenvolvimento do script automatizado de síntese em Tcl.
- Mapeamento tecnológico utilizando a biblioteca SAED32.
- Geração dos relatórios de área, timing, potência e qualidade da síntese.
- Exportação da netlist Verilog, do arquivo DDC e das restrições SDC.

## 3. Configuração da síntese

A síntese foi realizada utilizando a biblioteca saed32rvt_tt1p05v25c, considerando tecnologia de 32 nm, tensão de alimentação de 1,05 V, temperatura de 25 °C e condição de operação Typical-Typical (TT).

| Clock | Período | Frequência |
|---|---:|---:|
| REF_CLK | 0,50 ns | 2 GHz |
| SPI_CLK | 40 ns | 25 MHz |
| MEM_CLK | 5 ns | 200 MHz |
| SYS_CLK | 4 ns | 250 MHz |

O clock SYS_CLK foi definido como um clock gerado a partir do REF_CLK, considerando divisão por oito.

## 4. Resultados de área

| Parâmetro | Resultado |
|---|---:|
| Área combinacional | 308.159,52 µm² |
| Área sequencial | 239.269,98 µm² |
| Área total das células | 547.429,49 µm² |
| Área estimada do projeto | 813.710,04 µm² |
| Células combinacionais | 132.971 |
| Células sequenciais | 35.965 |
| Células lógicas finais | 168.936 |
| Buffers e inversores | 20.927 |
| Macros | 0 |

A quantidade elevada de células está associada, principalmente, à implementação da memória de 1024 × 32 bits utilizando células lógicas convencionais, sem utilização de uma macro SRAM dedicada.

## 5. Resultados de timing

| Domínio | Slack crítico | Violações de setup |
|---|---:|---:|
| REF_CLK | -0,37 ns | 436 |
| SPI_CLK | -0,20 ns | 1 |
| MEM_CLK | -4,53 ns | 32.832 |
| SYS_CLK | -8,27 ns | 34.425 |

| Indicador global | Resultado |
|---|---:|
| WNS de setup | -8,27 ns |
| TNS de setup | -119.535,45 ns |
| Violações globais de setup | 34.894 |
| WNS de hold | -0,08 ns |
| TNS de hold | -4,29 ns |
| Violações de hold | 87 |
| Violações de capacitância | 0 |
| Violações de transição | 0 |

O domínio SYS_CLK apresentou o maior déficit temporal, com caminho crítico de 12,14 ns e 112 níveis lógicos.

Os resultados indicam a necessidade de otimizações futuras e revisão das restrições temporais entre os diferentes domínios de clock.

## 6. Resultados de potência

| Parâmetro | Potência |
|---|---:|
| Potência de chaveamento | 499 mW |
| Potência interna | 49,7 mW |
| Potência de fuga | 56,8 mW |
| Potência total estimada | 605 mW |
| Potência da memória | 310 mW |
| Potência do núcleo AES | 14 mW |

A memória representa aproximadamente 51,1% da potência total estimada.

A análise foi realizada sem anotação de atividade de chaveamento por arquivo SAIF. Dessa forma, os resultados representam estimativas preliminares de potência.

## 7. Validação funcional

Após a adequação do módulo SPI, o teste de integração da Semana 07 foi executado novamente, apresentando o resultado esperado para o vetor de teste AES-128.

Texto cifrado obtido:

69C4E0D86A7B0430D8CDB78070B4C55A

Resultado: PASS – Integração MiniSoC AES W07.

## 8. Limitações e observações

- Foram identificadas violações temporais de setup e hold.
- Foram identificadas duas redes com elevado fanout.
- Foram identificados 32.800 pinos de clock associados a múltiplos clocks.
- A ferramenta identificou caminhos considerados inviáveis durante a otimização.
- As restrições temporais consideram inicialmente o PLL com divisão por oito.
- A validação completa dos cruzamentos entre domínios de clock permanece pendente.
- A memória foi sintetizada sem utilização de macro SRAM.
- A estimativa de potência foi realizada sem atividade de chaveamento anotada.
- A área reportada corresponde à estimativa de síntese, anterior à implementação física.

## 9. Artefatos gerados

- syn/constraints.sdc
- syn/synth.tcl
- syn/reports/area.rpt
- syn/reports/timing.rpt
- syn/reports/timing_min.rpt
- syn/reports/power.rpt
- syn/reports/qor.rpt
- syn/reports/clocks.rpt
- syn/reports/constraints.rpt
- syn/reports/check_design.rpt
- syn/reports/check_timing.rpt
- syn/reports/synthesis.log
- syn/outputs/minisoc_top_netlist.v
- syn/outputs/minisoc_top.ddc
- syn/outputs/minisoc_top.sdc

## 10. Conclusão

A síntese lógica do MiniSoC AES foi executada sem mensagens de erro identificadas no log, com geração dos relatórios e arquivos de saída previstos.

Os resultados estabelecem a primeira baseline de área, desempenho e potência do projeto, permitindo a comparação com futuras otimizações.

Embora o fechamento temporal ainda não tenha sido atingido, a baseline de síntese foi obtida e poderá ser utilizada na próxima etapa, correspondente à verificação de equivalência lógica utilizando Synopsys Formality.
