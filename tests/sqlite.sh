#!/bin/sh
# Makes databases with sqlite3 and checks that hako prints their commands.

set -eu

root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
saru=${SARU:-saru}

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT HUP INT TERM

"$saru" build -o "$tmp/hako" "$root" hako >/dev/null
hako="$tmp/hako"

fail() {
    printf 'FAIL: %s\n' "$*" >&2
    exit 1
}

check_db() {
    db=$1
    if ! "$hako" "$db" >"$tmp/out" 2>"$tmp/err"; then
        cat "$tmp/err" >&2
        fail "hako failed on $db"
    fi
    sqlite3 "$db" "SELECT sql || ';' FROM sqlite_schema WHERE sql <> '' ORDER BY rowid" >"$tmp/want"
    if ! cmp -s "$tmp/out" "$tmp/want"; then
        printf '%s\n' "--- hako ---" >&2
        cat "$tmp/out" >&2
        printf '%s\n' "--- sqlite3 ---" >&2
        cat "$tmp/want" >&2
        fail "output differs for $db"
    fi
}

# An empty file is a database without tables.
: >"$tmp/empty.db"
check_db "$tmp/empty.db"

# One table.
sqlite3 "$tmp/one.db" "CREATE TABLE t(a INTEGER, b TEXT);"
check_db "$tmp/one.db"

# Tables with indexes, a view and a trigger.
sqlite3 "$tmp/mixed.db" "
    CREATE TABLE a(id INTEGER PRIMARY KEY, v TEXT);
    CREATE TABLE b(x INTEGER, y REAL);
    CREATE INDEX ia ON a(v);
    CREATE UNIQUE INDEX ib ON b(x);
    CREATE VIEW av AS SELECT id, v FROM a;
    CREATE TRIGGER tr AFTER INSERT ON a BEGIN
        INSERT INTO b(x, y) VALUES (NEW.id, 0.0);
    END;
"
check_db "$tmp/mixed.db"

# Page sizes 512, 4096 and 65536.
for size in 512 4096 65536; do
    db="$tmp/page$size.db"
    sqlite3 "$db" "
        PRAGMA page_size=$size;
        VACUUM;
        CREATE TABLE t(a INTEGER, b TEXT);
        CREATE INDEX it ON t(b);
    "
    check_db "$db"
done

# At least 2000 tables with page size 512, so the tree of the schema has inner pages.
{
    printf 'PRAGMA page_size=512;\nVACUUM;\nBEGIN;\n'
    i=0
    while [ "$i" -lt 2000 ]; do
        printf 'CREATE TABLE t%04d(a INTEGER);\n' "$i"
        i=$((i + 1))
    done
    printf 'COMMIT;\n'
} | sqlite3 "$tmp/many.db"
check_db "$tmp/many.db"

# A table whose CREATE command is longer than 20000 bytes.
{
    printf 'CREATE TABLE big('
    i=0
    while [ "$i" -lt 700 ]; do
        if [ "$i" -gt 0 ]; then
            printf ','
        fi
        printf 'long_column_name_%04d INTEGER' "$i"
        i=$((i + 1))
    done
    printf ');\n'
} | sqlite3 "$tmp/long.db"
if [ "$(sqlite3 "$tmp/long.db" "SELECT length(sql) FROM sqlite_schema WHERE name = 'big'")" -le 20000 ]; then
    fail "long table command is too short"
fi
check_db "$tmp/long.db"

# A damaged file must end within 5 seconds with exit code 0 or 1, never by a signal.
run_damaged() {
    "$hako" "$1" >/dev/null 2>&1 &
    pid=$!
    n=0
    while kill -0 "$pid" 2>/dev/null; do
        if [ "$n" -ge 50 ]; then
            kill -9 "$pid" 2>/dev/null || true
            wait "$pid" 2>/dev/null || true
            fail "hako took too long on $1"
        fi
        sleep 0.1
        n=$((n + 1))
    done
    status=0
    wait "$pid" || status=$?
    if [ "$status" -ne 0 ] && [ "$status" -ne 1 ]; then
        fail "hako ended with status $status on $1"
    fi
}

# Cut a small database to one page.
dd if="$tmp/one.db" of="$tmp/cut.db" bs=4096 count=1 2>/dev/null
run_damaged "$tmp/cut.db"

# Overwrite bytes at 200 places chosen by a fixed seed in copies of a small database.
small="$tmp/one.db"
size=$(wc -c <"$small" | tr -d ' ')
awk -v size="$size" 'BEGIN {
    seed = 12345
    for (i = 0; i < 200; i++) {
        seed = (seed * 75 + 74) % 65537
        printf "%d\n", seed % size
    }
}' >"$tmp/positions"
printf '\377' >"$tmp/ff"
while read -r pos; do
    cp "$small" "$tmp/broken.db"
    dd if="$tmp/ff" of="$tmp/broken.db" bs=1 seek="$pos" conv=notrunc 2>/dev/null
    run_damaged "$tmp/broken.db"
done <"$tmp/positions"

# A file of text is no database.
printf 'this is not a database\n' >"$tmp/text.txt"
status=0
"$hako" "$tmp/text.txt" >/dev/null 2>"$tmp/err" || status=$?
if [ "$status" -ne 1 ]; then
    fail "text file gave status $status"
fi
if ! grep -F "it is no database" "$tmp/err" >/dev/null; then
    cat "$tmp/err" >&2
    fail "text file did not say it is no database"
fi

printf 'sqlite tests passed\n'
