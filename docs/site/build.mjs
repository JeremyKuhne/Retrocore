// Builds the web site from the Markdown in pages/: `node docs/site/build.mjs [output] [--ref v0.1.0]`.
// The output, artifacts/site by default, opens from disk as well as from a server: every link in it is relative.
// --ref is the tag, branch or commit that links into the repository use, main by default.
// The build fails on a broken link, a missing picture, and a machine of the app's that no page covers.

import { execSync } from "node:child_process";
import { cpSync, existsSync, mkdirSync, readFileSync, readdirSync, rmSync, writeFileSync } from "node:fs";
import { dirname, join, relative, resolve } from "node:path";
import { parseArgs } from "node:util";

const here = import.meta.dirname;
const root = resolve(here, "../..");
const pagesFolder = join(here, "pages");

if (!existsSync(join(here, "node_modules/markdown-it"))) {
    execSync("npm ci --no-audit --no-fund", { cwd: here, stdio: "inherit" });
}

const { groups, layout, home, machinePage, machineIndex, listing } = await import("./templates.mjs");
const { enlarge } = await import("./pictures.mjs");
const { default: MarkdownIt } = await import("markdown-it");

const { values: options, positionals } = parseArgs({
    allowPositionals: true,
    options: { ref: { type: "string", default: "main" } }
});

const output = resolve(positionals[0] ?? join(root, "artifacts/site"));
if (existsSync(output) && readdirSync(output).length > 0 && !existsSync(join(output, "site.css"))) {
    throw new Error(`${output} has files that are not the site's. Name another folder.`);
}

const facts = JSON.parse(readFileSync(join(here, "facts.json"), "utf8"));
const problems = [];

// ---- The app's machines ----

// The machines as the app's New Machine window lists them, by their id in the catalog: the page that covers one names
// its id, and takes its name and summary from here.
const directory = readFileSync(join(root, "src/Retrocore.Desktop/MachineDirectory.cs"), "utf8");
const machines = new Map();
for (const [, id, label, summary] of directory.matchAll(/\bOne\("([^"]+)", "([^"]+)", "([^"]+)"/g)) {
    machines.set(id, { label, summary });
}

for (const [, label, summary, variants] of directory.matchAll(/\bSeveral\("([^"]+)", "([^"]+)", "[^"]*", (.+)\),?$/gm)) {
    for (const [, variant, id] of variants.matchAll(/\("([^"]+)", "([^"]+)", "[^"]*"\)/g)) {
        machines.set(id, { label, summary, variant });
    }
}

if (machines.size < 90) { throw new Error(`Only ${machines.size} machines were found in MachineDirectory.cs.`); }

// ---- Pages ----

// A page is "key: value" lines between two lines of ---, then Markdown.
function readPage(path) {
    const text = readFileSync(join(pagesFolder, path), "utf8").replaceAll("\r\n", "\n");
    const [, head, body] = /^---\n([\s\S]*?)\n---\n([\s\S]*)$/.exec(text) ?? [];
    if (head === undefined) { throw new Error(`${path} has no heading lines.`); }
    const page = { path, body, url: path.replace(/\.md$/, ".html"), slug: path.replace(/^.*\/|\.md$/g, "") };
    for (const line of head.split("\n")) {
        const colon = line.indexOf(":");
        page[line.slice(0, colon).trim()] = line.slice(colon + 1).trim();
    }

    return page;
}

const pages = readdirSync(pagesFolder, { recursive: true })
    .map(path => path.replaceAll("\\", "/"))
    .filter(path => path.endsWith(".md"))
    .sort()
    .map(readPage);

// GitHub's anchor for a heading, which is also the site's.
const slug = text => text.toLowerCase().replace(/<[^>]+>|[*`]/g, "").replace(/[^\p{L}\p{N}\s_-]/gu, "").trim().replace(/\s/g, "-");

const guideAnchors = new Map();
function hasAnchor(file, anchor) {
    if (!guideAnchors.has(file)) {
        const text = readFileSync(file, "utf8").replace(/^```[\s\S]*?^```/gm, "");
        guideAnchors.set(file, new Set([...text.matchAll(/^#+ (.+)$/gm)].map(([, heading]) =>
            slug(heading.replace(/\[([^\]]*)\]\([^)]*\)/g, "$1")))));
    }

    return guideAnchors.get(file).has(anchor);
}

// A link to another page becomes one to its HTML; a link to any other file of the repository goes to GitHub.
function resolveLink(page, href) {
    // The printer fonts' page is published beside this site.
    if (/^(https?:|mailto:|#|(\.\.\/)*printer-fonts\/index\.html$)/.test(href)) { return href; }
    const [path, anchor] = href.split("#");
    const file = resolve(pagesFolder, dirname(page.path), path);
    const inSite = relative(pagesFolder, file).replaceAll("\\", "/");
    if (!existsSync(file)) { problems.push(`${page.path}: ${href} does not exist`); }
    if (!inSite.startsWith("..")) { return href.replace(/\.md(?=#|$)/, ".html"); }
    if (anchor && existsSync(file) && !hasAnchor(file, anchor)) { problems.push(`${page.path}: ${href} has no such heading`); }
    return `${facts.repository}/blob/${options.ref}/${relative(root, file).replaceAll("\\", "/")}${anchor ? `#${anchor}` : ""}`;
}

const markdown = new MarkdownIt({ html: true, typographer: false });

markdown.core.ruler.push("site", state => {
    const walk = tokens => {
        for (const [index, token] of tokens.entries()) {
            if (token.type === "heading_open") { token.attrSet("id", slug(tokens[index + 1].content)); }
            if (token.type === "link_open") { token.attrSet("href", resolveLink(state.env.page, token.attrGet("href"))); }
            if (token.children) { walk(token.children); }
        }
    };
    walk(state.tokens);
});

// A block of ```listing is a program to type, on the printer's paper. A block of ```asm is a source file to copy. Any
// other block is plain.
const fence = markdown.renderer.rules.fence;
markdown.renderer.rules.fence = (tokens, index, ...rest) =>
    tokens[index].info === "listing" ? listing(tokens[index].content.trimEnd())
        : tokens[index].info === "asm" ? `<div class="source"><button type="button" class="copy" hidden>Copy</button>${fence(tokens, index, ...rest)}</div>`
        : fence(tokens, index, ...rest);
markdown.renderer.rules.table_open = () => `<div class="table"><table>`;
markdown.renderer.rules.table_close = () => `</table></div>`;

const fill = text => text.replace(/\{\{([\w.]+)\}\}/g, (_, name) =>
    name.split(".").reduce((value, key) => value?.[key], facts) ?? problems.push(`no fact is named ${name}`));
const block = (page, text) => markdown.render(fill(text ?? ""), { page });
const inline = (page, text) => markdown.renderInline(fill(text ?? ""), { page });

// ---- Machine pages ----

const machinePages = pages.filter(page => page.path.startsWith("machines/"));
const covered = new Map();
for (const page of machinePages) {
    // The first listing is the program to try; the rest of the page follows it.
    const program = /^```listing\n([\s\S]*?)\n```\n?/m.exec(page.body);
    page.program = program?.[1];
    page.rest = block(page, program ? page.body.replace(program[0], "") : page.body);
    page.ids = page.machines.split(",").map(id => id.trim());
    page.models = [];
    for (const id of page.ids) {
        if (!machines.has(id)) { problems.push(`${page.path}: the app has no machine ${id}`); continue; }
        if (covered.has(id)) { problems.push(`${page.path}: ${covered.get(id)} has ${id} too`); }
        covered.set(id, page.path);
        const { label, summary, variant } = machines.get(id);
        const model = page.models.find(model => model.label === label);
        if (model) { model.variants.push(variant); } else { page.models.push({ label, summary, variants: variant ? [variant] : [] }); }
    }

    page.pick ??= page.models[0]?.label;
    for (const key of ["before", "ready", "enter", "end", "change", "choose", "summary", "needs"]) {
        if (page[key]) { page[`${key}Html`] = inline(page, page[key]); }
    }

    if (page.screen && !existsSync(join(here, "images/machines", page.screen))) { problems.push(`${page.path}: no picture ${page.screen}`); }
    if (!page.guide || !existsSync(join(root, "docs", page.guide))) { problems.push(`${page.path}: no guide ${page.guide}`); }
    if (!groups.includes(page.group)) { problems.push(`${page.path}: no group ${page.group}`); }
}

for (const [id, { label }] of machines) {
    if (!covered.has(id)) { problems.push(`no page covers ${label} (${id})`); }
}

// ---- Output ----

rmSync(output, { recursive: true, force: true });
mkdirSync(join(output, "machines"), { recursive: true });
cpSync(join(here, "images/app"), join(output, "images/app"), { recursive: true });
for (const page of machinePages.filter(page => page.screen)) {
    enlarge(join(here, "images/machines", page.screen), join(output, "images/machines"), page.aspect);
}

cpSync(join(here, "fonts"), join(output, "fonts"), { recursive: true });
for (const file of ["site.css", "site.js", "icon.svg"]) { cpSync(join(here, file), join(output, file)); }

// A picture of the app that also has a name-dark.png goes in as two, of which the style sheet shows one.
const inBothThemes = html => html.replace(/<img class="(\w+)" src="([^"]*images\/app\/([\w-]+))\.png"([^>]*)>/g, (img, kind, path, name, rest) =>
    !existsSync(join(here, `images/app/${name}-dark.png`)) ? img
        : `<img class="${kind} in-light" loading="lazy" src="${path}.png"${rest}><img class="${kind} in-dark" loading="lazy" src="${path}-dark.png"${rest}>`);

const written = new Map();
for (const page of pages) {
    const up = "../".repeat(page.path.split("/").length - 1);
    const site = { facts, up, machines: machinePages, ref: options.ref };
    const body = page.path === "index.md" ? home(page, site)
        : page.ids ? machinePage(page, site)
        : page.path === "machines.md" ? machineIndex(page, site, block(page, page.body))
        : `<article class="in text">${block(page, page.body)}</article>`;
    const html = layout(page, site, inBothThemes(body));
    written.set(page.url, html);
    writeFileSync(join(output, page.url), html);
}

// ---- Checks of what was written ----

for (const [url, html] of written) {
    const ids = [...html.matchAll(/\sid="([^"]+)"/g)].map(([, id]) => id);
    for (const id of new Set(ids.filter((id, index) => ids.indexOf(id) !== index))) { problems.push(`${url}: two elements have the id ${id}`); }
    for (const [, href] of html.matchAll(/\s(?:href|src)="([^"]*)"/g)) {
        if (/^(https?:|mailto:|data:)/.test(href)) { continue; }
        const [path, anchor] = href.split("#");
        // The printers' fonts page is made and published apart (see README.md).
        if (/^(\.\.\/)*printer-fonts\/index\.html$/.test(path)) { continue; }
        const target = path ? relative(output, resolve(output, dirname(url), path)).replaceAll("\\", "/") : url;
        if (!existsSync(join(output, target)) || href === "") { problems.push(`${url}: broken link ${href || "(empty)"}`); continue; }
        if (anchor && !written.get(target)?.includes(`id="${anchor}"`)) { problems.push(`${url}: no heading for ${href}`); }
    }
}

if (problems.length > 0) {
    console.error([...new Set(problems)].map(problem => `error: ${problem}`).join("\n"));
    process.exit(1);
}

console.log(`${written.size} pages, ${machines.size} machines: ${join(output, "index.html")}`);
