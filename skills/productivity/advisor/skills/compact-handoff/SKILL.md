---
name: compact-handoff
description: Hand-off before a compaction. Writes a file with the state that the session needs to continue, names other sessions to ask such as the advisor, and gives a /compact line that keeps it. Use when the user is about to compact, or asks to prepare the session for compaction.
argument-hint: "[next phase, for example: implement the tickets]"
---

# compact-handoff

The user will compact this session. The summary of a compaction loses detail: the user's exact words, the reasons for decisions, the paths, and the other sessions that can help. This skill writes a **hand-off**: a file that holds the state of the session, and a `/compact` line that keeps the path of the file in the summary.

The reader of the hand-off is the **cold reader**: you, after the compaction, with only the summary and this file. Write each line for the cold reader. The cold reader does not remember the conversation. A word such as "the plan", "the fix" or "as discussed" means nothing to it. Give the path, the name or the quote.

`$ARGUMENTS` names the next phase, for example "implement the tickets". When it is empty, take the next phase from the conversation.

## Step 1: Find the hand-off file

Use the first match:

1. A `PROGRESS.md` that this session made or updated (the `orchestrate` skill writes one in `.agents/specs/<task>/`). Update it: keep its sections and add the sections of Step 3 that it does not have.
2. The folder of the task files that this session made (spec, plan, tickets). Write `HANDOFF.md` in that folder.
3. Else write `HANDOFF.md` in the scratchpad folder of this session.

Done when: you have one absolute path for the hand-off file.

## Step 2: Find the other sessions

Other sessions keep their full context through your compaction. They can answer what the summary lost. Collect each of them:

- `ListAgents`: the first line is your own session name. Keep each session and subagent that this conversation sent a message to or got a message from. Keep each other session whose name ties it to this task.
- When `HC_TERMINAL_ID` is set, run `herdr-app ls` and record the Herdr terminal ID of each kept session.
- `CronList`, and each background task that this session started and that still runs: a `loop` watch, a `Monitor`, a background command.

For each session, record its role, what it knows, and when to ask it. An **advisor** (a session that runs `you-are-advisor`) is the most important one. It holds the whole conversation, the open blocker and risk numbers, and the review history. The cold reader must ask the advisor:

- each fact that the hand-off does not settle, before it guesses;
- for review mode on each finished ticket, before it marks the ticket done;
- for plan mode before a change to the plan.

Done when: each kept session has a name, an address and an "ask when" rule, or you found no other session.

## Step 3: Write the hand-off

Write these sections. Quote the user verbatim where the section says so. Give an absolute or repo-relative path for each file.

```markdown
# Hand-off: <task title>

Written: <date and time>, before compaction. Session: <your session name>.

## First actions after compaction
1. Read this file in full.
2. Read <each file that the next step needs, in order>.
3. Run `git status` and `git log -5`, and compare them with "Working state".
4. Send a short note to <advisor name>: compaction done, next step is <next step>.

## Goal
<the task in the user's words, quoted, with the ticket link when there is one>

## User rules for this task
- "<verbatim instruction or preference that the user gave in this session>"

## Task files
- <path>: <role: spec, plan, ticket N of M, ADR>. Status: <todo, in progress, done>.

## Next step
<the next phase from $ARGUMENTS, broken into the first concrete action. Name the ticket, the file and the test to write first.>

## Done
- <step>. Evidence: <commit, test command and result, or path:line>

## Decisions
- <decision>. Reason: <why>. Rejected: <the alternative and why it lost>

## Learnings
- <a fact that cost effort to find: a command that works, a trap, a wrong path that failed and why>

## Open questions
1. <question>. Ask: <user or session name>

## Working state
Branch: <branch>. Worktree: <path>. Base commit: <sha>. Uncommitted: <files, or none>.

## Sessions
- <name> (<role>). Address: <ListAgents name, Herdr terminal ID>. Knows: <what>. Ask when: <rule>. Open items: <advisor item numbers>.

## Background jobs
- <cron job ID, loop or monitor>: <what it does, and when to stop it>
```

Write `none` under an empty section. Leave out content that a task file already holds: point to the file.

Done when: the cold reader can start the next step from this file and the files that it names, and each question that the file leaves open names who answers it.

## Step 4: Give the /compact line

Give the user one line to paste, in a code block:

```
/compact Keep verbatim: the hand-off file <absolute path>, the next step "<next step in one sentence>", and the sessions <name (role, address), ...>. After the compaction, read the hand-off file in full before any other action. Drop tool output and exploration that the hand-off file covers.
```

Then tell the user, in one sentence each: the path of the hand-off file, and each session that the cold reader will ask.
