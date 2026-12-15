---
name: ask-advisor
description: Open a critical advisor for this session, in a Herdr pane to the right, as a subagent, or as a Codex agent, on a model that you choose (default Opus). The advisor runs the you-are-advisor skill.
argument-hint: "[model] [subagent | codex]"
disable-model-invocation: true
---

# ask-advisor

This session is the **main session**, and you are the **main session agent**. This skill opens an **advisor**: a second agent that runs the `you-are-advisor` skill. The advisor is your **red team**. It follows your work, challenges your plan, your assumptions and your changes, and sends each question for the user through you.

`<skill dir>` below is the base directory of this skill. The advisor's skill is `<skill dir>/../you-are-advisor/SKILL.md`.

## Step 1: Read the arguments

Read `$ARGUMENTS`:

- The word `subagent` selects **subagent mode**. The word `codex` selects **Codex mode**. Without either, use **pane mode**.
- Any other word is the **model**: an alias such as `opus`, `fable` or `sonnet`, or a full model ID. Without it, the model is `opus`. In Codex mode, the model is a Codex model, and without it Codex uses its default.

Pane mode needs Herdr. When `HC_TERMINAL_ID` is empty and `HERDR_ENV` is not `1`, use subagent mode and tell the user why. Codex mode needs the Herdr app (`HC_TERMINAL_ID` is set) and the `codex` command.

Get your own session name from the first line of `ListAgents`. Write the **brief** for the advisor: the goal that the user gave, the current step, and the mode that you want (follow, assumption, plan or review, with the base commit for a review).

Done when: you have the mode, the model, your session name and the brief.

## Step 2a: Open the pane

Do this step in pane mode.

The advisor name is `<your session name as a lowercase slug>-advisor`. Add a number when `ListAgents` already shows that name.

**Herdr app** (`HC_TERMINAL_ID` is set):

1. Find your pane: in `herdr-app ls`, the object with `"terminal": "<HC_TERMINAL_ID>"` has your pane ID in `pane`.
2. Split your pane to the right and start the advisor in the new pane:

   ```bash
   herdr-app do pane.split --direction right --pane "<your pane ID>" \
     --argv '["claude","--model","<model>","-n","<advisor name>","/athkatla-skills:you-are-advisor"]'
   ```

   The result gives the new `pane` and `terminal`. The new pane starts in your working folder.
3. Give the pane the advisor name: `herdr-app do pane.rename --pane "<new pane ID>" --name "<advisor name>"`.
4. Wait for the advisor: `hc wait <new terminal> --timeout 180`, then `hc read --lines 40 <new terminal>`.

**Herdr TUI** (`HERDR_ENV=1`): follow the `herdr` skill. Split your pane to the right, without a change of focus, and run the same `claude` command in the new pane. Wait until the agent in it is idle.

Done when: the advisor's screen shows its ready message with its session name.

Then send the first contact with `SendMessage` to the advisor name. Put in it: your session name, your Herdr terminal ID when you have one, and the brief. When the send result says that the advisor holds the message for approval, tell the user which pane waits for them.

## Step 2b: Start the subagent

Do this step in subagent mode.

Dispatch an `Agent` of the general-purpose type with the name `advisor`, and set `model` to the model from Step 1. The `Agent` tool takes only the aliases `opus`, `fable`, `sonnet` and `haiku`; for another model, use pane mode, or tell the user and use `opus`. Use this prompt:

> You are the advisor of the main session `<your session name>`. Read `<absolute path of the advisor's skill>` and do it in subagent mode. `<skill dir>` is `<absolute folder of that file>`. The brief: `<brief>`.

The advisor's replies come back as the result of the subagent. To send it the next message, use `SendMessage` to `advisor`.

Done when: the first reply of the advisor arrived.

## Step 2c: Start the Codex advisor

Do this step in Codex mode. Read the `codex-herdr` skill first: it explains the sandbox permissions in the command below.

1. Find your pane as in Step 2a item 1.
2. Tell the user, in one sentence, that you start a Codex advisor with write access to the herdr-core state folder and with network access, so that it can reply. Then split your pane to the right:

   ```bash
   herdr-app do pane.split --direction right --pane "<your pane ID>" \
     --argv '["codex","--add-dir","<folder of $HC_TERMINAL_SOCKET>","-c","sandbox_workspace_write.network_access=true","<prompt>"]'
   ```

   Put `"-m","<model>"` after `"codex"` when Step 1 gave a model. The prompt is:

   > You are the advisor `<advisor name>` of the main session `<your session name>`, Herdr terminal `<HC_TERMINAL_ID>`. Read `<absolute path of the advisor's skill>` and do it in Codex mode. `<skill dir>` is `<absolute folder of that file>`. The brief: `<brief>`.

3. Give the pane the advisor name as in Step 2a item 3.

The advisor's replies reach you as `<hc from="<terminal> …">` messages. To send it the next message, use `hc send <terminal> "<text>"`. Wait for a reply with `hc wait <terminal>`.

Done when: the first reply of the advisor arrived.

## Step 3: Work with the advisor

Each reply has numbered items under `BLOCKERS`, `RISKS`, `NITS` and `RELAY TO USER`. A reply is a set of challenges, not orders:

- Check each blocker and each risk before you act on it. Fix it when your check confirms it. Rebut it with evidence when your check refutes it.
- Answer each blocker and each risk by its item number in your next message to the advisor. The advisor repeats each item that has no answer.
- Give each `RELAY TO USER` item to the user as a numbered question, and send the answer to the advisor.
- Send the advisor a short note after each major step, and name the mode when you want more than follow mode.

When the task is done, tell the advisor that the task is done. In pane mode, this stops its watch. In pane mode and Codex mode, the pane stays open for the user.
