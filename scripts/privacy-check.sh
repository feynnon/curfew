#!/usr/bin/env bash
# Fails if tracked files hold anything personal or secret. Private words (names,
# numbers), one per line, live in ~/.config/momban/private-words, never in the repo.
# With a BASE (origin/main) it also reads what each commit since then added, and its
# message: something taken out again later would still be public.
#
#   scripts/privacy-check.sh [BASE]
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
bad=0
added=$(mktemp); trap 'rm -f "$added"' EXIT
if [[ -n "${1:-}" ]]; then
  git log -p --no-color --no-ext-diff --format='+++ %h%n+%B' "$1..HEAD" -- . ':!scripts/privacy-check.sh' | grep '^+' > "$added" || true
fi
check() {  # PATTERN WHY
  local hits
  hits=$(git grep -nIE -e "$1" -- . ':!scripts/privacy-check.sh' || true)
  hits+=$(grep -IE -e "$1" "$added" | sed 's/^/a commit adds: /' || true)
  if [[ -n "$hits" ]]; then echo "✗ $2:"; echo "$hits" | cut -c1-200 | head -20; bad=1; fi
}
check '(gho_|ghp_|xox[bp]-|sk-[a-zA-Z0-9]{20})' 'token-like strings'
check '/Users/[a-z]+/' 'home directory paths'
words=
for w in momban curfew; do  # curfew: the app's name until 2026-12-29
  if [[ -z "$words" && -s "$HOME/.config/$w/private-words" ]]; then words="$HOME/.config/$w/private-words"; fi
done
if [[ -n "$words" ]]; then
  while IFS= read -r w; do
    [[ -z "$w" || "$w" == \#* ]] && continue
    check "$(printf '%s' "$w" | sed 's/[][\.*^$/]/\\&/g')" "private word"
  done < "$words"
else
  echo "WARNING: no list of private words, so names and numbers were NOT checked. Put them, one per line, into ~/.config/momban/private-words" >&2
fi
[[ $bad -eq 0 ]] && echo "privacy check: clean"
exit $bad
