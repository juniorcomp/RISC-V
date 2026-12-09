# Somador/Subtrator Vetorial de 32 Bits (Atividade Prática AVX)

**Disciplina:** EEL580 — Arquitetura de Computadores (UFRJ / Escola Politécnica)  
**Professor:** Diego Leonel Cadete Dutra  
**Turma:** 2026.2  
**Integrantes:**
- Jeson Wen Chen — DRE: 123051893
- João Batista Alves Brasil Junior — DRE: 121091172
- Paulo Cesar Vaz de Barros — DRE: 123105464

**Repositório Principal:** https://github.com/juniorcomp/arqcomp_26_2  
**Submódulo RISC-V:** https://github.com/juniorcomp/RISC-V

---

## Visão Geral

Circuito combinacional único em VHDL (`vector_adder_subtractor.vhd`) que implementa um somador/subtrator vetorial de 32 bits com arquitetura *Carry-Lookahead* (CLA) hierárquica de dois níveis (8 grupos de 4 bits), operando sobre elementos inteiros empacotados de **4, 8, 16 ou 32 bits** selecionados por `vecSize_i` (`"00"`, `"01"`, `"10"`, `"11"`), sem duplicação de somadores e com isolamento estrito de *carry* e *borrow* entre elementos.

- **Relatório final:** [Relatorio/Somador Vetorial.pdf](Relatorio/Somador%20Vetorial.pdf)
- **Fonte LaTeX:** [Relatorio/LaTeX/main.tex](Relatorio/LaTeX/main.tex)
- **Hardware VHDL:** [vector_adder_subtractor.vhd](vector_adder_subtractor.vhd)
- **Circuito Digital:** [testbench.dig](testbench.dig)
- **Testbench GHDL (35 vetores):** [tb_vector_adder.vhd](tb_vector_adder.vhd)
- **Vetores de teste:** [test_cases.tv](test_cases.tv)

## Como Validar via GHDL

```powershell
ghdl -a --std=08 --ieee=synopsys vector_adder_subtractor.vhd tb_vector_adder.vhd
ghdl -r --std=08 --ieee=synopsys tb_vector_adder
```
Saída esperada: `PASS_AVX_ALL: All 35/35 test vectors PASSED in GHDL 6.0.0!`.
