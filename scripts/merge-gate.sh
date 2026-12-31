#!/usr/bin/env bash
# What a branch passes before it goes onto main. Run it in the branch's checkout.
#
#   scripts/merge-gate.sh [BASE]        # BASE defaults to origin/main
set -uo pipefail
cd "$(git rev-parse --show-toplevel)"
base="${1:-origin/main}"
failed=()
run() {  # NAME COMMAND...
  local name="$1" out; shift
  printf '%-34s' "$name"
  if out=$("$@" 2>&1); then echo ok; grep -E '^(WARNING|SKIPPED)' <<<"$out" | sed 's/^/  /'; else echo FAIL; echo "$out" | tail -25 | sed 's/^/  /'; failed+=("$name"); fi
}
clean() { [[ -z "$(git status --porcelain)" ]] || { git status --short; return 1; }; }
main_is_in() { git merge-base --is-ancestor "$base" HEAD || { echo "bring $base in first: git rebase $base"; return 1; }; }
authors() {
  local wrong; wrong=$(git log "$base..HEAD" --format='%h %ae' | grep -v '@users.noreply.github.com$')
  [[ -z "$wrong" ]] || { echo "commits with a private address:"; echo "$wrong"; return 1; }
}
extension() { local o; o=$(cd extension && npm test 2>&1) || { echo "$o"; return 1; }; ! grep FAIL <<<"$o"; }

run "everything is committed" clean
run "main is in the branch" main_is_in
run "nothing private, in any commit" scripts/privacy-check.sh "$base"
run "commit authors" authors
run "colours, type and contrast" scripts/tokens.py --check
run "build and tests" scripts/build.sh
run "every sequence, one step deeper" build/momban-tests --only walk --deeper 1
run "from curfew to Momban" Tests/migration.sh
if [[ -e extension/node_modules ]]; then run "Chrome extension" extension
else run "Chrome extension" bash -c 'echo "no extension/node_modules: cd extension && npm install"; exit 1'; fi
if (( ${#failed[@]} )); then echo "not ready: ${failed[*]}" >&2; exit 1; fi
echo "ready to merge"
