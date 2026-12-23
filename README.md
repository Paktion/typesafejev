# typesafejev

A small, portable kit for using **System One models** in any workflow: a command-line client, an agent skill, and one
command that pulls the docs for offline use, all for [TypeSafe](https://typesafe.ai)'s Jev. Clone it once, point your scripts and agents at it, and reuse it across projects.

## What a System One model is for

It answers typed questions about data you give it, with probabilities, and never writes prose. That suits the many small
judgments inside a workflow that are too fuzzy for `if` statements and too frequent for a full LLM.

| Question type | Returns | Example |
|---|---|---|
| **Noul** | Probability that something is true | Is this message asking for a refund? |
| **Choice** | One option from your list | Which team should handle this ticket? |
| **Score** | A position on a scale you describe | How severe is this bug report? |
| **Box** | Where something is in an image | Where is the signature on this page? |

Typical uses:

- **Route and triage**: inboxes, tickets, alerts, leads
- **Filter and rank**: search results, listings, large datasets
- **Extract safely**: code finds candidate values, the model picks the right one, so it can't invent any
- **Check agents and LLMs**: guardrails, citation checks, reviewing finished runs
- **Save cost**: screen everything cheaply, then send only the hard cases to a bigger model or a person

TypeSafe keeps a [longer list of use cases](https://docs.typesafe.ai/concepts/use-case-map) and worked cookbooks in its docs.

**Use something else** for writing text, arithmetic, counting, comparing dates, or multi-step reasoning.
TypeSafe lists the [known weak spots](https://docs.typesafe.ai/model-jaggedness).

## Setup

1. Clone the repo.
2. Copy `.env.example` to `.env` and paste your key from the [TypeSafe console](https://console.typesafe.ai).
3. Run `bin/jev sync-docs` to download the docs into `docs/`. They stay on your machine and are not part of this repo.
4. Optional: add `bin` to your `PATH`, and set `TYPESAFE_HOME` to this folder so other projects can find it.

The client needs Windows PowerShell. On other systems, use TypeSafe's SDKs or call the HTTP API directly; the
skill works anywhere.

## Command line

```
jev models                               list models and check your key
jev noul "Is this urgent?" -s "text"     quick yes/no probability (-f reads a file)
jev ask request.json                     send a full request (or - for stdin)
jev docs confidence                      search the local docs
jev sync-docs                            refresh the docs from docs.typesafe.ai
jev key                                  show where the key comes from, masked
```

## For agents

Point the agent at this folder and have it read, in order:

1. `skills/typesafe-ai/SKILL.md`: TypeSafe's own skill for designing questions and state
2. `docs/llms.txt`: index of every docs page (after `jev sync-docs`)
3. The matching page in `docs/patterns/` or `docs/cookbooks/`

A line you can drop into a project's `CLAUDE.md` or `AGENTS.md`:

> For small judgments such as classifying, routing, scoring or checking, use TypeSafe's Jev. The client and docs are in the folder
> named by `TYPESAFE_HOME`. Read `skills/typesafe-ai/SKILL.md` there first. Never print or commit the key.

To install the skill as a plugin instead, follow [TypeSafe's instructions](https://docs.typesafe.ai/agent-skill).

## Patterns worth keeping

- The model judges and code decides. Ask small questions and combine the answers in code.
- Ask every question about the same data in one request. The data is only billed once.
- Handle three outcomes: yes, no, and unsure. Send unsure to a person or a stronger model.
- Pin a model version once you have tuned thresholds. `jev-latest` can change under you.
- Treat the data you send as untrusted. Text inside it can try to sway the answer.

## Keys and credits

`.env` is ignored by git; only `.env.example` is tracked. Never commit a real key.

`skills/typesafe-ai/` is TypeSafe's skill, included under its MIT license (see the `LICENSE` there). TypeSafe's documentation belongs
to TypeSafe, so this repo downloads it instead of republishing it. This is a personal toolkit, not an official TypeSafe project.
