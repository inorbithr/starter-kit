// Draws the pictures of the README: each one for light and dark, wide and narrow.
//   node docs/img/draw.mjs           writes the .svg files beside this one
//   node docs/img/draw.mjs --check   says whether they are up to date
import { existsSync, readFileSync, writeFileSync } from "node:fs";

const themes = {
  light: { ink: "#0a0a0a", faint: "#6b6b6b", line: "#dedede", card: "#fafafa", amber: "#ff9e1b", amberText: "#9a5600", red: "#b3402b", redCard: "#fbeae5", green: "#15803d" },
  dark: { ink: "#fafafa", faint: "#a3a3a3", line: "#30343b", card: "#15181d", amber: "#ff9e1b", amberText: "#ff9e1b", red: "#f28b75", redCard: "#2b1a16", green: "#4ade80" },
};
const sans = "Inter,-apple-system,BlinkMacSystemFont,'Segoe UI',Helvetica,Arial,sans-serif";
const mono = "ui-monospace,SFMono-Regular,'SF Mono',Menlo,Consolas,'Liberation Mono',monospace";
const safe = (s) => s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");

const text = (x, y, s, { size = 13, fill, weight = 400, family = sans, middle = false, space = 0 } = {}) =>
  `<text x="${x}" y="${y}" font-family="${family}" font-size="${size}" font-weight="${weight}" fill="${fill}"` +
  `${middle ? ' text-anchor="middle"' : ""}${space ? ` letter-spacing="${space}"` : ""} xml:space="preserve">${safe(s)}</text>`;
const box = (x, y, w, h, { fill = "none", stroke = "none", r = 10 } = {}) =>
  `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="${r}" fill="${fill}" stroke="${stroke}"/>`;
const line = (d, stroke) =>
  `<path d="${d}" fill="none" stroke="${stroke}" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/>`;
const mark = (x, y, size, c) =>
  `<g transform="translate(${x} ${y}) scale(${size / 32})"><path d="M6 25 16 6l10 19M10.5 17.5h11" fill="none" stroke="${c.ink}" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/><circle cx="16" cy="17.5" r="2.6" fill="${c.amber}"/></g>`;
const svg = (w, h, title, parts) =>
  `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${w} ${h}" width="${w}" height="${h}" role="img"><title>${safe(title)}</title>\n${parts.flat(9).join("\n")}\n</svg>\n`;

// The banner: the name, and the three things that the kit adds to a repository.
const files = [
  ["AGENTS.md", "how to work here"],
  ["atlas/", "why it is as it is"],
  [".ahto/", "what may not happen"],
];
const tree = (x, y, c, gap, size, column) => [
  text(x, y + 5, "my-project/", { size, fill: c.faint, family: mono }),
  files.map(([name, why], i) => {
    const at = y + gap * (i + 1);
    return [
      line(`M${x + 8} ${i ? at - gap - 12 : y + 18}V${at - 12}q0 12 12 12h8`, c.line),
      `<circle cx="${x + 38}" cy="${at}" r="4" fill="${c.amber}"/>`,
      text(x + 52, at + 5, name, { size, fill: c.ink, weight: 600, family: mono }),
      text(x + column, at + 5, why, { size, fill: c.faint }),
    ];
  }),
];
const name = (x, y, c) => [
  text(x, y, "ahto", { size: 46, fill: c.ink, weight: 700, space: -1.4 }),
  text(x + 1, y + 39, "starter kit", { size: 30, fill: c.faint, space: -0.6 }),
];
const banner = {
  wide: (c) => svg(960, 210, "ahto starter kit", [
    mark(-8, 40, 104, c), name(112, 98, c), line("M422 34V176", c.line), tree(490, 44, c, 40, 17, 190),
  ]),
  narrow: (c) => svg(480, 330, "ahto starter kit", [
    mark(72, 14, 100, c), name(190, 70, c), tree(20, 160, c, 44, 19, 200),
  ]),
};

// The scene: one change, from the first look to the push.
const steps = [
  ["It reads first", (x, y, c) => [
    text(x, y, "AGENTS.md", { fill: c.ink, family: mono }),
    text(x, y + 22, "atlas/adr/", { fill: c.ink, family: mono }),
    text(x, y + 42, "  0004-sign-in.md", { fill: c.ink, family: mono }),
    text(x, y + 74, "How you test, and why", { fill: c.faint }),
    text(x, y + 92, "sign-in is as it is.", { fill: c.faint }),
  ]],
  ["Then it works", (x, y, c) => [
    text(x, y, "- expires: never", { fill: c.red, family: mono }),
    text(x, y + 20, "+ expires: 30 days", { fill: c.green, family: mono }),
    text(x, y + 42, "12 tests passed", { fill: c.ink, family: mono }),
    text(x, y + 74, "It writes down why, in", { fill: c.faint }),
    text(x, y + 92, "atlas/, for the next one.", { fill: c.faint }),
  ]],
  ["A rule stops it", (x, y, c) => [
    text(x, y, "git push --force", { fill: c.ink, family: mono }),
    box(x - 4, y + 18, 197, 76, { fill: c.redCard, r: 6 }),
    text(x + 8, y + 41, "Force push is off in this", { fill: c.ink }),
    text(x + 8, y + 60, "project. Push a new", { fill: c.ink }),
    text(x + 8, y + 79, "commit instead.", { fill: c.ink }),
  ]],
  ["You decide", (x, y, c) => [
    text(x, y, "git push", { fill: c.ink, family: mono }),
    text(x, y + 38, "Push to main?", { size: 17, fill: c.ink, weight: 650 }),
    box(x, y + 58, 112, 32, { fill: c.amber, r: 8 }),
    text(x + 56, y + 79, "Continue once", { fill: "#0a0a0a", weight: 600, middle: true }),
    box(x + 122, y + 58, 58, 32, { stroke: c.faint, r: 8 }),
    text(x + 151, y + 79, "Deny", { fill: c.ink, weight: 600, middle: true }),
  ]],
];
const about = "One change in four steps. The agent reads AGENTS.md and a decision in atlas. It changes the code and its tests pass. A rule stops its forced push. A person is asked before the push to main.";
const step = (i, x, y, w, c) => [
  box(x + 0.5, y + 32.5, w - 1, 135, { fill: c.card, stroke: c.line }),
  text(x + 2, y + 16, String(i + 1), { size: 14, fill: c.amberText, weight: 600, family: mono }),
  text(x + 20, y + 16, steps[i][0], { size: 15, fill: c.ink, weight: 650 }),
  steps[i][1](x + 18, y + 62, c),
];
const scene = {
  wide: (c) => svg(960, 174, about, steps.map((_, i) => [
    step(i, i * 243, 2, 231, c),
  ])),
  narrow: (c) => svg(480, 380, about, steps.map((_, i) => step(i, (i % 2) * 243, 2 + Math.floor(i / 2) * 200, 236, c))),
};

let stale = 0;
for (const [name, sizes] of Object.entries({ banner, scene })) {
  for (const [size, draw] of Object.entries(sizes)) {
    for (const [theme, colours] of Object.entries(themes)) {
      const file = new URL(`${name}-${size}-${theme}.svg`, import.meta.url);
      const now = draw(colours);
      if (process.argv[2] !== "--check") writeFileSync(file, now);
      else if (!existsSync(file) || readFileSync(file, "utf8") !== now) {
        console.log(`docs/img/${name}-${size}-${theme}.svg is not what draw.mjs draws: run it again`);
        stale = 1;
      }
    }
  }
}
process.exit(stale);
