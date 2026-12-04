import { readFile, writeFile } from "node:fs/promises";
import { fileURLToPath } from "node:url";

// The single-file edition and the editable page share exactly the same assets.
const root = new URL("../", import.meta.url);
const dist = new URL("dist/", root);
const read = (name) => readFile(new URL(name, dist), "utf8");
const [markup, styles, engine, controls] = await Promise.all(
  ["index.html", "studio.css", "engine.js", "studio.js"].map(read)
);

function replaceOnce(html, pattern, content) {
  if (Array.from(html.matchAll(pattern)).length !== 1) {
    throw new Error("离线打包时未找到唯一的网页入口标签：" + pattern);
  }
  return html.replace(pattern, () => content);
}

let html = replaceOnce(markup, /<link\b[^>]*\bhref="studio\.css"[^>]*>/gi,
  "<style>\n" + styles + "\n</style>");
for (const name of ["engine", "studio"]) {
  html = replaceOnce(html, new RegExp('<script\\b[^>]*\\bsrc="' + name + '\\.js"[^>]*>\\s*</script>', "gi"), "");
}
const scripts = [engine, controls].map(code =>
  "<script>\n" + code.replace(/<\/script/gi, "<\\/script") + "\n</script>\n"
).join("");
html = replaceOnce(html, /<\/body>/gi, scripts + "</body>");
const output = new URL("打开脉动阵列实验室.html", root);
await writeFile(output, html, "utf8");
console.log(fileURLToPath(output));
