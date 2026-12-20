#!/bin/sh
# Only run the packaged, authenticated origin with an explicit data source.
set -eu
umask 077
case "${CODEX_HOME:-}" in
  /*) test -d "$CODEX_HOME" || exit 1 ;;
  *) echo "Set an absolute CODEX_HOME." >&2; exit 1 ;;
esac
case "${BONSAI_ACCESS:-}" in
  /*) test -f "$BONSAI_ACCESS" || exit 1 ;;
  *) echo "Set an absolute BONSAI_ACCESS policy path." >&2; exit 1 ;;
esac
cd "$(dirname "$0")"
exec ./Shadow origin
