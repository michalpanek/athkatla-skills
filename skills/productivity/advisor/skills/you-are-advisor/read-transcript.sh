#!/usr/bin/env bash
set -euo pipefail

usage="usage: read-transcript.sh <session-name-or-id> <from-line | catch-up>"
session="${1:?$usage}"
position="${2:?$usage}"
catch_up_tail=40
first_prompts=3
last_prompts=20

fail() { echo "$2" >&2; exit "$1"; }

[[ "$position" == "catch-up" || "$position" =~ ^[1-9][0-9]*$ ]] ||
  fail 1 "from-line must be a positive number or catch-up: $position"

registry_entries() {
  for file in ~/.claude/sessions/*.json; do
    jq -c '{name, sessionId, updatedAt, cwd}' "$file" 2>/dev/null || true
  done
}

entry=$(registry_entries | jq -cs --arg s "$session" \
  'map(select(.name == $s or .sessionId == $s)) | sort_by(.updatedAt) | last // empty')
[[ -n "$entry" ]] || fail 1 "no session with name or id $session"
session_id=$(jq -r '.sessionId' <<< "$entry")
session_cwd=$(jq -r '.cwd // "unknown"' <<< "$entry")

transcript=$( (ls ~/.claude/projects/*/"$session_id".jsonl 2>/dev/null || true) | head -1)
[[ -n "$transcript" ]] || fail 1 "no transcript file for session $session_id"

last_line=$(wc -l < "$transcript" | tr -d ' ')

defs='
  def clip(n): tostring | if length > n then .[:n/2] + " …[clipped]… " + .[-(n/2):] else . end;
  def indent: gsub("\n"; "\n  ");
  def result_text: if type == "array" then map(.text? // "") | join(" ") else (. // "") end;
  def block:
    if .type == "text" then "  " + (.text | clip($text_clip) | indent)
    elif .type == "tool_use" then "  TOOL " + .name + " " + (.input | tojson | clip(600))
    elif .type == "tool_result" then "  RESULT " + (.content | result_text | clip(600) | indent)
    else empty end;
  def body:
    if .type == "attachment" then "  " + (.attachment.prompt | tostring | clip($text_clip) | indent)
    else (.message.content // []) | if type == "string" then "  " + (clip($text_clip) | indent) else .[] | block end
    end;
  def relevant:
    (.type == "user" or .type == "assistant" or (.type == "attachment" and .attachment.type == "queued_command"))
    and (.isMeta | not);
  def origin_kind: .attachment.origin.kind // "human";
  def entry_label:
    if .type != "attachment" then .type | ascii_upcase
    elif origin_kind == "human" then "QUEUED USER"
    elif origin_kind == "peer" then "PEER " + (.attachment.origin.name // "unknown")
    elif origin_kind == "task-notification" then "NOTIFICATION"
    else origin_kind | ascii_upcase end;
  def human_prompt:
    relevant and
    if .type == "attachment" then origin_kind == "human"
    else .type == "user" and (.message.content | type == "string" or (type == "array" and all(.[]; .type != "tool_result")))
    end;
  def readable_content:
    (.type == "user" or .type == "assistant") and (.isMeta | not) and .message.content != null
    and ((.message.content | type == "array" and all(.[]; .type == "thinking")) | not);
'
render="$defs"'
  .line as $line | .entry | select(relevant) | [body] as $lines | select($lines | length > 0)
  | "[\($line)] \(entry_label)", $lines[]
'

numbered_entries() {
  sed -n "${1},${last_line}p" "$transcript" |
    jq -c --argjson from "$1" '{line: (input_line_number + $from - 1), entry: .}'
}

user_prompts() {
  numbered_entries 1 |
    jq -c "$defs"'select(.entry | human_prompt)'
}

if [[ "$position" == "catch-up" ]]; then
  prompts=$(user_prompts |
    jq -cs --argjson f "$first_prompts" --argjson l "$last_prompts" '(.[:$f] + (.[$f:] | .[-$l:]))[]' |
    jq -r --argjson text_clip 1000 "$render")
  recent=$(numbered_entries 1 | jq -c "$defs"'select(.entry | relevant)' | tail -n "$catch_up_tail" |
    jq -r --argjson text_clip 4000 "$render")
  output=$(printf 'USER PROMPTS (first %s, last %s):\n%s\nLAST %s ENTRIES:\n%s' \
    "$first_prompts" "$last_prompts" "$prompts" "$catch_up_tail" "$recent")
  from_line=1
else
  from_line="$position"
  output=""
  (( from_line > last_line )) || output=$(numbered_entries "$from_line" | jq -r --argjson text_clip 4000 "$render")
fi

body_lines=$(printf '%s\n' "$output" | awk '/^  /' | wc -l | tr -d ' ')
if (( body_lines == 0 && from_line <= last_line )); then
  content_entries=$(numbered_entries "$from_line" | jq -c "$defs"'select(.entry | readable_content)' | wc -l | tr -d ' ')
  (( content_entries == 0 )) ||
    fail 2 "transcript format changed: $content_entries entries with content, none readable"
fi

echo "SESSION ID: $session_id"
echo "TRANSCRIPT: $transcript"
echo "CWD: $session_cwd"
echo "LAST LINE: $last_line"
printf '%s\n' "$output"
