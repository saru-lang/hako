#!/bin/sh
# Checks that hako and sqlite3 agree on the commands of SQL: each line of
# right.txt is accepted by both, and each line of wrong.txt is a syntax error
# for both.

set -eu

root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
saru=${SARU:-saru}

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT HUP INT TERM

"$saru" build -o "$tmp/mistake" "$root" mistake >/dev/null
hako="$tmp/mistake"

fail() {
    printf 'FAIL: %s\n' "$*" >&2
    exit 1
}

# All the right lines together, with each command ended on its own line.
awk '{ print; print ";" }' "$root/tests/sql/right.txt" >"$tmp/right.sql"
if ! out=$("$hako" "$tmp/right.sql" 2>"$tmp/err"); then
    cat "$tmp/err" >&2
    fail "hako failed on the right lines"
fi
if [ -n "$out" ]; then
    fail "hako rejected a right line: $out"
fi

while IFS= read -r line; do
    msg=$(printf '%s\n;\n' "$line" | sqlite3 :memory: 2>&1 || true)
    case "$msg" in
        *"syntax error"*|*"incomplete input"*|*"unrecognized token"*)
            fail "sqlite3 rejected a right line: $line: $msg"
            ;;
    esac
done <"$root/tests/sql/right.txt"

while IFS= read -r line; do
    printf '%s\n' "$line" >"$tmp/line.sql"
    out=$("$hako" "$tmp/line.sql" 2>"$tmp/err" || true)
    case "$out" in
        *"syntax error"*) ;;
        *) fail "hako accepted a wrong line: $line: $out" ;;
    esac
    msg=$(printf '%s\n;\n' "$line" | sqlite3 :memory: 2>&1 || true)
    case "$msg" in
        *"syntax error"*|*"incomplete input"*|*"unrecognized token"*) ;;
        *) fail "sqlite3 accepted a wrong line: $line: $msg" ;;
    esac
done <"$root/tests/sql/wrong.txt"

printf 'sql tests passed\n'
