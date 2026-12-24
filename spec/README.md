# What hako is

This is a draft until the first feature is built.

hako is a SQL database in a single file, within the program that uses it. It reads and writes the [file format of SQLite](https://www.sqlite.org/fileformat2.html).

## What it does

In this order: reading tables and indexes of existing files; writing by one process, with a journal and recovery after a crash; the usual `SELECT`, `INSERT`, `UPDATE`, `DELETE` and joins; several processes at once, and the write-ahead log.

## What it does not do

The C interface of SQLite, its loadable extensions, and a server.

## What is to be proved

No file, however damaged, makes it read outside of its data or run for ever. Later, that what was committed survives a loss of power.
