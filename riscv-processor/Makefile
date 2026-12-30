# RV32I cores (single-cycle and 5-stage pipelined): build and verification targets.
#
#   CORE picks the design for `directed` and `random`: riscv_core or riscv_core_pipe.
#   OUT is the build directory. Runs with different OUT values can go in parallel.
#
#   Questa (Grendel):  module load questa   then   make regress
#   Icarus fallback:   make icarus_<unit>  /  make icarus_directed   (plain-module tests only;
#                      the class-based environment needs Questa)
#
# Run `make help` for the target list.

SHELL := /bin/bash
CORE  ?= riscv_core
OUT   ?= sim/$(CORE)
WORK  := $(OUT)/work
JOBS  ?= 6
RTL   ?= $(wildcard src/*.v)
# the limit stops a simulator that hangs (seen on the network drive); no log then means FAIL
SIM_TIMEOUT ?= 1800
VSIM  := timeout -k 5 $(SIM_TIMEOUT) vsim
VLOG  := vlog -sv -quiet -suppress 220 -work $(WORK)

UNITS := alu data_mem instr_mem reg_file pc control branch_unit imm_gen forward_unit hazard_unit
TESTS := t_alu t_ldst t_branch t_jump t_fib t_fact t_sum t_bubble t_hazard

SEED       ?= 1
NUM_RANDOM ?= 500
ENV_SRC    := test/env/riscv_if.sv test/env/riscv_env_pkg.sv test/random_tb.sv
# pipeline assertions and coverage, bound to the pipelined core only
CHECKS     := $(if $(filter riscv_core_pipe,$(CORE)),+define+PIPE_CHECKS test/pipe_checks.sv)

# $(call vsim,<top>,<logname>,<extra args>): batch run, print result lines, fail on FAIL/Error
define vsim
	@rm -f $(OUT)/$(2).log; $(VSIM) -c -suppress 220 -work $(WORK) $(3) $(1) -do "run -all; quit -f" -l $(OUT)/$(2).log > /dev/null
	@grep -E "PASS|FAIL|\*\* (Error|Warning)" $(OUT)/$(2).log || true
	@grep -q PASS $(OUT)/$(2).log && ! grep -qE "FAIL|\*\* Error|\*\* Fatal" $(OUT)/$(2).log
endef

.PHONY: help compile lint asm asm_selftest units smoke directed env random regress clean \
        icarus_directed $(UNITS)

help:
	@echo "Questa targets (module load questa first):"
	@echo "  compile        compile all RTL"
	@echo "  lint           compile RTL with vlog -lint"
	@echo "  units          all per-module testbenches ($(UNITS))"
	@echo "  <unit>         one module testbench, e.g. make control"
	@echo "  smoke          core smoke test"
	@echo "  directed       9 directed programs through test/core_tb.sv (CORE=$(CORE))"
	@echo "  random         class-based env: directed + NUM_RANDOM random programs (SEED=$(SEED), NUM_RANDOM=$(NUM_RANDOM))"
	@echo "  regress        everything, both cores, $(JOBS) parts at a time (JOBS=n)"
	@echo "  mutate         inject bugs into the pipelined core and check they are caught"
	@echo "  CORE=riscv_core_pipe selects the pipelined core for directed and random"
	@echo "Python only:"
	@echo "  asm            assemble tests/*.s into .hex/.lst/.exp"
	@echo "  asm_selftest   check the assembler against known encodings"
	@echo "Icarus (iverilog -g2012), not verified on Grendel:"
	@echo "  icarus_<unit>  e.g. make icarus_alu"
	@echo "  icarus_directed"
	@echo "  clean"

# ---------------- assembler ----------------
asm: $(TESTS:%=tests/%.hex) tests/unit/smoke.hex

tests/%.hex: tests/%.s scripts/asm.py
	@python3 scripts/asm.py $<

asm_selftest:
	@python3 scripts/asm.py --selftest

# ---------------- Questa ----------------
$(WORK):
	@mkdir -p $(OUT) && vlib $(WORK) > /dev/null

compile: | $(WORK)
	$(VLOG) $(RTL)

lint: | $(WORK)
	@set -o pipefail; $(VLOG) -lint $(RTL) 2>&1 | tee $(OUT)/lint.log
	@! grep -qE "\*\* (Warning|Error)" $(OUT)/lint.log && echo "LINT CLEAN"

# all testbenches: compile once, simulate four at a time. Every one must print PASS.
units: | $(WORK)
	@$(VLOG) $(RTL) $(UNITS:%=test/%_tb.sv)
	@rm -f $(UNITS:%=$(OUT)/%.log)
	@echo $(UNITS) | tr ' ' '\n' | xargs -P4 -I{} sh -c '$(VSIM) -c -suppress 220 -work $(WORK) {}_tb \
	    +PROGRAM=tests/unit/imem_tb.hex -do "run -all; quit -f" -l $(OUT)/{}.log > /dev/null'
	@for u in $(UNITS); do echo "$$u: $$(grep -E 'PASS|FAIL|\*\* (Error|Fatal)' $(OUT)/$$u.log | sed 's/^# //' | paste -sd ';')"; done
	@for u in $(UNITS); do grep -q PASS $(OUT)/$$u.log && ! grep -qE "FAIL|\*\* (Error|Fatal)" $(OUT)/$$u.log || { echo "UNITS FAILED: $$u"; exit 1; }; done


alu data_mem reg_file pc control branch_unit imm_gen forward_unit hazard_unit: | $(WORK)
	@$(VLOG) $(RTL) test/$@_tb.sv
	$(call vsim,$@_tb,$@)

instr_mem: | $(WORK)
	@$(VLOG) $(RTL) test/$@_tb.sv
	$(call vsim,$@_tb,$@,+PROGRAM=tests/unit/imem_tb.hex)

smoke: tests/unit/smoke.hex | $(WORK)
	@$(VLOG) $(RTL) test/core_smoke_tb.sv
	$(call vsim,core_smoke_tb,smoke,+PROGRAM=tests/unit/smoke.hex)

# one simulation per program, four at a time, then a summary in list order
directed: asm | $(WORK)
	@$(VLOG) +define+CORE=$(CORE) $(RTL) $(CHECKS) test/core_tb.sv
	@vopt -quiet -suppress 220 -work $(WORK) core_tb -o core_tb_opt
	@rm -f $(TESTS:%=$(OUT)/%.log)
	@echo $(TESTS) | tr ' ' '\n' | xargs -P4 -I{} sh -c '$(VSIM) -c -suppress 220 -work $(WORK) core_tb_opt \
	    +PROGRAM=tests/{}.hex +EXPECT=tests/{}.exp +NAME={} -do "run -all; quit -f" -l $(OUT)/{}.log > /dev/null'
	@pass=0; fail=0; \
	for t in $(TESTS); do \
	  grep -E "^# (RESULT|  (MISMATCH|TIMEOUT|ERROR)|\*\* (Error|Fatal))" $(OUT)/$$t.log | sed 's/^# //'; \
	  if grep -q "^# RESULT: PASS" $(OUT)/$$t.log && ! grep -qE "\*\* (Error|Fatal)" $(OUT)/$$t.log; \
	  then pass=$$((pass+1)); else fail=$$((fail+1)); fi; \
	done; \
	echo "DIRECTED SUMMARY ($(CORE)): $$pass passed, $$fail failed"; \
	[ $$fail -eq 0 ]

env: asm | $(WORK)
	@$(VLOG) +define+CORE=$(CORE) +incdir+test/env $(RTL) $(CHECKS) $(ENV_SRC)

# +PROGRAM only stops instr_mem's $readmemh from warning; the driver overwrites memory anyway
random: env
	@rm -f $(OUT)/random.log $(OUT)/coverage_bins.txt
	@$(VSIM) -c -suppress 220 -work $(WORK) -onfinish stop random_tb $(PLUSARGS) +SEED=$(SEED) +NUM_RANDOM=$(NUM_RANDOM) \
	      +PROGRAM=tests/t_alu.hex -l $(OUT)/random.log \
	      -do "run -all; coverage report -cvg -details -file $(OUT)/coverage_bins.txt; quit -f" > /dev/null
	@echo "[$(CORE)]"
	@sed -n '/\[ENV\]/p;/\[DRIVER\]/p;/\[SB\]/p;/\*\* Error/p;/\*\* Fatal/p;/SCOREBOARD ===/,/^# =*$$/p;/COVERAGE ===/,/^# =*$$/p;/PIPELINE ===/,/^# =*$$/p' $(OUT)/random.log | sed 's/^# //'
	@echo "bin-level coverage report: $(OUT)/coverage_bins.txt"
	@grep -q "SCOREBOARD CLEAN" $(OUT)/random.log
	@! grep -qE "\*\* (Error|Fatal)" $(OUT)/random.log

# Parts of the regression that don't depend on each other. Each has its own OUT.
REG_PARTS := reg_units reg_dir_single reg_dir_pipe reg_rand_single reg_rand_pipe
.PHONY: $(REG_PARTS) mutate
reg_units:       ; @$(MAKE) --no-print-directory -j1 OUT=sim/units lint units smoke
reg_dir_single:  ; @$(MAKE) --no-print-directory CORE=riscv_core      OUT=sim/dir_single  directed
reg_dir_pipe:    ; @$(MAKE) --no-print-directory CORE=riscv_core_pipe OUT=sim/dir_pipe    directed
reg_rand_single: ; @$(MAKE) --no-print-directory CORE=riscv_core      OUT=sim/rand_single random
reg_rand_pipe:   ; @$(MAKE) --no-print-directory CORE=riscv_core_pipe OUT=sim/rand_pipe   random

regress: asm_selftest asm
	@$(MAKE) --no-print-directory -j$(JOBS) --output-sync=target $(REG_PARTS)
	@echo "REGRESSION PASSED"

# inject bugs into a copy of the pipelined RTL and check that the tests notice
mutate: asm
	@python3 scripts/mutate.py

# ---------------- Icarus fallback (plain modules only) ----------------
icarus_%:
	@mkdir -p sim
	iverilog -g2012 -o sim/$*_sim $(RTL) test/$*_tb.sv && vvp sim/$*_sim +PROGRAM=tests/unit/imem_tb.hex

icarus_directed: asm
	@mkdir -p sim
	iverilog -g2012 -DCORE=$(CORE) -o sim/core_tb_sim $(RTL) test/core_tb.sv
	@for t in $(TESTS); do vvp sim/core_tb_sim +PROGRAM=tests/$$t.hex +EXPECT=tests/$$t.exp +NAME=$$t | grep -E "RESULT|  [A-Z]"; done

clean:
	rm -rf sim/* transcript
