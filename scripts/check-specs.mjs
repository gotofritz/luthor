#!/usr/bin/env node
// Fails when the OpenSpec specs and the tests have drifted apart: a scenario in openspec/specs/ with no test, a test
// naming a scenario that does not exist, or a scenario named twice in one spec.
//
// A test covers a scenario with the `.scenario("<capability>", "<scenario name>")` trait (LuthorTestSupport):
//
//   @Test("finishing it logs an entry", .scenario("repeating-tasks", "Finishing an occurrence"))
//
// Scenarios come from `openspec show --json`, so only what OpenSpec itself parses counts. Tags are read from the
// Swift sources, never from a test run, so a partial run cannot hide a missing one. Only openspec/specs/ counts: the
// scenarios of a change in openspec/changes/ join it when the change is archived. Names are plain text with no
// quotes or backslashes.
//
//   check-specs.mjs [--root <repo>] [--openspec <command>]
import { execFileSync } from "node:child_process";
import { readdirSync, readFileSync } from "node:fs";
import { dirname, join, relative, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const INSTALL = "npm install -g @fission-ai/openspec";

/** Runs `openspec <args> --json` in `root` and parses the answer. */
function openspec(root, command, ...args) {
  try {
    const out = execFileSync(command, [...args, "--json"], {
      cwd: root,
      env: { ...process.env, OPENSPEC_TELEMETRY: "0" },
      encoding: "utf8",
      stdio: ["ignore", "pipe", "pipe"],
    });
    return JSON.parse(out);
  } catch (error) {
    if (error.code === "ENOENT") throw new Error(`\`${command}\` was not found: ${INSTALL}`);
    throw new Error(`\`${command} ${args.join(" ")}\` failed: ${error.stderr || error.message}`);
  }
}

/** Every scenario of every spec in `root/openspec/specs`, as `{capability, name}`, in OpenSpec's order. */
export function specScenarios(root, command = "openspec") {
  const scenarios = [];
  for (const spec of openspec(root, command, "list", "--specs").specs) {
    const shown = openspec(root, command, "show", spec.id, "--type", "spec", "--no-interactive");
    for (const requirement of shown.requirements) {
      for (const scenario of requirement.scenarios) {
        scenarios.push({ capability: spec.id, name: scenario.name });
      }
    }
  }
  return scenarios;
}

function* swiftFiles(dir) {
  for (const entry of readdirSync(dir, { withFileTypes: true }).sort((a, b) => (a.name < b.name ? -1 : 1))) {
    const path = join(dir, entry.name);
    if (entry.isDirectory()) yield* swiftFiles(path);
    else if (entry.name.endsWith(".swift")) yield path;
  }
}

const TAG = /\.scenario\(\s*"([^"\\\n]*)"\s*,\s*"([^"\\\n]*)"\s*\)/g;

/** Every `.scenario("capability", "name")` in the Swift files under `testsDir`, with where it is. */
export function taggedScenarios(testsDir, root = dirname(testsDir)) {
  const tags = [];
  for (const path of swiftFiles(testsDir)) {
    // Comments are blanked, not removed, so line numbers stay right.
    const text = readFileSync(path, "utf8").replace(/^[ \t]*\/\/.*$/gm, "");
    for (const match of text.matchAll(TAG)) {
      const line = text.slice(0, match.index).split("\n").length;
      tags.push({
        capability: match[1],
        name: match[2],
        where: `${relative(root, path)}:${line}`,
      });
    }
  }
  return tags;
}

const key = (scenario) => `${scenario.capability}: ${scenario.name}`;

/** What is wrong: scenarios named twice, scenarios with no test, tags with no scenario. */
export function check({ specs, tags }) {
  const tagged = new Set(tags.map(key));
  const known = new Set(specs.map(key));
  const counts = new Map();
  for (const spec of specs) counts.set(key(spec), (counts.get(key(spec)) ?? 0) + 1);
  return [
    ...[...counts].filter(([, n]) => n > 1).map(([k]) => `${k}: scenario named twice in its spec`),
    ...[...counts.keys()].filter((k) => !tagged.has(k)).map((k) => `${k}: no test`),
    ...tags.filter((tag) => !known.has(key(tag))).map((tag) => `${key(tag)}: no such scenario (${tag.where})`),
  ];
}

function main(argv) {
  const options = { root: resolve(dirname(fileURLToPath(import.meta.url)), ".."), openspec: "openspec" };
  for (let i = 0; i < argv.length; i += 2) {
    const name = argv[i]?.replace(/^--/, "");
    if (!(name in options) || argv[i + 1] === undefined) {
      console.error("usage: check-specs.mjs [--root <repo>] [--openspec <command>]");
      return 2;
    }
    options[name] = name === "root" ? resolve(argv[i + 1]) : argv[i + 1];
  }
  let specs;
  try {
    specs = specScenarios(options.root, options.openspec);
  } catch (error) {
    console.error(`check-specs: ${error.message}`);
    return 1;
  }
  const tags = taggedScenarios(join(options.root, "Tests"), options.root);
  const problems = check({ specs, tags });
  if (problems.length > 0) {
    for (const problem of problems) console.error(`check-specs: ${problem}`);
    console.error(`check-specs: ${problems.length} problem(s)`);
    return 1;
  }
  console.log(`check-specs: ${specs.length} scenarios, all with a test`);
  return 0;
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  process.exitCode = main(process.argv.slice(2));
}
