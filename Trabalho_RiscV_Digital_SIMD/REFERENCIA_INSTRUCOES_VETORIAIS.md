# Instruções Vetoriais RISC-V — Referência (Alinhada à AP AVX)

Documentação das instruções vetoriais implementadas na extensão SIMD da CPU RISC-V com suporte dinâmico a subpalavras de **4, 8, 16 e 32 bits** (`vecSize`).

---

## Visão Geral

A extensão vetorial implementa operações SIMD com:
- **32 registradores vetoriais** (`v0`–`v31`) de **128 bits** (4 *lanes* × 32 bits)
- **Larguras de elemento configuráveis (`vecSize`)** por instrução, reutilizando 4 núcleos **CLA hierárquicos de 32 bits** (`cla_vector_adder32.vhd`):
  - `.4` (`vecSize = "00"`): **32 elementos de 4 bits** (8 por *lane*)
  - `.8` (`vecSize = "01"`): **16 elementos de 8 bits** (4 por *lane*)
  - `.16` (`vecSize = "10"`): **8 elementos de 16 bits** (2 por *lane*)
  - `.32` (`vecSize = "11"`): **4 elementos de 32 bits** (1 por *lane*, padrão quando o sufixo é omitido)
- **`v0` é gravável** (diferente de `x0` escalar)

---

## Opcodes (Espaços Custom RISC-V)

| Nome | Opcode (binário) | Opcode (hex) | Uso |
|------|------------------|--------------|-----|
| `custom-0` | `0001011` | `0x0B` | R-type (`vadd.<w>`, `vsub.<w>`, `vsll.<w>`, `vsrl.<w>`) e Shift-I (`vslli.<w>`, `vsrli.<w>`) + legado `vaddi` (`funct3 = 010`) |
| `custom-1` | `0101011` | `0x2B` | `vauipc` (U-type, 32 bits por *lane*) |
| `custom-2` | `1011011` | `0x5B` | `vaddi.<w>` (I-type com `vecSize` em `funct3[1:0]`) |

---

## Tabela de `vecSize`

| Sufixo | `vecSize` | Bits por elemento | Elementos em 128 bits | Máscara de `shamt` |
|--------|-----------|-------------------|-----------------------|--------------------|
| `.4`   | `00`      | 4 bits            | 32 (8 por *lane*)     | `shamt[1:0]` (0–3) |
| `.8`   | `01`      | 8 bits            | 16 (4 por *lane*)     | `shamt[2:0]` (0–7) |
| `.16`  | `10`      | 16 bits           | 8 (2 por *lane*)      | `shamt[3:0]` (0–15) |
| `.32`  | `11`      | 32 bits           | 4 (1 por *lane*)      | `shamt[4:0]` (0–31) |

---

## Instruções R-type (`custom-0 = 0001011`)

Formato: `funct7[6:0] | rs2[4:0] | rs1[4:0] | funct3[2:0] | rd[4:0] | opcode[6:0]`, onde `funct7[1:0] = vecSize`.

| Instrução | `funct7` | `funct3` | Operação por subpalavra |
|-----------|----------|----------|-------------------------|
| `vadd.<w> vd, vs1, vs2` | `00000` & `vecSize` | `000` | `vd[e] = vs1[e] + vs2[e]` (CLA sem vazamento de carry) |
| `vsub.<w> vd, vs1, vs2` | `01000` & `vecSize` | `000` | `vd[e] = vs1[e] - vs2[e]` (C2 por elemento) |
| `vsll.<w> vd, vs1, vs2` | `00000` & `vecSize` | `001` | `vd[e] = vs1[e] << (vs2[e] & mask)` |
| `vsrl.<w> vd, vs1, vs2` | `00000` & `vecSize` | `101` | `vd[e] = vs1[e] >>_L (vs2[e] & mask)` |

---

## Instruções I-type de Deslocamento (`custom-0 = 0001011`)

Formato: `00000 | vecSize[1:0] | shamt[4:0] | rs1[4:0] | funct3[2:0] | rd[4:0] | opcode[6:0]` (`funct7[1:0] = inst[26:25] = vecSize`).

| Instrução | `funct7` | `funct3` | Operação por subpalavra |
|-----------|----------|----------|-------------------------|
| `vslli.<w> vd, vs1, shamt` | `00000` & `vecSize` | `011` | `vd[e] = vs1[e] << (shamt & mask)` |
| `vsrli.<w> vd, vs1, shamt` | `00000` & `vecSize` | `111` | `vd[e] = vs1[e] >>_L (shamt & mask)` |

---

## Instrução `vaddi.<w>` (`custom-2 = 1011011`)

Formato: `imm[11:0] | rs1[4:0] | 0 | vecSize[1:0] | rd[4:0] | opcode[6:0]`.

| Instrução | `funct3` | Operação |
|-----------|----------|----------|
| `vaddi.4 vd, vs1, imm`  | `000` | `vd[e] = vs1[e] + imm[3:0]` (32 elementos de 4 bits) |
| `vaddi.8 vd, vs1, imm`  | `001` | `vd[e] = vs1[e] + imm[7:0]` (16 elementos de 8 bits) |
| `vaddi.16 vd, vs1, imm` | `010` | `vd[e] = vs1[e] + sext(imm[11:0])[15:0]` (8 elementos de 16 bits) |
| `vaddi.32 vd, vs1, imm` | `011` | `vd[e] = vs1[e] + sext(imm[11:0])` (4 elementos de 32 bits) |

> **Compatibilidade e bits reservados:**
> - Instruções `custom-0` com `funct3 = 010` continuam sendo decodificadas como `vaddi.32` (compatibilidade legada). Já as demais instruções legadas em `custom-0` que possuíam `funct7[1:0] = 00` passam a mapear para `.4` devido à reutilização desse campo por `vecSize`.
> - Codificações com bits reservados inválidos (`funct3[2] = 1` em `custom-2` ou `funct7[6:2]` inválido em `custom-0`) são decodificadas como `NOP` (sem escrita em registrador vetorial).

---

## `vauipc` (`custom-1 = 0101011`, formato U)

Formato: `imm[31:12] | rd[4:0] | opcode[6:0]` (`vecSize = "11"` — opera exclusivamente em 32 bits; o assembler aceita `vauipc` ou `vauipc.32`).

| Instrução | Opcode | Operação |
|-----------|--------|----------|
| `vauipc vd, imm20` | `0101011` | `vd[k] = PC + (imm20 << 12)` em todas as 4 *lanes* de 32 bits |

> **Observabilidade (`vcarry_o` / `voverflow_o`):** nos modos subpalavra (`.4`, `.8`, `.16`), os sinais de depuração de 4 bits `vcarry_o` e `voverflow_o` (1 bit por *lane*) reportam o *carry*/*borrow* e o *overflow* com sinal do subelemento mais significativo de cada *lane* de 32 bits (bit 31), preservando a pinagem de `Circuito.dig`.

---

## Exemplos de Codificação (conferidos com `vector_assembler.py`)

| Assembly | Binário / Hex | Observação |
|----------|---------------|------------|
| `vaddi.32 v1, v0, 5` | `0x005030DB` | `custom-2`, `funct3=011`, `imm=5` |
| `vadd.32 v3, v1, v2` | `0x0620818B` | `custom-0`, `funct7=0000011`, `funct3=000` |
| `vsub.32 v4, v1, v2` | `0x4620820B` | `custom-0`, `funct7=0100011`, `funct3=000` |
| `vaddi.8 v6, v0, 0xFF` | `0x0FF0135B` | `custom-2`, `funct3=001`, replica byte `0xFF` |
| `vadd.8 v8, v6, v7` | `0x0273040B` | `custom-0`, `funct7=0000001`, 16 bytes em paralelo |
| `vaddi.4 v9, v0, 8` | `0x008004DB` | `custom-2`, `funct3=000`, replica nibble `0x8` |

---

## Assembler

Use `vector_assembler.py` para gerar palavras hexadecimais e a linha CSV da ROM do Digital:

```bash
python vector_assembler.py test_vector.asm
```

Saída CSV gerada para `test_vector.asm`:
```
5030db,30315b,620818b,4620820b,620b28b,ff0135b,1013db,273040b,8004db,94850b,13
```
