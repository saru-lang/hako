# hako

hako is a SQL database in a single file, within the program that uses it. It reads and writes the [file format of SQLite](https://www.sqlite.org/fileformat2.html).

`hako FILE` prints the commands that made the tables, indexes, views and triggers of a database, and `hako FILE SQL` prints the rows that a `SELECT` gives, for one table so far. It is written in [Saru](https://github.com/saru-lang/saru): `saru build -o hako . hako` builds it, and `./hako FILE` runs it. [Issue 1](https://github.com/saru-lang/hako/issues/1) says what it is to be, and it has no ties to the project whose format or commands it follows.

## License

[Apache 2.0](LICENSE)
