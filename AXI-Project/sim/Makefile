#------------------------------------------------------------------------------
# Makefile for AXI4-Lite Interconnect UVM Verification Testbench
# Run from the sim/ directory:  cd sim && make <target>
#
# SIMULATOR = VCS    for Synopsys VCS + Verdi
# SIMULATOR = Questa for Siemens/Mentor QuestaSim
#------------------------------------------------------------------------------

SIMULATOR ?= VCS
USE_FSDB  ?= 1

FSDB_PATH ?= /home/cad/eda/SYNOPSYS/verdi_vX-2025.06/verdi/X-2025.06/share/PLI/VCS/LINUX64
HAS_FSDB  := $(wildcard $(FSDB_PATH)/novas.tab)

# Paths relative to sim/
RTL  = ../rtl/axil_default_slave.v ../rtl/axil_interconnect.v
INC  = +incdir+../tb +incdir+../wr_Agent_top +incdir+../rd_Agent_top +incdir+../slave_Agent_top +incdir+../test +incdir+../sva
SVIF = ../rtl/axil_if.sv
SVPK = ../test/axil_test_pkg.sv
SVCK = ../sva/axil_protocol_checker.sv ../sva/axil_route_checker.sv
SVTB = ../tb/top.sv ../sva/axil_bind.sv
ALL_SRC = $(RTL) $(SVIF) $(SVPK) $(SVCK) $(SVTB)

work = work
TEST ?= smoke_test
SEED ?= 1
BUG  ?=
COV  ?= 1
WAVES ?= 0
LOG_DIR ?= logs
COV_DIR ?= simv.vdb

BUG_FLAG   := $(if $(BUG),+define+$(BUG),)
FSDB_FLAGS := $(if $(and $(filter 1,$(USE_FSDB)),$(HAS_FSDB)),+define+VCS_FSDB -kdb -lca -P $(FSDB_PATH)/novas.tab $(FSDB_PATH)/pli.a,)
VPD_FLAGS  := $(if $(filter 1,$(WAVES)),+vcs+vcdpluson,)

# Questa options
VSIMOPT   = -vopt -voptargs=+acc
VSIMCOV   = -coverage -sva

# VCS options
VCS_CM     = -cm line+cond+fsm+tgl+branch+assert
VCS_FLAGS  = -l vcs.log -timescale=1ns/1ps -sverilog -ntb_opts uvm-1.2 -assert enable_diag \
             -debug_access+all -full64 $(VCS_CM) $(FSDB_FLAGS) $(VPD_FLAGS) $(BUG_FLAG)

help:
	@echo "================================================================================================================="
	@echo "! USAGE (run inside sim/):  make <target> [SIMULATOR=VCS|Questa] [BUG=BUG_01..BUG_15]                          !"
	@echo "! clean         => Clean logs, coverage DBs, waveforms, and intermediate compile files.                         !"
	@echo "! sv_cmp        => Compile rtl/, wr/rd/slave agents, tb/, sva/, and test/ in dependency order.                  !"
	@echo "! hello         => M0 sanity check (hello_uvm_test).                                                            !"
	@echo "! run_one       => Clean, compile, and run TEST=<uvm_test_name> (default: smoke_test).                          !"
	@echo "! run_test      => REQ-02..05 : Smoke R/W test             (smoke_test)           -> wave1  / mem_cov1          !"
	@echo "! run_test1     => REQ-02,6,7 : Address sweep test         (addr_sweep_test)      -> wave2  / mem_cov2          !"
	@echo "! run_test2     => REQ-02..11 : Constrained-random mix     (rand_traffic_test)    -> wave3  / mem_cov3          !"
	@echo "! run_test3     => REQ-03,D11 : WSTRB pattern sweep        (strobe_test)          -> wave4  / mem_cov4          !"
	@echo "! run_test4     => REQ-08     : AW/W ordering sweep        (order_test)           -> wave5  / mem_cov5          !"
	@echo "! run_test5     => REQ-09     : Heavy READY/VALID delays   (backpressure_test)    -> wave6  / mem_cov6          !"
	@echo "! run_test6     => REQ-09     : Corner 0/max delays        (corner_delay_test)    -> wave7  / mem_cov7          !"
	@echo "! run_test7     => REQ-11     : Zero-gap back-to-back      (b2b_test)             -> wave8  / mem_cov8          !"
	@echo "! run_test8     => REQ-10     : Concurrent read & write    (concurrent_test)      -> wave9  / mem_cov9          !"
	@echo "! run_test9     => REQ-05,D9  : Slave write SLVERR         (slverr_wr_test)       -> wave10 / mem_cov10         !"
	@echo "! run_test10    => REQ-05,D10 : Slave read SLVERR          (slverr_rd_test)       -> wave11 / mem_cov11         !"
	@echo "! run_test11    => REQ-05..07 : Mixed OKAY/SLVERR/DECERR   (mixed_resp_test)      -> wave12 / mem_cov12         !"
	@echo "! run_test12    => REQ-06,07  : Unmapped DECERR isolation  (decerr_test)          -> wave13 / mem_cov13         !"
	@echo "! run_test13    => REQ-02     : Region edge boundaries     (boundary_test)        -> wave14 / mem_cov14         !"
	@echo "! run_test14    => REQ-01,14  : Mid-flight reset recovery  (reset_midflight_test) -> wave15 / mem_cov15         !"
	@echo "! run_test15    => D12        : Unaligned address behavior (unaligned_test)       -> wave16 / mem_cov16         !"
	@echo "! run_test16    => REQ-03,04  : All PROT encodings (0..7)  (prot_test)            -> wave17 / mem_cov17         !"
	@echo "! run_test17    => REQ-16     : Slow slave latency         (slow_slave_test)      -> wave18 / mem_cov18         !"
	@echo "! run_test18    => EI-C7      : Stuck slave watchdog check (stuck_slave_test)     -> wave19 / mem_cov19         !"
	@echo "! run_test19    => Cat-D      : SVA violation self-test    (violation_selftest)   -> wave20 / mem_cov20         !"
	@echo "! run_test20    => All REQs   : Full random closure run    (full_random_test)     -> wave21 / mem_cov21         !"
	@echo "! regress       => Clean, compile once, run all 21 tests, and merge coverage report.                            !"
	@echo "! bug_sweep     => Run BUG_01..BUG_15 mutation sweep via Python script.                                         !"
	@echo "! report        => Merge coverage databases (mem_cov1..mem_cov21) into HTML/text report.                        !"
	@echo "! cov           => Open merged coverage report (Verdi / Firefox).                                               !"
	@echo "! view_wave1..4 => Open waveform viewer for wave1..wave4.                                                       !"
	@echo "================================================================================================================="

.PHONY: help clean sv_cmp compile run hello run_one regress bug_sweep report cov \
	run_test run_test1 run_test2 run_test3 run_test4 run_test5 run_test6 run_test7 run_test8 run_test9 \
	run_test10 run_test11 run_test12 run_test13 run_test14 run_test15 run_test16 run_test17 run_test18 run_test19 run_test20 \
	view_wave1 view_wave2 view_wave3 view_wave4

clean: clean_$(SIMULATOR)
sv_cmp: sv_cmp_$(SIMULATOR)
compile: sv_cmp_$(SIMULATOR)
run_one: run_one_$(SIMULATOR)
run_test: run_test_$(SIMULATOR)
run_test1: run_test1_$(SIMULATOR)
run_test2: run_test2_$(SIMULATOR)
run_test3: run_test3_$(SIMULATOR)
run_test4: run_test4_$(SIMULATOR)
run_test5: run_test5_$(SIMULATOR)
run_test6: run_test6_$(SIMULATOR)
run_test7: run_test7_$(SIMULATOR)
run_test8: run_test8_$(SIMULATOR)
run_test9: run_test9_$(SIMULATOR)
run_test10: run_test10_$(SIMULATOR)
run_test11: run_test11_$(SIMULATOR)
run_test12: run_test12_$(SIMULATOR)
run_test13: run_test13_$(SIMULATOR)
run_test14: run_test14_$(SIMULATOR)
run_test15: run_test15_$(SIMULATOR)
run_test16: run_test16_$(SIMULATOR)
run_test17: run_test17_$(SIMULATOR)
run_test18: run_test18_$(SIMULATOR)
run_test19: run_test19_$(SIMULATOR)
run_test20: run_test20_$(SIMULATOR)
view_wave1: view_wave1_$(SIMULATOR)
view_wave2: view_wave2_$(SIMULATOR)
view_wave3: view_wave3_$(SIMULATOR)
view_wave4: view_wave4_$(SIMULATOR)
regress: regress_$(SIMULATOR)
report: report_$(SIMULATOR)
cov: cov_$(SIMULATOR)

hello:
	$(MAKE) run_one TEST=hello_uvm_test SIMULATOR=$(SIMULATOR)

# Single-run hook used by scripts/run_regression.py and scripts/run_bug_sweep.py
run:
	mkdir -p $(LOG_DIR)
ifeq ($(SIMULATOR),Questa)
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "run -all; exit" -l $(LOG_DIR)/$(TEST)_s$(SEED).log -sv_seed $(SEED) work.top +UVM_TESTNAME=$(TEST) +UVM_VERBOSITY=UVM_MEDIUM
else
	./simv -l $(LOG_DIR)/$(TEST)_s$(SEED).log $(if $(filter 1,$(COV)),$(VCS_CM) -cm_dir $(COV_DIR) -cm_name $(TEST)_s$(SEED),) +ntb_random_seed=$(SEED) +UVM_TESTNAME=$(TEST) +UVM_VERBOSITY=UVM_MEDIUM
endif

bug_sweep:
	python3 ../scripts/run_bug_sweep.py

# ----------------------------- Start of Definitions for Siemens/Mentor Questa -------------------------------#

sv_cmp_Questa:
	vlib $(work)
	vmap work $(work)
	vlog -sv -work $(work) -timescale 1ns/1ps $(BUG_FLAG) $(INC) $(ALL_SRC)

run_one_Questa: clean_Questa sv_cmp_Questa
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "log -r /*; coverage save -onexit mem_cov_one; run -all; exit" -wlf wave_one.wlf -l $(TEST).log -sv_seed random work.top +UVM_TESTNAME=$(TEST) +UVM_VERBOSITY=UVM_MEDIUM

run_test_Questa: clean_Questa sv_cmp_Questa run_only_test_Questa
run_only_test_Questa:
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "log -r /*; coverage save -onexit mem_cov1; run -all; exit" -wlf wave_file1.wlf -l test1_smoke.log -sv_seed random work.top +UVM_TESTNAME=smoke_test
	vcover report -cvg -details -nocompactcrossbins -codeAll -assert -directive -html mem_cov1

run_test1_Questa:
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "log -r /*; coverage save -onexit mem_cov2; run -all; exit" -wlf wave_file2.wlf -l test2_addr_sweep.log -sv_seed random work.top +UVM_TESTNAME=addr_sweep_test

run_test2_Questa:
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "log -r /*; coverage save -onexit mem_cov3; run -all; exit" -wlf wave_file3.wlf -l test3_rand_traffic.log -sv_seed random work.top +UVM_TESTNAME=rand_traffic_test

run_test3_Questa:
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "log -r /*; coverage save -onexit mem_cov4; run -all; exit" -wlf wave_file4.wlf -l test4_strobe.log -sv_seed random work.top +UVM_TESTNAME=strobe_test

run_test4_Questa:
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "log -r /*; coverage save -onexit mem_cov5; run -all; exit" -wlf wave_file5.wlf -l test5_order.log -sv_seed random work.top +UVM_TESTNAME=order_test

run_test5_Questa:
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "log -r /*; coverage save -onexit mem_cov6; run -all; exit" -wlf wave_file6.wlf -l test6_backpressure.log -sv_seed random work.top +UVM_TESTNAME=backpressure_test

run_test6_Questa:
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "log -r /*; coverage save -onexit mem_cov7; run -all; exit" -wlf wave_file7.wlf -l test7_corner_delay.log -sv_seed random work.top +UVM_TESTNAME=corner_delay_test

run_test7_Questa:
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "log -r /*; coverage save -onexit mem_cov8; run -all; exit" -wlf wave_file8.wlf -l test8_b2b.log -sv_seed random work.top +UVM_TESTNAME=b2b_test

run_test8_Questa:
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "log -r /*; coverage save -onexit mem_cov9; run -all; exit" -wlf wave_file9.wlf -l test9_concurrent.log -sv_seed random work.top +UVM_TESTNAME=concurrent_test

run_test9_Questa:
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "log -r /*; coverage save -onexit mem_cov10; run -all; exit" -wlf wave_file10.wlf -l test10_slverr_wr.log -sv_seed random work.top +UVM_TESTNAME=slverr_wr_test

run_test10_Questa:
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "log -r /*; coverage save -onexit mem_cov11; run -all; exit" -wlf wave_file11.wlf -l test11_slverr_rd.log -sv_seed random work.top +UVM_TESTNAME=slverr_rd_test

run_test11_Questa:
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "log -r /*; coverage save -onexit mem_cov12; run -all; exit" -wlf wave_file12.wlf -l test12_mixed_resp.log -sv_seed random work.top +UVM_TESTNAME=mixed_resp_test

run_test12_Questa:
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "log -r /*; coverage save -onexit mem_cov13; run -all; exit" -wlf wave_file13.wlf -l test13_decerr.log -sv_seed random work.top +UVM_TESTNAME=decerr_test

run_test13_Questa:
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "log -r /*; coverage save -onexit mem_cov14; run -all; exit" -wlf wave_file14.wlf -l test14_boundary.log -sv_seed random work.top +UVM_TESTNAME=boundary_test

run_test14_Questa:
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "log -r /*; coverage save -onexit mem_cov15; run -all; exit" -wlf wave_file15.wlf -l test15_reset_midflight.log -sv_seed random work.top +UVM_TESTNAME=reset_midflight_test

run_test15_Questa:
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "log -r /*; coverage save -onexit mem_cov16; run -all; exit" -wlf wave_file16.wlf -l test16_unaligned.log -sv_seed random work.top +UVM_TESTNAME=unaligned_test

run_test16_Questa:
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "log -r /*; coverage save -onexit mem_cov17; run -all; exit" -wlf wave_file17.wlf -l test17_prot.log -sv_seed random work.top +UVM_TESTNAME=prot_test

run_test17_Questa:
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "log -r /*; coverage save -onexit mem_cov18; run -all; exit" -wlf wave_file18.wlf -l test18_slow_slave.log -sv_seed random work.top +UVM_TESTNAME=slow_slave_test

run_test18_Questa:
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "log -r /*; coverage save -onexit mem_cov19; run -all; exit" -wlf wave_file19.wlf -l test19_stuck_slave.log -sv_seed random work.top +UVM_TESTNAME=stuck_slave_test

run_test19_Questa:
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "log -r /*; coverage save -onexit mem_cov20; run -all; exit" -wlf wave_file20.wlf -l test20_violation_selftest.log -sv_seed random work.top +UVM_TESTNAME=violation_selftest

run_test20_Questa:
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "log -r /*; coverage save -onexit mem_cov21; run -all; exit" -wlf wave_file21.wlf -l test21_full_random.log -sv_seed random work.top +UVM_TESTNAME=full_random_test

view_wave1_Questa:
	vsim -view wave_file1.wlf
view_wave2_Questa:
	vsim -view wave_file2.wlf
view_wave3_Questa:
	vsim -view wave_file3.wlf
view_wave4_Questa:
	vsim -view wave_file4.wlf

report_Questa:
	vcover merge mem_cov mem_cov1 mem_cov2 mem_cov3 mem_cov4 mem_cov5 mem_cov6 mem_cov7 mem_cov8 mem_cov9 mem_cov10 mem_cov11 mem_cov12 mem_cov13 mem_cov14 mem_cov15 mem_cov16 mem_cov17 mem_cov18 mem_cov19 mem_cov20 mem_cov21
	vcover report -cvg -details -nocompactcrossbins -codeAll -assert -directive -html mem_cov

regress_Questa: clean_Questa sv_cmp_Questa run_only_test_Questa run_test1_Questa run_test2_Questa run_test3_Questa run_test4_Questa run_test5_Questa run_test6_Questa run_test7_Questa run_test8_Questa run_test9_Questa run_test10_Questa run_test11_Questa run_test12_Questa run_test13_Questa run_test14_Questa run_test15_Questa run_test16_Questa run_test17_Questa run_test18_Questa run_test19_Questa run_test20_Questa report_Questa

cov_Questa:
	firefox covhtmlreport/index.html &

clean_Questa:
	rm -rf transcript* *log* fcover* covhtml* mem_cov* *.wlf modelsim.ini work $(LOG_DIR)

# ----------------------------- Start of Definitions for Synopsys VCS ----------------------------------------#

sv_cmp_VCS:
	vcs $(VCS_FLAGS) $(INC) $(ALL_SRC)

run_one_VCS: clean_VCS sv_cmp_VCS
	./simv -l $(TEST).log +DUMP_FSDB +fsdbfile+wave_one.fsdb $(VCS_CM) -cm_dir ./mem_cov_one +ntb_random_seed_automatic +UVM_TESTNAME=$(TEST) +UVM_VERBOSITY=UVM_MEDIUM

run_test_VCS: clean_VCS sv_cmp_VCS run_only_test_VCS
run_only_test_VCS:
	./simv -l test1_smoke.log +DUMP_FSDB +fsdbfile+wave1.fsdb $(VCS_CM) -cm_dir ./mem_cov1 +ntb_random_seed_automatic +UVM_TESTNAME=smoke_test
	urg -dir mem_cov1.vdb -format both -report urgReport1

run_test1_VCS:
	./simv -l test2_addr_sweep.log +DUMP_FSDB +fsdbfile+wave2.fsdb $(VCS_CM) -cm_dir ./mem_cov2 +ntb_random_seed_automatic +UVM_TESTNAME=addr_sweep_test

run_test2_VCS:
	./simv -l test3_rand_traffic.log +DUMP_FSDB +fsdbfile+wave3.fsdb $(VCS_CM) -cm_dir ./mem_cov3 +ntb_random_seed_automatic +UVM_TESTNAME=rand_traffic_test

run_test3_VCS:
	./simv -l test4_strobe.log +DUMP_FSDB +fsdbfile+wave4.fsdb $(VCS_CM) -cm_dir ./mem_cov4 +ntb_random_seed_automatic +UVM_TESTNAME=strobe_test

run_test4_VCS:
	./simv -l test5_order.log +DUMP_FSDB +fsdbfile+wave5.fsdb $(VCS_CM) -cm_dir ./mem_cov5 +ntb_random_seed_automatic +UVM_TESTNAME=order_test

run_test5_VCS:
	./simv -l test6_backpressure.log +DUMP_FSDB +fsdbfile+wave6.fsdb $(VCS_CM) -cm_dir ./mem_cov6 +ntb_random_seed_automatic +UVM_TESTNAME=backpressure_test

run_test6_VCS:
	./simv -l test7_corner_delay.log +DUMP_FSDB +fsdbfile+wave7.fsdb $(VCS_CM) -cm_dir ./mem_cov7 +ntb_random_seed_automatic +UVM_TESTNAME=corner_delay_test

run_test7_VCS:
	./simv -l test8_b2b.log +DUMP_FSDB +fsdbfile+wave8.fsdb $(VCS_CM) -cm_dir ./mem_cov8 +ntb_random_seed_automatic +UVM_TESTNAME=b2b_test

run_test8_VCS:
	./simv -l test9_concurrent.log +DUMP_FSDB +fsdbfile+wave9.fsdb $(VCS_CM) -cm_dir ./mem_cov9 +ntb_random_seed_automatic +UVM_TESTNAME=concurrent_test

run_test9_VCS:
	./simv -l test10_slverr_wr.log +DUMP_FSDB +fsdbfile+wave10.fsdb $(VCS_CM) -cm_dir ./mem_cov10 +ntb_random_seed_automatic +UVM_TESTNAME=slverr_wr_test

run_test10_VCS:
	./simv -l test11_slverr_rd.log +DUMP_FSDB +fsdbfile+wave11.fsdb $(VCS_CM) -cm_dir ./mem_cov11 +ntb_random_seed_automatic +UVM_TESTNAME=slverr_rd_test

run_test11_VCS:
	./simv -l test12_mixed_resp.log +DUMP_FSDB +fsdbfile+wave12.fsdb $(VCS_CM) -cm_dir ./mem_cov12 +ntb_random_seed_automatic +UVM_TESTNAME=mixed_resp_test

run_test12_VCS:
	./simv -l test13_decerr.log +DUMP_FSDB +fsdbfile+wave13.fsdb $(VCS_CM) -cm_dir ./mem_cov13 +ntb_random_seed_automatic +UVM_TESTNAME=decerr_test

run_test13_VCS:
	./simv -l test14_boundary.log +DUMP_FSDB +fsdbfile+wave14.fsdb $(VCS_CM) -cm_dir ./mem_cov14 +ntb_random_seed_automatic +UVM_TESTNAME=boundary_test

run_test14_VCS:
	./simv -l test15_reset_midflight.log +DUMP_FSDB +fsdbfile+wave15.fsdb $(VCS_CM) -cm_dir ./mem_cov15 +ntb_random_seed_automatic +UVM_TESTNAME=reset_midflight_test

run_test15_VCS:
	./simv -l test16_unaligned.log +DUMP_FSDB +fsdbfile+wave16.fsdb $(VCS_CM) -cm_dir ./mem_cov16 +ntb_random_seed_automatic +UVM_TESTNAME=unaligned_test

run_test16_VCS:
	./simv -l test17_prot.log +DUMP_FSDB +fsdbfile+wave17.fsdb $(VCS_CM) -cm_dir ./mem_cov17 +ntb_random_seed_automatic +UVM_TESTNAME=prot_test

run_test17_VCS:
	./simv -l test18_slow_slave.log +DUMP_FSDB +fsdbfile+wave18.fsdb $(VCS_CM) -cm_dir ./mem_cov18 +ntb_random_seed_automatic +UVM_TESTNAME=slow_slave_test

run_test18_VCS:
	./simv -l test19_stuck_slave.log +DUMP_FSDB +fsdbfile+wave19.fsdb $(VCS_CM) -cm_dir ./mem_cov19 +ntb_random_seed_automatic +UVM_TESTNAME=stuck_slave_test

run_test19_VCS:
	./simv -l test20_violation_selftest.log +DUMP_FSDB +fsdbfile+wave20.fsdb $(VCS_CM) -cm_dir ./mem_cov20 +ntb_random_seed_automatic +UVM_TESTNAME=violation_selftest

run_test20_VCS:
	./simv -l test21_full_random.log +DUMP_FSDB +fsdbfile+wave21.fsdb $(VCS_CM) -cm_dir ./mem_cov21 +ntb_random_seed_automatic +UVM_TESTNAME=full_random_test

view_wave1_VCS:
	verdi -ssf wave1.fsdb
view_wave2_VCS:
	verdi -ssf wave2.fsdb
view_wave3_VCS:
	verdi -ssf wave3.fsdb
view_wave4_VCS:
	verdi -ssf wave4.fsdb

report_VCS:
	urg -dir mem_cov1.vdb mem_cov2.vdb mem_cov3.vdb mem_cov4.vdb mem_cov5.vdb mem_cov6.vdb mem_cov7.vdb mem_cov8.vdb mem_cov9.vdb mem_cov10.vdb mem_cov11.vdb mem_cov12.vdb mem_cov13.vdb mem_cov14.vdb mem_cov15.vdb mem_cov16.vdb mem_cov17.vdb mem_cov18.vdb mem_cov19.vdb mem_cov20.vdb mem_cov21.vdb -dbname merged_dir -format both -report urgReport

regress_VCS: clean_VCS sv_cmp_VCS run_only_test_VCS run_test1_VCS run_test2_VCS run_test3_VCS run_test4_VCS run_test5_VCS run_test6_VCS run_test7_VCS run_test8_VCS run_test9_VCS run_test10_VCS run_test11_VCS run_test12_VCS run_test13_VCS run_test14_VCS run_test15_VCS run_test16_VCS run_test17_VCS run_test18_VCS run_test19_VCS run_test20_VCS report_VCS

cov_VCS:
	verdi -cov -covdir merged_dir.vdb

clean_VCS:
	rm -rf simv* csrc* *.tmp *.vpd *.vdb *.key *.log *hdrs.h urgReport* *.fsdb novas* verdi* mem_cov* merged_dir* $(LOG_DIR)
