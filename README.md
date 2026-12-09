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

Este submódulo reúne os dois projetos de CPU RISC-V em VHDL para o simulador **Digital** + **GHDL**, mantendo cada biblioteca `work` isolada em seu próprio diretório:

| Pasta | Descrição | Relatório PDF |
| :--- | :--- | :--- |
| [Somador_Vetorial_VHDL/](Somador_Vetorial_VHDL/) | Somador/subtrator combinacional CLA de 32 bits (Atividade Prática AVX) para elementos de 4, 8, 16 e 32 bits, validado em 35/35 vetores no GHDL | [Somador Vetorial.pdf](Somador_Vetorial_VHDL/Relatorio/Somador%20Vetorial.pdf) |
| [Trabalho_RiscV_Digital_Basic/](Trabalho_RiscV_Digital_Basic/) | CPU RISC-V 32 bits (RV32I, 21 instruções) em pipeline de 5 estágios com *forwarding*, *bypass* WB→ID, *load-use stall*, *flush*, `reset` e pausa `load_enable` | [RiscVBásico.pdf](Trabalho_RiscV_Digital_Basic/Relatorio/RiscVBásico.pdf) |
| [Trabalho_RiscV_Digital_SIMD/](Trabalho_RiscV_Digital_SIMD/) | Extensão vetorial SIMD ($32 \times 128$ bits, 4 lanes de 32 bits, 8 instruções em `custom-0`/`custom-1`) preservando integralmente o pipeline escalar | [RiscVVetorial.pdf](Trabalho_RiscV_Digital_SIMD/Relatorio/RiscVVetorial.pdf) |

---

## Validação Rápida via GHDL

Cada pasta possui scripts de compilação (`compile_vhdl.bat` / `compile_vhdl.sh`) e um *testbench* autoverificável em VHDL-2008:

```powershell
# CPU Básica (21 instruções RV32I + hazards + pausa)
cd Trabalho_RiscV_Digital_Basic
.\compile_vhdl.bat
ghdl -a --std=08 --ieee=synopsys riscv_cpu.vhd tb_riscv_basic.vhd
ghdl -r --std=08 --ieee=synopsys tb_riscv_basic

# CPU Vetorial SIMD (8 instruções vetoriais + coexistência escalar + pausa)
cd ..\Trabalho_RiscV_Digital_SIMD
.\compile_vhdl.bat
ghdl -a --std=08 --ieee=synopsys tb_riscv_simd.vhd
ghdl -r --std=08 --ieee=synopsys tb_riscv_simd
```
