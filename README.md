# dsh-mobile-remote

Control your desktop **DeepSeek Harness** (dsh) from your phone over an
encrypted **Tailscale tailnet** — no public exposure, no port forwarding, no
same‑Wi‑Fi requirement. Reachable from anywhere.

---

## What it does

DeepSeek Harness runs a local web console at `http://127.0.0.1:3080` by default
— loopback only, so a phone can't reach it. This project:

1. Publishes dsh's console into your private **Tailscale tailnet** as
   `https://<machine>.ts.net` (encrypted, tailnet-only).
2. Wires that tailnet host into dsh's **`/api` browser-trust fence** so the API
   answers over the tunnel instead of returning **HTTP 403**.
3. The heavy work (running agents, reading files, using your model subscription)
   stays on your computer — **your phone is just a remote control.**

The core is an **installable dsh plugin bundle** (a `cordis.patch.yml` + a
`package.json` declaring `dsh.bundle.patch`). Community users install it with a
single `dsh plugin` command; no code to build.

## Features

- ✅ Same UI as on your computer: sessions, projects, conversations, model switch
- ✅ Watch agent output in real time
- ✅ Browse / add workspace directories
- ✅ Works from anywhere (phone and computer need not share a network)
- ✅ Encrypted, private, no public exposure

## Repository layout

```
dsh-mobile-remote/
├── package.json                # dsh bundle manifest (dsh.bundle.patch)
├── cordis.patch.yml            # the installable plugin (trusted-host fence)
├── index.js                    # package entry / docs
├── config/
│   └── cordis.patch.yml.example # manual-patch example
├── scripts/
│   ├── setup.ps1               # Windows wizard (Tailscale + serve + env)
│   ├── setup.sh                # macOS/Linux wizard
│   ├── verify-remote.ps1       # diagnose 403 over the tailnet
│   └── verify-patch.mjs        # CI sanity gate for the patch
└── docs/
    ├── install.md              # step-by-step install
    ├── security.md             # security model & boundaries
    ├── troubleshooting.md      # the 403 problem end-to-end
    └── architecture.md         # how it all fits together
```

## Quick start

```sh
# 1. Install the plugin into your web profile
dsh plugin --profile web add dsh-mobile-remote
#    (or, from this checkout:)
dsh plugin --profile web add git+https://github.com/<you>/dsh-mobile-remote.git

# 2. Run the setup wizard on your computer
powershell -ExecutionPolicy Bypass -File ./scripts/setup.ps1   # Windows
bash ./scripts/setup.sh                                        # macOS/Linux

# 3. Install Tailscale on your phone, sign in with the SAME account,
#    restart dsh, and open the printed https://<machine>.ts.net/ on the phone.
```

Full walkthrough: [docs/install.md](docs/install.md).

## Security

**Read [docs/security.md](docs/security.md) before deploying.** The short
version:

- This does **not** change the webserver bind — dsh stays on loopback. Only
  `tailscale serve` publishes the port, into your private tailnet.
- `trustedHosts` is a **DNS-rebinding fence, not authentication.** Sensitive
  operations (settings / credentials / presets) remain loopback-only by design.
- Keep your ts.net URL private. **Do not enable Tailscale "funnel"** — that
  would expose the console to the public internet.

## Troubleshooting

Page loads but "no sessions" / directory picker fails with **HTTP 403**? The
tailnet host isn't reaching the trust fence. Run `scripts/verify-remote.ps1` or
see [docs/troubleshooting.md](docs/troubleshooting.md).

## Requirements

- DeepSeek Harness `dsh` (web profile), version 0.1.0-rc.x or newer
- Node.js >= 20 (for the repo tooling; the bundle needs nothing at runtime)
- A free Tailscale account

## License

[MIT](LICENSE)
