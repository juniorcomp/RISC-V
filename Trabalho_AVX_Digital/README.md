# Atividade Prática AVX — Somador/Subtrator Vetorial de 32 Bits (CLA Hierárquico)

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

Circuito combinacional único em VHDL sintetizável que implementa um **somador/subtrator vetorial de 32 bits** capaz de operar sobre vetores de inteiros de **4, 8, 16 e 32 bits**. Para atingir baixa latência sem uso de blocos de ALU prontos do Digital ou somadores *ripple-carry*, o projeto utiliza uma arquitetura **Carry-Lookahead (CLA) hierárquica de dois níveis** inspirada nos CIs *bit-sliced* 74S181 e 74S182:

- **Nível 1 ([cla_4bit.vhd](cla_4bit.vhd)):** 8 fatias CLA de 4 bits que calculam seus *carries* internos em paralelo e exportam *Group Propagate* ($P$) e *Group Generate* ($G$).
- **Nível 2 ([cla_lookahead_unit.vhd](cla_lookahead_unit.vhd)):** 2 unidades de *lookahead* de 16 bits (4 grupos cada) com lógica vetorial de quebra/propagação de *carry* nas fronteiras de 4, 8 e 16 bits.
- **Núcleo ([avx_adder_core.vhd](avx_adder_core.vhd)):** integra as 8 fatias, as 2 unidades de *lookahead*, a inversão de `B_i` controlada por `mode_i` e exporta sinais internos de depuração (`nibble_cin_o`, `nibble_cout_o`, `p_group_o`, `g_group_o`, `prop_ctrl_o`).
- **Top-Level ([avx_adder_subtractor.vhd](avx_adder_subtractor.vhd)):** expõe exclusivamente a interface exigida para *testvectors* no Digital.

---

## Interface Top-Level (`avx_adder_subtractor`)

| Porta | Direção | Tipo | Descrição |
| :--- | :--- | :--- | :--- |
| `A_i` | `in` | `std_logic_vector(31 DOWNTO 0)` | Operando vetorial A |
| `B_i` | `in` | `std_logic_vector(31 DOWNTO 0)` | Operando vetorial B |
| `mode_i` | `in` | `std_logic` | `0` = Soma ($A + B$), `1` = Subtração ($A - B$) |
| `vecSize_i` | `in` | `std_logic_vector(1 DOWNTO 0)` | `00` = 4 bits, `01` = 8 bits, `10` = 16 bits, `11` = 32 bits |
| `S_o` | `out` | `std_logic_vector(31 DOWNTO 0)` | Resultado vetorial de 32 bits |

---

## Como Validar

### 1. Gerador e Modelo Dourado em Python
```powershell
python gen_testvectors.py
```
Verifica as equações bit a bit do hardware CLA contra um modelo aritmético independente em 41 casos de borda curados e 10.000 vetores aleatórios, gerando [testvectors.txt](testvectors.txt).

### 2. Compilação e Testbench via GHDL
```powershell
.\compile_vhdl.bat
ghdl -r --std=08 --ieee=synopsys tb_avx_adder
```
Saída esperada: `PASS_AVX_ADDER`.

### 3. Simulação e Testvectors no Digital
1. Execute `compile_vhdl.bat` (ou `compile_vhdl.sh` no Linux/macOS) para popular a biblioteca `work` (`work-obj08.cf`).
2. Abra [Circuito.dig](Circuito.dig) no **Digital** e execute os *testvectors* do componente `AVX_Testvectors`.
