#!/bin/bash
# =====================================================================
#  run_demos.sh  --  builds the simulator and runs all demonstrations.
#  Every output is saved in outputs/ .
#
#  usage (inside WSL):  ./run_demos.sh
# =====================================================================
set -e
cd "$(dirname "$0")"
mkdir -p outputs; rm -f outputs/*
SIM=./build/sim
SIM_NOLOG=./build_nolog/sim
T=100000000          # Sitar's own time limit (the model stops itself earlier)
result() { grep RESULT; }

echo "### building (normal and --no-logging) ..."
mkdir -p build
./build.sh                > build/build_log.txt 2>&1
./build.sh --no-logging  >> build/build_log.txt 2>&1

# ---------------------------------------------------- core-memory (cache off)
echo "### 01 core-memory only (cache disabled), full activity log"
CACHE_ENABLED=0 TOTAL_INSTRUCTIONS=8 $SIM $T > outputs/01_core_memory_log.txt

echo "### 02 validation: all delays 0, P_LOAD=P_STORE=0, sequential IFETCH from address 0"
EXECUTION_DELAY=0 MEMORY_DELAY=0 CACHE_DELAY=0 P_LOAD=0 P_STORE=0 TOTAL_INSTRUCTIONS=16 \
    $SIM $T > outputs/02_validation_zero_delays.txt

echo "### 03 out-of-bounds addresses (data region beyond the 64 KB memory)"
DATA_BASE=70000 P_LOAD=1 P_STORE=0 TOTAL_INSTRUCTIONS=3 $SIM $T > outputs/03_out_of_bounds.txt

echo "### 04 stop on MAX_CYCLES before the program ends"
LOG=0 TOTAL_INSTRUCTIONS=100000 MAX_CYCLES=500 $SIM $T > outputs/04_stop_max_cycles.txt

# ---------------------------------------------------------- logging control
echo "### 05 logging: only the cache logs (LOG_P=0 LOG_M=0)"
LOG_P=0 LOG_M=0 TOTAL_INSTRUCTIONS=6 $SIM $T > outputs/05_log_cache_only.txt

echo "### 06 logging: all off at run time (LOG=0)"
LOG=0 TOTAL_INSTRUCTIONS=1000 $SIM $T > outputs/06_log_off_runtime.txt

echo "### 07 logging: compiled out (--no-logging build)"
TOTAL_INSTRUCTIONS=1000 $SIM_NOLOG $T > outputs/07_log_off_compiletime.txt

# -------------------------------------------------------------------- cache
echo "### 08 cache, write-back: hits, misses, block fills"
TOTAL_INSTRUCTIONS=10 P_LOAD=0.5 P_STORE=0.5 DATA_SPAN=64 $SIM $T > outputs/08_cache_writeback_log.txt

echo "### 09 cache, write-back: dirty victims written back"
TOTAL_INSTRUCTIONS=12 P_LOAD=0.5 P_STORE=0.8 DATA_SPAN=4096 SEED=3 $SIM $T > outputs/09_cache_dirty_writebacks.txt

echo "### 10 cache, write-through + no-write-allocate (write-around)"
TOTAL_INSTRUCTIONS=10 P_LOAD=0.5 P_STORE=0.8 DATA_SPAN=4096 WRITE_POLICY=WT WRITE_ALLOCATE=0 \
    $SIM $T > outputs/10_cache_writethrough_noalloc.txt

# -------------------------------------------------------------- experiments
echo "### 11 execution time vs P_LOAD and P_STORE (cache off, 1000 instructions)"
{
  echo "P     cycles_vs_P_LOAD(P_STORE=0)   cycles_vs_P_STORE(P_LOAD=0)"
  for p in 0.0 0.2 0.4 0.6 0.8 1.0; do
    a=$(LOG=0 CACHE_ENABLED=0 TOTAL_INSTRUCTIONS=1000 P_LOAD=$p P_STORE=0 $SIM_NOLOG $T | result | sed 's/.*cycles=\([0-9]*\).*/\1/')
    b=$(LOG=0 CACHE_ENABLED=0 TOTAL_INSTRUCTIONS=1000 P_LOAD=0 P_STORE=$p $SIM_NOLOG $T | result | sed 's/.*cycles=\([0-9]*\).*/\1/')
    printf "%-5s %-29s %s\n" $p $a $b
  done
} > outputs/11_sweep_pload_pstore.txt

echo "### 12 all write/replacement policies + correctness stress (20000 instr, 8 KB data, 1 KB cache)"
{
  printf "%-7s %-3s %-6s | %s\n" REPL WP ALLOC RESULT
  for R in LRU RANDOM; do for W in WB WT; do for A in 1 0; do
    r=$(TOTAL_INSTRUCTIONS=20000 P_LOAD=0.4 P_STORE=0.4 DATA_SPAN=8192 \
        WRITE_POLICY=$W WRITE_ALLOCATE=$A REPLACEMENT=$R $SIM_NOLOG $T | result)
    printf "%-7s %-3s %-6s | %s\n" $R $W $A "$r"
  done; done; done
} > outputs/12_policy_comparison.txt

echo "### 13 hit rate vs data working-set size"
{
  echo "DATA_SPAN(bytes)  RESULT"
  for span in 256 512 1024 2048 4096 8192 16384; do
    printf "%-17s %s\n" $span "$(TOTAL_INSTRUCTIONS=20000 DATA_SPAN=$span $SIM_NOLOG $T | result)"
  done
} > outputs/13_hit_rate_vs_working_set.txt

echo "### 14 cache ON vs OFF (same program)"
{
  echo "cache OFF: $(CACHE_ENABLED=0 TOTAL_INSTRUCTIONS=20000 $SIM_NOLOG $T | result)"
  echo "cache ON : $(CACHE_ENABLED=1 TOTAL_INSTRUCTIONS=20000 $SIM_NOLOG $T | result)"
} > outputs/14_cache_on_vs_off.txt

echo "### done. Results are in outputs/"
ls outputs
