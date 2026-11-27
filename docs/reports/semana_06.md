# Relatório — Semana 06: AES Engine e memória compartilhada

**Projeto:** MiniSoC AES — Residência em Microeletrônica / Design Verification (Polo UFCG)
**Ambiente:** Synopsys VCS `X-2025.06-SP2_Full64`
**Referência:** *Block Guide — MiniSoC AES*, v1.0.0, seções 7 e 8; cronograma da Semana 6.

## 1. Objetivo e atividades realizadas

A Semana 6 teve como objetivo implementar a memória compartilhada e o controlador do AES Engine, reutilizando o datapath AES-128 e a expansão de chave desenvolvidos na Semana 4. Foram implementados:

- **`rtl/minisoc_mem/minisoc_memory.sv`:** memória de 1024 palavras de 32 bits, acesso síncrono e porta única, sem reset de conteúdo. O sinal `mem_sel_aes` seleciona o proprietário da porta (interface externa `MEMORY DATA` ou AES Engine). Cada bloco AES de 128 bits ocupa quatro posições consecutivas, com processamento *in-place*.
- **`rtl/minisoc_aes/minisoc_aes_top.sv`:** controlador que, após `START` válido, captura as configurações, lê quatro palavras por bloco, solicita a operação ao datapath AES-128, grava quatro palavras de resultado na mesma região da memória e atualiza `BUSY`, `DONE`, `ERROR` e `BLOCKS_DONE`.
- **Modos implementados:** ECB (`MODE=000`), CBC (`MODE=001`) e CTR (`MODE=101`), em criptografia e descriptografia. No CTR, utiliza-se a primitiva de cifragem nos dois sentidos. Os modos PCBC, CFB e OFB não integram o escopo desta semana.

## 2. Verificação funcional

Foram utilizados `tb/tb_minisoc_memory.sv` e `tb/tb_minisoc_aes_top.sv`, com vetores de referência gerados por `tb/gen_w06_vectors.py` em `tb/aes_w06_golden.hex`. O gerador Python passou no vetor AES-128 FIPS-197 C.1 e gerou **3.072 palavras de 32 bits** para comparação. A execução foi realizada por `make test_w06`.

| Teste | Cobertura | Resultado |
|---|---|---|
| Memória | Leitura/escrita externa; endereço 1023; acesso por cada proprietário; troca de `mem_sel_aes` | **PASS** |
| ECB | Encrypt e Decrypt com 1, 2 e 256 blocos | **PASS** |
| CBC | Encrypt e Decrypt com 1, 2 e 256 blocos | **PASS** |
| CTR | Encrypt e Decrypt com 1, 2 e 256 blocos | **PASS** |
| Configurações inválidas | `NUM_BLOCKS=0`, `NUM_BLOCKS=257` e `MODE=6`; verificação de `ERROR` | **PASS** |
| Execução automatizada | `make test_w06` (memória, geração de vetores e AES Engine) | **PASS** |

**Mensagens finais observadas:** `PASS: Todos os testes da memoria` e `PASS: Todos os testes do AES Engine W06`.

## 3. Compilação e lint

A compilação e a elaboração pelo Synopsys VCS ocorreram **sem erros**. Na execução de `vlogan` com `+lint=all`, foram registrados dois avisos `Lint-[NS] Null statement`, ambos no **testbench** `tb/tb_minisoc_aes_top.sv`:

| Linha | Construção | Justificativa |
|---|---|---|
| 100 | `@(negedge clk);` | Espera de evento utilizada para sincronizar estímulos no testbench. |
| 162 | `#0.001;` | Atraso de simulação empregado para observação dos sinais após atualização. |

Essas construções são válidas em testbench, não representam erros funcionais do RTL e não comprometeram os resultados. Nenhum aviso de lint do RTL da memória ou do controlador AES foi apresentado nos logs enviados.

## 4. Ocorrências e limitações

Não foram identificadas falhas nos cenários executados. O conteúdo inicial da memória não é definido, de acordo com a especificação. A transferência de propriedade da porta pressupõe mestres ociosos; o multiplexador de clock usado no modelo RTL não constitui, por si só, uma implementação física de troca de clock livre de glitches. Os testes desta semana são **funcionais em simulação** e não substituem análise de CDC nem a integração completa do `minisoc_top.sv`, previstas para etapa posterior.

## 5. Próximos passos

Na Semana 7, integrar os blocos no `minisoc_top.sv`, implementar a sequência de reset do domínio do sistema, executar o teste de ponta a ponta e verificar os cruzamentos entre domínios de clock conforme o cronograma. Versionar os arquivos RTL, testbenches, gerador de vetores, referências, `Makefile` e este relatório.

## 6. Reprodução

Na raiz do repositório, com o ambiente Synopsys configurado:

```bash
make test_w06
```

Logs produzidos na execução: `build/aes_w06/mem/{syntax.log,compile.log,simulation.log}` e `build/aes_w06/engine/{syntax.log,compile.log,simulation.log}`. Caso os artefatos do diretório `build/` sejam ignorados pelo Git, preservar cópias dos logs de lint necessários à entrega em diretório versionado.
