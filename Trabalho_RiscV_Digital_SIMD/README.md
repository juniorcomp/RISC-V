# CPU RISC-V Vetorial — Extensão SIMD AVX (4, 8, 16 e 32 bits)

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

Extensão SIMD da CPU RISC-V de 32 bits em pipeline de cinco estágios, adicionando 32 registradores vetoriais de 128 bits (`v0`–`v31`, com `v0` gravável), 4 núcleos CLA hierárquicos de 32 bits (`cla_vector_adder32.vhd`, reaproveitando a arquitetura da Atividade Prática AVX) operando sobre subpalavras configuráveis de **4, 8, 16 ou 32 bits** (`vecSize`), *shifts* isolados por fronteira, pipeline e *forwarding* vetoriais dedicados e as oito instruções vetoriais (`vadd`, `vaddi`, `vauipc`, `vsub`, `vsll`, `vslli`, `vsrl`, `vsrli`) nos espaços `custom-0` (`0x0B`), `custom-1` (`0x2B`) e `custom-2` (`0x5B`), mantendo total compatibilidade com o pipeline escalar RV32I.

- **Relatório final:** [Relatorio/RiscVVetorial.pdf](Relatorio/RiscVVetorial.pdf)
- **Fonte LaTeX:** [Relatorio/LaTeX/main.tex](Relatorio/LaTeX/main.tex)
- **Circuito Digital:** [Circuito.dig](Circuito.dig)
- **Testbench GHDL:** [tb_riscv_simd.vhd](tb_riscv_simd.vhd) e [tb_mem_load_async.vhd](tb_mem_load_async.vhd)
- **Referência vetorial:** [REFERENCIA_INSTRUCOES_VETORIAIS.md](REFERENCIA_INSTRUCOES_VETORIAIS.md)
- **Referência escalar:** [REFERENCIA_INSTRUCOES.md](REFERENCIA_INSTRUCOES.md)
- **Guia de setup Digital + GHDL:** [TUTORIAL_SETUP.md](TUTORIAL_SETUP.md)

## Como Compilar e Simular (GHDL)

```powershell
.\compile_vhdl.bat
ghdl -a --std=08 --ieee=synopsys tb_riscv_simd.vhd tb_valu_isolation.vhd tb_bench_simd.vhd tb_mem_load_async.vhd
# Validação das 8 instruções vetoriais + coexistência escalar (com waveform opcional --vcd)
ghdl -r --std=08 --ieee=synopsys tb_riscv_simd --vcd=wave_simd.vcd
# Isolamento de carry/overflow (ADD/SUB) e subpalavras de 4, 8, 16 e 32 bits
ghdl -r --std=08 --ieee=synopsys tb_valu_isolation
# Benchmark SIMD de 16 elementos (35 ciclos vs. 119 escalar -> speedup 3,40x)
ghdl -r --std=08 --ieee=synopsys tb_bench_simd
# Validação de carga assíncrona de IMEM e DMEM via mem_load_mux
ghdl -r --std=08 --ieee=synopsys tb_mem_load_async
```
Saída esperada: `PASS_SIMD`, `PASS_VALU_ISOLATION`, `BENCH_SIMD_16: cycles=35 instrs=25 flushes=3 stalls=0 lane0=64 sum_4lanes=256` e `PASS_MEM_LOAD_SIMD`. O arquivo `wave_simd.vcd` pode ser aberto no GTKWave para inspeção gráfica dos sinais.
