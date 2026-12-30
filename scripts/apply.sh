#!/bin/sh
# Wrapper around apply.ps1 so there is a single implementation. Requires PowerShell 7 (pwsh).
#
# Usage:
#   ./apply.sh --target /path/to/project [--stack node|python|dotnet] [--full] [--ci]
#              [--force] [--dry-run] [--backup]

set -e

if ! command -v pwsh >/dev/null 2>&1; then
  printf "Error: PowerShell 7 (pwsh) is required: https://aka.ms/powershell\n" >&2; exit 1
fi

count=$#
while [ "$count" -gt 0 ]; do
  arg="$1"; shift; count=$((count - 1))
  case "$arg" in
    --target)  set -- "$@" -TargetPath ;;
    --stack)   set -- "$@" -Stack ;;
    --full)    set -- "$@" -Full ;;
    --ci)      set -- "$@" -CI ;;
    --force)   set -- "$@" -Force ;;
    --dry-run) set -- "$@" -DryRun ;;
    --backup)  set -- "$@" -Backup ;;
    *)         set -- "$@" "$arg" ;;
  esac
done

exec pwsh -NoProfile -File "$(dirname "$0")/apply.ps1" "$@"
