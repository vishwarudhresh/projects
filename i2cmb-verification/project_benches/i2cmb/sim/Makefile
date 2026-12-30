export ECE745_PROJECT_HOME ?= $(PWD)/../../..

include $(ECE745_PROJECT_HOME)/verification_ip/ncsu_pkg/Makefile
include $(ECE745_PROJECT_HOME)/verification_ip/interface_packages/wb_pkg/Makefile
include $(ECE745_PROJECT_HOME)/verification_ip/interface_packages/i2c_pkg/Makefile
include $(ECE745_PROJECT_HOME)/verification_ip/environment_packages/i2cmb_env_pkg/Makefile

TESTPLAN_XML  = i2cmb_test_plan.xml
TESTPLAN_UCDB = i2cmb_test_plan.ucdb
SIM_UCDB      = test_top.ucdb
MERGED_UCDB   = sim_and_testplan_merged.ucdb

clean:
	rm -rf work *.wlf transcript qrun.out

comp_I2C_MB:
	vcom -cover bces ../rtl/iicmb_int_pkg.vhd
	vcom -cover bces ../rtl/iicmb_pkg.vhd
	vcom -cover bces ../rtl/mbyte.vhd
	vcom -cover bces ../rtl/mbit.vhd
	vcom -cover bces ../rtl/bus_state.vhd
	vcom -cover bces ../rtl/filter.vhd
	vcom -cover bces ../rtl/conditioner.vhd
	vcom -cover bces ../rtl/conditioner_mux.vhd
	vcom -cover bces ../rtl/iicmb_m.vhd
	vcom -cover bces ../rtl/regblock.vhd
	vcom -cover bces ../rtl/wishbone.vhd
	vcom -cover bces ../rtl/iicmb_m_wb.vhd

comp_bench: comp_ncsu_pkg comp_wb_pkg comp_i2c_pkg comp_i2cmb_env_pkg
	vlog ../testbench/top.sv

optimize:
	vopt +acc top -o optimized_debug_top_tb

compile: comp_I2C_MB comp_bench optimize

simulate:
	vsim -i -classdebug -msgmode both -do "set NoQuitOnFinish 1; do wave.do" optimized_debug_top_tb

debug_3step: clean compile simulate

debug:
	qrun -64 -gui -visualizer -onfinish stop -classdebug -uvmcontrol=all -msgmode both -permit_unmatched_virtual_intf -l run.log -f lab1_filelist.f -sv_seed 123456 -msglimit error -msglimitcount 20 -do "set IterationLimit 140000; set NoQuitOnFinish 1; coverage attribute -name TESTNAME -value test_top; coverage save -onexit $(SIM_UCDB); do wave.do" -debug,livesim -qwavedb=+signal+memory=1024+report+parameter+class+assertion+uvm_schematic+msg+classmemory=1024+statictaskfunc -top top -covermultiuserenv -designfile design.bin

# run_p3: run one test and open merged coverage
run_p3:
	qrun -64 -classdebug -uvmcontrol=all -msgmode both -permit_unmatched_virtual_intf -l run.log -f lab1_filelist.f -sv_seed 123456 -msglimit error -msglimitcount 20 -cover bces -do "set IterationLimit 140000; coverage attribute -name TESTNAME -value test_top; coverage save -onexit $(SIM_UCDB); run -all; quit -f" -top top -covermultiuserenv -designfile design.bin
	xml2ucdb -format Excel $(TESTPLAN_XML) $(TESTPLAN_UCDB)
	vcover merge -stats=none -strip 0 -totals $(MERGED_UCDB) $(SIM_UCDB) $(TESTPLAN_UCDB)
	vsim -viewcov $(MERGED_UCDB)

# run_test: called by regress.sh for each testlist entry
# Usage: make run_test TNAME=<name> TSEED=<seed> TUCDB=<output.ucdb>
run_test:
	qrun -64 -classdebug -uvmcontrol=all -msgmode both -permit_unmatched_virtual_intf -l run_$(TNAME).log -f lab1_filelist.f -sv_seed $(TSEED) -msglimit error -msglimitcount 20 -cover bces -do "set IterationLimit 140000; coverage attribute -name TESTNAME -value $(TNAME); coverage save -onexit $(TUCDB); run -all; quit -f" -top top -covermultiuserenv -designfile design.bin
