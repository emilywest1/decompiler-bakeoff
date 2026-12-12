#!/usr/bin/env bash
# D4: angr before/after process isolation on mbedtls, sqlite, mongoose at -O2.
# Runs inside the bakeoff image. /d4 = runs/d4. DECOMP_TIMEOUT=60 s per function.
set -uo pipefail
export DECOMP_TIMEOUT=60 OPT_LEVELS=O2
cd /bakeoff
declare -A SRC=([mbedtls]=mbedtls__selftest [sqlite]=sqlite__sqlite3 [mongoose]=mongoose__mdns-server)

run() {   # folder, description, command...
    local name=$1 d=/d4/$1; shift; local desc=$1; shift
    rm -rf "$d"; mkdir -p "$d/out/bin" "$d/results"
    for n in mbedtls sqlite mongoose; do
        cp "/d4/candidates/bin/${SRC[$n]}" "$d/out/bin/$n-O2"
        cp "/d4/candidates/bin/${SRC[$n]}.stripped" "$d/out/bin/$n-O2.stripped"
    done
    {
      echo "condition: $desc"
      echo "angr: $(python3 -c 'import angr; print(angr.__version__)')   timeout: ${DECOMP_TIMEOUT}s/function   opt: -O2"
      echo "harness code: decompile/run_angr.py from the bakeoff image (repo HEAD $(cat /d4/config/HEAD 2>/dev/null))"
      echo "started: $(date -Is)"
      echo "binaries (sha256 of stripped copy):"; (cd "$d/out/bin" && sha256sum *.stripped | sed 's/^/  /')
    } > "$d/RUN_INFO.txt"
    local s=$(date +%s)
    OUT=$d/out "$@" > "$d/angr.log" 2>&1; local rc=$?
    echo "finished: $(date -Is)   wall time: $(( $(date +%s) - s )) s   exit: $rc" >> "$d/RUN_INFO.txt"
    OUT=$d/out RESULTS=$d/results python3 measure/score.py >> "$d/angr.log" 2>&1
    echo "[d4] $name done (exit $rc)"
}

run before-order1 "BEFORE (no isolation) - BASELINE ORDER: one shared process, mbedtls -> sqlite -> mongoose" \
    python3 /d4/config/run_angr_shared.py /d4/before-order1/out mbedtls sqlite mongoose
run before-order2 "BEFORE (no isolation) - ADDITIONAL ORDER (reversed): one shared process, mongoose -> sqlite -> mbedtls" \
    python3 /d4/config/run_angr_shared.py /d4/before-order2/out mongoose sqlite mbedtls
run after "AFTER (process isolation): current run_angr.py, one fresh subprocess per binary" \
    python3 decompile/run_angr.py mbedtls sqlite mongoose
