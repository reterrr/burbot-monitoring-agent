import { build } from "esbuild";
import { zipSync } from "fflate";
import { cp, mkdir, readFile, rm, writeFile } from "node:fs/promises";
import { resolve } from "node:path";

const root = resolve(import.meta.dirname, "..");
const dist = resolve(root, "dist");
const extension = resolve(dist, "extension");
await rm(dist, { recursive: true, force: true });
await mkdir(extension, { recursive: true });
await build({
  absWorkingDir: root,
  entryPoints: {
    background: "headless/background.ts",
    "monitoring-capture": "src/content/monitoring-capture.ts",
  },
  bundle: true,
  target: "firefox140",
  platform: "browser",
  format: "iife",
  minify: true,
  outdir: extension,
});
await cp(resolve(root, "headless/manifest.json"), resolve(extension, "manifest.json"));
await cp(resolve(root, "public/monitoring-tab.html"), resolve(extension, "monitoring-tab.html"));
const files = Object.fromEntries(await Promise.all(
  ["manifest.json", "background.js", "monitoring-capture.js", "monitoring-tab.html"]
    .map(async (name) => [name, await readFile(resolve(extension, name))]),
));
await writeFile(resolve(dist, "monitoring-agent.xpi"), zipSync(files, {
  mtime: new Date(2020, 0, 1),
}));
