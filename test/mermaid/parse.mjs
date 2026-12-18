// Parses Mermaid diagrams with the real Mermaid parser.
//
// stdin:  JSON array of {"name": string, "source": string}
// stdout: JSON array of {"name": string, "ok": boolean, "error": string|null}
import { readFileSync } from "node:fs";
import { JSDOM } from "jsdom";

const dom = new JSDOM("<!doctype html><html><body></body></html>");
globalThis.window = dom.window;
globalThis.document = dom.window.document;

const { default: mermaid } = await import("mermaid");
mermaid.initialize({ startOnLoad: false });

const diagrams = JSON.parse(readFileSync(0, "utf8"));
const results = [];

for (const { name, source } of diagrams) {
  try {
    await mermaid.parse(source);
    results.push({ name, ok: true, error: null });
  } catch (error) {
    results.push({ name, ok: false, error: String(error?.message ?? error) });
  }
}

process.stdout.write(JSON.stringify(results));
