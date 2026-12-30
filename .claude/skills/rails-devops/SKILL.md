---
name: rails-devops
description: >-
  Docker, scripts.sh, CI/CD, credentials, and environment setup for this Rails app.
  Use for container issues, dev/test workflows, and deployment troubleshooting.
  Covers Dokploy production inspection via the dokploy MCP server.
compatibility: opencode
---

# Rails DevOps

Read the document for the task (paths from the repo root):

| Task                                                                   | Document                    |
| ---------------------------------------------------------------------- | --------------------------- |
| Run, test, lint or check something                                     | `.agent-docs/commands.md`   |
| Docker services, versions, credentials, CI/CD, Renovate, local trouble | `.agent-docs/operations.md` |
| Roll back a deploy, restore the database, email, firewall              | `.agent-docs/operations.md` |
| MCP servers and tokens                                                 | `.agent-docs/ai-tooling.md` |
| Set up a new machine                                                   | `README.md`                 |

## Dokploy (production)

Production is the Dokploy application `web`, running `ghcr.io/dimitristrechas/skateparks:latest` with Dokploy-managed Postgres and Redis. Pushing or merging to `main` deploys it, so treat that as a deploy action. Never deploy by editing compose on the server.

Use the `dokploy` MCP server to inspect application status, deployments, logs, domains and server metrics, instead of asking the user to paste dashboard output.

- **Confirm with the user before any write** (`deploy`, `redeploy`, `create`, `update`, `delete`, `remove`, `start`, `stop`, `save*`). State the impact and the application.
- Keep `DOKPLOY_REDACT_ENV=true` (the default) so secrets stay redacted.
- No tools, or the server fails to start: check that `DOKPLOY_URL` (no trailing `/api`) and `DOKPLOY_API_KEY` are exported in the shell that launched the agent.
- 401 or 403: ask the user to regenerate the key in Dokploy Settings → API/CLI.
