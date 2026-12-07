#!/usr/bin/env bash
# يسجل تشغيل مهمة ثم يشغل البوابات. لا ينشئ فرعاً ولا يدمج أو يدفع أو ينشر.
set -uo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd -- "$script_dir/.." && pwd)"
task_arg="${1:-}"
mode="${2:-agentic}"

if [[ -z "$task_arg" ]]; then
  echo "Usage: bash scripts/run-task.sh .ai-work/tasks/task-name.md [baseline|agentic]" >&2
  exit 64
fi

if [[ "$task_arg" == /* ]]; then
  task_file="$task_arg"
else
  task_file="$repo_root/$task_arg"
fi

if [[ ! -f "$task_file" ]]; then
  echo "Task file not found: $task_file" >&2
  exit 66
fi

cd "$repo_root"
branch="$(git branch --show-current 2>/dev/null || true)"
if [[ -z "$branch" ]]; then
  echo "Could not determine Git branch; run this from a Git repository." >&2
  exit 69
fi
if [[ "$branch" == "main" || "$branch" == "master" ]]; then
  echo "Refusing task run on protected branch '$branch'. Use a disposable experiment branch." >&2
  exit 77
fi

task_name="$(basename "$task_file")"
task_slug="${task_name%.*}"
task_slug="$(printf '%s' "$task_slug" | tr -cs '[:alnum:]_.-' '-')"
start="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
run_id="$(date -u +%Y%m%dT%H%M%SZ)_$task_slug"
run_dir="$repo_root/.ai-work/runs/$run_id"
mkdir -p "$run_dir"
cp -- "$task_file" "$run_dir/task.md"

{
  printf 'task=%s\n' "$task_name"
  printf 'mode=%s\n' "$mode"
  printf 'start=%s\n' "$start"
  printf 'branch=%s\n' "$branch"
  printf 'commit=%s\n' "$(git rev-parse --short HEAD 2>/dev/null || printf 'unknown')"
  printf '\n-- git status before --\n'
  git status --short 2>&1 || true
} > "$run_dir/run.txt"

set +e
bash "$script_dir/gates.sh" > "$run_dir/gates.log" 2>&1
gate_code=$?
set -e
cat "$run_dir/gates.log"

end="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
if (( gate_code == 0 )); then
  gates_result="Passed"
elif (( gate_code == 2 )); then
  gates_result="Incomplete"
else
  gates_result="Failed"
fi

{
  printf '\nend=%s\n' "$end"
  printf 'gates_result=%s\n' "$gates_result"
  printf '\n-- git status after --\n'
  git status --short 2>&1 || true
} >> "$run_dir/run.txt"

csv_escape() {
  local value="$1"
  value="${value//\"/\"\"}"
  printf '"%s"' "$value"
}

metrics="$repo_root/.ai-work/metrics.csv"
if [[ ! -f "$metrics" ]]; then
  printf 'task,mode,start,end,gates_result,reviewer_findings,human_fixes,cost,notes\n' > "$metrics"
fi
{
  csv_escape "$task_name"; printf ','
  csv_escape "$mode"; printf ','
  csv_escape "$start"; printf ','
  csv_escape "$end"; printf ','
  csv_escape "$gates_result"; printf ',,,,'
  printf '\n'
} >> "$metrics"

echo "Run record: $run_dir"
echo "Metrics row added. Fill reviewer_findings, human_fixes, cost, and notes after review."
exit "$gate_code"
