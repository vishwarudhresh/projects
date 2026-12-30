.RECIPEPREFIX = >
# Project 2 - Decode environment (decode_in_pkg + decode_out_pkg + decode_env_pkg)
# Run with: make p2_debug        (GUI, waveforms + transaction viewing)
#      or : make p2_batch        (headless)
#
# Setup (once per login): module load questa
# A local questa.ini is created automatically (vmap -c) so qrun never
# tries to write the read-only ini in the Questa install.

VIP_IN_DIR   = ../../../verification_ip/interface_packages/decode_in_pkg
VIP_OUT_DIR  = ../../../verification_ip/interface_packages/decode_out_pkg
ENV_DIR      = ../../../verification_ip/environment_packages/decode_env_pkg
LC3_PRED_DIR = $(ENV_DIR)/lc3_prediction_pkg
TEST_DIR     = ../tb/tests/decode_test_pkg
TB_DIR       = ../tb/testbench
RTL_DIR      = ../rtl

QRUN_OPTS = -uvm -sv -access=rw+/. -ini questa.ini

# Compile order: RTL -> interface packages -> interfaces/BFMs ->
# lc3_prediction_pkg -> decode_env_pkg -> test package -> tops
SOURCES = +incdir+$(RTL_DIR) \
          +incdir+$(VIP_IN_DIR) \
          +incdir+$(VIP_OUT_DIR) \
          +incdir+$(LC3_PRED_DIR) \
          +incdir+$(ENV_DIR) \
          +incdir+$(TEST_DIR) \
          $(RTL_DIR)/Decode_Pipelined.v \
          $(VIP_IN_DIR)/decode_in_pkg.sv \
          $(VIP_IN_DIR)/src/decode_in_if.sv \
          $(VIP_IN_DIR)/src/decode_in_driver_bfm.sv \
          $(VIP_IN_DIR)/src/decode_in_monitor_bfm.sv \
          $(VIP_OUT_DIR)/decode_out_pkg.sv \
          $(VIP_OUT_DIR)/src/decode_out_if.sv \
          $(VIP_OUT_DIR)/src/decode_out_monitor_bfm.sv \
          $(LC3_PRED_DIR)/lc3_prediction_pkg.sv \
          $(ENV_DIR)/decode_env_pkg.sv \
          $(TEST_DIR)/decode_test_pkg.sv \
          $(TB_DIR)/hdl_top.sv \
          $(TB_DIR)/hvl_top.sv

# Local, writable copy of the default Questa ini.
questa.ini:
>vmap -c

p2_debug: questa.ini
>qrun -64 -gui -uvm -coverage -onfinish stop -classdebug -uvmcontrol=all -msgmode both -ini questa.ini -voptargs=+acc -l run.log $(SOURCES) -do "set NoQuitOnFinish 1; run 0; do wave.do; run -a;" +UVM_VERBOSITY=UVM_MEDIUM -top hdl_top -top hvl_top

p2_batch: questa.ini
>qrun -64 $(QRUN_OPTS) -l run.log $(SOURCES) -top hdl_top -top hvl_top -do "run -all; quit -f" +UVM_VERBOSITY=UVM_MEDIUM

p2_view:
>vsim -view vsim.wlf -do "do wave.do"

clean:
>rm -rf qrun.out work *.log *.wlf transcript *.ucdb *.vstf design.bin qwave.db .qrun* questa.ini
