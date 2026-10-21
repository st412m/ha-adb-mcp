#!/usr/bin/env node
// Release consistency of the Home Assistant app, also run by CI. Checks
// - adb_mcp/config.yaml version = the top entry of adb_mcp/CHANGELOG.md;
// - that entry names the server ("Server: brickproof-adb x.y.z"), and the
//   brickproof-adb@x.y.z pin in adb_mcp/Dockerfile is that version;
// - adb_mcp/Dockerfile.local installs brickproof-adb-x.y.z.tgz of the same version;
// - adb_mcp/ holds no server code of 1.x (*.js, toolchain-check.sh).
// No dependencies, no network.
//
//   node tools/check-release.mjs
import fs from 'node:fs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';

const ROOT = path.resolve(import.meta.dirname, '..');
const APP = 'adb_mcp';
const SERVER_RE = /^Server: brickproof-adb (\d+\.\d+\.\d+)\s*$/m;

function read(root, rel) {
  return fs.readFileSync(path.join(root, rel), 'utf8');
}

// The top "## <version>" entry of the changelog: its version and its text.
function topEntry(changelog) {
  const m = /^## (\S+)[^\n]*\n([\s\S]*?)(?=^## |(?![\s\S]))/m.exec(changelog);
  return m ? { version: m[1], body: m[2] } : null;
}

/** Returns { problems, version, server }; problems is empty when the release is consistent. */
export function checkRelease(root = ROOT) {
  const problems = [];
  const config = read(root, `${APP}/config.yaml`);
  const version = /^version:\s*"?([^"\s]+)"?\s*$/m.exec(config)?.[1];
  const entry = topEntry(read(root, `${APP}/CHANGELOG.md`));
  if (!version) problems.push(`${APP}/config.yaml has no version`);
  if (!entry) problems.push(`${APP}/CHANGELOG.md has no "## <version>" entry`);
  else if (entry.version !== version) problems.push(`${APP}/CHANGELOG.md top entry is ${entry.version}, ${APP}/config.yaml version is ${version}`);

  const server = entry && SERVER_RE.exec(entry.body)?.[1];
  if (entry && !server) problems.push(`${APP}/CHANGELOG.md entry ${entry.version} does not name the server ("Server: brickproof-adb x.y.z")`);
  const pin = /\bbrickproof-adb@([^\s\\]+)/.exec(read(root, `${APP}/Dockerfile`))?.[1];
  if (server && pin !== server) problems.push(`${APP}/Dockerfile installs brickproof-adb@${pin ?? '(missing)'}, the changelog entry names brickproof-adb ${server}`);

  const localFile = `${APP}/Dockerfile.local`;
  if (fs.existsSync(path.join(root, localFile))) {
    const tarballs = [...new Set([...read(root, localFile).matchAll(/\bbrickproof-adb-([^\s/\\]+)\.tgz\b/g)].map(m => m[1]))];
    if (server && (tarballs.length !== 1 || tarballs[0] !== server))
      problems.push(`${localFile} installs ${tarballs.length ? tarballs.map(v => `brickproof-adb-${v}.tgz`).join(', ') : 'no brickproof-adb tarball'}, the changelog entry names brickproof-adb ${server}`);
  } else {
    problems.push(`${localFile} is missing`);
  }

  const leftovers = fs.readdirSync(path.join(root, APP)).filter(n => n.endsWith('.js') || n === 'toolchain-check.sh');
  if (leftovers.length) problems.push(`${APP}/ still holds server code of 1.x: ${leftovers.join(', ')}`);
  return { problems, version, server };
}

function isMain() {
  try {
    return import.meta.url === pathToFileURL(fs.realpathSync(process.argv[1])).href;
  } catch {
    return false;
  }
}

if (isMain()) {
  const { problems, version, server } = checkRelease();
  for (const p of problems) console.error(`check-release: ${p}`);
  if (problems.length) process.exitCode = 1;
  else console.log(`check-release: app ${version}, brickproof-adb ${server} pinned`);
}
