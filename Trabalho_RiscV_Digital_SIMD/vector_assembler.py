#!/usr/bin/env python3
"""
Assembler para a extensao vetorial SIMD do projeto RISC-V (EEL580 - UFRJ).
Suporta as 8 instrucoes vetoriais com largura configuravel (.4, .8, .16, .32;
padrao .32 quando omitida) nos espacos custom-0 (0x0B), custom-1 (0x2B) e
custom-2 (0x5B), alem de instrucoes escalares basicas RV32I e nop.

Uso:
    python vector_assembler.py test_vector.asm
"""

import re
import sys

OP_REG   = 0b0110011
OP_IMM   = 0b0010011
OP_LUI   = 0b0110111
OP_AUIPC = 0b0010111
OP_VEC0  = 0b0001011  # custom-0: vadd, vsub, vsll, vsrl, vslli, vsrli
OP_VEC1  = 0b0101011  # custom-1: vauipc
OP_VEC2  = 0b1011011  # custom-2: vaddi.<w>

VEC_SIZE = {
    "4":  0b00,
    "8":  0b01,
    "16": 0b10,
    "32": 0b11,
}

VEC_R = {
    "vadd": (0b0000000, 0b000),
    "vsub": (0b0100000, 0b000),
    "vsll": (0b0000000, 0b001),
    "vsrl": (0b0000000, 0b101),
}

VEC_SHIFT_I = {
    "vslli": 0b011,
    "vsrli": 0b111,
}

SCALAR_R = {
    "add": (0b0000000, 0b000),
    "sub": (0b0100000, 0b000),
    "and": (0b0000000, 0b111),
    "or":  (0b0000000, 0b110),
    "xor": (0b0000000, 0b100),
    "sll": (0b0000000, 0b001),
    "srl": (0b0000000, 0b101),
}

SCALAR_I = {
    "addi": 0b000,
    "andi": 0b111,
    "ori":  0b110,
    "xori": 0b100,
    "slli": 0b001,
    "srli": 0b101,
}


def parse_reg(tok: str, prefix: str) -> int:
    m = re.fullmatch(rf"{prefix}(\d+)", tok.lower())
    if not m:
        raise ValueError(f"Registrador invalido '{tok}' (esperado {prefix}0..{prefix}31)")
    num = int(m.group(1))
    if not (0 <= num <= 31):
        raise ValueError(f"Numero de registrador fora do intervalo: {tok}")
    return num


def parse_imm(tok: str) -> int:
    return int(tok, 0)


def split_vec_mnemonic(mnem: str, lineno: int):
    if "." in mnem:
        base, width = mnem.split(".", 1)
        if width not in VEC_SIZE:
            raise ValueError(f"Linha {lineno}: largura vetorial invalida '.{width}' (use .4, .8, .16 ou .32)")
        return base, VEC_SIZE[width]
    return mnem, VEC_SIZE["32"]


def enc_r(funct7: int, rs2: int, rs1: int, funct3: int, rd: int, opcode: int) -> int:
    return ((funct7 & 0x7F) << 25) | ((rs2 & 0x1F) << 20) | ((rs1 & 0x1F) << 15) | \
           ((funct3 & 0x7) << 12) | ((rd & 0x1F) << 7) | (opcode & 0x7F)


def enc_i(imm: int, rs1: int, funct3: int, rd: int, opcode: int) -> int:
    return ((imm & 0xFFF) << 20) | ((rs1 & 0x1F) << 15) | \
           ((funct3 & 0x7) << 12) | ((rd & 0x1F) << 7) | (opcode & 0x7F)


def enc_u(imm20: int, rd: int, opcode: int) -> int:
    return ((imm20 & 0xFFFFF) << 12) | ((rd & 0x1F) << 7) | (opcode & 0x7F)


def assemble_line(line: str, lineno: int):
    # Remove comments (# or //)
    code = re.split(r"#|//", line, maxsplit=1)[0].strip()
    if not code:
        return None
    parts = [p for p in re.split(r"[\s,]+", code) if p]
    mnem = parts[0].lower()

    if mnem == "nop":
        return 0x00000013

    base, vec_size = split_vec_mnemonic(mnem, lineno)
    if base in VEC_R:
        base_f7, f3 = VEC_R[base]
        vd, vs1, vs2 = parse_reg(parts[1], "v"), parse_reg(parts[2], "v"), parse_reg(parts[3], "v")
        return enc_r(base_f7 | vec_size, vs2, vs1, f3, vd, OP_VEC0)
    if base in VEC_SHIFT_I:
        f3 = VEC_SHIFT_I[base]
        vd, vs1, shamt = parse_reg(parts[1], "v"), parse_reg(parts[2], "v"), parse_imm(parts[3])
        imm12 = (vec_size << 5) | (shamt & 0x1F)
        return enc_i(imm12, vs1, f3, vd, OP_VEC0)
    if base == "vaddi":
        vd, vs1, imm = parse_reg(parts[1], "v"), parse_reg(parts[2], "v"), parse_imm(parts[3])
        return enc_i(imm, vs1, vec_size, vd, OP_VEC2)
    if mnem == "vauipc":
        vd, imm20 = parse_reg(parts[1], "v"), parse_imm(parts[2])
        return enc_u(imm20, vd, OP_VEC1)

    if mnem in SCALAR_R:
        f7, f3 = SCALAR_R[mnem]
        rd, rs1, rs2 = parse_reg(parts[1], "x"), parse_reg(parts[2], "x"), parse_reg(parts[3], "x")
        return enc_r(f7, rs2, rs1, f3, rd, OP_REG)
    if mnem in SCALAR_I:
        f3 = SCALAR_I[mnem]
        rd, rs1, imm = parse_reg(parts[1], "x"), parse_reg(parts[2], "x"), parse_imm(parts[3])
        if mnem in ("slli", "srli"):
            imm &= 0x1F
        return enc_i(imm, rs1, f3, rd, OP_IMM)
    if mnem == "lui":
        return enc_u(parse_imm(parts[2]), parse_reg(parts[1], "x"), OP_LUI)
    if mnem == "auipc":
        return enc_u(parse_imm(parts[2]), parse_reg(parts[1], "x"), OP_AUIPC)

    raise ValueError(f"Linha {lineno}: instrucao nao suportada '{mnem}'")


def main() -> int:
    if len(sys.argv) < 2:
        print("Uso: python vector_assembler.py <arquivo.asm>", file=sys.stderr)
        return 2

    words = []
    with open(sys.argv[1], encoding="utf-8") as f:
        for lineno, raw in enumerate(f, 1):
            word = assemble_line(raw, lineno)
            if word is not None:
                words.append((lineno, raw.strip(), word))

    for idx, (_, src, w) in enumerate(words):
        print(f"0x{idx*4:04X}: 0x{w:08X}  # {src}")

    digital_csv = ",".join(f"{w:x}" for _, _, w in words)
    print("\nSaida para Digital ROM:")
    print(digital_csv)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
