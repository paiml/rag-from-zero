# How pmat query finds code

Runs at this commit. The search tool is pmat 3.75.1.

> First, it cuts the whole repository into pieces: every function and every type. This one has ninety-four. (`94`)

```console
$ pmat query "search films" --summary 2>&1 | grep -o 'Index: [0-9]* functions in [0-9]* files'
Index: 94 functions in 9 files
```

> Fifty pieces match at least one of the two words. (`50`)

```console
$ pmat query "search films" --limit 200 --format json 2>/dev/null | jq length
50
```

> The tests go too. Thirty-two are left. (`32`)

```console
$ pmat query "search films" --exclude-tests --limit 200 --format json 2>/dev/null | jq length
32
```

> What you get is a short list: the best match first, with its file, its line numbers, and its quality grade. (`run_aprender`, `A+`)

```console
$ pmat query "search films" --exclude-tests --limit 3 --summary --no-docs 2>/dev/null >found.txt
$ grep '^[0-9]' found.txt
1. crates/vec-cli/src/main.rs:96 - run_aprender
2. crates/vec-qdrant/src/lib.rs:145 - upsert_films
3. crates/vec-cli/src/main.rs:119 - run_qdrant
$ grep -o 'TDG: [^|]*[^| ]' found.txt
TDG: A+ (95.5)
TDG: A+ (98.5)
TDG: A+ (95.5)
```
