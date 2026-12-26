#!/usr/bin/env bash
# Plants one fault after the other in a small demo: check-demos.sh must refuse each one, and pass the demo without a fault.
set -euo pipefail
root=$(git rev-parse --show-toplevel)
work=$(mktemp -d)
trap 'rm -rf "${work:?}"' EXIT
git clone --quiet --no-local "$root" "$work/repo"
rm -f "$work/repo/demos/"*.md
failed=0

try() { # WANTED NAME TEXT, with %b signs; WANTED is a part of the message
  printf '%b' "$3" >"$work/repo/demos/planted.md"
  said=$(env -C "$work/repo" bash "$root/scripts/check-demos.sh" 2>&1) && code=0 || code=1
  if [[ $said != *"$1"* || ($2 == good && $code != 0) || ($2 != good && $code == 0) ]]; then
    echo "$2: exit $code, $said" >&2
    failed=1
  fi
}

run='```console\n$ echo one two\none two\n```\n'
try "1 commands run" good "> First (\`one\`)\n> second (\`two\`)\n\n$run"
while IFS='|' read -r name text; do
  try "form is not known" "$name" "$text\n\n$run"
done <<'EOF'
other-block|```sh\n$ echo a\nb\n```
blank-behind|```console \n$ echo a\nb\n```
tilde-block|~~~\n$ echo a\nb\n~~~
bare-command|$ echo a\nb
indented-command|    $ echo a\n    b
list-command|- $ echo a
html-command|<pre>$ echo a</pre>
block-in-quote|> ```sh\n> $ echo a\n> b\n> ```
command-in-quote|> $ echo a
indented-quote|  > First (`900`)
run-on-quote|> First (`one`)\nand (`900`)
double-backticks|> First (``900``)
code-in-text|It prints `900`
carriage-return|Text\r
EOF
try "not a command" comment-only "\`\`\`console\n\$ # nothing\n\`\`\`\n"
try "not a command" hidden-command "\`\`\`console\n\$ echo ok #\r\$ echo never\nok\n\`\`\`\n"
try "the quote says three" first-quote-line "> First (\`three\`)\n> second (\`two\`)\n\n$run"
try "no block after it" quote-at-end "$run\n> Last\n"
try "no command was run" no-command "# Title\n\n\`\`\`console\n\`\`\`\n"
try "not the recorded one" wrong-output "\`\`\`console\n\$ echo a\nb\n\`\`\`\n"
printf '%b' "$run" >"$work/repo/demos/good.md"
try "no command was run" second-file "# Title\n"
((failed == 0)) && echo "every planted fault was refused"
