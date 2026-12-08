# CPU RISC-V Vetorial — Extensão SIMD (4 × 32 bits)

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

Extensão SIMD da CPU RISC-V de 32 bits em pipeline de cinco estágios, adicionando 32 registradores vetoriais de 128 bits (`v0`–`v31`, 4 lanes de 32 bits, com `v0` gravável), 4 ALUs paralelas sem propagação de *carry* entre lanes, pipeline e *forwarding* vetoriais dedicados e oito instruções vetoriais (`vadd`, `vaddi`, `vauipc`, `vsub`, `vsll`, `vslli`, `vsrl`, `vsrli`) codificadas nos espaços `custom-0` (`0x0B`) e `custom-1` (`0x2B`), mantendo total compatibilidade com o pipeline escalar RV32I.

- **Relatório final:** [Relatorio/RiscVVetorial.pdf](Relatorio/RiscVVetorial.pdf)
- **Fonte LaTeX:** [Relatorio/LaTeX/main.tex](Relatorio/LaTeX/main.tex)
- **Circuito Digital:** [Circuito.dig](Circuito.dig)
- **Testbench GHDL:** [tb_riscv_simd.vhd](tb_riscv_simd.vhd)
- **Referência vetorial:** [REFERENCIA_INSTRUCOES_VETORIAIS.md](REFERENCIA_INSTRUCOES_VETORIAIS.md)
- **Referência escalar:** [REFERENCIA_INSTRUCOES.md](REFERENCIA_INSTRUCOES.md)
- **Guia de setup Digital + GHDL:** [TUTORIAL_SETUP.md](TUTORIAL_SETUP.md)

## Como Compilar e Simular (GHDL)

```powershell
.\compile_vhdl.bat
ghdl -a --std=08 --ieee=synopsys tb_riscv_simd.vhd
ghdl -r --std=08 --ieee=synopsys tb_riscv_simd
```
Saída esperada: `PASS_SIMD: All 8 vector instructions (4 lanes), v0 writability, vector forwarding, scalar RV32I coexistence (stalls=1), reset, and load_enable pause VERIFIED!`.
