# Third-party components

Academic Research Hub is an orchestration/reference implementation. It does not vendor the upstream runtimes below.

| Component | Role | Tested baseline | License / distribution |
| --- | --- | --- | --- |
| DeepSeek Harness (`dsh`) | Local agent harness and Web profile | 0.1.1-rc.2 | MIT; upstream: `deepseek-ai/deepseek-harness` |
| Serena (`serena`) | Semantic code intelligence | 1.7.0 | MIT; upstream: `oraios/serena` |
| `@beforewave/dsh-with-chatgpt` | DSH-to-Agent-Helm integration | 0.1.2 | MIT; installed from its upstream package |
| `@beforewave/agent-helm` | Local MCP/coding capability layer | 0.1.2 | MIT; transitive dependency of the integration package |
| OpenAI `tunnel-client` | Secure MCP Tunnel client | 0.0.11 tested | External OpenAI prerequisite; not bundled or redistributed by this repository |
| Node.js | JavaScript runtime | 24.19.0 tested | External prerequisite |

## Important boundaries

The version numbers above describe the environment that has been tested, not a promise that newer versions are incompatible.

Academic Research Hub does not redistribute OpenAI `tunnel-client`, create Secure MCP Tunnel access, or grant OpenAI account/workspace eligibility. Users must obtain Secure MCP Tunnel access and the client through the channels made available by OpenAI.

The repository also does not bundle private DSH extensions such as local UI skins, browser-debug MCP servers, statistical-software MCP servers, model routers, or machine-specific profile customizations.
