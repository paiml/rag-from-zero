#!/usr/bin/env bash
# Runs every "$" line of demos/*.md in a new copy of this commit and compares what it prints with the file, letter by
# letter. Each word in backticks in a quote must stand in the output of its block. What was not run is not green.
set -euo pipefail

root=$(git rev-parse --show-toplevel)
work=$(mktemp -d)
trap 'rm -rf "${work:?}"' EXIT
count=0

for demo in "$root"/demos/*.md; do
  name=$(basename "$demo" .md)
  copy="$work/$name"
  git clone --quiet --no-local "$root" "$copy"
  want=()
  block=0
  printed=""
  : >"$work/$name.new"
  while IFS= read -r line; do
    if [[ $block == 1 && $line == "\$ "* ]]; then
      if ((${#line} > 102)); then
        echo "$name: a command is longer than 100 characters: $line" >&2
        exit 1
      fi
      printf '%s\n' "$line" >>"$work/$name.new"
      out=$(env -C "$copy" LC_ALL=C TZ=UTC sh -c "${line:2}" 2>&1 </dev/null) || true
      if [[ -n $out ]]; then
        printf "%s\n" "$out" >>"$work/$name.new"
      fi
      printed+=" ${out//$'\n'/ }"
      count=$((count + 1))
      continue
    fi
    if [[ $line == '```console' ]]; then
      block=1
      printed=""
    elif [[ $line == '```' ]]; then
      block=0
      for word in ${want[@]+"${want[@]}"}; do
        if [[ " $printed " != *[[:space:]]"$word"[[:space:]]* ]]; then
          echo "$name: the quote says $word, the output does not" >&2
          exit 1
        fi
      done
      want=()
    elif [[ $block == 1 ]]; then
      continue
    elif [[ $line == "> "* ]]; then
      mapfile -t want < <(grep -o '`[^`]*`' <<<"$line" | tr -d '`')
    fi
    printf '%s\n' "$line" >>"$work/$name.new"
  done <"$demo"
  if ! diff -u "$demo" "$work/$name.new"; then
    echo "$name: the output is not the recorded one" >&2
    exit 1
  fi
done

if ((count == 0)); then
  echo "no demo was run" >&2
  exit 1
fi
echo "$count commands run, every output as recorded"
