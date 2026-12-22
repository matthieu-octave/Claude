# Deep researcher (Claude Managed Agents)

Built from the Console's "Deep researcher" quickstart template. Web research agent on
Claude Opus 5.5 (effort `low`), graded against an outcome rubric. Unrestricted networking,
no third-party credentials, tools on `auto` (the server judges each call).

Run every command from the repository root, on a machine where you can sign in.

## 1. Install and sign in

    brew install anthropics/tap/ant      # macOS; Linux: see github.com/anthropics/anthropic-cli/releases
    ant --version                        # 2.18.0 or later
    ant auth login                       # opens the browser: pick the organization and workspace
    ant auth status                      # check the organization and workspace

## 2. Create the agent and environment

    ant apply --dry-run -v agents/deep-researcher/agent.md agents/deep-researcher/environment.yaml
    ant apply agents/deep-researcher/agent.md agents/deep-researcher/environment.yaml

The IDs are written to `claude-lock.json`. Commit it with `agents/`: without it the next
`ant apply` creates duplicates. After editing `agent.md`, run the same `ant apply` again
(it publishes a new agent version).

## 3. Test session ($5 cap)

    AGENT_ID=$(jq -r '.resources["./agents/deep-researcher/agent.md"].id' claude-lock.json)
    ENV_ID=$(jq -r '.resources["./agents/deep-researcher/environment.yaml"].id' claude-lock.json)
    SID=$({ printf 'agent: %s\nenvironment_id: %s\n' "$AGENT_ID" "$ENV_ID"; cat agents/deep-researcher/session.yaml; } \
      | ant beta:sessions create --transform id -r)
    echo "https://platform.claude.com/workspaces/default/agents/sessions/$SID"
    ant beta:sessions connect "$SID"     # watch it live

Replace `default` in the URL with your workspace ID if the key is not in the Default workspace.
To stop a run: `ant beta:sessions archive --session-id "$SID"`.

To ask another question, edit the `text:` of the first event in `session.yaml`.
