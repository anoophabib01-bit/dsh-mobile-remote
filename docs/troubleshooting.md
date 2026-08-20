# Troubleshooting

## Symptom: page loads but "no sessions", directory picker fails with `HTTP 403`

**Cause:** dsh's `/api` browser-trust fence rejects the request because the
`Host` header is the ts.net host, which isn't trusted. This is dsh's
DNS-rebinding protection working as intended.

**Fix:**

1. Confirm `DSH_TAILNET_HOST` is set:
   - Windows: `Get-Content "$HOME\.dsh\.env"`
   - macOS/Linux: `cat "$HOME/.dsh/.env"`
   The value must be the bare authority (`jin.xxx.ts.net`), **no** `https://`,
   **no** trailing slash.
2. Confirm the plugin bundle is actually installed and its patch applied:
   - `dsh plugin --profile web why dsh-mobile-remote`
   - or `dsh --profile web --dump-config` and check the `connection` row shows
     your host in `trustedHosts`.
3. **Restart dsh.** The composition (and the patch) is loaded at boot — a live
   patch edit or env change won't take effect until restart.
4. Re-run the diagnostic:
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\scripts\verify-remote.ps1 -Url "https://jin.xxx.ts.net/"
   ```

## Symptom: `tailscale serve` says "Serve is not enabled"

**Cause:** the Tailscale account hasn't enabled the Serve feature.

**Fix:** run `tailscale serve --bg 3080`, open the printed
`https://login.tailscale.com/f/serve?node=...` link, click **Enable**, then
re-run the command / setup script.

## Symptom: phone shows offline, or drops after a while

**Cause (Android):** the OS suspends the VPN when the screen locks.

**Fix:** enable **Always-on VPN** (Settings → VPN → Tailscale) and exempt
Tailscale from battery optimization.

## Symptom: can't reach it when away from home

**Cause:** the computer is asleep, dsh is closed, or the computer lost network.

**Fix:** disable sleep / hibernate on the host, keep dsh running, and keep the
computer online. Tailscale only works while the host is reachable.

## Symptom: HTTP 403 only on some operations, others work

**Expected behavior.** dsh keeps **sensitive operations** (settings /
credentials / presets) loopback-only even for trusted hosts. Only sessions,
conversations, workspace, and agent output are reachable over the tailnet. This
is a deliberate security boundary — not a bug.

## Symptom: patch validator (`verify-patch.mjs`) fails in CI

The validator checks three invariants: `package.json` declares
`dsh.bundle.patch`, that file exists, and it contains a `connection` row with a
`trustedHosts: !!js` expression referencing `ctx.webRuntime.trustedHosts` and
`DSH_TAILNET_HOST`. If you change the patch shape, update the validator to
match.

## Still stuck?

Check that you're using the **same Tailscale account** on the phone and the
computer, and that both devices appear as online in
https://login.tailscale.com/admin/machines.
