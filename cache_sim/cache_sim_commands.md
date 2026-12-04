# Cache simulator — run commands

Run everything in the **Ubuntu (WSL) terminal**. Always start with:
```bash
cd ~/pratik/codebase/sitar_cache_simulator/cache_sim
```
The number at the end (`1000000` / `100000000`) is Sitar's maximum simulation time in cycles.
Use `100000000` for long runs. The simulator normally stops by itself before that.

**Contents**
1. Build
2. Basic runs
3. Cache on / off
4. Write policies
5. Replacement policy
6. All 8 policy combinations
7. Delays (latency)
8. Load / store probability
9. Data size vs hit rate
10. Errors and stopping
11. Logging control
12. Random seed
13. Save output to a file
14. Change the cache shape (rebuild needed)
15. All settings
16. Expected latencies (to check the log)

---

## 1. Build
```bash
./build.sh                      # translate + compile -> ./build/sim
./build.sh --no-logging         # fast version, logs removed -> ./build_nolog/sim
```

---

## 2. Basic runs
```bash
# default run (20 instructions, full log + report)
./build/sim 1000000

# small run, easy to explain line by line
TOTAL_INSTRUCTIONS=5 P_LOAD=0.5 P_STORE=0.5 ./build/sim 1000000

# only the final report, no log lines
LOG=0 ./build/sim 1000000

# long run, report only
LOG=0 TOTAL_INSTRUCTIONS=20000 ./build/sim 100000000

# only the one-line RESULT
LOG=0 TOTAL_INSTRUCTIONS=20000 ./build/sim 100000000 | grep RESULT
```

---

## 3. Cache on / off ("show the system without a cache")
```bash
# core-memory system only (cache disabled), with log
CACHE_ENABLED=0 TOTAL_INSTRUCTIONS=5 ./build/sim 1000000

# same program, cache off vs on
LOG=0 TOTAL_INSTRUCTIONS=20000 CACHE_ENABLED=0 ./build/sim 100000000 | grep RESULT
LOG=0 TOTAL_INSTRUCTIONS=20000 CACHE_ENABLED=1 ./build/sim 100000000 | grep RESULT
```
Look at `cycles=`. Result I got: OFF = 440,462, ON = 162,083, about **2.7× faster** with the cache.

---

## 4. Write policies
```bash
# write-back (default)
TOTAL_INSTRUCTIONS=10 P_STORE=0.8 DATA_SPAN=4096 WRITE_POLICY=WB ./build/sim 1000000

# write-through: every store also goes to memory
TOTAL_INSTRUCTIONS=10 P_STORE=0.8 DATA_SPAN=4096 WRITE_POLICY=WT ./build/sim 1000000

# no-write-allocate (write-around): store miss goes straight to memory
TOTAL_INSTRUCTIONS=10 P_STORE=0.8 DATA_SPAN=4096 WRITE_ALLOCATE=0 ./build/sim 1000000

# write-through + no-write-allocate
TOTAL_INSTRUCTIONS=10 P_STORE=0.8 DATA_SPAN=4096 WRITE_POLICY=WT WRITE_ALLOCATE=0 ./build/sim 1000000
```
In the log, look for:
- `evict DIRTY block ... (write back)` and `write-back of ... done` (write-back)
- `store ... written to memory (write-through)`
- `MISS, no-write-allocate: store goes directly to memory` and `(write-around)`

**Write-back vs write-through with numbers:**
```bash
LOG=0 TOTAL_INSTRUCTIONS=20000 P_LOAD=0.3 P_STORE=0.3 DATA_SPAN=512 WRITE_POLICY=WB ./build/sim 100000000 | grep RESULT
LOG=0 TOTAL_INSTRUCTIONS=20000 P_LOAD=0.3 P_STORE=0.3 DATA_SPAN=512 WRITE_POLICY=WT ./build/sim 100000000 | grep RESULT
```
Result I got: WB = 116,300 cycles and 24 memory accesses; WT = 187,868 cycles and 5,988 memory accesses (**1.6× slower**).

---

## 5. Replacement policy
```bash
TOTAL_INSTRUCTIONS=10 DATA_SPAN=4096 REPLACEMENT=LRU ./build/sim 1000000
TOTAL_INSTRUCTIONS=10 DATA_SPAN=4096 REPLACEMENT=RANDOM ./build/sim 1000000
```

---

## 6. All 8 policy combinations (one command)
```bash
for R in LRU RANDOM; do for W in WB WT; do for A in 1 0; do echo "$R $W ALLOC=$A : $(LOG=0 TOTAL_INSTRUCTIONS=20000 DATA_SPAN=4096 REPLACEMENT=$R WRITE_POLICY=$W WRITE_ALLOCATE=$A ./build/sim 100000000 | grep RESULT)"; done; done; done
```
Point to show: **`mismatches=0` in all 8**, so the cache always returns correct data.

Result I got:
| Replacement | Write | Allocate | Cycles | Mem accesses |
|---|---|---|---|---|
| LRU | WB | 1 | 264,695 | 12,883 |
| LRU | WB | 0 | 223,019 | 9,410 |
| LRU | WT | 1 | 268,919 | 13,235 |
| LRU | WT | 0 | 224,255 | 9,513 |
| RANDOM | WB | 1 | 268,571 | 13,206 |
| RANDOM | WB | 0 | 228,119 | 9,835 |
| RANDOM | WT | 1 | 273,107 | 13,584 |
| RANDOM | WT | 0 | 229,319 | 9,935 |

---

## 7. Delays (latency)
```bash
# all delays 0 (hit = 2 cycles, cache off = 4)
EXECUTION_DELAY=0 CACHE_DELAY=0 MEMORY_DELAY=0 TOTAL_INSTRUCTIONS=5 ./build/sim 1000000

# slower memory (miss becomes 3 + 2 + 20 = 25)
MEMORY_DELAY=20 TOTAL_INSTRUCTIONS=5 ./build/sim 1000000

# slower cache (hit becomes 2 + 3 = 5)
CACHE_DELAY=3 TOTAL_INSTRUCTIONS=5 ./build/sim 1000000

# longer execute time
EXECUTION_DELAY=5 TOTAL_INSTRUCTIONS=5 ./build/sim 1000000
```
Check the `(latency N cycles)` numbers in the log (see section 16).

---

## 8. Load / store probability
```bash
TOTAL_INSTRUCTIONS=10 P_LOAD=1 P_STORE=0 ./build/sim 1000000     # every instruction loads
TOTAL_INSTRUCTIONS=10 P_LOAD=0 P_STORE=1 ./build/sim 1000000     # every instruction stores
TOTAL_INSTRUCTIONS=10 P_LOAD=0 P_STORE=0 ./build/sim 1000000     # only instruction fetches
```
**Sweep P_LOAD with the cache off (time grows in a straight line):**
```bash
for p in 0.0 0.2 0.4 0.6 0.8 1.0; do echo "P_LOAD=$p : $(LOG=0 CACHE_ENABLED=0 TOTAL_INSTRUCTIONS=1000 P_LOAD=$p P_STORE=0 ./build/sim 100000000 | grep RESULT)"; done
```
Same for stores:
```bash
for p in 0.0 0.2 0.4 0.6 0.8 1.0; do echo "P_STORE=$p : $(LOG=0 CACHE_ENABLED=0 TOTAL_INSTRUCTIONS=1000 P_LOAD=0 P_STORE=$p ./build/sim 100000000 | grep RESULT)"; done
```
Expected: 15,000 cycles at P = 0, 29,000 at P = 1 (each access adds about 14 cycles).

---

## 9. Data size vs hit rate ("working set")
```bash
for S in 256 512 1024 2048 4096 8192; do echo "DATA_SPAN=$S : $(LOG=0 TOTAL_INSTRUCTIONS=20000 DATA_SPAN=$S ./build/sim 100000000 | grep RESULT)"; done
```
Result I got:
| DATA_SPAN | Misses | Cycles |
|---|---|---|
| 256 | 16 | 110,291 |
| 512 | 24 | 110,387 |
| 1024 | 3,040 | 162,083 |
| 2048 | 7,216 | 234,251 |
| 4096 | 9,249 | 264,695 |
| 8192 | 10,307 | 279,527 |

Misses jump once the data no longer fits in the 1 KB cache. At 1 KB it already misses because the code (256 B) also uses sets 0–7.

---

## 10. Errors and stopping
```bash
# out-of-bounds address (memory is only 64 KB, 70000 is beyond it)
DATA_BASE=70000 P_LOAD=1 P_STORE=0 TOTAL_INSTRUCTIONS=3 ./build/sim 1000000

# stop early at MAX_CYCLES
LOG=0 TOTAL_INSTRUCTIONS=100000 MAX_CYCLES=500 ./build/sim 100000000
```
- First: look for `ERROR ... OUT_OF_BOUNDS` and `errors from memory` in the report.
- Second: look for `stop reason : MAX_CYCLES (500) reached`.

---

## 11. Logging control
```bash
LOG_P=0 LOG_M=0 TOTAL_INSTRUCTIONS=5 ./build/sim 1000000     # only cache logs
LOG_C=0 TOTAL_INSTRUCTIONS=5 ./build/sim 1000000             # hide cache logs
LOG_P=0 TOTAL_INSTRUCTIONS=5 ./build/sim 1000000             # hide processor logs
LOG=0 TOTAL_INSTRUCTIONS=5 ./build/sim 1000000               # all logs off at run time

# logs removed at compile time (fastest)
./build.sh --no-logging
TOTAL_INSTRUCTIONS=1000 ./build_nolog/sim 1000000
```

---

## 12. Random seed (same seed = same result)
```bash
LOG=0 TOTAL_INSTRUCTIONS=1000 SEED=1 ./build/sim 1000000 | grep RESULT
LOG=0 TOTAL_INSTRUCTIONS=1000 SEED=1 ./build/sim 1000000 | grep RESULT   # same as above
LOG=0 TOTAL_INSTRUCTIONS=1000 SEED=7 ./build/sim 1000000 | grep RESULT   # different
```

---

## 13. Save output to a file
```bash
TOTAL_INSTRUCTIONS=10 ./build/sim 1000000 > run1.txt
cat run1.txt
```

---

## 14. Change the cache shape (rebuild needed)
The shape is the line `submodule C : Cache<16, 2, 32>` in module Top
(`Cache<NUM_SETS, NUM_WAYS, BLOCK_SIZE>`). Each command below changes that line, rebuilds and runs.

```bash
# direct-mapped (16 sets x 1 way x 32 B = 512 B)
sed -i 's/Cache<16, 2, 32>/Cache<16, 1, 32>/' cache_simulator.sitar && ./build.sh && LOG=0 TOTAL_INSTRUCTIONS=20000 DATA_SPAN=4096 ./build/sim 100000000

# fully associative (1 set x 32 ways x 32 B = 1 KB)
sed -i 's/Cache<16, 2, 32>/Cache<1, 32, 32>/' cache_simulator.sitar && ./build.sh && LOG=0 TOTAL_INSTRUCTIONS=20000 DATA_SPAN=4096 ./build/sim 100000000

# bigger blocks (16 sets x 2 ways x 64 B = 2 KB)
sed -i 's/Cache<16, 2, 32>/Cache<16, 2, 64>/' cache_simulator.sitar && ./build.sh && LOG=0 TOTAL_INSTRUCTIONS=20000 DATA_SPAN=4096 ./build/sim 100000000

# 4-way (16 sets x 4 ways x 32 B = 2 KB)
sed -i 's/Cache<16, 2, 32>/Cache<16, 4, 32>/' cache_simulator.sitar && ./build.sh && LOG=0 TOTAL_INSTRUCTIONS=20000 DATA_SPAN=4096 ./build/sim 100000000
```

**IMPORTANT: after each shape change, restore the original file before the next one:**
```bash
git checkout cache_simulator.sitar && ./build.sh
```
(Each `sed` looks for the original `Cache<16, 2, 32>`, so it only works on the original file.
`git checkout` also removes any other unsaved changes in this file.)

Rules: all three numbers must be powers of 2, and BLOCK_SIZE must be between 16 and 64.
A wrong value stops the build with an error message.

Result I got (DATA_SPAN=4096):
| Shape | Size | Misses | Cycles |
|---|---|---|---|
| direct-mapped 16×1×32 | 512 B | 11,763 | 297,227 |
| 2-way 16×2×32 (default) | 1 KB | 9,249 | 264,695 |
| fully associative 1×32×32 | 1 KB | 9,565 | 268,343 |
| 64-byte blocks 16×2×64 | 2 KB | 6,091 | 218,999 |
| 4-way 16×4×32 | 2 KB | 5,819 | 216,083 |

---

## 15. All settings (put any of them before `./build/sim`)

| Setting | Default | Meaning |
|---|---|---|
| `TOTAL_INSTRUCTIONS` | 20 | how many instructions to run |
| `P_LOAD` | 0.3 | probability an instruction does a LOAD |
| `P_STORE` | 0.2 | probability an instruction does a STORE |
| `EXECUTION_DELAY` | 1 | cycles of "execute" per instruction |
| `CACHE_DELAY` | 1 | cache lookup time (HIT_DELAY) |
| `MEMORY_DELAY` | 10 | memory response time |
| `CACHE_ENABLED` | 1 | 0 = cache off (core-memory system) |
| `WRITE_POLICY` | WB | WB = write-back, WT = write-through |
| `WRITE_ALLOCATE` | 1 | 0 = no-write-allocate (write-around) |
| `REPLACEMENT` | LRU | LRU or RANDOM |
| `DATA_BASE` | 32768 (0x8000) | start of the data region |
| `DATA_SPAN` | 1024 | size of the data region in bytes (multiple of 4) |
| `CODE_SIZE` | 256 | size of the code region in bytes |
| `SEED` | 1 | random seed |
| `MAX_CYCLES` | 1000000 | model stops here with a report |
| `LOG` | 1 | 0 = all logs off |
| `LOG_P` / `LOG_C` / `LOG_M` | 1 | 0 = processor / cache / memory logs off |

Example with many settings together:
```bash
TOTAL_INSTRUCTIONS=50 P_LOAD=0.4 P_STORE=0.3 MEMORY_DELAY=20 WRITE_POLICY=WT REPLACEMENT=RANDOM DATA_SPAN=2048 ./build/sim 1000000
```

---

## 16. Expected latencies (to check the `(latency N cycles)` in the log)
Default delays: CACHE_DELAY = 1, MEMORY_DELAY = 10.

| Case | Formula | Default |
|---|---|---|
| cache hit | 2 + CACHE_DELAY | **3** |
| miss (clean victim) | 2 + CACHE_DELAY + (2 + MEMORY_DELAY) | **15** |
| miss with dirty victim (write-back) | 2 + CACHE_DELAY + 2 × (2 + MEMORY_DELAY) | **27** |
| write-through store hit | 2 + CACHE_DELAY + (2 + MEMORY_DELAY) | **15** |
| write-around store miss | 2 + CACHE_DELAY + (2 + MEMORY_DELAY) | **15** |
| cache disabled | 2 + 2 + MEMORY_DELAY | **14** |

Why the "2": each trip through a net costs 1 cycle (push in phase 1, pull in the next cycle's phase 0),
and a request + response is 2 trips.
