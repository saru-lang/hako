# hako

hako is a SQL database in a single file, in the format of SQLite, written in [Saru](https://github.com/saru-lang/saru). [Issue 1](https://github.com/saru-lang/hako/issues/1) says what it is to be. Read `skills/saru/SKILL.md` in the repository of Saru, and its `references/proofs.md`, before you write any code here.

## Who writes what

Each directory is a module. Its `spec.sa` says what it promises, and is written apart from the code. Whoever writes the code changes no `spec.sa`. A promise that is wrong or cannot be kept is reported with the reason, because one that is weakened to fit the code says nothing.

The code, the proofs and lemmas go into the other files of the module.

## Checks

Build `saru` from its `main` branch, and run these in the root of the repository:

```sh
saru fmt --check .
saru check .
sh tests/sqlite.sh
sh tests/sql.sh
sh tests/values.sh
sh tests/select.sh
```

`saru check .` proves all modules that the root uses, and is done when it ends with `0 failed`. `--only FUNCTION` proves one function, such as `--only tree.rows`. A module that uses another one of this repository can only be checked from the root.

A proof shows that the code does what `spec.sa` says. That `spec.sa` says what SQLite does is shown by four scripts, and a change in behavior adds a case to one of them. `tests/sqlite.sh` makes databases with `sqlite3` and compares the answers. `tests/sql.sh` checks that both accept each line of `tests/sql/right.txt` and find a syntax error in each line of `tests/sql/wrong.txt`. `tests/values.sh` checks that both print the same answers to the expressions of `tests/values/right.txt` and report an error for each line of `tests/values/wrong.txt`. `tests/select.sh` checks that both give the same rows, or an error, for each line of `tests/select/queries.txt` and the tables of `tests/select/setup.sql`.
