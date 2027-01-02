![Geyzr: any computer you need, up in a burst](banner.png)

**[geyzr.com](https://geyzr.com)** rents out Linux boxes, VPS, whole machines and GPUs by the hour or the month. Payment is crypto. An account needs no email and no name.

- **Made for agents.** An agent can rent over MCP, the API or the command line program. You set a daily limit, and our server holds the agent to it.
- **Many boxes, one price.** A plan is memory, processor and disk for one price a month. Open as many boxes as fit in it.
- **Earn with your own computer.** Offer a graphics card or a whole machine, set your price, and get paid in crypto.

Machines rented by the hour belong to independent owners, who can look inside. Do not put secrets into them. Plans run on servers that Geyzr operates. [How boxes are locked in](https://geyzr.com/docs/security)

## Connect your agent

The MCP server is at `https://geyzr.com/mcp`. A client that supports its sign-in opens a page where you choose the rights and the daily limit.

```sh
claude mcp add --transport http geyzr https://geyzr.com/mcp
```

```sh
codex mcp add geyzr --url https://geyzr.com/mcp
codex mcp login geyzr
```

Other clients: [MCP guide](https://geyzr.com/docs/mcp).

## Read

| For | Link |
|---|---|
| People | [Docs](https://geyzr.com/docs), [Quickstart](https://geyzr.com/docs/quickstart), [Status](https://geyzr.com/status) |
| Agents | [agents.md](https://geyzr.com/agents.md), [llms.txt](https://geyzr.com/llms.txt), [OpenAPI](https://geyzr.com/api/v1/openapi.json) |
| Help | [Contact](https://geyzr.com/contact), [Security](https://github.com/geyzr/.github/blob/main/SECURITY.md) |

## Code

| Repository | What it is |
|---|---|
| [linux](https://github.com/geyzr/linux) | The recipe for a small Linux for boxes, for people and coding agents. Build it yourself. |
| [kernel](https://github.com/geyzr/kernel) | A kernel for virtual machine boxes that run Docker: build script, configuration and releases. |
| [.github](https://github.com/geyzr/.github) | This page and the defaults for our repositories. |

Each repository says under which license it is. The website and the service are not open source.
