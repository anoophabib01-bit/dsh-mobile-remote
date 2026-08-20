# Install

This page walks through connecting your phone to DeepSeek Harness end-to-end.

## Prerequisites

- DeepSeek Harness `dsh` running with the web profile (your GUI at
  `http://127.0.0.1:3080`).
- Node.js (for the repo tooling only — the bundle itself needs nothing at
  runtime).
- A free [Tailscale](https://tailscale.com) account (sign in with Google /
  GitHub / Microsoft).
- A phone (Android or iOS).

## Step 1 — Install the plugin

The plugin is a dsh bundle: a `cordis.patch.yml` that patches the `connection`
row's `trustedHosts`, declared by `dsh.bundle.patch` in `package.json`. Install
it into your web profile:

```sh
# From npm (once published)
dsh plugin --profile web add dsh-mobile-remote

# Or directly from a git checkout / GitHub URL
dsh plugin --profile web add git+https://github.com/<you>/dsh-mobile-remote.git
```

> What this does: dsh runs `pnpm add <package>` in the profile directory, then
> reconciles the profile's bundle layer list — a dependency declaring
> `dsh.bundle` joins the layer stack, so its `cordis.patch.yml` applies at boot.
> No build step needed.

If you prefer not to install a plugin, you can apply the same patch manually —
copy `config/cordis.patch.yml.example` to `%DSH_HOME%/profiles/web/cordis.patch.yml`,
fill in your ts.net host, and restart. (Choose one approach; don't keep both.)

## Step 2 — Run the setup wizard

On your computer, from the repo root:

**Windows**
```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\setup.ps1
```

**macOS / Linux**
```sh
bash ./scripts/setup.sh
```

The wizard:

1. Checks Tailscale is installed (and offers to install it on Windows).
2. Confirms you're signed in.
3. Runs `tailscale serve --bg 3080`. On first use it prints a
   "Serve is not enabled" link — open it, click **Enable**, then re-run.
4. Parses the printed URL (e.g. `https://jin.xxx.ts.net/`), strips it to the
   bare authority (`jin.xxx.ts.net`), and writes `DSH_TAILNET_HOST` to
   `$DSH_HOME/.env`.
5. Prints the next steps.

The `connection` row's `trustedHosts` `!!js` expression reads
`process.env.DSH_TAILNET_HOST` at boot and merges it with the runtime-trusted
hosts, so the API stops returning 403 over the tailnet.

## Step 3 — Set up the phone

1. Install Tailscale on your phone (Android APK / iOS App Store) and sign in
   with the **same account** as the computer.
2. On Android, enable **Always-on VPN** (Settings → VPN → Tailscale) so the
   tunnel doesn't drop when the screen locks.
3. Open the printed `https://<machine>.ts.net/` in the phone's browser.

## Step 4 — Restart dsh

Fully quit and reopen DeepSeek Harness — the composition (including the patch)
is loaded at boot. Opening the ts.net URL on your phone should now show the
same UI as the computer.

## Verify

Run the diagnostic (Windows):

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\verify-remote.ps1 -Url "https://jin.xxx.ts.net/"
```

It checks that `DSH_TAILNET_HOST` is set and probes the `/api` fence.

## Uninstall

```sh
dsh plugin --profile web remove dsh-mobile-remote
```

Also remove the `DSH_TAILNET_HOST` line from `$DSH_HOME/.env` if you want a
clean rollback. To stop publishing the port:

```sh
tailscale serve --https=443 off
```
