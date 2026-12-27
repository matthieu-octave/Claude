# Claude

Definitions for [Claude Managed Agents](https://platform.claude.com/), kept as code and
deployed with the `ant` CLI. Each agent lives in its own folder under `agents/`. The
`ant apply` command creates or updates the agent and its environment on the Claude Platform.

## Agents

| Agent | What it does | Model | Docs |
| --- | --- | --- | --- |
| [Deep researcher](agents/deep-researcher/) | Multi-step web research. It splits a question into sub-questions, reads primary sources and writes a cited report that ends with a confidence-and-gaps section. | Claude Opus 5.5, effort `low` | [README](agents/deep-researcher/README.md) |

## Layout

```text
.
├── claude-lock.json            # IDs of the resources ant apply created (commit this)
└── agents/
    └── <agent-name>/
        ├── agent.md            # model, tools and system prompt (front matter + body)
        ├── environment.yaml    # where the agent runs: cloud, networking rules
        ├── session.yaml        # test session body: first message, budget, outcome rubric
        └── README.md           # how to deploy and run this agent
```

## Quick start

Requires `ant` 2.18.0 or later and a Claude Platform account. Run every command from the
repository root.

```sh
ant auth login                  # choose the organization and workspace
ant auth status

# Preview, then create or update the agent and its environment
ant apply --dry-run -v agents/deep-researcher/agent.md agents/deep-researcher/environment.yaml
ant apply agents/deep-researcher/agent.md agents/deep-researcher/environment.yaml
```

To start a test session, watch it live or stop it, see the
[agent's README](agents/deep-researcher/README.md#3-test-session-5-cap).

## `claude-lock.json`

`ant apply` writes the platform IDs of each agent and environment it creates to
`claude-lock.json`. **Commit this file.** Without it, the next `ant apply` cannot find the
existing resources and creates duplicates. It holds the organization and workspace IDs but
no secrets.

## Adding an agent

1. Create `agents/<name>/` with an `agent.md` and an `environment.yaml`. Copy
   `agents/deep-researcher/` as a starting point.
2. Run `ant apply --dry-run -v` on both files, then `ant apply`.
3. Commit the new folder together with the updated `claude-lock.json`.
4. Add a row to the **Agents** table above.

Editing `agent.md` and running `ant apply` again publishes a new version of the agent.
