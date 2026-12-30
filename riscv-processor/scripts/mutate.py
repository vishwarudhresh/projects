#!/usr/bin/env python3
"""Mutation test for the pipelined core: does the testbench notice real bugs?

Each mutant is a copy of src/ with one line broken, in sim/mut/<name>/src
(set MUT_OUT to a local disk to run faster). It runs
the directed programs and 100 random programs (no directed ones), both with the
pipeline assertions on. src/ itself is never touched.
Usage: python3 scripts/mutate.py [name ...]        (needs vsim on PATH)
"""
import os, re, shutil, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

CORE, FWD, HAZ = "riscv_core_pipe.v", "forward_unit.v", "hazard_unit.v"
A_IF = "if      (reg_write_m && rd_m != 5'd0 && rd_m == rs1_e) fwd_a"
MUTANTS = {   # name: (file, old, new, description)
    "none":           (CORE, "", "", "control run: unmodified RTL"),
    "no_fwd_mem":     (FWD, A_IF, A_IF.replace("reg_write_m", "1'b0"), "no EX/MEM forwarding to rs1"),
    "no_fwd_wb":      (FWD, "rd_w == rs2_e) fwd_b = 2'b01", "rd_w == rs2_e) fwd_b = 2'b00", "no WB forwarding to rs2"),
    "fwd_priority":   (FWD, A_IF, A_IF.replace("if      (", "if (!(reg_write_w && rd_w == rs1_e) && "),
                       "older result (WB) wins over newer (EX/MEM)"),
    "fwd_x0":         (FWD, A_IF, A_IF.replace("rd_m != 5'd0", "1'b1"), "forwards writes to x0"),
    "no_id_bypass":   (CORE, "byp_b_d ? result_wb : rf_rs2", "rf_rs2", "no WB->ID bypass on rs2"),
    "no_load_stall":  (HAZ, "wire load_use = mem_read_e", "wire load_use = 1'b0 && mem_read_e", "no load-use stall"),
    "stall_rs1_only": (HAZ, "|| (uses_rs2_d && rs2_d == rd_e)", "", "load-use check ignores rs2"),
    "stall_ifid":     (HAZ, "assign stall_d = load_use", "assign stall_d = 1'b0", "stall holds the PC but not IF/ID"),
    "no_flush_d":     (HAZ, "assign flush_d = redirect_e", "assign flush_d = 1'b0", "taken branch leaves IF/ID alive"),
    "no_flush_e":     (HAZ, "redirect_e | load_use", "load_use", "taken branch leaves ID/EX alive"),
    "store_raw":      (CORE, "store_data_m <= rs2_fwd_e", "store_data_m <= rs2_data_e", "store data not forwarded"),
    "branch_raw":     (CORE, ".rs1(rs1_fwd_e), .rs2(rs2_fwd_e), .funct3", ".rs1(rs1_data_e), .rs2(rs2_fwd_e), .funct3",
                       "branch compares the unforwarded rs1"),
    "link_value":     (CORE, "jump_e ? (pc_e + 32'd4)", "jump_e ? (pc_f + 32'd4)", "link value from the fetch PC"),
    "false_stall":    (CORE, "(alu_src_d && !alu_a_src_d && !is_lui_d)", "alu_src_d", "LUI/AUIPC stall on stray rs1 bits (slow, not wrong)"),
    # the ones below once got past every test; an independent review found them
    "store_base":     (CORE, "uses_rs2_d || (alu_src_d &&", "is_rtype_d || branch_d || (alu_src_d && !mem_write_d &&",
                       "no stall when a store's base was just loaded"),
    "reset_store":    (CORE, "mem_write_m & ~reset", "mem_write_m", "a store in MEM still writes during reset"),
    "reset_exmem":    (CORE, "        reg_write_m <= 1'b0;", "        reg_write_m <= reg_write_e;", "reset does not clear EX/MEM reg_write"),
    "stall_2bit":     (HAZ, "rs1_d == rd_e", "rs1_d[1:0] == rd_e[1:0]", "load-use compares 2 of 5 bits (slow, not wrong)"),
    "stall_itype":    (CORE, "wire uses_rs2_d  = is_rtype_d", "wire uses_rs2_d  = reg_write_d", "I-type stalls on stray rs2 bits (slow, not wrong)"),
    "dbg_rd":         (CORE, "assign dbg_rd        = rd_w", "assign dbg_rd        = 5'd0", "observation port reports the wrong rd"),
    "hang":           (CORE, "assign dbg_valid     = valid_w & ~reset;",
                       "integer hc = 0; always @(posedge clk) hc <= hc + 1; assign dbg_valid = valid_w & ~reset & (hc < 15000);",
                       "core stops retiring late in the run"),
}

def run(name):
    r = run_once(name)
    return run_once(name) if not r[2] else r      # retry when the simulator itself failed

def run_once(name):
    file, old, new, _ = MUTANTS[name]
    out = Path(os.environ.get("MUT_OUT", "sim/mut")) / name
    shutil.rmtree(out, ignore_errors=True)
    shutil.copytree("src", out / "src")
    f = out / "src" / file
    text = f.read_text()
    if old and text.count(old) != 1:
        return name, f"BAD MUTANT: pattern found {text.count(old)} times", "", "", False
    if old:
        f.write_text(text.replace(old, new))
    rtl = " ".join(sorted(str(p) for p in (out / "src").glob("*.v")))
    r = subprocess.run(["make", "--no-print-directory", "-k", "directed", "random", "CORE=riscv_core_pipe", f"OUT={out}",
                        f"RTL={rtl}", "NUM_RANDOM=100", "SIM_TIMEOUT=120", "PLUSARGS=+NO_DIRECTED"], capture_output=True, text=True)
    failed = re.findall(r"RESULT: FAIL (\S+)", r.stdout)
    ran = len(re.findall(r"RESULT: (?:PASS|FAIL)", r.stdout))
    late = "MISSING:" in r.stdout or re.search(r"[1-9]\d* driver timeouts", r.stdout)
    m = re.search(r"programs:\s+(\d+) passed, (\d+) failed", r.stdout)
    if ran != 9 or not m:      # a simulation that never ran must not count as a catch
        return name, "DID NOT RUN: " + (r.stdout + r.stderr)[-300:], "", "", False
    logs = "".join(p.read_text(errors="replace") for p in out.glob("*.log"))
    svas = sorted(set(re.findall(r"u_checks\.(a_\w+)", logs)))
    caught = bool(failed or int(m[2]) or svas or late)
    return name, f"{len(failed)}/{ran}", f"{m[2]}/{int(m[1]) + int(m[2])}", ",".join(svas) or "-", caught

names = sys.argv[1:] or list(MUTANTS)
print(f"{'mutant':15} {'directed':>8} {'random':>8}  verdict   assertions fired  [bug]")
ok = True
with ThreadPoolExecutor(5) as ex:
    for name, d, r, sva, caught in ex.map(run, names):
        good = caught != (name == "none") and r != ""
        ok &= good
        verdict = ("CAUGHT" if caught else "clean") if good else "*** " + ("MISSED" if r else "ERROR")
        print(f"{name:15} {d:>8} {r:>8}  {verdict:8}  {sva}  [{MUTANTS[name][3]}]", flush=True)
print("MUTATION TEST PASSED" if ok else "MUTATION TEST FAILED")
sys.exit(not ok)
