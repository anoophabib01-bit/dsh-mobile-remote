/**
 * dsh-mobile-remote
 *
 * Publish the DeepSeek Harness Web console to your phone over an encrypted
 * Tailscale tailnet.
 *
 * This package is a dsh *patch-only* bundle: the actual behaviour lives in
 * cordis.patch.yml, declared via package.json's `dsh.bundle.patch`. There is
 * no runtime code to execute. This file exists so the package has a valid
 * `main` entry and a place to document the contract.
 *
 * Install into a dsh web profile:
 *
 *     dsh plugin --profile web add dsh-mobile-remote
 *   # or, from a git checkout / GitHub:
 *     dsh plugin --profile web add git+https://github.com/<you>/dsh-mobile-remote.git
 *
 * Then run the setup script (see README / scripts/):
 *
 *     powershell -ExecutionPolicy Bypass -File ./scripts/setup.ps1   # Windows
 *     bash ./scripts/setup.sh                                       # macOS/Linux
 *
 * The setup script installs Tailscale, runs `tailscale serve --bg 3080`,
 * captures the printed `https://<machine>.ts.net/` URL, and writes its bare
 * authority to DSH_TAILNET_HOST. The patch then adds that authority to the
 * /api trust fence so the API answers over the tailnet instead of returning
 * HTTP 403.
 */

export const name = 'dsh-mobile-remote'
export const description = 'Mobile access to DeepSeek Harness over Tailscale.'
