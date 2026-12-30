#!/bin/sh
# Wrapper around new-project.ps1 so there is a single implementation. Requires PowerShell 7 (pwsh).
#
# Usage:
#   ./new-project.sh --name my-api --stack node [--base /path] [--full] [--ci]
#                    [--github] [--visibility private] [--no-starter] [--skip-shared-install]

set -e

if ! command -v pwsh >/dev/null 2>&1; then
  printf "Error: PowerShell 7 (pwsh) is required: https://aka.ms/powershell\n" >&2; exit 1
fi

count=$#
while [ "$count" -gt 0 ]; do
  arg="$1"; shift; count=$((count - 1))
  case "$arg" in
    --name)       set -- "$@" -Name ;;
    --stack)      set -- "$@" -Stack ;;
    --base)       set -- "$@" -BasePath ;;
    --full)       set -- "$@" -Full ;;
    --ci)         set -- "$@" -CI ;;
    --no-starter) set -- "$@" -NoStarter ;;
    --skip-shared-install) set -- "$@" -SkipSharedInstall ;;
    --github)     set -- "$@" -GitHubRepo ;;
    --visibility) set -- "$@" -Visibility ;;
    *)            set -- "$@" "$arg" ;;
  esac
done

exec pwsh -NoProfile -File "$(dirname "$0")/new-project.ps1" "$@"
