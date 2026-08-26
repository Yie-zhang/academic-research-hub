# hub.config.example.psd1
#
# Academic Research Hub — example (public) configuration.
#
# This file ships in the repository and contains ONLY public placeholders. It is
# safe to commit. Copy it to "hub.config.local.psd1" in the same directory and
# edit that local copy for your environment. The local file is ignored by
# version control and must never be committed or shared.
#
#   Copy-Item config\hub.config.example.psd1 config\hub.config.local.psd1
#
# The only field you MUST fill in before the hub can reach the control plane is
# TunnelId. Everything else has a working default.

@{
    # -------------------------------------------------------------------------
    # Control-plane tunnel
    # -------------------------------------------------------------------------
    # The OpenAI Secure MCP Tunnel identifier that your local tunnel-client uses
    # to connect back to the OpenAI control plane. This value is created for you
    # by OpenAI and must live only in the local config file.
    #
    # Replace the placeholder with your real tunnel identifier in the LOCAL copy.
    # Never commit a real tunnel ID.
    # -------------------------------------------------------------------------
    TunnelId = 'YOUR_TUNNEL_ID'

    # -------------------------------------------------------------------------
    # Control ports
    # -------------------------------------------------------------------------
    # Three local services cooperate in the runtime. All are configurable, and
    # the defaults below match the reference deployment.
    #   DshWeb       - DeepSeek Harness web app (serves the research UI).
    #   AgentHelm    - Agent Helm orchestrator that drives Serena / DSH agents.
    #   SecureTunnel - OpenAI Secure MCP Tunnel tunnel-client (the control-plane
    #                  link; also exposes /metrics with the control-plane poll
    #                  gauge used for health classification).
    # -------------------------------------------------------------------------
    Ports = @{
        DshWeb       = 3080
        AgentHelm    = 3457
        SecureTunnel = 3458
    }

    # -------------------------------------------------------------------------
    # Proxy (optional, DISABLED by default)
    # -------------------------------------------------------------------------
    # Academic Research Hub does not assume a local proxy. Traffic is routed
    # directly unless you explicitly enable a proxy here. If you use a proxy
    # such as Clash on port 7890, set Enabled to $true and provide the Url.
    # -------------------------------------------------------------------------
    Proxy = @{
        Enabled = $false
        Url     = ''     # e.g. 'http://127.0.0.1:7890'
    }

    # -------------------------------------------------------------------------
    # Local secret storage (optional)
    # -------------------------------------------------------------------------
    # The Runtime API Key used to authenticate local command execution is stored
    # as a DPAPI-encrypted blob OUTSIDE this repository. If omitted, the scripts
    # default to:
    #   %LOCALAPPDATA%\AcademicResearchHub\runtime-key.dpapi
    # You normally never need to set this. If you set it, use an absolute path.
    # -------------------------------------------------------------------------
    # SecretFile = 'C:\Path\To\runtime-key.dpapi'

    # -------------------------------------------------------------------------
    # Executables (optional overrides)
    # -------------------------------------------------------------------------
    # By default the scripts resolve `dsh`, `serena`, and `tunnel-client` from
    # PATH. Override here only if they are not on PATH in your environment.
    # -------------------------------------------------------------------------
    # Commands = @{
    #     Dsh          = 'dsh'
    #     Serena       = 'serena'
    #     TunnelClient = 'tunnel-client'
    # }

    # -------------------------------------------------------------------------
    # Timeouts (seconds)
    # -------------------------------------------------------------------------
    # How long Start waits for local ports, local readiness, and control-plane
    # polling to converge.
    # -------------------------------------------------------------------------
    Timeouts = @{
        PortsSeconds    = 40
        ReadySeconds    = 30
        ControlPlaneSeconds = 60
    }
}