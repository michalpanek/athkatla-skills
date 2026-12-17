---
name: orchestrate
description: Start or resume a task as the main session: set up a PROGRESS.md file that a new session can continue from, and open a Fable advisor in a Herdr pane to the right.
argument-hint: "[task, ticket ID or link]"
disable-model-invocation: true
---

# orchestrate

This session is the **main session** for one task, and you are the **main session agent**. You own the task, the user and every change. An **advisor** in a second session challenges your work. A **progress file** holds the state of the task, so that a new session can continue it after a stop, a `/clear` or a compaction.

`<skill dir>` below is the base directory of this skill.

## Order

- `$ARGUMENTS` has a task: do Steps 1, 2, 3 and 4 in this order.
- `$ARGUMENTS` is empty: do Step 3 first, with the brief "No task yet. Wait for my next message." Then ask the user for the task number and the task, and end your turn. When the user answers, do Steps 1, 2 and 4. Then send the advisor the brief from Step 3: the task, the task folder and the progress file.

## Step 1: Find the task

Pick the **task folder** in the repo root:

- `.agents/specs/<task number>/` when the task has a task number or ticket ID, such as `HYP-1021`.
- `.agents/specs/<task slug>/` for other tasks. The slug is 2 to 5 lowercase words from the task.

When `<task folder>/PROGRESS.md` exists, or another folder in `.agents/specs/` holds a `PROGRESS.md` for this task, this is a **resume**. Read that file in full, and check its "Next step" against `git status` and `git log`. A `HANDOFF.md` in the task folder belongs to an old compaction of another session: delete it, and use only `PROGRESS.md`.

Done when: you have the task folder, and you know whether this is a new task or a resume.

## Step 2: Write the progress file

For a new task, create `<task folder>/PROGRESS.md` with the sections below. For a resume, update the sections that `git status` and `git log` show as out of date.

```markdown
# <task title>

## Goal
<the task in the user's words, with the ticket link when there is one>

## User rules
- "<verbatim instruction or preference that the user gave for this task>"

## Status
<one line: current phase, and what blocks it>

## Next step
<one concrete action that a new session can start with no other context>

## Done
- <step>. Evidence: <commit, test command and result, or path:line>

## Decisions
- <decision>. Reason: <why>. Rejected: <the alternative and why it lost>

## Learnings
- <a fact that cost effort to find: a command that works, a trap, a wrong path that failed and why>

## Open questions
1. <question for the user>

## Advisor
<advisor session name, mode, and the item numbers of open blockers and risks>

## Key files
- <path>: <its role in the task>
```

Done when: a reader with no access to this conversation can start the next step from the file alone.

## Step 3: Open the advisor

Do this step only inside Herdr (`HC_TERMINAL_ID` is set, or `HERDR_ENV=1`). Outside Herdr, tell the user that `/athkatla-skills:ask-advisor subagent` opens an advisor as a subagent, and skip this step.

On a resume, read the "Advisor" section. When `ListAgents` still shows that advisor, send it your session name, the task folder and the next step, and skip the rest of this step.

Read `<skill dir>/../ask-advisor/SKILL.md` and do it with the model `fable`. Put the path of the progress file in the brief. Write the advisor's session name in the "Advisor" section of the progress file.

Done when: the advisor's first reply arrived, or you told the user why there is no advisor.

## Step 4: Work the task

Work with the advisor as `ask-advisor` Step 3 says.

Update the progress file after each major step: a decision, a finished part, a passing or failing test run, a change of plan, an answer from the user. Update "Next step" and "Status" each time. Update it also before you tell the user that you stop.

Before a compaction, read `<skill dir>/../compact-handoff/SKILL.md` and do it. It updates the progress file, writes a `HANDOFF.md` for the first actions after the compaction, and gives the user the `/compact` line.

When the task is done, set "Status" to `done`, and tell the advisor that the task is done.
