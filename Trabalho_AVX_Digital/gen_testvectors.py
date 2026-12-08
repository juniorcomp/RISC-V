#!/usr/bin/env python3
"""
Gerador de testvectors e modelo dourado bit-a-bit (CLA vs. aritmética vetorial)
para a Atividade Prática AVX (somador/subtrator vetorial combinacional de 32 bits).

Valida a equivalência exata entre as equações booleanas de Carry-Lookahead (CLA)
implementadas nos módulos VHDL e a semântica aritmética por elemento em 4, 8, 16 e 32 bits.
"""

from __future__ import annotations

import os
import random
from pathlib import Path


VEC_WIDTHS = {
    0: 4,   # vecSize_i = "00"
    1: 8,   # vecSize_i = "01"
    2: 16,  # vecSize_i = "10"
    3: 32,  # vecSize_i = "11"
}


def cla_4bit(a4: int, b4: int, cin: int) -> tuple[int, int, int, int]:
    """Modelo exato de cla_4bit.vhd -> (s4, p_group, g_group, cout)."""
    p = [(a4 ^ b4) >> i & 1 for i in range(4)]
    g = [(a4 & b4) >> i & 1 for i in range(4)]

    c = [0, 0, 0, 0]
    c[0] = cin & 1
    c[1] = g[0] | (p[0] & c[0])
    c[2] = g[1] | (p[1] & g[0]) | (p[1] & p[0] & c[0])
    c[3] = g[2] | (p[2] & g[1]) | (p[2] & p[1] & g[0]) | (p[2] & p[1] & p[0] & c[0])

    s4 = 0
    for i in range(4):
        s4 |= (p[i] ^ c[i]) << i

    p_group = p[3] & p[2] & p[1] & p[0]
    g_group = (
        g[3]
        | (p[3] & g[2])
        | (p[3] & p[2] & g[1])
        | (p[3] & p[2] & p[1] & g[0])
    )
    cout = g_group | (p_group & c[0])
    return s4, p_group, g_group, cout


def cla_lookahead_unit(
    p4: list[int],
    g4: list[int],
    cin: int,
    mode: int,
    prop_4: int,
    prop_8: int,
) -> tuple[list[int], int, int, int]:
    """Modelo exato de cla_lookahead_unit.vhd -> (c_list, p_super, g_super, cout)."""
    c0 = cin & 1
    c1 = (g4[0] | (p4[0] & c0)) if prop_4 else mode
    c2 = (g4[1] | (p4[1] & g4[0]) | (p4[1] & p4[0] & c0)) if prop_8 else mode
    if prop_8:
        c3 = (
            g4[2]
            | (p4[2] & g4[1])
            | (p4[2] & p4[1] & g4[0])
            | (p4[2] & p4[1] & p4[0] & c0)
        )
    elif prop_4:
        c3 = g4[2] | (p4[2] & mode)
    else:
        c3 = mode

    p_super = p4[3] & p4[2] & p4[1] & p4[0]
    g_super = (
        g4[3]
        | (p4[3] & g4[2])
        | (p4[3] & p4[2] & g4[1])
        | (p4[3] & p4[2] & p4[1] & g4[0])
    )
    cout = g_super | (p_super & c0)
    return [c0, c1, c2, c3], p_super, g_super, cout


def avx_cla_hardware_model(a: int, b: int, mode: int, vec_size: int) -> int:
    """Modelo exato do núcleo hierárquico CLA de 32 bits (avx_adder_core.vhd)."""
    if mode not in (0, 1):
        raise ValueError(f"mode inválido: {mode}")
    if vec_size not in VEC_WIDTHS:
        raise ValueError(f"vecSize inválido: {vec_size}")

    b_eff = (b ^ 0xFFFFFFFF) if mode == 1 else (b & 0xFFFFFFFF)
    prop_4 = ((vec_size >> 1) & 1) | (vec_size & 1)
    prop_8 = (vec_size >> 1) & 1
    prop_16 = ((vec_size >> 1) & 1) & (vec_size & 1)

    p_groups = [0] * 8
    g_groups = [0] * 8
    for i in range(8):
        a_nib = (a >> (i * 4)) & 0xF
        b_nib = (b_eff >> (i * 4)) & 0xF
        _, p_groups[i], g_groups[i], _ = cla_4bit(a_nib, b_nib, 0)

    c_low, _, _, cout_low = cla_lookahead_unit(
        p_groups[0:4], g_groups[0:4], mode, mode, prop_4, prop_8
    )
    cin_high = cout_low if prop_16 else mode
    c_high, _, _, _ = cla_lookahead_unit(
        p_groups[4:8], g_groups[4:8], cin_high, mode, prop_4, prop_8
    )

    nibble_cins = c_low + c_high
    result = 0
    for i in range(8):
        a_nib = (a >> (i * 4)) & 0xF
        b_nib = (b_eff >> (i * 4)) & 0xF
        s_nib, _, _, _ = cla_4bit(a_nib, b_nib, nibble_cins[i])
        result |= (s_nib & 0xF) << (i * 4)

    return result & 0xFFFFFFFF


def avx_arithmetic_reference(a: int, b: int, mode: int, vec_size: int) -> int:
    """Referência aritmética independente por elemento (4, 8, 16 ou 32 bits)."""
    if mode not in (0, 1):
        raise ValueError(f"mode inválido: {mode}")
    if vec_size not in VEC_WIDTHS:
        raise ValueError(f"vecSize inválido: {vec_size}")

    width = VEC_WIDTHS[vec_size]
    mask = (1 << width) - 1
    lanes = 32 // width
    result = 0

    for lane in range(lanes):
        shift = lane * width
        ea = (a >> shift) & mask
        eb = (b >> shift) & mask
        es = (ea + eb) & mask if mode == 0 else (ea - eb) & mask
        result |= es << shift

    return result & 0xFFFFFFFF


def build_curated_cases() -> list[tuple[int, int, int, int, str]]:
    """Casos de borda curados para validar isolamento de carry e complemento de 2."""
    cases: list[tuple[int, int, int, int, str]] = []

    # 1. Propagação total vs. isolamento em 0xFFFFFFFF + 0x00000001
    for vs in range(4):
        cases.append((0xFFFFFFFF, 0x00000001, 0, vs, f"overflow lane0 vs={vs}"))

    # 2. Overflow simultâneo em todos os nibbles (0xF0F0F0F0 + 0x10101010 e 0xFFFFFFFF + 0x11111111)
    for vs in range(4):
        cases.append((0xF0F0F0F0, 0x10101010, 0, vs, f"carry alternado nibbles vs={vs}"))
        cases.append((0xFFFFFFFF, 0x11111111, 0, vs, f"overflow todas lanes vs={vs}"))

    # 3. Subtração com borrow nas fronteiras (0x00000000 - 0x00000001 e 0x00000000 - 0x11111111)
    for vs in range(4):
        cases.append((0x00000000, 0x00000001, 1, vs, f"borrow lane0 vs={vs}"))
        cases.append((0x00000000, 0x11111111, 1, vs, f"borrow todas lanes vs={vs}"))

    # 4. Casos específicos por largura de elemento (soma e subtração)
    cases.extend([
        # 4 bits (8 lanes)
        (0x12345678, 0x11111111, 0, 0, "4b soma simples sem overflow"),
        (0xFEDCBA98, 0x12345678, 0, 0, "4b overflow isolado por nibble"),
        (0x88888888, 0x88888888, 0, 0, "4b -8 + -8 = 0 sem vazamento"),
        (0x01234567, 0x11111111, 1, 0, "4b sub borrow isolado por nibble"),
        (0x76543210, 0x76543210, 1, 0, "4b A - A = 0"),
        # 8 bits (4 lanes)
        (0xFF01FE02, 0x01010202, 0, 1, "8b overflow nos bytes 3 e 1 sem vazar"),
        (0x7F80FF00, 0x01800101, 0, 1, "8b limites signed/unsigned"),
        (0x00100020, 0x01050110, 1, 1, "8b borrow nos bytes sem vazar"),
        (0x807F0001, 0x01FF0102, 1, 1, "8b sub sinal e borrow cruzado"),
        # 16 bits (2 lanes)
        (0xFFFF0001, 0x0001FFFF, 0, 2, "16b overflow nas duas halfwords"),
        (0x7FFF8000, 0x00018000, 0, 2, "16b limites signed 16 bits"),
        (0x00001234, 0x00015678, 1, 2, "16b borrow entre halfwords isolado"),
        (0x80000000, 0x00010001, 1, 2, "16b underflow/borrow"),
        # 32 bits (1 lane)
        (0x0000FFFF, 0x00000001, 0, 3, "32b carry atravessa bit 15->16"),
        (0x7FFFFFFF, 0x00000001, 0, 3, "32b overflow signed INT_MAX + 1"),
        (0x12345678, 0x9ABCDEF0, 0, 3, "32b soma geral com varios carries"),
        (0x80000000, 0x00000001, 1, 3, "32b INT_MIN - 1"),
        (0x00010000, 0x00000001, 1, 3, "32b borrow atravessa bit 16->15"),
        (0xCAFEBABE, 0xCAFEBABE, 1, 3, "32b A - A = 0"),
        # Neutros
        (0x00000000, 0x00000000, 0, 3, "zeros soma"),
        (0x00000000, 0x00000000, 1, 0, "zeros sub"),
    ])

    return cases


def main() -> None:
    curated = build_curated_cases()
    for idx, (a, b, mode, vs, desc) in enumerate(curated):
        hw = avx_cla_hardware_model(a, b, mode, vs)
        ref = avx_arithmetic_reference(a, b, mode, vs)
        assert hw == ref, (
            f"Falha no caso curado #{idx} ({desc}): "
            f"A=0x{a:08X} B=0x{b:08X} mode={mode} vecSize={vs} -> hw=0x{hw:08X} ref=0x{ref:08X}"
        )

    rng = random.Random(20260580)
    num_random = 10_000
    for idx in range(num_random):
        a = rng.getrandbits(32)
        b = rng.getrandbits(32)
        mode = rng.randint(0, 1)
        vs = rng.randint(0, 3)
        hw = avx_cla_hardware_model(a, b, mode, vs)
        ref = avx_arithmetic_reference(a, b, mode, vs)
        assert hw == ref, (
            f"Falha no teste aleatório #{idx}: "
            f"A=0x{a:08X} B=0x{b:08X} mode={mode} vecSize={vs} -> hw=0x{hw:08X} ref=0x{ref:08X}"
        )

    out_path = Path(__file__).resolve().parent / "testvectors.txt"
    lines = ["A_i B_i mode_i vecSize_i S_o"]
    for a, b, mode, vs, desc in curated:
        s = avx_cla_hardware_model(a, b, mode, vs)
        lines.append(f"# {desc}")
        lines.append(f"0x{a:08X} 0x{b:08X} {mode} {vs} 0x{s:08X}")

    out_path.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(
        f"PASS_GEN_TESTVECTORS: {len(curated)} casos curados + "
        f"{num_random} aleatorios verificados; salvo em {os.path.basename(out_path)}"
    )


if __name__ == "__main__":
    main()
