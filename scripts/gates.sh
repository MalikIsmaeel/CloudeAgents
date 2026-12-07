#!/usr/bin/env bash
# بوابات قابلة للإعداد. gates.conf ملف أوامر موثوق يحرره صاحب المشروع فقط.
set -u

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
config="$script_dir/gates.conf"

if [[ ! -f "$config" ]]; then
  echo "GATES: FAILED (missing $config)" >&2
  exit 1
fi

fail=0
not_run=0
ran=0

trim() {
  local value="$1"
  value="${value#"${value%%[![:space:]]*}"}"
  value="${value%"${value##*[![:space:]]}"}"
  printf '%s' "$value"
}

while IFS=: read -r name cmd || [[ -n "${name:-}${cmd:-}" ]]; do
  name="$(trim "${name:-}")"
  cmd="$(trim "${cmd:-}")"
  [[ -z "$name" || "$name" == \#* ]] && continue

  if [[ -z "$cmd" ]]; then
    echo "$name: Not Run"
    not_run=$((not_run + 1))
    continue
  fi

  echo "== $name: $cmd"
  ran=$((ran + 1))
  # `eval` مقصود لدعم أوامر shell الخاصة بالمشروع؛ لا تشغّل إعداداً غير موثوق.
  if (cd "$script_dir/.." && eval "$cmd"); then
    echo "$name: Passed"
  else
    echo "$name: FAILED"
    fail=1
  fi
done < "$config"

if (( fail != 0 )); then
  echo "GATES: FAILED"
  exit 1
elif (( ran == 0 || not_run != 0 )); then
  echo "GATES: INCOMPLETE (one or more gates are Not Run)"
  exit 2
fi

echo "GATES: PASSED"
exit 0
