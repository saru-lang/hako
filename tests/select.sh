#!/bin/sh
# Checks that hako and sqlite3 give the same answers for a database: each line of
# queries.txt gives the same rows from both, or an error from both.

set -eu

root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
saru=${SARU:-saru}

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT HUP INT TERM

"$saru" build -o "$tmp/hako" "$root" hako >/dev/null
hako="$tmp/hako"
db="$tmp/test.db"
sqlite3 "$db" <"$root/tests/select/setup.sql"

fail() {
    printf 'FAIL: %s\n' "$*" >&2
    exit 1
}

# compare DATABASE QUERY
compare() {
    got=0
    "$hako" "$1" "$2" >"$tmp/hako.out" 2>"$tmp/hako.err" || got=$?
    want=0
    sqlite3 "$1" "$2" >"$tmp/sqlite.out" 2>"$tmp/sqlite.err" || want=$?
    if [ "$want" -ne 0 ]; then
        [ "$got" -eq 1 ] || fail "sqlite3 has an error and hako ends with $got: $2"
        [ -s "$tmp/hako.err" ] || fail "hako does not say what is wrong: $2"
        return
    fi
    if [ "$got" -ne 0 ]; then
        cat "$tmp/hako.err" >&2
        fail "hako ends with $got: $2"
    fi
    if ! cmp -s "$tmp/hako.out" "$tmp/sqlite.out"; then
        diff "$tmp/hako.out" "$tmp/sqlite.out" | head -20 >&2
        fail "answers differ: $2"
    fi
}

while IFS= read -r line; do
    compare "$db" "$line"
done <"$root/tests/select/queries.txt"

# Many rows, so that what takes a step for each pair of rows does not end in time.
big="$tmp/big.db"
sqlite3 "$big" "
    CREATE TABLE t(id INTEGER PRIMARY KEY, a INTEGER, b TEXT, c REAL);
    WITH RECURSIVE n(i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM n WHERE i < 200000)
    INSERT INTO t SELECT i, i * 7919 % 100003, 'name ' || (i * 31 % 5000), i / 8.0 FROM n;
"
for query in \
    "SELECT count(*), sum(a), min(b), max(c) FROM t" \
    "SELECT * FROM t WHERE a % 1000 = 7 ORDER BY b, a DESC" \
    "SELECT b, count(*), sum(c) FROM t GROUP BY b ORDER BY 2 DESC, 1 LIMIT 20" \
    "SELECT count(DISTINCT a), count(DISTINCT b) FROM t" \
    "SELECT DISTINCT b FROM t ORDER BY id DESC LIMIT 10" \
    "SELECT id FROM t ORDER BY a, id LIMIT 5 OFFSET 100000" \
    "SELECT length(group_concat(b)) FROM t"; do
    start=$(date +%s)
    compare "$big" "$query"
    [ $(($(date +%s) - start)) -le 5 ] || fail "too slow: $query"
done

# What another program has not finished changes what the file says, so hako does
# not read it.
refused() {
    status=0
    "$hako" "$db" "SELECT 1" >"$tmp/out" 2>"$tmp/err" || status=$?
    [ "$status" -eq 1 ] || fail "hako ends with $status beside $1"
}
printf 'x' >"$db-journal"
refused "a journal"
printf '\0\0\0\0' >"$db-journal"
compare "$db" "SELECT count(*) FROM k"
rm "$db-journal"
printf 'x' >"$db-wal"
refused "a log"
rm "$db-wal"

printf 'select tests passed\n'
