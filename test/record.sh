#!/usr/bin/env bash
# Exercise the runner interface without granting any release credentials.
set -euo pipefail
cd "$(dirname "$0")/.."
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
export PATH="$temp:$PATH" GITHUB_OUTPUT="$temp/output" CALL="$temp/call"
export WORKSPACE=true CATALOG="$temp/catalog name" DAEMON=http://localhost:1234 TOKEN_FILE="$temp/token"
export RELEASE=false ENTITY='' RELEASE_ID=''
touch "$TOKEN_FILE"
cat > "$temp/frontseat" <<'CLI'
#!/usr/bin/env bash
set -eu
printf '%s\n' "$@" >> "$CALL"
echo "${REPLY:-build_123}"
CLI
chmod +x "$temp/frontseat"
expect() {
  local id=$1
  shift
  : > "$CALL"
  : > "$GITHUB_OUTPUT"
  REPLY=$id bash record.sh
  printf '%s\n' checkout -state "$CATALOG" -record "$DAEMON" -token-file "$TOKEN_FILE" "$@" | diff - "$CALL"
  test "$(cat "$GITHUB_OUTPUT")" = "id=$id"
}
refuse() {
  : > "$CALL"
  : > "$GITHUB_OUTPUT"
  if bash record.sh 2>/dev/null; then echo "Unexpected success" >&2; exit 1; fi
  test ! -s "$CALL"
  test ! -s "$GITHUB_OUTPUT"
}
expect build_123
RELEASE=true ENTITY=app expect rel_123 -release app
RELEASE_ID=rel_123 expect rel_123 -release-id rel_123
RELEASE=true ENTITY=app RELEASE_ID=rel_123 refuse
RELEASE=true refuse
ENTITY=app refuse
WORKSPACE=false refuse
WORKSPACE=typo refuse
TOKEN_FILE='' refuse
CATALOG='' refuse
DAEMON='' refuse
: > "$GITHUB_OUTPUT"
if REPLY=$'build_1\nother=123' bash record.sh 2>/dev/null; then exit 1; fi
test ! -s "$GITHUB_OUTPUT"
