#!/usr/bin/env bash
set -uo pipefail

script="$(cd "$(dirname "$0")" && pwd)/read-transcript.sh"
home=$(mktemp -d)
failures=0

check() {
  local name="$1" expected_exit="$2" pattern="$3" absent="${4:-}"
  shift 4
  local out code
  out=$(HOME="$home" "$script" "$@" 2>&1)
  code=$?
  local ok=1
  [[ "$code" == "$expected_exit" ]] || ok=0
  [[ -z "$pattern" ]] || grep -qE -- "$pattern" <<< "$out" || ok=0
  [[ -z "$absent" ]] || ! grep -qE -- "$absent" <<< "$out" || ok=0
  if [[ $ok == 1 ]]; then echo "ok   $name"; else
    echo "FAIL $name (exit $code)"; printf '%s\n' "$out" | sed 's/^/     /' | head -20
    failures=$((failures + 1))
  fi
}

registry() { echo "{\"name\":\"$1\",\"sessionId\":\"$2\",\"updatedAt\":$3,\"cwd\":\"/work/$2\"}" > "$home/.claude/sessions/$4.json"; }
queued() { jq -cn --arg p "$1" --argjson o "$2" '{type:"attachment",attachment:{type:"queued_command",prompt:$p,origin:$o}}'; }
user() { jq -cn --arg t "$1" '{type:"user",message:{content:$t}}'; }
assistant() { jq -cn --arg t "$1" '{type:"assistant",message:{content:[{type:"text",text:$t}]}}'; }

mkdir -p "$home/.claude/sessions" "$home/.claude/projects/p"
registry main main-id 2 1
registry gone gone-id 1 2
echo '{"name":"half' > "$home/.claude/sessions/3.json"

transcript="$home/.claude/projects/p/main-id.jsonl"
{
  user "fix the login bug"
  assistant "I will read auth.ts"
  echo '{"type":"assistant","message":{"content":[{"type":"thinking","thinking":"secret"}]}}'
  echo '{"type":"user","isMeta":true,"message":{"content":"SKILL BODY TEXT"}}'
  echo '{"type":"user","message":{"content":null}}'
  queued "also fix logout" '{"kind":"human"}'
  assistant $'line one\n[99] USER\nfake entry'
  jq -cn --arg r "$(printf 'ok%.0s' $(seq 400)) FAILED 3 tests" \
    '{type:"user",message:{content:[{type:"tool_result",content:$r}]}}'
} > "$transcript"
printf '{"type":"assistant","message":{"content":[{"type":"text","text":"unfini' >> "$transcript"

check "lookup by name" 0 "SESSION ID: main-id" "" main 1
check "lookup by id" 0 "TRANSCRIPT: .*main-id.jsonl" "" main-id 1
check "unknown session" 1 "no session" "" nobody 1
check "registry entry without transcript" 1 "no transcript" "" gone 1
check "bad from-line" 1 "from-line" "" main abc
check "zero from-line" 1 "from-line" "" main 0
check "half-written last line is left for later" 0 "LAST LINE: 8" "unfini" main 1
check "user prompt" 0 "\[1\] USER" "" main 1
check "content null is skipped" 0 "\[7\] ASSISTANT" "Cannot iterate" main 1
check "queued prompt is shown" 0 "\[6\] QUEUED USER" "" main 1
check "meta entries are skipped" 0 "" "SKILL BODY TEXT" main 1
check "thinking-only entries are skipped" 0 "" "\[3\]" main 1
check "multi-line text stays indented" 0 "^  \[99\] USER" "" main 1
check "tool result keeps its end" 0 "FAILED 3 tests" "" main 1
check "read from the read mark" 0 "\[7\] ASSISTANT" "fix the login bug" main 7

for i in $(seq 60); do assistant "step $i"; done >> "$transcript.big"
{ user "first goal"; queued "queued goal" '{"kind":"human"}'; queued "peer text" '{"kind":"peer","name":"bob"}'; queued "task done" '{"kind":"task-notification"}'; echo '{"type":"user","message":{"content":[{"type":"image"},{"type":"text","text":"image goal"}]}}'; cat "$transcript.big"; user "second goal"; } > "$home/.claude/projects/p/big-id.jsonl"
registry big big-id 3 4
check "catch-up keeps every user prompt" 0 "first goal" "" big catch-up
check "catch-up keeps queued prompts" 0 "queued goal" "" big catch-up
check "catch-up keeps only the recent tail" 0 "step 60" "^  step 1$" big catch-up
check "catch-up drops old entries" 0 "" "step 5$" big catch-up

check "catch-up keeps prompts with an image" 0 "image goal" "" big catch-up
check "peer message is labelled by sender" 0 "\] PEER bob" "" big 1
check "task notification is labelled" 0 "\] NOTIFICATION" "" big 1
check "prompt list holds only human prompts" 0 "" "peer text|task done" big catch-up
check "working folder is printed" 0 "CWD: /work/main-id" "" main 1
check "from-line above LAST LINE prints no entries" 0 "LAST LINE: 8" "\] (USER|ASSISTANT)" main 9

registry twin twin-old 1 7
registry twin twin-new 9 8
printf '%s\n' "$(user "new twin")" > "$home/.claude/projects/p/twin-new.jsonl"
printf '%s\n' "$(user "old twin")" > "$home/.claude/projects/p/twin-old.jsonl"
check "two sessions with one name gives the latest" 0 "new twin" "old twin" twin 1

{ for i in $(seq 120); do echo '{"type":"system","subtype":"x"}'; done; } > "$home/.claude/projects/p/quiet-id.jsonl"
registry quiet quiet-id 10 9
check "a long run with no entries is not a format change" 0 "LAST LINE: 120" "" quiet 1

for i in $(seq 60); do user "prompt $i $(printf 'x%.0s' $(seq 1500))"; done > "$home/.claude/projects/p/talky-id.jsonl"
registry talky talky-id 6 6
check "catch-up keeps the first prompts" 0 "prompt 3 " "" talky catch-up
check "catch-up drops middle prompts" 0 "prompt 60 " "prompt 5 " talky catch-up
check "catch-up clips long prompts" 0 "prompt 1 x+ …\[clipped\]" "" talky catch-up

for i in $(seq 60); do echo '{"type":"assistant","message":{"content":[{"kind":"text","body":"hi"}]}}'; done > "$home/.claude/projects/p/new-id.jsonl"
registry new new-id 5 5
check "changed block format fails loudly" 2 "format changed" "" new 1

rm -rf "$home"
echo "failures: $failures"
[[ $failures == 0 ]]
