#!/usr/bin/env node
// dsh-mobile-remote — local validator for the cordis.patch.yml in this repo.
//
// Checks the two things that would make the bundle fail to install:
//   1. package.json declares dsh.bundle.patch and the file exists.
//   2. cordis.patch.yml is a YAML top-level array with a `connection` row whose
//      config has a trustedHosts !!js expression (the loader dialect).
//
// This is NOT a full dsh boot; it's a cheap sanity gate for CI and contributors.
// Run: node scripts/verify-patch.mjs

import { readFileSync, existsSync } from 'node:fs'
import { fileURLToPath } from 'node:url'
import { dirname, join } from 'node:path'

const root = dirname(dirname(fileURLToPath(import.meta.url)))
let failures = 0

function check(ok, msg) {
  if (ok) console.log(`  ok   ${msg}`)
  else { console.error(`  FAIL ${msg}`); failures++ }
}

// 1. package.json manifest
const pkgPath = join(root, 'package.json')
check(existsSync(pkgPath), 'package.json exists')
const pkg = JSON.parse(readFileSync(pkgPath, 'utf8'))
const patchPath = pkg?.dsh?.bundle?.patch
check(Boolean(patchPath), `package.json declares dsh.bundle.patch = ${JSON.stringify(patchPath)}`)
if (patchPath) check(existsSync(join(root, patchPath)), `patch file exists: ${patchPath}`)

// 2. patch content: top-level YAML array, connection row, trustedHosts key
const patchFile = join(root, patchPath ?? 'cordis.patch.yml')
const raw = readFileSync(patchFile, 'utf8')
check(/^-\s+id:\s+connection\s*$/m.test(raw), 'patch has a `connection` row')
check(/trustedHosts\s*:\s*!!js/.test(raw), 'connection row has a trustedHosts !!js expression')
check(/ctx\.webRuntime/.test(raw), 'expression spreads ctx.webRuntime.trustedHosts')
check(/DSH_TAILNET_HOST/.test(raw), 'expression reads DSH_TAILNET_HOST')

if (failures > 0) {
  console.error(`\n${failures} check(s) failed.`)
  process.exit(1)
}
console.log('\nAll checks passed.')
