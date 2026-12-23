#!/usr/bin/env node
// Runs one of the tools without Ahto Term: in a git hook, in CI, or to try it.
//   git diff origin/main...HEAD | node scripts/run-tool.mjs push-check diff=-
//   node scripts/run-tool.mjs undo-check command='git reset --hard'
//
// `name=text` is a text, `name=-` is what comes in on standard input. It prints the answer, and
// ends with 0 when `ok` is true, with 1 when it is false, and with 2 when the tool could not run.
// The tool gets what Ahto Term gives it: its input, and the files that its tool.toml names. Here
// nobody has approved it, and only Node 18 or newer is needed.
import { existsSync, readdirSync, readFileSync, statSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const top = resolve(dirname(fileURLToPath(import.meta.url)), "..");
const fail = (why) => {
  console.error(why);
  process.exit(2);
};

const [name, ...words] = process.argv.slice(2);
if (!name || !/^[a-z][a-z0-9_-]*$/.test(name)) fail("usage: node scripts/run-tool.mjs <tool> name=text name=-");
const folder = join(top, ".ahto/term/tools", name);
if (!existsSync(join(folder, "tool.wasm"))) fail(`There is no tool ${name} in .ahto/term/tools`);

const input = {};
for (const word of words) {
  const at = word.indexOf("=");
  if (at < 1) fail(`${word}: write name=text`);
  const text = word.slice(at + 1);
  input[word.slice(0, at)] = text === "-" ? readFileSync(0, "utf8") : text;
}

// What the tool may read: read = ["...", "..."] in tool.toml.
const read = /^read\s*=\s*\[([^\]]*)\]/m.exec(readFileSync(join(folder, "tool.toml"), "utf8"));
const globs = read ? [...read[1].matchAll(/"([^"]*)"/g)].map((m) => m[1]) : [];
const pattern = (glob) =>
  new RegExp(
    "^" +
      glob
        .split(/(\*\*\/|\*\*|\*|\?)/)
        .map((p) => ({ "**/": "(?:.*/)?", "**": ".*", "*": "[^/]*", "?": "[^/]" })[p] ?? p.replace(/[.+^${}()|[\]\\]/g, "\\$&"))
        .join("") +
      "$",
  );
const allowed = (path) => globs.some((g) => pattern(g).test(path));
const files = (folder = "") =>
  readdirSync(join(top, folder), { withFileTypes: true }).flatMap((e) => {
    const path = folder ? `${folder}/${e.name}` : e.name;
    if (e.isDirectory()) return e.name === ".git" || e.name === "node_modules" ? [] : files(path);
    return e.isFile() && !e.name.startsWith(".env") ? [path] : [];
  });

let wasm;
const text = (at, length) => new TextDecoder().decode(new Uint8Array(wasm.memory.buffer, at, length));
const give = (value) => {
  const bytes = new TextEncoder().encode(JSON.stringify(value));
  const at = wasm.ahto_alloc(bytes.length);
  new Uint8Array(wasm.memory.buffer).set(bytes, at);
  return [at, bytes.length];
};
const packed = ([at, length]) => (BigInt(at) << 32n) | BigInt(length);
const host = {
  list: (at, length) => {
    const only = text(at, length);
    const paths = files().filter((p) => allowed(p) && (!only || pattern(only).test(p)));
    return packed(give({ paths: paths.slice(0, 2000), truncated: paths.length > 2000 }));
  },
  read: (at, length) => {
    const path = text(at, length);
    const parts = path.split("/");
    if (!allowed(path) || parts.includes("..") || parts.includes(".git") || parts.at(-1).startsWith(".env")) {
      return packed(give({ error: "not in what a tool may read" }));
    }
    const file = join(top, path);
    if (!existsSync(file)) return packed(give({ error: "no such file" }));
    if (statSync(file).size > 256 * 1024) return packed(give({ error: "larger than 256 KB" }));
    return packed(give({ path, text: readFileSync(file, "utf8") }));
  },
};

try {
  const module = await WebAssembly.compile(readFileSync(join(folder, "tool.wasm")));
  wasm = (await WebAssembly.instantiate(module, globs.length ? { ahto: host } : {})).exports;
  const out = BigInt.asUintN(64, wasm.ahto_call(...give(input)));
  const answer = JSON.parse(text(Number(out >> 32n), Number(out & 0xffffffffn)));
  console.log(JSON.stringify(answer, null, 2));
  process.exitCode = answer.ok === false ? 1 : 0;
} catch (why) {
  fail(`${name} could not run: ${why.message}`);
}
