"""BEFORE condition for D4: no process isolation.

Decompiles every binary named on the command line, in that order, in ONE Python
process, using the exact decompile() function of the current decompile/run_angr.py.
The only difference from the AFTER condition (run_angr.py, one subprocess per binary)
is that angr state can carry over from one binary to the next.

Usage: python3 run_angr_shared.py <out_dir> <name> [<name> ...]
       reads <out_dir>/bin/<name>-O2.stripped, writes <out_dir>/decomp/angr/<name>-O2.{csv,c}
"""
import os, sys, time
sys.path.insert(0, "/bakeoff/decompile")
from run_angr import decompile          # same per-binary code as the AFTER condition

out, names = sys.argv[1], sys.argv[2:]
dest = os.path.join(out, "decomp", "angr")
os.makedirs(dest, exist_ok=True)
print(f"[shared] pid {os.getpid()}, order: {' -> '.join(names)}", flush=True)
for i, n in enumerate(names, 1):
    t = time.time()
    decompile(os.path.join(out, "bin", f"{n}-O2.stripped"),
              os.path.join(dest, f"{n}-O2.csv"), os.path.join(dest, f"{n}-O2.c"))
    print(f"[time] position {i}: {n} {time.time() - t:.0f} s (same pid {os.getpid()})", flush=True)
