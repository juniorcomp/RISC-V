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

Implementação em VHDL sintetizável de uma CPU RISC-V de 32 bits (subconjunto RV32I de 21 instruções) com pipeline de cinco estágios (`IF`, `ID`, `EX`, `MEM`, `WB`), arquitetura Harvard (IMEM `EEPROMDualPort` e DMEM `RAMDualPort` com carga assíncrona via `mem_load_mux`), *forwarding* EX/MEM→EX, *bypass* interno WB→ID no banco de registradores, detecção de *hazards* (*load-use stall* e *branch/jump flush*), `reset` assíncrono, pausa `load_enable_i` e portas dedicadas de depuração.

- **Relatório final:** [Relatorio/RiscVBásico.pdf](Relatorio/RiscVBásico.pdf)
- **Fonte LaTeX:** [Relatorio/LaTeX/main.tex](Relatorio/LaTeX/main.tex)
- **Circuito Digital:** [Circuito.dig](Circuito.dig)
- **Testbench GHDL:** [tb_riscv_basic.vhd](tb_riscv_basic.vhd), [tb_mem_load_async.vhd](tb_mem_load_async.vhd) e [tb_alu_flags.vhd](tb_alu_flags.vhd)
- **Referência de instruções:** [REFERENCIA_INSTRUCOES.md](REFERENCIA_INSTRUCOES.md)
- **Guia de setup Digital + GHDL:** [TUTORIAL_SETUP.md](TUTORIAL_SETUP.md)

## Como Compilar e Simular (GHDL)

```powershell
.\compile_vhdl.bat
ghdl -a --std=08 --ieee=synopsys riscv_cpu.vhd tb_riscv_basic.vhd tb_bench_scalar.vhd tb_mem_load_async.vhd tb_alu_flags.vhd
# Validação completa das 21 instruções + traço de pipeline (com waveform opcional --vcd)
ghdl -r --std=08 --ieee=synopsys tb_riscv_basic --vcd=wave_basic.vcd
# Benchmark escalar de 16 elementos (119 ciclos, 85 instruções, CPI = 1,40)
ghdl -r --std=08 --ieee=synopsys tb_bench_scalar
# Validação de carga assíncrona de IMEM e DMEM via mem_load_mux
ghdl -r --std=08 --ieee=synopsys tb_mem_load_async
# Validação das flags carry_o e overflow_o da ALU em ADD e SUB
ghdl -r --std=08 --ieee=synopsys tb_alu_flags
```
Saída esperada: `PASS_BASIC`, `BENCH_SCALAR_16: cycles=119 instrs=85 flushes=15 stalls=0 acc=256`, `PASS_MEM_LOAD_BASIC` e `PASS_ALU_FLAGS`. O arquivo `wave_basic.vcd` pode ser aberto no GTKWave para inspeção gráfica dos sinais.
