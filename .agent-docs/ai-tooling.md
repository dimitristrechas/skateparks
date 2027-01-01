# AI tooling

The repository supports Cursor, Claude Code, OpenCode and Codex. Do not add GitHub Copilot instructions, agent files or MCP endpoints.

## File map

`AGENTS.md`, `.claude/agents/` and `.claude/skills/` are canonical. Edit those, not the symlinks.

| Tool        | Rules                                  | Subagents                           | Skills                       | MCP servers          |
| ----------- | -------------------------------------- | ----------------------------------- | ---------------------------- | -------------------- |
| Claude Code | `CLAUDE.md`, which imports `AGENTS.md` | `.claude/agents/`                   | `.claude/skills/`            | `.mcp.json`          |
| Cursor      | `AGENTS.md`, `.cursor/rules/*.mdc`     | `.cursor/agents/` (symlinks)        | `.cursor/skills/` (symlinks) | `.cursor/mcp.json`   |
| OpenCode 2  | `AGENTS.md`                            | `opencode.json` → `.claude/agents/` | `.agents/skills/` (symlinks) | `opencode.json`      |
| Codex       | `AGENTS.md`                            | `.codex/agents/*.toml` (copies)     | `.agents/skills/` (symlinks) | `.codex/config.toml` |

- Codex needs TOML agents, so `.codex/agents/*.toml` repeats the canonical descriptions and instructions. It loads `.codex/` only in trusted projects.
- Only OpenCode 2 is supported. Write `opencode.json` in the native v2 format (`agents`, `mcp.servers`, `permissions`), not the v1 keys (`agent`, `mcp.<name>`, `permission`).
- OpenCode asks before `git commit`, `push`, `reset` and `reflog`, and before Dokploy and Cloudflare API calls (`permissions` in `opencode.json`). The last matching rule wins, and an unknown `action` is ignored without an error, so check changes with `opencode debug agents`.
- Every agent checks the browser with the **agent-browser** CLI through `sh scripts.sh browser` and the `browser-smoke` skill. It needs no MCP server. Editor browsers are fine for ad hoc use only.

## MCP servers

All four MCP files define the same servers, URLs and env var names:

| Server                                                                                    | Endpoint                              | Auth                             |
| ----------------------------------------------------------------------------------------- | ------------------------------------- | -------------------------------- |
| [`github`](https://github.com/github/github-mcp-server)                                   | `https://api.githubcopilot.com/mcp/`  | `GITHUB_MCP_TOKEN`               |
| [`linear`](https://linear.app/docs/mcp)                                                   | `https://mcp.linear.app/mcp`          | `LINEAR_MCP_TOKEN`               |
| [`context7`](https://github.com/upstash/context7)                                         | `https://mcp.context7.com/mcp`        | `CONTEXT7_API_KEY`               |
| [`cloudflare-api`](https://github.com/cloudflare/mcp) (can change DNS, R2, Email Routing) | `https://mcp.cloudflare.com/mcp`      | `CLOUDFLARE_API_TOKEN`           |
| [`cloudflare-docs`](https://github.com/cloudflare/mcp-server-cloudflare)                  | `https://docs.mcp.cloudflare.com/mcp` | none                             |
| [`exa`](https://docs.exa.ai/reference/mcp)                                                | `https://mcp.exa.ai/mcp`              | none                             |
| [`posthog`](https://posthog.com/docs/model-context-protocol)                              | `https://mcp.posthog.com/mcp`         | OAuth login in each client       |
| [`dokploy`](https://github.com/Dokploy/mcp)                                               | `npx -y @dokploy/mcp@latest`          | `DOKPLOY_URL`, `DOKPLOY_API_KEY` |

The syntax differs per file:

| File                 | Env var syntax                                              | Notes                                                                           |
| -------------------- | ----------------------------------------------------------- | ------------------------------------------------------------------------------- |
| `.mcp.json`          | `${VAR}`                                                    | Remote servers use `type: http`                                                 |
| `.cursor/mcp.json`   | `${env:VAR}`                                                |                                                                                 |
| `opencode.json`      | `{env:VAR}`                                                 | `oauth: false` on remote servers, except `posthog` so OpenCode can detect OAuth |
| `.codex/config.toml` | `bearer_token_env_var = "VAR"`, or `env_vars` for `dokploy` | Run `codex mcp login posthog` once                                              |

### Tokens

Export the tokens from `~/.zshenv`, or a file it sources. Do not use `~/.zshrc`: non-interactive shells skip it, and the MCP server then silently disappears from the agent's tools.

```bash
export GITHUB_MCP_TOKEN=<token>
export LINEAR_MCP_TOKEN=<token>
export CONTEXT7_API_KEY=<token>
export CLOUDFLARE_API_TOKEN=<token> # Profile → API Tokens: Account Resources Read, plus the Zone DNS, R2 and Email Routing scopes you use
export DOKPLOY_URL=<base-url>       # without /api
export DOKPLOY_API_KEY=<token>      # Dokploy Settings → API/CLI
```

**If a server is missing or rejects you:**

1. Check that non-interactive shells see the variable:

   ```bash
   zsh -c 'test -n "$LINEAR_MCP_TOKEN" && echo ok || echo unset'
   ```

2. Restart the agent session, so its MCP servers start with the new environment.
3. Apps opened from the Dock or Spotlight read neither zsh file. Start them from a terminal, or run `launchctl setenv LINEAR_MCP_TOKEN "$(zsh -ic 'print -r -- $LINEAR_MCP_TOKEN')"`.
4. Linear's MCP endpoint needs `Authorization: Bearer <key>`, but its GraphQL API at `api.linear.app` needs the bare key.

## Changing agents, skills or MCP servers

**Agent:**

1. Edit `.claude/agents/<name>.md`.
2. Copy `description` changes to `opencode.json`, and all changes to `.codex/agents/<name>.toml`.
3. For a new agent, add the `opencode.json` entry under `agents` (`mode: subagent`, `system: "{file:./.claude/agents/<name>.md}"`) and a symlink in `.cursor/agents/`.

**Skill:**

1. Edit `.claude/skills/<name>/SKILL.md`. The frontmatter needs `name`, matching the directory (lowercase words joined by hyphens), and a `description` of at most 1024 characters, which tools use to decide when to load it.
2. For a new skill, add symlinks in `.cursor/skills/` and `.agents/skills/`.

**MCP server:** update all four MCP files and the tables above.
