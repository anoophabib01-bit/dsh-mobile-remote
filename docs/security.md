# Security

This page explains the security model and boundaries of dsh-mobile-remote.
**Read it before deploying to anything you care about.**

## The core principle

**The harness stays on loopback.** This project deliberately does **not** change
the dsh webserver bind. Your console keeps listening on `127.0.0.1:3080`. The
only change is that `tailscale serve` publishes that port into your *private
tailnet*, and the tailnet host is added to dsh's `/api` trust fence.

Why this matters: dsh is an agent harness with real shell/file-tool power. The
upstream project **deliberately blocks `--host 0.0.0.0`** because binding to all
interfaces would expose remote code execution to the network with no auth and no
TLS. We do not undo that safety gate. Instead, we ride Tailscale, which gives us
an encrypted, authenticated, private tunnel — the phone connects as if it were
on your LAN, and nothing is exposed to the public internet.

## What Tailscale provides

- **Encrypted** — traffic between phone and computer is WireGuard-encrypted.
- **Private** — only devices in **your account's tailnet** can reach the ts.net
  URL. The URL is not routable from the public internet.
- **Authenticated** — device identity comes from your Tailscale account login.

## What `trustedHosts` is (and isn't)

The `/api` browser-trust fence (dsh's DNS-rebinding protection) accepts requests
from loopback by default. This plugin adds the tailnet host to that fence so the
API answers over the tunnel.

**Important: `trustedHosts` is a DNS-rebinding fence, not authentication.** It
says "this Host header is allowed", not "this caller is authorized". Even when a
host is trusted, dsh keeps **sensitive operations (settings / credentials /
presets) loopback-only by design**. Anyone who can reach the ts.net URL can
interact with the agent as a trusted client — that is the intended remote-control
model, and it's why the tunnel must remain private to your account.

## Boundaries you must respect

| Do | Don't |
|---|---|
| Keep the ts.net URL private to you | Share the URL publicly |
| Sign the phone in with your own account | Add strangers to your tailnet |
| Leave the harness on loopback | Enable Tailscale **funnel** |
| Restart dsh after editing the patch | Bind the webserver to `0.0.0.0` |

**Tailscale `funnel`** publishes the ts.net URL to the *public internet*. That
would expose a tool-powerful agent console with no authentication to anyone who
finds the URL. This project assumes funnel is off. If you enable it, you take on
full responsibility for the exposure.

## Threat model

- **Phone lost/stolen:** an attacker with the unlocked phone and your tailnet
  session could reach the console. Use your phone's lock screen; revoke the
  device in the Tailscale admin console if lost.
- **Compromised Tailscale account:** full access. Enable 2FA on your Tailscale
  account.
- **Untrusted LAN:** irrelevant here — traffic rides the tailnet, not the LAN,
  and the harness never binds to the LAN interface.

## Summary

The safe way to "access from anywhere" is an authenticated private tunnel
(Tailscale) over a loopback-bound harness — which is exactly what this plugin
sets up. It does not open a public port and does not weaken dsh's loopback-only
protection for sensitive operations.
