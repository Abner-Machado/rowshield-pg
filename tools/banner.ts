// Generates docs/banner.svg, the repository banner, with no dependency.
// Run it with: node tools/banner.ts
//
// The drawing is deterministic: every random value comes from a seeded
// generator, so the same commit always produces the same file.

import { mkdirSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

interface Palette {
  readonly background: string;
  readonly grid: string;
  readonly accent: string;
  readonly support: string;
  readonly text: string;
  readonly muted: string;
}

interface Row {
  readonly y: number;
  readonly width: number;
  readonly allowed: boolean;
}

const WIDTH = 1280;
const HEIGHT = 640;
const SEED = 20261208;

const PALETTE: Palette = {
  background: "#080D14",
  grid: "#121C28",
  accent: "#F59E0B",
  support: "#38BDF8",
  text: "#E6EDF3",
  muted: "#8B9AA7",
};

const COPY = {
  title: "RowShield PG",
  subtitle: "PostgreSQL Row Level Security for multi-tenant apps",
  caption: "22 principles, versioned migrations, cross-tenant test, review checklist",
  footer: "github.com/Abner-Machado/rowshield-pg",
} as const;

const TABLE = {
  x: 672,
  top: 128,
  rowHeight: 26,
  gap: 12,
  count: 12,
  maxWidth: 470,
  barrier: 648,
} as const;

function mulberry32(seed: number): () => number {
  let state = seed >>> 0;
  return function next(): number {
    state = (state + 0x6d2b79f5) >>> 0;
    let t = state;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

function buildRows(seed: number): Row[] {
  const random = mulberry32(seed);
  const rows: Row[] = [];
  for (let i = 0; i < TABLE.count; i += 1) {
    const y = TABLE.top + i * (TABLE.rowHeight + TABLE.gap);
    const width = Math.round(TABLE.maxWidth * (0.62 + random() * 0.38));
    rows.push({ y, width, allowed: random() < 0.34 });
  }
  return rows;
}

function gridLines(): string {
  const parts: string[] = [];
  for (let x = 0; x <= WIDTH; x += 40) {
    parts.push(`<line x1="${x}" y1="0" x2="${x}" y2="${HEIGHT}" />`);
  }
  for (let y = 0; y <= HEIGHT; y += 40) {
    parts.push(`<line x1="0" y1="${y}" x2="${WIDTH}" y2="${y}" />`);
  }
  return `<g stroke="${PALETTE.grid}" stroke-width="1" opacity="0.55">${parts.join("")}</g>`;
}

function rowShapes(rows: readonly Row[]): string {
  const parts: string[] = [];
  for (const row of rows) {
    const fill = row.allowed ? PALETTE.accent : PALETTE.muted;
    const opacity = row.allowed ? 0.92 : 0.16;
    parts.push(
      `<rect x="${TABLE.x}" y="${row.y}" width="${row.width}" height="${TABLE.rowHeight}" rx="3" fill="${fill}" opacity="${opacity}" />`,
    );
    const markX = TABLE.x - 26;
    const markY = row.y + TABLE.rowHeight / 2;
    if (row.allowed) {
      parts.push(
        `<circle cx="${markX}" cy="${markY}" r="5" fill="${PALETTE.accent}" />`,
      );
    } else {
      parts.push(
        `<path d="M ${markX - 5} ${markY - 5} L ${markX + 5} ${markY + 5} M ${markX + 5} ${markY - 5} L ${markX - 5} ${markY + 5}" stroke="${PALETTE.muted}" stroke-width="2" opacity="0.5" />`,
      );
    }
  }
  return parts.join("\n  ");
}

function barrier(rows: readonly Row[]): string {
  const first = rows[0];
  const last = rows[rows.length - 1];
  const top = first.y - 18;
  const bottom = last.y + TABLE.rowHeight + 18;
  return [
    `<line x1="${TABLE.barrier}" y1="${top}" x2="${TABLE.barrier}" y2="${bottom}" stroke="${PALETTE.support}" stroke-width="3" opacity="0.85" />`,
    `<text x="${TABLE.barrier - 14}" y="${top + 2}" fill="${PALETTE.support}" font-family="${FONT}" font-size="15" text-anchor="end" opacity="0.9">deny by default</text>`,
  ].join("\n  ");
}

const FONT = "Segoe UI, Helvetica Neue, Arial, sans-serif";

function textBlock(): string {
  return [
    `<text x="72" y="262" fill="${PALETTE.text}" font-family="${FONT}" font-size="74" font-weight="700">${COPY.title}</text>`,
    `<rect x="74" y="288" width="104" height="5" rx="2" fill="${PALETTE.accent}" />`,
    `<text x="72" y="340" fill="${PALETTE.text}" font-family="${FONT}" font-size="22">${COPY.subtitle}</text>`,
    `<text x="72" y="376" fill="${PALETTE.muted}" font-family="${FONT}" font-size="17">${COPY.caption}</text>`,
    `<text x="72" y="566" fill="${PALETTE.muted}" font-family="${FONT}" font-size="16" opacity="0.8">${COPY.footer}</text>`,
  ].join("\n  ");
}

function renderSvg(): string {
  const rows = buildRows(SEED);
  return `<svg xmlns="http://www.w3.org/2000/svg" width="${WIDTH}" height="${HEIGHT}" viewBox="0 0 ${WIDTH} ${HEIGHT}" role="img" aria-label="${COPY.title}">
  <rect width="${WIDTH}" height="${HEIGHT}" fill="${PALETTE.background}" />
  ${gridLines()}
  ${textBlock()}
  ${rowShapes(rows)}
  ${barrier(rows)}
</svg>
`;
}

function main(): void {
  const here = dirname(fileURLToPath(import.meta.url));
  const docs = join(here, "..", "docs");
  mkdirSync(docs, { recursive: true });
  const target = join(docs, "banner.svg");
  writeFileSync(target, renderSvg(), "utf8");
  process.stdout.write(`wrote ${target}\n`);
}

main();
