#!/usr/bin/env bash
set -euo pipefail

usage="usage: run_macos.sh [--plan idle,replay,day,onboarding,fullscreen] [--size WIDTHxHEIGHT] [--seconds N] [--float]"
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
bench="$root/build/bench/macos/Field Notes Bench.app"
executable="$bench/Contents/MacOS/Field Notes"

plan=""
size=""
seconds=""
window="normal"
while (($#)); do
  case "$1" in
    --plan)
      [[ $# -ge 2 && "$2" =~ ^[a-z]+(,[a-z]+)*$ ]] || { echo "$usage" >&2; exit 2; }
      plan="$2"
      shift 2
      ;;
    --size)
      [[ $# -ge 2 && "$2" =~ ^[1-9][0-9]{0,5}x[1-9][0-9]{0,5}$ ]] || { echo "$usage" >&2; exit 2; }
      size="$2"
      shift 2
      ;;
    --seconds)
      [[ $# -ge 2 && "$2" =~ ^[1-9][0-9]{0,5}$ ]] || { echo "$usage" >&2; exit 2; }
      seconds="$2"
      shift 2
      ;;
    --float)
      window="float"
      shift
      ;;
    *)
      echo "$usage" >&2
      exit 2
      ;;
  esac
done

if [[ ! -x "$executable" ]]; then
  echo "No bench app at $bench; build it with tool/bench/build_macos.sh." >&2
  exit 1
fi

environment=("BENCH_WINDOW=$window")
[[ -n "$plan" ]] && environment+=("BENCH_PLAN=$plan")
[[ -n "$size" ]] && environment+=("BENCH_SIZE=$size")
[[ -n "$seconds" ]] && environment+=("BENCH_SECONDS=$seconds")

output="$(mktemp -t fn_bench_run)"
trap 'rm -f "$output"' EXIT
status=0
env "${environment[@]}" "$executable" </dev/null >"$output" || status=$?
sed -n 's/^BENCH_RESULT //p' "$output"
exit "$status"
