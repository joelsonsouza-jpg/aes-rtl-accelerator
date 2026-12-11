# Semana 07 — Integração do MiniSoC AES

## 1. Objetivo

Realizar a integração dos módulos RTL desenvolvidos nas semanas anteriores, formando o sistema MiniSoC AES.

## 2. Atividades desenvolvidas

- Implementação do módulo minisoc_top.sv.
- Integração do SPI, banco de registradores, PLL Mock, AES Engine e memória compartilhada.
- Implementação da sequência de reset interno.
- Implementação da sincronização do comando START por toggle.
- Desenvolvimento do testbench de integração.
- Atualização do Makefile com o target test_w07.

## 3. Resultados obtidos

A compilação e a simulação foram realizadas utilizando o Synopsys VCS X-2025.06-SP2_Full64.

| Parâmetro | Resultado |
|---|---|
| Compilação | Aprovada |
| PLL Locked | PASS |
| AES DONE | PASS |
| Criptografia AES-128 ECB | PASS |
| Tempo de simulação | 23,3376 µs |

Plaintext: 00112233445566778899AABBCCDDEEFF

Chave: 000102030405060708090A0B0C0D0E0F

Ciphertext esperado: 69C4E0D86A7B0430D8CDB78070B4C55A

Ciphertext obtido: 69C4E0D86A7B0430D8CDB78070B4C55A

## 4. Problemas encontrados

Foram identificados avisos de lint relacionados aos comandos de temporização do testbench, sem impacto no resultado da simulação.

## 5. Conclusão

O teste funcional de ponta a ponta foi aprovado, demonstrando a integração dos módulos para o cenário AES-128 ECB avaliado.

## 6. Próximos passos

- Complementar a validação dos cruzamentos entre domínios de clock.
- Avaliar a comutação do clock da memória.
- Preparar as restrições SDC.
- Executar a síntese lógica.
- Obter os relatórios de área, timing e potência da semana 8.

