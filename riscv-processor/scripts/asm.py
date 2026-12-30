#!/usr/bin/env python3
"""Tiny RV32I assembler: prog.s -> prog.hex (one 32-bit word per line) + prog.lst (encoding table).

Usage:  python3 scripts/asm.py tests/t_alu.s            # writes tests/t_alu.hex, .lst and .exp
        python3 scripts/asm.py --selftest                # check against known encodings

Supports every RV32I base instruction, labels, comments (# or //), and the pseudos
nop, li, mv, not, neg, j, jr, ret, beqz, bnez, bgt, ble, bgtu, bleu.
Instruction memory starts at address 0.
Expected results for core_tb are written as comments: "#@ x5 0x1234" or "#@ mem 0x100 0x1234";
they are collected into prog.exp ("reg <n> <hex>" / "mem <addr> <hex>" lines).
"""
import re
import sys

ABI = ["zero", "ra", "sp", "gp", "tp", "t0", "t1", "t2", "s0", "s1"] + \
      [f"a{i}" for i in range(8)] + [f"s{i}" for i in range(2, 12)] + [f"t{i}" for i in range(3, 7)]
REGS = {f"x{i}": i for i in range(32)}
REGS.update({name: i for i, name in enumerate(ABI)})
REGS["fp"] = 8

# name: (format, opcode, funct3, funct7)
OPS = {
    "lui":  ("U", 0b0110111, 0, 0), "auipc": ("U", 0b0010111, 0, 0),
    "jal":  ("J", 0b1101111, 0, 0), "jalr":  ("I", 0b1100111, 0, 0),
    "beq":  ("B", 0b1100011, 0, 0), "bne":  ("B", 0b1100011, 1, 0),
    "blt":  ("B", 0b1100011, 4, 0), "bge":  ("B", 0b1100011, 5, 0),
    "bltu": ("B", 0b1100011, 6, 0), "bgeu": ("B", 0b1100011, 7, 0),
    "lb":   ("L", 0b0000011, 0, 0), "lh":   ("L", 0b0000011, 1, 0), "lw": ("L", 0b0000011, 2, 0),
    "lbu":  ("L", 0b0000011, 4, 0), "lhu":  ("L", 0b0000011, 5, 0),
    "sb":   ("S", 0b0100011, 0, 0), "sh":   ("S", 0b0100011, 1, 0), "sw": ("S", 0b0100011, 2, 0),
    "addi": ("I", 0b0010011, 0, 0), "slti": ("I", 0b0010011, 2, 0), "sltiu": ("I", 0b0010011, 3, 0),
    "xori": ("I", 0b0010011, 4, 0), "ori":  ("I", 0b0010011, 6, 0), "andi":  ("I", 0b0010011, 7, 0),
    "slli": ("SH", 0b0010011, 1, 0x00), "srli": ("SH", 0b0010011, 5, 0x00), "srai": ("SH", 0b0010011, 5, 0x20),
    "add":  ("R", 0b0110011, 0, 0x00), "sub": ("R", 0b0110011, 0, 0x20), "sll": ("R", 0b0110011, 1, 0x00),
    "slt":  ("R", 0b0110011, 2, 0x00), "sltu": ("R", 0b0110011, 3, 0x00), "xor": ("R", 0b0110011, 4, 0x00),
    "srl":  ("R", 0b0110011, 5, 0x00), "sra": ("R", 0b0110011, 5, 0x20), "or":  ("R", 0b0110011, 6, 0x00),
    "and":  ("R", 0b0110011, 7, 0x00),
    "fence": ("RAW", 0x0000000F, 0, 0), "ecall": ("RAW", 0x00000073, 0, 0), "ebreak": ("RAW", 0x00100073, 0, 0),
}


class AsmError(Exception):
    pass


def reg(tok):
    tok = tok.strip().lower()
    if tok not in REGS:
        raise AsmError(f"bad register '{tok}'")
    return REGS[tok]


def num(tok):
    try:
        return int(tok.strip(), 0)
    except ValueError:
        raise AsmError(f"bad number '{tok}'")


def check_range(val, bits, signed=True, what="immediate"):
    lo, hi = (-(1 << (bits - 1)), (1 << (bits - 1)) - 1) if signed else (0, (1 << bits) - 1)
    if not lo <= val <= hi:
        raise AsmError(f"{what} {val} out of range [{lo}, {hi}]")


def split_hi_lo(value):
    """Split a 32-bit constant so that (hi << 12) + sext(lo) == value (lui + addi)."""
    value &= 0xFFFFFFFF
    lo = value & 0xFFF
    if lo >= 0x800:
        lo -= 0x1000
    hi = ((value - lo) >> 12) & 0xFFFFF
    return hi, lo


def expand(mn, args):
    """Turn a pseudo-instruction into a list of (mnemonic, args) real instructions."""
    if mn == "nop":  return [("addi", ["x0", "x0", "0"])]
    if mn == "mv":   return [("addi", [args[0], args[1], "0"])]
    if mn == "not":  return [("xori", [args[0], args[1], "-1"])]
    if mn == "neg":  return [("sub",  [args[0], "x0", args[1]])]
    if mn == "j":    return [("jal",  ["x0", args[0]])]
    if mn == "jr":   return [("jalr", ["x0", "0(" + args[0] + ")"])]
    if mn == "ret":  return [("jalr", ["x0", "0(ra)"])]
    if mn == "beqz": return [("beq",  [args[0], "x0", args[1]])]
    if mn == "bnez": return [("bne",  [args[0], "x0", args[1]])]
    if mn == "bgt":  return [("blt",  [args[1], args[0], args[2]])]
    if mn == "ble":  return [("bge",  [args[1], args[0], args[2]])]
    if mn == "bgtu": return [("bltu", [args[1], args[0], args[2]])]
    if mn == "bleu": return [("bgeu", [args[1], args[0], args[2]])]
    if mn == "li":
        val = num(args[1])
        if not -(1 << 31) <= val <= 0xFFFFFFFF:
            raise AsmError(f"li constant {val} does not fit in 32 bits")
        if -2048 <= val <= 2047:
            return [("addi", [args[0], "x0", str(val)])]
        hi, lo = split_hi_lo(val)
        out = [("lui", [args[0], hex(hi)])]
        if lo:
            out.append(("addi", [args[0], args[0], str(lo)]))
        return out
    if mn == "jal" and len(args) == 1:      # "jal label" means "jal ra, label"
        return [("jal", ["ra", args[0]])]
    return [(mn, args)]


def mem_operand(tok):
    m = re.fullmatch(r"\s*(-?\w*)\s*\(\s*(\w+)\s*\)\s*", tok)
    if not m:
        raise AsmError(f"expected offset(reg), got '{tok}'")
    return num(m.group(1) or "0"), reg(m.group(2))


def target(tok, labels, pc):
    tok = tok.strip()
    if tok in labels:
        return labels[tok] - pc
    return num(tok)          # numeric operand = byte offset from this instruction


def encode(mn, args, labels, pc):
    if mn not in OPS:
        raise AsmError(f"unknown instruction '{mn}'")
    fmt, opc, f3, f7 = OPS[mn]

    def need(n):
        if len(args) != n:
            raise AsmError(f"{mn} expects {n} operands, got {len(args)}")

    if fmt == "RAW":
        need(0); return opc
    if fmt == "R":
        need(3); rd, rs1, rs2 = map(reg, args)
        return (f7 << 25) | (rs2 << 20) | (rs1 << 15) | (f3 << 12) | (rd << 7) | opc
    if fmt == "I":
        if mn == "jalr" and len(args) == 2:            # jalr rd, off(rs1)
            imm, rs1 = mem_operand(args[1]); rd = reg(args[0])
        elif mn == "jalr" and len(args) == 1:          # jalr rs1
            rd, rs1, imm = 1, reg(args[0]), 0
        else:
            need(3); rd, rs1, imm = reg(args[0]), reg(args[1]), num(args[2])
        check_range(imm, 12)
        return ((imm & 0xFFF) << 20) | (rs1 << 15) | (f3 << 12) | (rd << 7) | opc
    if fmt == "SH":
        need(3); rd, rs1, sh = reg(args[0]), reg(args[1]), num(args[2])
        check_range(sh, 5, signed=False, what="shift amount")
        return (f7 << 25) | (sh << 20) | (rs1 << 15) | (f3 << 12) | (rd << 7) | opc
    if fmt == "L":
        need(2); rd = reg(args[0]); imm, rs1 = mem_operand(args[1])
        check_range(imm, 12)
        return ((imm & 0xFFF) << 20) | (rs1 << 15) | (f3 << 12) | (rd << 7) | opc
    if fmt == "S":
        need(2); rs2 = reg(args[0]); imm, rs1 = mem_operand(args[1])
        check_range(imm, 12)
        imm &= 0xFFF
        return ((imm >> 5) << 25) | (rs2 << 20) | (rs1 << 15) | (f3 << 12) | ((imm & 0x1F) << 7) | opc
    if fmt == "B":
        need(3); rs1, rs2 = reg(args[0]), reg(args[1]); off = target(args[2], labels, pc)
        check_range(off, 13, what="branch offset")
        if off & 1:
            raise AsmError("branch offset must be even")
        o = off & 0x1FFF
        return (((o >> 12) & 1) << 31) | (((o >> 5) & 0x3F) << 25) | (rs2 << 20) | (rs1 << 15) | \
               (f3 << 12) | (((o >> 1) & 0xF) << 8) | (((o >> 11) & 1) << 7) | opc
    if fmt == "U":
        need(2); rd, imm = reg(args[0]), num(args[1])
        if imm < 0:
            check_range(imm, 20)
        else:
            check_range(imm, 20, signed=False, what="upper immediate")
        return ((imm & 0xFFFFF) << 12) | (rd << 7) | opc
    if fmt == "J":
        need(2); rd = reg(args[0]); off = target(args[1], labels, pc)
        check_range(off, 21, what="jump offset")
        if off & 1:
            raise AsmError("jump offset must be even")
        o = off & 0x1FFFFF
        return (((o >> 20) & 1) << 31) | (((o >> 1) & 0x3FF) << 21) | (((o >> 11) & 1) << 20) | \
               (((o >> 12) & 0xFF) << 12) | (rd << 7) | opc
    raise AsmError(f"unhandled format {fmt}")


def sext(val, bits):
    return val - (1 << bits) if val & (1 << (bits - 1)) else val


def fields(word):
    """Format-aware field breakdown for the listing (shows the decoded immediate)."""
    opc = word & 0x7F
    rd, f3, rs1, rs2, f7 = (word >> 7) & 31, (word >> 12) & 7, (word >> 15) & 31, (word >> 20) & 31, word >> 25
    if opc == 0b0110011:
        return f"R  f7={f7:07b} rs2={rs2:<2} rs1={rs1:<2} f3={f3:03b} rd={rd:<2}"
    if opc in (0b0010011, 0b0000011, 0b1100111):
        return f"I  imm={sext(word >> 20, 12):<6} rs1={rs1:<2} f3={f3:03b} rd={rd:<2}"
    if opc == 0b0100011:
        return f"S  imm={sext((f7 << 5) | rd, 12):<6} rs2={rs2:<2} rs1={rs1:<2} f3={f3:03b}"
    if opc == 0b1100011:
        imm = ((word >> 31) << 12) | (((word >> 7) & 1) << 11) | (((word >> 25) & 0x3F) << 5) | (((word >> 8) & 0xF) << 1)
        return f"B  imm={sext(imm, 13):<6} rs2={rs2:<2} rs1={rs1:<2} f3={f3:03b}"
    if opc in (0b0110111, 0b0010111):
        return f"U  imm=0x{word >> 12:05x} rd={rd:<2}"
    if opc == 0b1101111:
        imm = ((word >> 31) << 20) | (((word >> 12) & 0xFF) << 12) | (((word >> 20) & 1) << 11) | (((word >> 21) & 0x3FF) << 1)
        return f"J  imm={sext(imm, 21):<6} rd={rd:<2}"
    return f"-  op={opc:07b}"


def assemble(text):
    """Return list of (addr, word, source_line)."""
    # pass 1: strip comments, collect labels, expand pseudos to know addresses
    items, labels, pc = [], {}, 0
    for lineno, raw in enumerate(text.splitlines(), 1):
        line = re.split(r"#|//", raw, maxsplit=1)[0].strip()
        while True:                                   # allow "label: instr"
            m = re.match(r"^([A-Za-z_]\w*)\s*:\s*(.*)$", line)
            if not m:
                break
            if m.group(1) in labels:
                raise AsmError(f"line {lineno}: duplicate label '{m.group(1)}'")
            labels[m.group(1)] = pc
            line = m.group(2)
        if not line:
            continue
        parts = line.split(None, 1)
        mn = parts[0].lower()
        args = [a.strip() for a in parts[1].split(",")] if len(parts) > 1 else []
        try:
            for real in expand(mn, args):
                items.append((pc, real, lineno, raw.strip()))
                pc += 4
        except AsmError as e:
            raise AsmError(f"line {lineno}: {e}")
    # pass 2: encode with all labels known
    out = []
    for pc, (mn, args), lineno, src in items:
        try:
            out.append((pc, encode(mn, args, labels, pc), f"{mn} {', '.join(args)}", src))
        except AsmError as e:
            raise AsmError(f"line {lineno}: {e}  [{src}]")
    if len(out) > 256:
        raise AsmError(f"program has {len(out)} words; instruction memory holds 256")
    return out


def expectations(text):
    """Collect '#@ x5 0x1234' and '#@ mem 0x100 0x1234' annotations -> lines for the .exp file."""
    out = []
    for lineno, raw in enumerate(text.splitlines(), 1):
        m = re.search(r"#@\s*(.*)$", raw)
        if not m:
            continue
        tok = m.group(1).split()
        try:
            # anything after the value is a free-form comment
            if len(tok) >= 2 and tok[0].lower() in REGS:
                out.append(f"reg {reg(tok[0])} {num(tok[1]) & 0xFFFFFFFF:08x}")
            elif len(tok) >= 3 and tok[0] == "mem":
                addr = num(tok[1])
                if addr & 3 or not 0 <= addr < 1024:
                    raise AsmError(f"mem address {tok[1]} must be word-aligned and < 0x400")
                out.append(f"mem {addr:03x} {num(tok[2]) & 0xFFFFFFFF:08x}")
            else:
                raise AsmError(f"bad annotation '{m.group(1)}'")
        except AsmError as e:
            raise AsmError(f"line {lineno}: {e}")
    return out


def selftest():
    known = {   # encodings cross-checked against the RISC-V spec / GNU as output
        "addi x1, x0, 5": 0x00500093, "beq x0, x0, 0": 0x00000063, "lui x1, 0xABCDE": 0xABCDE0B7,
        "jal x0, -4": 0xFFDFF06F, "sw x2, -4(x1)": 0xFE20AE23, "beq x0, x0, -8": 0xFE000CE3,
        "add x3, x1, x2": 0x002081B3, "sub x3, x1, x2": 0x402081B3, "srai x1, x1, 31": 0x41F0D093,
        "lw x5, 8(x2)": 0x00812283, "ret": 0x00008067, "ecall": 0x00000073, "jal x1, 2048": 0x001000EF,
        "addi x1, x0, -1": 0xFFF00093, "lbu a0, 0(sp)": 0x00014503, "bne a0, a1, 16": 0x00B51863,
        "auipc t0, 0": 0x00000297, "sltiu t1, t2, -1": 0xFFF3B313,
    }
    bad = 0
    for src, want in known.items():
        got = assemble(src)[0][1]
        if got != want:
            print(f"SELFTEST FAIL: {src:24s} got {got:08x} want {want:08x}")
            bad += 1
    hi, lo = split_hi_lo(0x12345FFF)
    if (hi << 12) + lo != 0x12345FFF:
        print("SELFTEST FAIL: split_hi_lo"); bad += 1
    print("ASM SELFTEST PASS" if bad == 0 else f"ASM SELFTEST FAIL ({bad})")
    return bad


def main():
    if len(sys.argv) == 2 and sys.argv[1] == "--selftest":
        sys.exit(1 if selftest() else 0)
    if len(sys.argv) != 2 or not sys.argv[1].endswith(".s"):
        print(__doc__); sys.exit(2)
    src = sys.argv[1]
    try:
        text = open(src).read()
        prog = assemble(text)
        exp = expectations(text)
    except AsmError as e:
        print(f"{src}: error: {e}"); sys.exit(1)
    base = src[:-2]
    with open(base + ".hex", "w") as f:
        f.writelines(f"{w:08x}\n" for _, w, _, _ in prog)
    with open(base + ".lst", "w") as f:
        f.write(f"{'addr':>6}  {'word':8}  {'fields':44}  instruction\n")
        for pc, w, ins, _ in prog:
            f.write(f"{pc:06x}  {w:08x}  {fields(w):44}  {ins}\n")
    if exp:
        with open(base + ".exp", "w") as f:
            f.writelines(line + "\n" for line in exp)
    print(f"{src}: {len(prog)} words, {len(exp)} expectations -> {base}.hex/.lst" + ("/.exp" if exp else ""))


if __name__ == "__main__":
    main()
