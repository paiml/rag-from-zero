#!/usr/bin/env bash
# Runs every "$" line of demos/*.md in a new copy of this commit and compares what it prints with the file, letter by
# letter. Each word in backticks in a quote must stand in the output of the block after it. What was not run is not green.
# The exit code of a command does not count, only what it prints. A demo file has one closed form: outside a block a
# line is empty, a heading, a quote, plain text or the start of a console block. Every other line is refused.
set -euo pipefail

root=$(git rev-parse --show-toplevel)
work=$(mktemp -d)
trap 'rm -rf "${work:?}"' EXIT
total=0
plain=$'[^`<>$\\\\\r]' # no code, no HTML, no command, no escape, no carriage return
heading="^#{1,6} $plain+\$"
text="^[A-Za-z]$plain*\$"
quoted="^> [A-Za-z]$plain*(\`[^\`\\]+\`$plain+)*(\`[^\`\\]+\`)?\$"

red() {
  echo "$name: $1" >&2
  exit 1
}

for demo in "$root"/demos/*.md; do
  name=$(basename "$demo" .md)
  copy="$work/$name"
  git clone --quiet --no-local "$root" "$copy"
  want=()
  before=other
  quote=0
  block=0
  count=0
  printed=""
  : >"$work/$name.new"
  while IFS= read -r line || [[ -n $line ]]; do
    if [[ $block == 1 && $line == "\$ "* ]]; then
      [[ $line =~ ^..[a-z] && $line != *$'\r'* ]] || red "not a command: $line"
      ((${#line} <= 102)) || red "a command is longer than 100 characters: $line"
      printf '%s\n' "$line" >>"$work/$name.new"
      out=$(env -C "$copy" LC_ALL=C TZ=UTC sh -c "${line:2}" 2>&1 </dev/null) || true
      [[ -z $out ]] || printf "%s\n" "$out" >>"$work/$name.new"
      printed+=" ${out//$'\n'/ }"
      count=$((count + 1))
      continue
    elif [[ $block == 1 && $line == '```' ]]; then
      block=0
      quote=0
      for word in ${want[@]+"${want[@]}"}; do
        [[ " $printed " == *[[:space:]]"$word"[[:space:]]* ]] || red "the quote says $word, the output does not"
      done
      want=()
    elif [[ $block == 1 && $line != *'```'* ]]; then
      continue # recorded output: the comparison at the end finds every difference
    elif [[ $block == 0 && $line == '```console' ]]; then
      block=1
      printed=""
      before=other
    elif [[ $block == 0 && $line =~ $quoted ]]; then
      before=quote
      quote=1
      mapfile -t -O "${#want[@]}" want < <(grep -o '`[^`]*`' <<<"$line" | tr -d '`')
    elif [[ $block == 0 && (-z $line || $line =~ $heading || ($before == other && $line =~ $text)) ]]; then
      before=other
    else
      red "this file form is not known: $line"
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
