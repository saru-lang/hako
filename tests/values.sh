#!/bin/sh
# Checks that hako and sqlite3 give the same answers to expressions: each line
# of right.txt gives one line from both, and each line of wrong.txt is an error
# for both.

set -eu

root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
saru=${SARU:-saru}

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT HUP INT TERM

"$saru" build -o "$tmp/answers" "$root" answers >/dev/null
hako="$tmp/answers"

fail() {
    printf 'FAIL: %s\n' "$*" >&2
    exit 1
}

if [ "$(wc -l <"$root/tests/values/right.txt")" -lt 300 ]; then
    fail "right.txt has fewer than 300 lines"
fi
if [ "$(wc -l <"$root/tests/values/wrong.txt")" -lt 20 ]; then
    fail "wrong.txt has fewer than 20 lines"
fi

# The right lines, each ended by a semicolon of its own, and 2000 numbers made
# by a fixed rule that go from text to real and back with the last digit at
# stake.
awk '{ print; print ";" }' "$root/tests/values/right.txt" >"$tmp/right.sql"
awk 'BEGIN {
    seed = 12345
    for (n = 0; n < 2000; n++) {
        seed = (seed * 48271) % 2147483647
        first = seed % 9 + 1
        seed = (seed * 48271) % 2147483647
        ex = seed % 41 - 20
        text = first "."
        for (i = 0; i < 15; i++) {
            seed = (seed * 48271) % 2147483647
            text = text (seed % 10)
        }
        sign = "+"
        if (ex < 0) {
            sign = "-"
            ex = -ex
        }
        if (ex < 10) {
            ex = "0" ex
        }
        printf "SELECT CAST(CAST(\047%s\047 AS REAL) AS TEXT);\n", text "e" sign ex
    }
}' >>"$tmp/right.sql"

if ! "$hako" "$tmp/right.sql" >"$tmp/hako.out" 2>"$tmp/err"; then
    cat "$tmp/err" >&2
    fail "hako failed on the right lines"
fi
if ! sqlite3 :memory: <"$tmp/right.sql" >"$tmp/sqlite.out" 2>"$tmp/err"; then
    cat "$tmp/err" >&2
    fail "sqlite3 failed on the right lines"
fi
if ! cmp -s "$tmp/hako.out" "$tmp/sqlite.out"; then
    printf '%s\n' "--- hako ---" >&2
    cat "$tmp/hako.out" >&2
    printf '%s\n' "--- sqlite3 ---" >&2
    cat "$tmp/sqlite.out" >&2
    fail "answers differ"
fi

while IFS= read -r line; do
    printf '%s\n' "$line" >"$tmp/line.sql"
    out=$("$hako" "$tmp/line.sql" 2>"$tmp/err" || true)
    if [ "$out" != "error" ]; then
        fail "hako did not report an error for: $line: $out"
    fi
    if msg=$(printf '%s\n;\n' "$line" | sqlite3 :memory: 2>&1); then
        fail "sqlite3 accepted a wrong line: $line: $msg"
    fi
done <"$root/tests/values/wrong.txt"

printf 'value tests passed\n'
