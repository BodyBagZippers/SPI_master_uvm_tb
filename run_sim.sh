#!/usr/bin/env bash
# ============================================================
# File    : run_sim.sh  (SPI project)
# Usage   :
#   ./run_sim.sh                       # spi_random_test
#   ./run_sim.sh spi_corner_test
#   ./run_sim.sh spi_backtoback_test
#   SIM_TOOL=vcs ./run_sim.sh spi_corner_test
# ============================================================

set -e

TEST=${1:-spi_random_test}
TOOL=${SIM_TOOL:-xrun}

RTL="../rtl/spi_master.sv"
TB_FILES="../tb/spi_if.sv ../tb/spi_sva.sv ../tb/spi_uvm_pkg.sv ../tb/spi_tb_top.sv"
UVM_OPTS="+UVM_TESTNAME=${TEST} +UVM_VERBOSITY=UVM_MEDIUM"

mkdir -p ../sim
cd ../sim

echo "========================================================"
echo "  Tool   : $TOOL"
echo "  Test   : $TEST"
echo "========================================================"

case $TOOL in

  xrun)
    xrun -access +rwc -uvm -sv \
         $RTL $TB_FILES $UVM_OPTS \
         -coverage all \
         -covdb covdb_${TEST} \
         -log sim_${TEST}.log
    ;;

  vcs)
    vcs -full64 -sverilog -ntb_opts uvm-1.2 \
        $RTL $TB_FILES \
        -cm line+cond+tgl+fsm+branch+assert \
        -cm_dir cm_${TEST}.vdb \
        -o simv_${TEST}
    ./simv_${TEST} $UVM_OPTS \
        -cm line+cond+tgl+fsm+branch+assert \
        -cm_dir cm_${TEST}.vdb \
        -l sim_${TEST}.log
    ;;

  vsim)
    vlib work
    vmap work work
    vlog -sv -mfcu +incdir+. $RTL $TB_FILES
    vsim -c work.spi_tb_top $UVM_OPTS \
         -do "coverage save -onexit cov_${TEST}.ucdb; run -all; quit" \
         -l sim_${TEST}.log
    ;;

  *)
    echo "ERROR: Unknown SIM_TOOL='$TOOL'."
    exit 1
    ;;
esac

echo "Simulation complete. Log: sim/sim_${TEST}.log"
