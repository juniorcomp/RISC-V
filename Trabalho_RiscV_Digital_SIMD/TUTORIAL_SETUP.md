# Tutorial de Setup - CPU RISC-V Vetorial no Digital

> **CIRCUITO PRÉ-MONTADO**: O arquivo `Circuito.dig` já contém o circuito completo montado com CPU vetorial, memórias e conexões. Para utilizá-lo:
> 1. Execute `compile_vhdl.bat` (Windows) ou `compile_vhdl.sh` (Linux/macOS) para compilar os módulos VHDL
> 2. Configure o Digital conforme a **Seção 3** (caminho do GHDL no Edit → Settings)
> 3. Abra `Circuito.dig` no Digital
> 4. Clique duas vezes no componente `riscv_cpu_vector` e configure:
>    - Aba **Basic**: Altere o **Code file** para o caminho absoluto do `riscv_cpu_vector.vhd` no seu computador
>    - Aba **Options**: Configure o **GHDL Options** com `--std=08 --ieee=synopsys --workdir="CAMINHO_DA_PASTA"`
>
> As instruções abaixo são para quem deseja reconstruir o circuito do zero.

---

## 1. Pré-requisitos

- **Digital Simulator**: https://github.com/hneemann/Digital
- **GHDL**: https://github.com/ghdl/ghdl/releases

> **IMPORTANTE**: O GHDL deve estar nas variáveis de ambiente (PATH) do sistema.

---

## 2. Compilar Componentes

Os componentes VHDL devem ser pré-compilados antes de usar no Digital. O script compila tanto os módulos escalares quanto os vetoriais.

**Windows:**
```cmd
compile_vhdl.bat
```

**Linux/macOS:**
```bash
chmod +x compile_vhdl.sh
./compile_vhdl.sh
```

### Módulos Compilados

| Módulo | Descrição |
|--------|-----------|
| `alu.vhd` | ALU escalar |
| `register_file.vhd` | Banco de registradores escalares |
| `mem_load_mux.vhd` | Multiplexador de carga assíncrona de memória |
| `cla_vector_adder32.vhd` | Núcleo somador/subtrator CLA hierárquico de 32 bits (4/8/16/32 bits) |
| `vector_alu.vhd` | ALU vetorial (4 núcleos CLA + *shifts* isolados por largura) |
| `vector_register_file.vhd` | Banco de registradores vetoriais (128 bits) |
| `vector_forwarding_unit.vhd` | Forwarding vetorial |
| `vector_pipeline_regs.vhd` | Registradores de pipeline vetoriais |
| `riscv_cpu_vector.vhd` | Top-level com extensão vetorial |

---

## 3. Configurar o Digital

1. Abra o Digital → **Edit → Settings**
2. Na aba **External**, configure:
   - **GHDL**: Caminho do executável (ou deixe vazio se GHDL estiver no PATH)

---

## 4. Adicionar a CPU Vetorial no Circuito

1. **Components → Misc. → External File**
2. Configure na aba **Basic**:

| Campo | Valor |
|-------|-------|
| Application type | GHDL |
| Label | riscv_cpu_vector |
| Code file | Selecione `riscv_cpu_vector.vhd` |
| Inputs | `clk_i,reset_i,load_enable_i,imem_data_i:32,dmem_rdata_i:32,reg_sel_i:5,vreg_sel_i:5` |
| Outputs | `imem_addr_o:32,dmem_addr_o:32,dmem_wdata_o:32,dmem_we_o,pc_debug_o:32,instr_debug_o:32,alu_result_debug_o:32,reg_debug_o:32,stage_if_pc_o:32,stage_id_pc_o:32,stage_ex_pc_o:32,hazard_stall_o,hazard_flush_o,vreg_debug_lane0_o:32,vreg_debug_lane1_o:32,vreg_debug_lane2_o:32,vreg_debug_lane3_o:32,valu_result_lane0_o:32,valu_result_lane1_o:32,valu_result_lane2_o:32,valu_result_lane3_o:32,alu_carry_debug_o,alu_overflow_debug_o,valu_carry_debug_o:4,valu_overflow_debug_o:4` |

3. Na aba **Options**, configure o campo **GHDL Options**:
   ```
   --std=08 --ieee=synopsys --workdir="CAMINHO_DA_PASTA_DO_PROJETO"
   ```
   
   Substitua `CAMINHO_DA_PASTA_DO_PROJETO` pelo caminho completo onde estão os arquivos VHDL.

---

## 5. Conectar Memórias

O RISC-V usa **endereçamento de bytes**, mas as memórias do Digital usam **endereçamento de palavras**. É necessário usar um **Splitter** para converter os endereços.

### Configurando o Splitter

1. **Components → Wires → Splitter**
2. Configure:
   - **Input Bits**: 32
   - **Output Splitting**: Separe em 3 partes

### Exemplo para memória de 256 palavras (8 bits de endereço):

```
Splitter: 32 bits → [2, 8, 22]
  - Saída 0: bits 0-1 (descartar - alinhamento de bytes)
  - Saída 1: bits 2-9 (usar como endereço da memória)
  - Saída 2: bits 10-31 (descartar - não usado)
```

### Memória de Instruções (`EEPROMDualPort` / IMEM)
A memória de instruções (`IMEM`, `EEPROMDualPort` com `isProgramMemory=true`) suporta carga assíncrona via segunda instância de `mem_load_mux.vhd` quando `Load Enable` (`load_enable_i`) está ativo (mantenha `Label = mem_load_mux` no componente externo para coincidir com `entity mem_load_mux` exigida pelo GHDL do Digital):
```
load_enable_i = '0': imem_addr_o (bits 9:2 via Splitter) → IMEM Address
load_enable_i = '1': Ext IMEM Addr / Ext IMEM Data / Ext IMEM WE / Ext IMEM Clk → IMEM
IMEM Data Out → imem_data_i
```

### Memória de Dados (`RAMDualPort` / DMEM)
```
load_enable_i = '0': dmem_addr_o (bits 9:2), dmem_wdata_o, dmem_we_o, clk → RAM
load_enable_i = '1': Ext RAM Addr / Ext RAM Data / Ext RAM WE / Ext RAM Clk → RAM
RAM Data Out → dmem_rdata_i
```

### Tabela de Bits por Tamanho de Memória

| Palavras | Bits de Endereço | Splitter Config |
|----------|------------------|-----------------|
| 64       | 6                | [2, 6, 24]      |
| 256      | 8                | [2, 8, 22]      |
| 1024     | 10               | [2, 10, 20]     |
| 4096     | 12               | [2, 12, 18]     |

---

## 6. Sinais de Debug Vetorial

### Novos Sinais de Entrada

| Sinal | Bits | Descrição |
|-------|------|-----------|
| `vreg_sel_i` | 5 | Seleção do registrador vetorial para debug (0-31) |

### Novos Sinais de Saída

| Sinal | Bits | Descrição |
|-------|------|-----------|
| `vreg_debug_lane0_o` | 32 | Lane 0 (bits 31:0) do vreg selecionado |
| `vreg_debug_lane1_o` | 32 | Lane 1 (bits 63:32) do vreg selecionado |
| `vreg_debug_lane2_o` | 32 | Lane 2 (bits 95:64) do vreg selecionado |
| `vreg_debug_lane3_o` | 32 | Lane 3 (bits 127:96) do vreg selecionado |
| `valu_result_lane*_o` | 32 | Resultado da VALU por lane |
| `valu_carry_debug_o` | 4 | Flags de *carry*/*not-borrow* por *lane* (bit 31 da *lane*) |
| `valu_overflow_debug_o` | 4 | Flags de *overflow* com sinal por *lane* |

> **Nota:** As saídas vetoriais já estão divididas em 4 lanes de 32 bits para compatibilidade com o limite de 64 bits do Splitter do Digital.

---

## 7. Procedimento de Execução

1. Ative `Load Enable = 1` (`load_enable_i = 1`)
2. Carregue o programa na `IMEM` (`EEPROMDualPort`) via `Ext IMEM Addr/Data/WE/Clk` (ou pelo editor **Edit content** da `IMEM`) e dados opcionais na `DMEM` via `Ext RAM Addr/Data/WE/Clk`
3. Aplique `reset_i = 1` por alguns ciclos
4. Desative `reset_i = 0`
5. Desative `Load Enable = 0` (`load_enable_i = 0`)
6. A CPU executará a partir do endereço 0x00000000

---

## 8. Exemplo de Programa Vetorial

Programa de teste pré-carregado na `IMEM` (`test_vector.asm`, formato hexadecimal):

```hex
005030DB   # vaddi.32 v1, v0, 5     (v1 = [5, 5, 5, 5])
0030315B   # vaddi.32 v2, v0, 3     (v2 = [3, 3, 3, 3])
0620818B   # vadd.32  v3, v1, v2    (v3 = [8, 8, 8, 8])
4620820B   # vsub.32  v4, v1, v2    (v4 = [2, 2, 2, 2])
0620B28B   # vslli.32 v5, v1, 2     (v5 = [20, 20, 20, 20])
0FF0135B   # vaddi.8  v6, v0, 0xFF  (v6 = [0xFFFFFFFF, ...])
001013DB   # vaddi.8  v7, v0, 1     (v7 = [0x01010101, ...])
0273040B   # vadd.8   v8, v6, v7    (v8 = [0x00000000, ...] - wrap em bytes)
008004DB   # vaddi.4  v9, v0, 8     (v9 = [0x88888888, ...])
0094850B   # vadd.4   v10, v9, v9   (v10 = [0x00000000, ...] - wrap em nibbles)
00000013   # nop
```

**Para carregar no Digital:**
1. Clique com o botão direito na `IMEM` (`EEPROMDualPort`) → **Edit content** (ou utilize os pinos `Ext IMEM Addr/Data/WE/Clk` com `Load Enable = 1` em tempo de simulação)
2. Cole os valores hexadecimais (um por linha, sem os comentários), ou gere a linha CSV via `python vector_assembler.py test_vector.asm`

### Verificação

1. Configure `vreg_sel_i = 1` para observar `v1`
2. Execute alguns ciclos
3. Verifique se `vreg_debug_lane*_o` mostra `0x00000005` em cada lane
4. Configure `vreg_sel_i = 3` para observar `v3` (`0x00000008`), `vreg_sel_i = 8` para observar `v8` (`0x00000000` após *wrap-around* de bytes) e `vreg_sel_i = 10` para `v10` (`0x00000000` após *wrap-around* de *nibbles*)

---

## 9. Sinais de Debug Escalares (Mantidos)

| Sinal | Descrição |
|-------|-----------|
| `pc_debug_o` | Valor atual do PC |
| `instr_debug_o` | Instrução no estágio ID |
| `alu_result_debug_o` | Resultado da ALU escalar |
| `reg_debug_o` | Valor do registrador escalar selecionado |
| `stage_if/id/ex_pc_o` | PC em cada estágio |
| `hazard_stall_o` | Indica stall |
| `hazard_flush_o` | Indica flush |
| `alu_carry_debug_o` | Flag de *carry* (*not-borrow* na subtração) da ALU escalar |
| `alu_overflow_debug_o` | Flag de *overflow* com sinal da ALU escalar |

Use `reg_sel_i` (0-31) para selecionar qual registrador escalar observar em `reg_debug_o`.

---

## 10. Solução de Problemas

### Erro: "GHDL not found"
- Verifique se o GHDL está instalado e no PATH
- Reinicie o Digital após instalar o GHDL

### Erro: Entidades não encontradas
- Certifique-se de que todos os arquivos VHDL foram compilados
- Execute `compile_vhdl.bat` ou `compile_vhdl.sh` novamente

### Saídas não mudam
- Verifique se o clock está funcionando
- Verifique se `load_enable_i = 0` e `reset_i = 0`
- Verifique se a memória de instruções está carregada

### Registradores vetoriais mostram valores incorretos
- Verifique se as instruções usam o opcode correto (`0x0B` para `custom-0`, `0x2B` para `custom-1` ou `0x5B` para `custom-2`) e os bits de largura `vecSize` adequados
- Verifique se `vreg_sel_i` está configurado para o registrador desejado

---

## 11. Referências

- [RISC-V ISA Specification](https://riscv.org/specifications/)
- [Digital Simulator](https://github.com/hneemann/Digital)
- [GHDL](https://github.com/ghdl/ghdl)
- [REFERENCIA_INSTRUCOES_VETORIAIS.md](REFERENCIA_INSTRUCOES_VETORIAIS.md) - Documentação completa das instruções vetoriais
