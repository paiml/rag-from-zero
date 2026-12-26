#!/usr/bin/env bash
# Runs every "$" line of demos/*.md in a new copy of this commit and compares what it prints with the file, letter by
# letter. Each word in backticks in a quote must stand in the output of the block after it. What was not run is not green.
# The exit code of a command does not count, only what it prints.
set -euo pipefail

root=$(git rev-parse --show-toplevel)
work=$(mktemp -d)
trap 'rm -rf "${work:?}"' EXIT
total=0
shown='^[[:space:]]*[$][[:space:]]'

red() {
  echo "$name: $1" >&2
  exit 1
}

for demo in "$root"/demos/*.md; do
  name=$(basename "$demo" .md)
  copy="$work/$name"
  if grep -q $'\r' "$demo"; then
    red "a line ends with a carriage return"
  fi
  git clone --quiet --no-local "$root" "$copy"
  want=()
  quote=0
  block=0
  count=0
  printed=""
  : >"$work/$name.new"
  while IFS= read -r line || [[ -n $line ]]; do
    if [[ $block == 0 && $line =~ $shown ]]; then
      red "a command outside a console block: $line"
    fi
    if [[ $line == "\$ "* ]]; then
      ((${#line} <= 102)) || red "a command is longer than 100 characters: $line"
      printf '%s\n' "$line" >>"$work/$name.new"
      out=$(env -C "$copy" LC_ALL=C TZ=UTC sh -c "${line:2}" 2>&1 </dev/null) || true
      if [[ -n $out ]]; then
        printf "%s\n" "$out" >>"$work/$name.new"
      fi
      printed+=" ${out//$'\n'/ }"
      count=$((count + 1))
      continue
    fi
    if [[ $block == 0 && $line == '```console' ]]; then
      block=1
      printed=""
    elif [[ $block == 1 && $line == '```' ]]; then
      block=0
      quote=0
      for word in ${want[@]+"${want[@]}"}; do
        [[ " $printed " == *[[:space:]]"$word"[[:space:]]* ]] || red "the quote says $word, the output does not"
      done
      want=()
    elif [[ $line =~ ^[[:space:]]*(\`\`\`|~~~) ]]; then
      red "a block that is not run: $line"
    elif [[ $block == 1 ]]; then
      continue
    elif [[ $line == ">"* ]]; then
      quote=1
      mapfile -t -O "${#want[@]}" want < <(grep -o '`[^`]*`' <<<"$line" | tr -d '`')
    fi
    printf '%s\n' "$line" >>"$work/$name.new"
  done <"$demo"
  ((block == 0)) || red "the last block has no end"
  ((quote == 0)) || red "a quote has no block after it"
  ((count > 0)) || red "no command was run"
  diff -u "$demo" "$work/$name.new" || red "the output is not the recorded one"
  total=$((total + count))
done
echo "$total commands run, every output as recorded"
