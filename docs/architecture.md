# Architecture

This page explains how dsh-mobile-remote fits together.

## The problem

DeepSeek Harness's web console binds to `127.0.0.1:3080` (loopback) by default.
Its `/api` routes sit behind a **browser-trust fence** (DNS-rebinding
protection): a request is only accepted if its `Host` authority is loopback or
in a configured `trustedHosts` allowlist. Reach the console from a phone and you
hit two walls at once:

1. **Network** — the phone isn't on loopback.
2. **Trust fence** — even if you could route to it, the `/api` fence returns
   HTTP 403 for any non-listed host.

## The solution: two cooperating halves

```
 ┌────────────────────────────┐        ┌──────────────────────────────┐
 │  Phone browser             │        │  Computer (dsh host)         │
 │                            │        │                              │
 │  https://jin.xxx.ts.net/   │        │  tailscale serve             │
 │        │                   │  tls   │      │                       │
 │        │   Tailscale       │  ▬▬▬▬▬▬ │      v                     │
 │        └───────────────────┼──────►  │  http://127.0.0.1:3080      │
 │                            │  tls   │      │                       │
 │                            │  ▬▬▬▬▬▬ │      v                     │
 └────────────────────────────┘        │  /api  browser-trust fence   │
                                        │    (trustedHosts += ts.net)  │
                                        └──────────────────────────────┘
```

### Half 1 — Tailscale (transport)

`tailscale serve --bg 3080` publishes the loopback port into your **private
tailnet** as `https://<machine>.ts.net`. It terminates TLS and forwards to
`127.0.0.1:3080`. The harness never binds to a non-loopback interface, so there
is **no remote-code-execution exposure** to the LAN or internet. Only devices in
your account's tailnet can reach the URL.

### Half 2 — the plugin (trust fence)

The installable bundle (`cordis.patch.yml`) rewrites the `connection` row's
`trustedHosts` so the tailnet host is accepted by the `/api` fence:

```yaml
- id: connection
  config:
    trustedHosts: !!js >-
      (() => {
        const extra = process.env.DSH_TAILNET_HOST ? [process.env.DSH_TAILNET_HOST] : [];
        const base = ctx.webRuntime.trustedHosts ?? [];
        return [...extra, ...base].filter((h, i, a) => h && a.indexOf(h) === i);
      })()
```

- `DSH_TAILNET_HOST` is written by the setup scripts into `$DSH_HOME/.env`
  (dsh loads `.env` files as ordinary launch-environment layers, so the variable
  is present in `process.env` at boot).
- `ctx.webRuntime.trustedHosts` is the runtime-derived value dsh already
  provides (LAN IP literals for an all-interfaces bind, plus any `--trusted-host`
  extras). The spread preserves it, and the filter de-duplicates.
- A patch replaces the **whole** `config` of the targeted row, so this restates
  the single key (`trustedHosts`) the `connection` row owns.

## Why a bundle (and not just a config edit)

dsh's plugin system installs a package whose `package.json` declares
`dsh.bundle.patch`. `dsh plugin --profile web add <pkg>` runs `pnpm add` in the
profile directory, then reconciles the profile's bundle layer list — a dependency
that resolves to a `dsh.bundle`-declaring package joins the layer stack and its
`cordis.patch.yml` applies at boot. That means:

- **One command to install** for any community user.
- **Versionable / updatable** via the normal plugin mechanism.
- **No build step** — the whole "plugin" is a declarative patch.

## Data flow on a mobile session

1. Phone opens `https://jin.xxx.ts.net/`; Tailscale authenticates the device.
2. `tailscale serve` forwards the (TLS-decrypted) request to `127.0.0.1:3080`.
3. dsh's `/api` fence sees `Host: jin.xxx.ts.net`, which is in `trustedHosts`,
   and accepts the request.
4. The agent runs on the computer (files, models, tools); the phone only sends
   session commands and renders the streamed output.

## Config surface

| Thing | Where | Owned by |
|---|---|---|
| Tailnet host value | `DSH_TAILNET_HOST` in `$DSH_HOME/.env` | setup script / user |
| Trust fence entry | `connection.trustedHosts` (patch) | plugin bundle |
| Transport / TLS | `tailscale serve` | user / setup script |
| Bind address | `127.0.0.1` (unchanged) | dsh default |

## Security boundary summary

The design keeps dsh on loopback (safe default), rides an authenticated private
tunnel for transport, and only widens the DNS-rebinding fence. It never adds
authentication, and it never exposes a public port. See
[security.md](security.md) for the full model.
