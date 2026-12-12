# RISC-V — CPU Pipeline de 5 Estágios (RV32I Básico e Extensão Vetorial SIMD)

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

## Estrutura do Submódulo

Este submódulo reúne os três projetos em VHDL para o simulador **Digital** + **GHDL** (Somador Vetorial AVX, CPU RISC-V Básica e CPU RISC-V Vetorial SIMD), mantendo cada biblioteca `work` isolada em seu próprio diretório:

| Pasta | Descrição | Relatório PDF |
| :--- | :--- | :--- |
| [Somador_Vetorial_VHDL/](Somador_Vetorial_VHDL/) | Somador/subtrator combinacional CLA de 32 bits (Atividade Prática AVX) para elementos de 4, 8, 16 e 32 bits, validado em 35/35 vetores no GHDL | [Somador Vetorial.pdf](Somador_Vetorial_VHDL/Relatorio/Somador%20Vetorial.pdf) |
| [Trabalho_RiscV_Digital_Basic/](Trabalho_RiscV_Digital_Basic/) | CPU RISC-V 32 bits (RV32I, 21 instruções) em pipeline de 5 estágios com *forwarding*, *bypass* WB→ID, *load-use stall*, *flush*, `reset` e pausa `load_enable` | [RiscVBásico.pdf](Trabalho_RiscV_Digital_Basic/Relatorio/RiscVBásico.pdf) |
| [Trabalho_RiscV_Digital_SIMD/](Trabalho_RiscV_Digital_SIMD/) | Extensão vetorial SIMD ($32 \times 128$ bits, 4 núcleos CLA de 32 bits com subpalavras de 4/8/16/32 bits, 8 instruções em `custom-0`/`custom-1`/`custom-2`) preservando integralmente o pipeline escalar | [RiscVVetorial.pdf](Trabalho_RiscV_Digital_SIMD/Relatorio/RiscVVetorial.pdf) |

---

## Validação Rápida via GHDL

As pastas de CPU possuem scripts de compilação (`compile_vhdl.bat` / `compile_vhdl.sh`), e cada um dos três projetos conta com um *testbench* autoverificável em VHDL-2008:

```powershell
# 1. Somador Vetorial AVX (35/35 vetores de 4, 8, 16 e 32 bits)
cd Somador_Vetorial_VHDL
ghdl -a --std=08 --ieee=synopsys vector_adder_subtractor.vhd tb_vector_adder.vhd
ghdl -r --std=08 --ieee=synopsys tb_vector_adder

# 2. CPU Básica (21 instruções RV32I + hazards + pausa + carga assíncrona IMEM/DMEM + benchmark)
cd ..\Trabalho_RiscV_Digital_Basic
.\compile_vhdl.bat
ghdl -a --std=08 --ieee=synopsys riscv_cpu.vhd tb_riscv_basic.vhd tb_bench_scalar.vhd tb_mem_load_async.vhd tb_alu_flags.vhd
ghdl -r --std=08 --ieee=synopsys tb_riscv_basic
ghdl -r --std=08 --ieee=synopsys tb_bench_scalar
ghdl -r --std=08 --ieee=synopsys tb_mem_load_async
ghdl -r --std=08 --ieee=synopsys tb_alu_flags

# 3. CPU Vetorial SIMD (8 instruções vetoriais + isolamento 4 lanes + carga assíncrona + benchmark + assembler)
cd ..\Trabalho_RiscV_Digital_SIMD
.\compile_vhdl.bat
ghdl -a --std=08 --ieee=synopsys tb_riscv_simd.vhd tb_valu_isolation.vhd tb_bench_simd.vhd tb_mem_load_async.vhd
ghdl -r --std=08 --ieee=synopsys tb_riscv_simd
ghdl -r --std=08 --ieee=synopsys tb_valu_isolation
ghdl -r --std=08 --ieee=synopsys tb_bench_simd
ghdl -r --std=08 --ieee=synopsys tb_mem_load_async
python vector_assembler.py test_vector.asm
```
