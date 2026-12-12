# D4: angr before/after process isolation (mbedtls, SQLite, mongoose, -O2)

angr 10.0.5, gcc 13.3.0 -O2 -g, 60 s per-function timeout, bakeoff Docker image (repo HEAD e20f5c3).

| Folder | Condition | Order | Wall time |
|---|---|---|---|
| `before-order1/` | BEFORE, no isolation, **baseline order** | one process: mbedtls -> sqlite -> mongoose | 2,500 s |
| `before-order2/` | BEFORE, no isolation, **additional order (reversed)** | one process: mongoose -> sqlite -> mbedtls | 2,555 s |
| `after/` | AFTER, process isolation (current `run_angr.py`) | one fresh process per binary | 2,430 s |

## Programs (tip of default branch, 2026-12-09)

| Program | Commit | Binary | GT functions |
|---|---|---|---|
| mbedtls | ae4c2b2532fee699f4b2d24011b87fc275e5f2de | programs/test/selftest | 982 |
| SQLite | 01d2ef3cb63efd8212382f23b810bee0e80eab7c | sqlite3 shell | 2,218 |
| mongoose | 3afc9c91be21329d7a230c83477a0fade7556284 | tutorials/mdns-server | 312 |

## Results (angr arity correct)

| Program | Before, order 1 (baseline) | After (isolation) | Before, order 2 (additional) |
|---|---|---|---|
| mbedtls | 48/982 = 4.9% | 48/982 = 4.9% | 48/982 = 4.9% |
| SQLite | 82/2,164 = 3.8% (end-to-end 82/2,218 = 3.7%) | same | same |
| mongoose | 233/297 = 78.5% (end-to-end 233/312 = 74.7%) | same | same |

Every function was found in all runs; SQLite had 2 functions fail to decompile in all runs.
The per-function angr output CSVs are byte-identical across all three conditions.

**Conclusion:** process isolation has no effect on these programs, and neither does the order of
binaries in a shared process. mbedtls and SQLite fail (nearly all functions recovered as zero
parameters) even when decompiled first in a fresh process.

Build notes: mbedtls 4.x needed jinja2==3.1.4 and jsonschema==4.23.0 for source generation,
installed in the throwaway build container only. Candidate list: `candidates/candidates.csv`.
