---
name: compact-handoff
description: Hand-off before a compaction. Writes a file with the state that the session needs to continue, names other sessions to ask such as the advisor, and gives a /compact line that keeps it. Use when the user is about to compact, or asks to prepare the session for compaction.
argument-hint: "[next phase, for example: implement the tickets]"
---

# compact-handoff

The user will compact this session. The summary of a compaction loses detail: the user's exact words, the reasons for decisions, the paths, and the other sessions that can help. This skill puts that detail on disk in two files with different lifetimes:

- The **progress file** (`PROGRESS.md`) is the log of the task. It lives as long as the task, through compactions, `/clear` and new sessions.
- The **hand-off** (`HANDOFF.md`) is the start file for one compaction. It holds only what is true for this session now: the first actions, the other sessions, the background jobs and the working state. The cold reader deletes it after the first actions.

The reader of both files is the **cold reader**: you, after the compaction, with only the summary and these files. Write each line for the cold reader. The cold reader does not remember the conversation. A word such as "the plan", "the fix" or "as discussed" means nothing to it. Give the path, the name or the quote.

`<skill dir>` below is the base directory of this skill. `$ARGUMENTS` names the next phase, for example "implement the tickets". When it is empty, take the next phase from the conversation.

## Step 1: Find the task folder

Use the first match:

1. The folder of a `PROGRESS.md` that this session made, read or updated.
2. The folder of the task files that this session made (spec, plan, tickets).
3. The scratchpad folder of this session.

The progress file is `<task folder>/PROGRESS.md`. The hand-off is `<task folder>/HANDOFF.md`.

When the task folder is in a git repo, make git ignore the hand-off. Run `git check-ignore -q <hand-off path>`. When it exits with 1, add the repo-relative path of the hand-off to the file that `git rev-parse --git-path info/exclude` names. For a path in `.agents/specs/`, add `.agents/specs/*/HANDOFF.md`. This file is local, so the tracked `.gitignore` of the repo stays unchanged.

Done when: you have the absolute paths of both files, and `git check-ignore` passes for the hand-off, or the folder is outside git.

## Step 2: Find the other sessions

Other sessions keep their full context through your compaction. They can answer what the summary lost. Collect each of them:

- `ListAgents`: the first line is your own session name. Keep each session and subagent that this conversation sent a message to or got a message from. Keep each other session whose name ties it to this task.
- When `HC_TERMINAL_ID` is set, run `herdr-app ls` and record the Herdr terminal ID of each kept session.
- `CronList`, and each background task that this session started and that still runs: a `loop` watch, a `Monitor`, a background command.

For each session, record its role, what it knows, and when to ask it. An **advisor** (a session that runs `you-are-advisor`) is the most important one. It holds the whole conversation, the open blocker and risk numbers, and the review history. The cold reader must ask the advisor:

- each fact that the files do not settle, before it guesses;
- for review mode on each finished ticket, before it marks the ticket done;
- for plan mode before a change to the plan.

Done when: each kept session has a name, an address and an "ask when" rule, or you found no other session.

## Step 3: Update the progress file

The format of the progress file is the template in Step 2 of `<skill dir>/../orchestrate/SKILL.md`. Read it there.

When the progress file does not exist, create it from the template. When it exists, add each template section that it does not have, and update each section that this session changed. Quote the user verbatim in "Goal" and "User rules". Put each learning of this session in "Learnings". Set "Next step" from `$ARGUMENTS`: name the first ticket, the file and the test to write first. Leave out content that a task file already holds: point to the file.

Done when: a reader with no access to this conversation can start the next step from the progress file and the files that it names.

## Step 4: Write the hand-off

The hand-off holds only content that is true for this session now. Content that lives as long as the task goes in the progress file. Write these sections:

```markdown
# Hand-off: <task title>

Written <date and time> by session <your session name>, for its next compaction. Another session must delete this file and use the progress file.

## First actions after compaction
1. Read <progress file path> in full.
2. Read <each file that the next step needs, in order>.
3. Run `git status` and `git log -5`, and compare them with "Working state".
4. Send a short note to <advisor name>: compaction done, next step is <next step>.
5. Delete this file.

## Working state
Branch: <branch>. Worktree: <path>. Base commit: <sha>. Uncommitted: <files, or none>.

## Sessions
- <name> (<role>). Address: <ListAgents name, Herdr terminal ID>. Knows: <what>. Ask when: <rule>. Open items: <advisor item numbers>.

## Background jobs
- <cron job ID, loop or monitor>: <what it does, and when to stop it>
```

Write `none` under an empty section. Remove item 4 when there is no advisor.

Done when: each open question in the progress file names who answers it: the user or a session in "Sessions".

## Step 5: Give the /compact line

Give the user one line to paste, in a code block:

```
/compact Keep verbatim: the hand-off file <hand-off path>, the progress file <progress file path>, the next step "<next step in one sentence>", and the sessions <name (role, address), ...>. After the compaction, read the hand-off file in full and do its first actions before any other action. Drop tool output and exploration that these files cover.
```

Then tell the user, in one sentence each: the paths of both files, and each session that the cold reader will ask.
