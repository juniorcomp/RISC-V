# CPU RISC-V Básica — Pipeline RV32I de 5 Estágios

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

Implementação em VHDL sintetizável de uma CPU RISC-V de 32 bits (subconjunto RV32I de 21 instruções) com pipeline de cinco estágios (`IF`, `ID`, `EX`, `MEM`, `WB`), arquitetura Harvard (ROM e RAM separadas), *forwarding* EX/MEM→EX, *bypass* interno WB→ID no banco de registradores, detecção de *hazards* (*load-use stall* e *branch/jump flush*), `reset` assíncrono, pausa `load_enable_i` para carga externa de memória e portas dedicadas de depuração.

- **Relatório final:** [Relatorio/RiscVBásico.pdf](Relatorio/RiscVBásico.pdf)
- **Fonte LaTeX:** [Relatorio/LaTeX/main.tex](Relatorio/LaTeX/main.tex)
- **Circuito Digital:** [Circuito.dig](Circuito.dig)
- **Testbench GHDL:** [tb_riscv_basic.vhd](tb_riscv_basic.vhd)
- **Referência de instruções:** [REFERENCIA_INSTRUCOES.md](REFERENCIA_INSTRUCOES.md)
- **Guia de setup Digital + GHDL:** [TUTORIAL_SETUP.md](TUTORIAL_SETUP.md)

## Como Compilar e Simular (GHDL)

```powershell
.\compile_vhdl.bat
ghdl -a --std=08 --ieee=synopsys riscv_cpu.vhd tb_riscv_basic.vhd
ghdl -r --std=08 --ieee=synopsys tb_riscv_basic
```
Saída esperada: `PASS_BASIC: All 21 RV32I instructions, forwarding, load-use stall (stalls=1), branch/jump flush (flushes=5), reset, and load_enable pause VERIFIED!`.
