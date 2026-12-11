#------------------------------------------------------------------------------
# File:        sim/Makefile
# Holds:       Synopsys VCS compile, simulation, coverage, and clean targets.
# Why:         One-command single-test execution and bug-switch builds (Sec 11).
# Connects to: scripts/run_regression.py, scripts/run_bug_sweep.py.
#------------------------------------------------------------------------------

TEST    ?= smoke_test
SEED    ?= 1
BUG     ?=
COV     ?= 1
WAVES   ?= 0
SIMV    ?= simv
LOG_DIR ?= logs
COV_DIR ?= simv.vdb

BUG_FLAG  := $(if $(BUG),+define+$(BUG),)
COV_FLAGS := $(if $(filter 1,$(COV)),-cm line+cond+fsm+tgl+branch+assert -cm_dir $(COV_DIR),)
COV_RUN   := $(if $(filter 1,$(COV)),-cm line+cond+fsm+tgl+branch+assert -cm_dir $(COV_DIR) -cm_name $(TEST)_s$(SEED),)
DBG_FLAGS := $(if $(filter 1,$(WAVES)),-debug_access+all +vcs+vcdpluson,)

INC_DIRS := \
	+incdir+../tb \
	+incdir+../wr_Agent_top \
	+incdir+../rd_Agent_top \
	+incdir+../slave_Agent_top \
	+incdir+../test \
	+incdir+../sva

SRCS := \
	../rtl/axil_default_slave.v \
	../rtl/axil_interconnect.v \
	../rtl/axil_if.sv \
	../test/axil_test_pkg.sv \
	../sva/axil_protocol_checker.sv \
	../sva/axil_route_checker.sv \
	../tb/top.sv \
	../sva/axil_bind.sv

VCS_FLAGS := \
	-full64 \
	-sverilog \
	-ntb_opts uvm-1.2 \
	-timescale=1ns/1ps \
	-assert enable_diag \
	$(COV_FLAGS) \
	$(DBG_FLAGS) \
	$(BUG_FLAG) \
	$(INC_DIRS)

.PHONY: all compile run hello cov clean

all: compile run

$(LOG_DIR):
	mkdir -p $(LOG_DIR)

compile: $(LOG_DIR)
	vcs $(VCS_FLAGS) -l $(LOG_DIR)/compile.log -o $(SIMV) $(SRCS)

run: $(LOG_DIR)
	./$(SIMV) +UVM_TESTNAME=$(TEST) +ntb_random_seed=$(SEED) \
		+UVM_VERBOSITY=UVM_MEDIUM $(COV_RUN) \
		-l $(LOG_DIR)/$(TEST)_s$(SEED).log

hello:
	$(MAKE) compile run TEST=hello_uvm_test SEED=1 COV=0

cov:
	urg -full64 -dir $(COV_DIR) -format both -report urgReport

clean:
	rm -rf $(SIMV) $(SIMV).daidir csrc *.log ucli.key vc_hdrs.h \
		$(COV_DIR) urgReport $(LOG_DIR) vcdplus.vpd
