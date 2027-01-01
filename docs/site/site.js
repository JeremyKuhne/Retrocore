// Everything here adds to pages that work without it.

// ---- Dark mode ----

// The page follows the system until the visitor chooses. Choosing what the system has goes back to following it.
const systemDark = matchMedia("(prefers-color-scheme: dark)");
const themeButton = document.getElementById("theme");
const isDark = () => (document.documentElement.dataset.theme ?? (systemDark.matches ? "dark" : "light")) === "dark";
const showTheme = () => { themeButton.setAttribute("aria-pressed", isDark()); };
themeButton.hidden = false;
themeButton.addEventListener("click", () => {
    const dark = !isDark();
    const chosen = dark === systemDark.matches ? undefined : dark ? "dark" : "light";
    if (chosen) { document.documentElement.dataset.theme = chosen; } else { delete document.documentElement.dataset.theme; }
    try { if (chosen) { localStorage.setItem("theme", chosen); } else { localStorage.removeItem("theme"); } } catch { /* It lasts for this page. */ }
    showTheme();
});
systemDark.addEventListener("change", showTheme);
showTheme();

// ---- Copy a listing ----

// A page opened from disk has no clipboard API in some browsers, which still copy what is selected.
function copyText(text) {
    if (navigator.clipboard && isSecureContext) { return navigator.clipboard.writeText(text); }
    const area = document.createElement("textarea");
    area.value = text;
    document.body.append(area);
    area.select();
    const copied = document.execCommand("copy");
    area.remove();
    return copied ? Promise.resolve() : Promise.reject(new Error("The browser refused to copy."));
}

function showCopyButtons(part) {
    for (const button of part.querySelectorAll(".copy")) { button.hidden = false; }
}

document.addEventListener("click", event => {
    const button = event.target.closest(".copy");
    if (!button) { return; }
    // Retrocore presses Enter at the end of a line, so the last needs one to run.
    copyText(button.parentElement.querySelector("pre").textContent + "\n").then(
        () => { button.textContent = "Copied"; },
        () => { button.textContent = "Select the text to copy it"; });
    setTimeout(() => { button.textContent = "Copy"; }, 2500);
});

showCopyButtons(document);

// ---- Pictures ----

// On a phone the app's pictures are too small to read, so one opens by itself, where it can be made larger.
for (const picture of document.querySelectorAll("img.wide")) {
    picture.classList.add("zoom");
    picture.addEventListener("click", () => { location.href = picture.src; });
}

// ---- The home page ----

const pick = document.getElementById("pick");
if (pick) {
    const machines = JSON.parse(document.getElementById("machines").textContent);
    const byId = id => document.getElementById(id);
    const buttons = machines.map(machine => {
        const link = pick.querySelector(`[href="machines/${machine.slug}.html"]`);
        const button = document.createElement("button");
        button.type = "button";
        button.innerHTML = link.innerHTML;
        button.addEventListener("click", () => {
            show(machine);
            history.replaceState(null, "", `#${machine.slug}`);
        });
        link.replaceWith(button);
        return button;
    });

    function show(machine) {
        const image = byId("screen").firstElementChild;
        image.srcset = image.srcset.replace(/[\w-]+(?=-\d+\.png)/g, machine.screen);
        image.src = image.src.replace(/[\w-]+(?=-\d+\.png)/, machine.screen);
        image.alt = `The ${machine.name}'s screen after running the program below`;
        byId("list").innerHTML = machine.listing;
        byId("how").textContent = `Try it on the ${machine.name}`;
        byId("steps").innerHTML = machine.steps;
        byId("next").innerHTML = machine.next;
        byId("more").textContent = `More about the ${machine.name}`;
        byId("more").href = `machines/${machine.slug}.html`;
        buttons.forEach((button, index) => button.setAttribute("aria-pressed", machines[index] === machine));
        showCopyButtons(document);
    }

    show(machines.find(machine => `#${machine.slug}` === location.hash) ?? machines.find(machine => machine.slug === "commodore-64"));

    // The button downloads the visitor's own version. A phone or tablet can't run any, and goes to what to do at a computer.
    const get = byId("get");
    const system = navigator.userAgent;
    if (/Android|iPhone|iPad/.test(system) || (/Macintosh/.test(system) && navigator.maxTouchPoints > 1)) {
        get.textContent = "Get it on your computer";
        get.href = "get-started.html";
    } else if (/Macintosh/.test(system)) {
        get.textContent = "Download for Mac";
        get.href = get.dataset.mac;
    } else if (/Linux|X11/.test(system)) {
        get.textContent = "Download for Linux";
        get.href = get.dataset.linux;
    }
}
