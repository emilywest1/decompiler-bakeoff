#!/usr/bin/env bash
# D4 candidate builds (runs inside the bakeoff Docker image, gcc 13.3.0).
# Builds every candidate program of mbedtls and mongoose, plus the sqlite3 shell,
# at -O2 -g, strips them, and lists stripped size + ground-truth function count, so
# the binary for each project can be chosen. Pinned commits are passed in env vars.
#   /work  -> scratch checkouts      /d4 -> runs/d4 (candidates/ written here)
set -uo pipefail
export CFLAGS="-O2 -g"
JOBS=$(nproc)
C=/d4/candidates
mkdir -p "$C/bin" "$C/logs" /work
cd /work

fetch() {   # dir repo commit
    rm -rf "$1" && mkdir -p "$1" && git -C "$1" init -q \
    && git -C "$1" fetch -q --depth 1 "$2" "$3" && git -C "$1" checkout -q FETCH_HEAD
}

STEPS=${STEPS:-"mbedtls mongoose sqlite"}
has() { [[ " $STEPS " == *" $1 "* ]]; }

# ---- mbedtls: all programs via its own CMake build -------------------------------
# mbedtls 4.x generates sources with Python; these two packages are installed into the
# throwaway container only (pinned), the image is unchanged.
if has mbedtls; then
pip install -q jinja2==3.1.4 jsonschema==4.23.0 > "$C/logs/mbedtls_pip.log" 2>&1
fetch mbedtls https://github.com/Mbed-TLS/mbedtls "$MBEDTLS_COMMIT" \
 && git -C mbedtls submodule update -q --init --recursive --depth 1 \
 && cmake -S mbedtls -B mbedtls/b -DCMAKE_BUILD_TYPE=None -DCMAKE_C_FLAGS="$CFLAGS" \
          -DENABLE_TESTING=OFF -DUSE_SHARED_MBEDTLS_LIBRARY=OFF > "$C/logs/mbedtls.log" 2>&1 \
 && cmake --build mbedtls/b -j"$JOBS" >> "$C/logs/mbedtls.log" 2>&1
echo "[mbedtls] build exit $? (log: candidates/logs/mbedtls.log)"
find mbedtls/b/programs -type f -executable ! -name '*.so*' ! -path '*CMakeFiles*' | while read -r p; do
    cp "$p" "$C/bin/mbedtls__$(basename "$p")"
done
fi

# ---- mongoose: every Linux-hostable tutorial, compiled with the single-file library --
if has mongoose; then
fetch mongoose https://github.com/cesanta/mongoose "$MONGOOSE_COMMIT"
for d in mongoose/tutorials/*/*/; do
    [ -f "$d/main.c" ] || continue
    name=$(basename "$d")
    if gcc $CFLAGS -I"$d" -Imongoose -o "$C/bin/mongoose__$name" "$d"/*.c mongoose/mongoose.c \
           > "$C/logs/mongoose__$name.log" 2>&1; then :; else rm -f "$C/bin/mongoose__$name"; fi
done
echo "[mongoose] built $(ls "$C/bin" | grep -c '^mongoose__') tutorials"
fi

# ---- sqlite: the sqlite3 shell (autosetup uses its bundled jimsh when tclsh is absent)
if has sqlite; then
fetch sqlite https://github.com/sqlite/sqlite "$SQLITE_COMMIT" \
 && (cd sqlite && ./configure --disable-shared > "$C/logs/sqlite.log" 2>&1 \
     && make -j"$JOBS" sqlite3 >> "$C/logs/sqlite.log" 2>&1) \
 && cp sqlite/sqlite3 "$C/bin/sqlite__sqlite3"
echo "[sqlite] build exit $? (log: candidates/logs/sqlite.log)"
fi

# ---- strip, size, ground-truth count ---------------------------------------------
cd /bakeoff
echo "binary,stripped_bytes,gt_functions,opt_flags" > "$C/candidates.csv"
for b in "$C"/bin/*; do
    case "$b" in *.stripped) continue;; esac
    [ -s "$b" ] || continue
    strip --strip-all -o "$b.stripped" "$b"
    gt=$(python3 -c "import sys; sys.path.insert(0,'measure'); import score; print(len(score.ground_truth(sys.argv[1])))" "$b" 2>/dev/null || echo err)
    opts=$(readelf --debug-dump=info "$b" 2>/dev/null | grep DW_AT_producer | grep -oE ' -O[0-9sgz]?' | sort -u | tr -d ' ' | tr '\n' ' ')
    echo "$(basename "$b"),$(stat -c%s "$b.stripped"),$gt,$opts" >> "$C/candidates.csv"
done
