#!/usr/bin/env bash
# The runner owns the prepared workspace, its credentials and the daemon.
set -euo pipefail
fail() { echo "frontseat-action: $1" >&2; exit 1; }
[[ "$WORKSPACE" == true ]] || fail "Workspace inputs require workspace: true"
[[ -n "$CATALOG" && -n "$DAEMON" && -n "$TOKEN_FILE" ]] ||
  fail "Set checkout-state, daemon-url and token-file for a named workspace"
[[ -f "$TOKEN_FILE" && -r "$TOKEN_FILE" ]] || fail "Cannot read the daemon token file"
args=(-state "$CATALOG" -record "$DAEMON" -token-file "$TOKEN_FILE")
case "$RELEASE" in
  true)
    [[ -z "$RELEASE_ID" && -n "$ENTITY" ]] ||
      fail "A new release needs an entity and cannot also import a release ID"
    args+=(-release "$ENTITY")
    ;;
  false)
    [[ -z "$ENTITY" ]] || fail "Only set entity when starting a release"
    if [[ -n "$RELEASE_ID" ]]; then
      args+=(-release-id "$RELEASE_ID")
    fi
    ;;
  *) fail "release must be true or false" ;;
esac
id=$(frontseat checkout "${args[@]}")
if [[ -n "$RELEASE_ID" || "$RELEASE" == true ]]; then
  [[ "$id" =~ ^rel_[a-zA-Z0-9]+$ && ( -z "$RELEASE_ID" || "$id" == "$RELEASE_ID" ) ]] ||
    fail "Expected the recorded release ID"
else
  [[ "$id" =~ ^build_[a-zA-Z0-9]+$ ]] || fail "Expected a recorded build ID"
fi
printf 'id=%s\n' "$id" >> "$GITHUB_OUTPUT"
