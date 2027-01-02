// The site's HTML: what surrounds a page, and the pages that are made from the machines' facts.

import { widths } from "./pictures.mjs";

export const escape = text => text.replaceAll("&", "&amp;").replaceAll("<", "&lt;").replaceAll(">", "&gt;").replaceAll('"', "&quot;");

/** A program to type, on the paper of the site's printer, with a button that copies it. */
const longest = program => Math.max(...program.split("\n").map(line => line.length));

export const listing = (program, copies = true) => `<div class="fan${longest(program) > 45 ? " long" : longest(program) > 36 ? " wide" : ""}">${copies ? `<button type="button" class="copy" hidden>Copy</button>` : ""}
<pre tabindex="0" aria-label="Program to type">${escape(program)}</pre></div>`;

// The machines page's groups and the home page's, in order.
export const groups = ["Apple", "Commodore", "Tandy and Radio Shack", "Atari", "Britain", "IBM", "More home computers", "Early personal computers"];

const grouped = machines => groups.map(name => ({
    name,
    machines: machines.filter(machine => machine.group === name).sort((a, b) => a.order - b.order)
}));

const colors = machine => `--b:${machine.border};--f:${machine.ink ?? "#fff"}`;

// The machine's screen in the size that fits the page and the visitor's display.
const sized = (machine, up, sizes) => {
    const at = width => `${up}images/machines/${machine.screen.replace(".png", `-${width}.png`)}`;
    return `src="${at(widths[0])}" srcset="${widths.map(width => `${at(width)} ${width}w`).join(", ")}" sizes="${sizes}"`;
};

const image = (machine, up) => `<img class="screen" ${sized(machine, up, "(min-width: 1101px) 640px, (min-width: 901px) 55vw, 95vw")} style="aspect-ratio:${machine.aspect ?? "4/3"}" alt="${escape(machine.title)}'s screen${machine.shows ? "" : " after running the program on this page"}">`;

// The picture of a machine that has no program on its page says what it shows.
const screen = (machine, up) => machine.shows
    ? `<figure class="shows">${image(machine, up)}<figcaption>${escape(machine.shows)}</figcaption></figure>` : image(machine, up);

// A screen so wide that a card, which is 4 by 3, would cut too much off.
const wide = machine => { const [width, height] = (machine.aspect ?? "4/3").split("/"); return width / height > 1.6; };

// A portrait screen, beside which a centered title would start far down.
const tall = machine => { const [width, height] = (machine.aspect ?? "4/3").split("/"); return width < height; };

const appIcon = (name, label, up) => `<img class="icon" src="${up}images/app/${name}.png" alt="${label}">`;

// Some machines lose pasted text, so their pages have no button that copies it.
const copies = machine => machine.copy !== "no";

// Machines whose mouse has a right button, so that a right click on the screen is theirs and doesn't paste.
const rightButton = /^(ibm|pcjr|tandy-1000)/;

// Machines whose program the app shows in a window that saves it.
const saves = /^(amstrad-cpc|apple-ii|apple-iigs|atari-8-bit|bbc-micro|color-computer|commodore-|dragon|msx|pet|ti-99|trs-80|vic-20|zx)/;

// How every machine is started, which only says once what the app's buttons are called.
function steps(machine, up) {
    const choose = `Type <code>${escape(machine.search ?? machine.pick.toLowerCase())}</code> and choose <strong>${escape(machine.pick)}</strong>${up && machine.ids.length > 1 ? ` (or <a href="#models">another model</a>)` : ""}`;
    const click = `${machine.needs ? "Click the machine's screen to close the pane on the left." : "Click the machine's screen to type on it."} ${machine.readyHtml}`;
    const start = [
        `${up ? "Open Retrocore." : `<a href="get-started.html">Install</a> and open Retrocore.`} Select ${appIcon("machine-library", "the icon of books and a computer", up)} at the left edge of the window, and then ${appIcon("new-machine", "the icon of a computer with a plus", up)} <strong>New Machine</strong> at the top.`,
        ...machine.beforeHtml
            ? [`${choose}.`, machine.beforeHtml, `Select <strong>Start This Machine</strong>. ${click}`]
            : [`${choose}, and then <strong>Start This Machine</strong>.`, click]
    ];
    if (machine.program) {
        start.push(machine.enterHtml ?? `Type the lines as printed, with Enter after each one.${copies(machine) ? ` Or select <strong>Copy</strong> on the listing, and paste with Shift+Insert${rightButton.test(machine.slug) ? "" : " or a right click"}, or Command+V on a Mac.` : ""}`);
    }

    return `<ol class="steps">${start.map(step => `<li><div>${step}</div></li>`).join("")}</ol>`;
}

const next = (machine, up) => machine.program ? `<div class="next">${machine.endHtml ? `<p>${machine.endHtml}</p>` : ""}${machine.changeHtml
    ? `<p>${machine.changeHtml}</p>${machine.line ? listing(`${machine.line.replaceAll("|", "\n")}\nRUN`, copies(machine)) : ""}` : ""}${saves.test(machine.slug) ? `<p>To keep a program, see <a href="${up}get-started.html#save-your-program">Save your program</a>.</p>` : ""}</div>` : "";

// Runs before the page is drawn, so that a visitor who chose dark or light never sees the other first. Some browsers
// refuse storage to a page opened from disk.
const theme = `try { const theme = localStorage.getItem("theme"); if (theme) { document.documentElement.dataset.theme = theme } } catch { }`;

export function layout(page, site, body) {
    const { up, facts } = site;
    const title = page.path === "index.md" ? page.title : `${page.title} · Retrocore`;
    const hero = page.border ? "set" : page.theme === "dev" ? "set navy" : "set plain";
    const here = name => page.nav === name ? ' aria-current="page"' : "";
    const top = page.path === "index.md" || page.machines ? "" : `<div class="in heading"><h1>${escape(page.title)}</h1><p>${page.summaryText ?? escape(page.summary)}</p></div>`;
    return `<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="color-scheme" content="light dark">
<title>${escape(title)}</title>
<meta name="description" content="${escape(page.summary.replace(/\[([^\]]*)\]\([^)]*\)|[*`]/g, "$1"))}">
<link rel="icon" href="${up}icon.svg">
<link rel="preload" href="${up}fonts/jost.woff2" as="font" type="font/woff2" crossorigin>
<link rel="stylesheet" href="${up}site.css">
<script>${theme}</script>
<script src="${up}site.js" defer></script>
</head>
<body>
<a class="skip" href="#main">Skip to the page</a>
<header class="${hero}" id="set"${page.border ? ` style="${colors(page)}"` : ""}>
<nav class="in bar" aria-label="Site"><a class="name" href="${up}index.html"><img src="${up}icon.svg" width="32" height="32" alt="">Retrocore</a>
<a href="${up}get-started.html"${here("start")}>Get started</a><a href="${up}machines.html"${here("machines")}>Machines</a><a href="${up}disks-and-tapes.html"${here("disks")}>Disks and tapes</a><a href="${up}features.html"${here("features")}>Features</a><a href="${up}developers.html"${here("developers")}>For developers</a><a href="${facts.repository}">GitHub</a>
<button type="button" class="theme" id="theme" aria-label="Dark mode" title="Dark mode" hidden><svg viewBox="0 0 24 24" width="22" height="22" aria-hidden="true"><circle cx="12" cy="12" r="9" fill="none" stroke="currentColor" stroke-width="2"/><path d="M12 3a9 9 0 0 1 0 18z" fill="currentColor"/></svg></button></nav>
${page.top ?? top}
</header>
<main id="main">
${body}
</main>
<footer><div class="in"><p>Retrocore is open source, under the MIT License. It is not made or endorsed by the computers' makers.</p>
<nav aria-label="More"><a href="${facts.repository}/tree/${site.ref}/docs">All guides</a><a href="${up}printer-fonts/index.html">Printer fonts</a><a href="${facts.repository}/issues">Report a problem</a></nav></div></footer>
</body>
</html>
`;
}

// ---- Home ----

export function home(page, site) {
    const { facts, machines } = site;
    const shown = machines.filter(machine => machine.home).sort((a, b) => a.home - b.home);
    const first = shown.find(machine => machine.slug === "commodore-64");
    const data = shown.map(machine => ({
        slug: machine.slug, name: machine.homeName ?? machine.title,
        screen: machine.screen.replace(".png", ""), listing: listing(machine.program, copies(machine)), steps: steps(machine, ""), next: next(machine, "")
    }));
    page.top = `<div class="in top"><div><h1>Which computer do you remember?</h1>
<p>Retrocore runs dozens of classic computers on the one you have now. Pick one, type in a short program and watch it go.</p>
<a class="get" id="get" href="${facts.windows}" data-mac="${facts.mac}" data-linux="${facts.linux}">Download for Windows</a>
<p class="small" id="other">Free, for <a href="get-started.html#windows">Windows</a>, <a href="get-started.html#mac">Mac</a> and <a href="get-started.html#linux">Linux</a>.
Your computer may warn you the first time. <a href="get-started.html">What to do</a></p></div>
<div id="screen">${screen(first, "")}</div></div>
<div class="in"><p class="picked">Each picture is a real screen. The program that drew it, and how to run it, are <a href="#try">below</a>.</p>
<div class="pick" id="pick">${shown.map(machine => `<a href="machines/${machine.slug}.html"${machine === first ? ' class="on"' : ""}>${escape(machine.homeName ?? machine.title)}<span>${machine.homeYear ?? machine.years}</span></a>`).join("")}</div></div>`;
    const name = machine => `<a href="${machine.url}">${escape(machine.short ?? machine.title)}</a>`;
    return `<section class="in try" id="try"><div id="list">${listing(first.program)}</div>
<div><h2 id="how">Try it on the ${escape(first.title)}</h2><div id="steps">${steps(first, "")}</div></div>
<div><div id="next">${next(first, "")}</div><p class="onward"><a id="more" href="${first.url}">More about the ${escape(first.title)}</a></p></div></section>
<section class="grey"><div class="in"><h2>Yours is probably here too</h2><div class="groups">
${grouped(machines).map(group => `<div><h3>${group.name}</h3><p>${group.machines.map(name).join(", ")}</p></div>`).join("\n")}
</div><p class="note">Most are ready to type on as soon as they start. A few, such as the Macintosh, Lisa and Alto, need a system disk before they do much. Each machine's page says what it needs.</p><p class="note"><a href="features.html">Everything Retrocore can do</a></p></div></section>
<section class="in two"><div><h2>Found your old disks?</h2><p>If you have copies of your disks or tapes as files, drop one on the window. Retrocore picks the machine it was made for and starts it.</p>
<p>Anything you change stays separate from your file until you choose to save it.</p><p><a href="disks-and-tapes.html">Using disks and tapes</a></p></div>
<img class="shot" src="images/app/commodore-64.png" alt="Retrocore running a Commodore 64. A bar on the left has the machine, the libraries and its tape recorder."></section>
<section class="navy"><div class="in two"><h2>Want to see how it works inside?</h2><div><p>The Retrocore extension for VS Code lets you write BASIC and assembly for these machines and step through every line, from your own program into the computer's ROM. You can debug BASIC, machine code and the system together, and stop on a memory write, an operating system call or a line of the picture.</p>
<p><a href="vs-code.html">Get started in VS Code</a></p><p><a href="debugging.html">What is different about the debugger</a></p></div></div></section>
<script type="application/json" id="machines">${JSON.stringify(data).replaceAll("<", "\\u003c")}</script>`;
}

// ---- A machine's page ----

const needs = machine => machine.needsHtml ? `<p class="needs">${machine.needsHtml}</p>` : "";

export function machinePage(page, site) {
    const { up, facts, ref } = site;
    page.nav = "machines";
    page.top = `<div class="in top${page.screen ? tall(page) ? " tall" : "" : " alone"}"><div><h1>${escape(page.title)}</h1><p class="years">${page.years}</p><p>${page.summaryHtml}</p>${needs(page)}</div>
${page.screen ? screen(page, up) : ""}</div>`;
    const row = ({ label, summary, variants }) => [`${escape(label)}${variants.length > 1 ? `, as ${escape(variants.join(" or "))}` : ""}`, escape(summary)];
    const models = page.ids.length > 1 && page.models.length === 1 ? `<h2 id="models">Which one to choose</h2><p>${page.chooseHtml ? `${page.chooseHtml} ` : ""}<strong>New Machine</strong> has one ${escape(page.models[0].label)}, with a button for each version: ${escape(new Intl.ListFormat("en", { type: "disjunction", style: "long" }).format(page.models[0].variants).replace(/, or /, " or "))}.</p>` : page.ids.length > 1 ? `<h2 id="models">Which one to choose</h2><p>${page.chooseHtml ?? `Not sure? Choose <strong>${escape(page.pick)}</strong>.`}</p><div class="table"><table><thead><tr><th>In New Machine</th><th>What it is</th></tr></thead><tbody>${page.models.map(model =>
        `<tr>${row(model).map(cell => `<td>${cell}</td>`).join("")}</tr>`).join("")}</tbody></table></div>` : "";
    return `${page.program ? `<section class="in try"><div>${listing(page.program, copies(page))}</div><div><h2>Type this in</h2>${steps(page, up)}</div>${next(page, up)}</section>`
        : page.readyHtml ? `<section class="in text start"><h2>Start it</h2>${steps(page, up)}</section>` : ""}
<article class="in text${page.program ? " after" : ""}">${page.rest}${models}
<h2 id="guide">Everything else</h2><p>The keyboard icon ${appIcon("keys", "", up)} at the bottom right of the window lists all of the machine's keys. The <a href="${facts.repository}/blob/${ref}/docs/${page.guide}">full guide on GitHub</a> covers its options, its hardware and debugging.</p></article>`;
}

// ---- All machines ----

export function machineIndex(page, site, intro) {
    const note = machine => machine.screen && machine.needs ? `<span class="needs-disk">${escape(machine.blank ?? "Needs a disk")}</span>` : "";
    const card = machine => `<li><a href="${machine.url}">
${machine.screen ? `<img ${sized(machine, "", "(max-width: 600px) 45vw, 230px")} alt="" loading="lazy"${wide(machine) ? ` class="wide"` : ""} style="background:${machine.border}">` : `<span class="blank" style="${colors(machine)}">${escape(machine.blank ?? "Needs a disk")}</span>`}
<b>${escape(machine.title)}</b></a>${note(machine)}${machine.models.length > 1 ? `<span>${machine.models.map(model => escape(model.label)).join(", ")}</span>` : ""}</li>`;
    return `<div class="in text">${intro}</div><div class="in">
${grouped(site.machines).map(group => `<section class="maker"><h2 id="${group.name.toLowerCase().replaceAll(" ", "-")}">${group.name}</h2><ul class="cards">${group.machines.map(card).join("")}</ul></section>`).join("\n")}</div>`;
}
