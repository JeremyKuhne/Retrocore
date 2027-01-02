// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import * as assert from "node:assert/strict";
import { test } from "node:test";
import { Script, createContext } from "node:vm";
import { panelSwitch } from "../panel";
import { panelJoystick, panelKeyCode, panelKoalaPad, panelMatrixKey, panelPen, webviewHtml } from "../display";

function panelScript(focusOnLoad = true): string {
    const html = webviewHtml("NONCE", focusOnLoad);
    const open = '<script nonce="NONCE">';
    const start = html.indexOf(open);
    const end = html.lastIndexOf("</script>");
    assert.ok(start >= 0 && end > start, "the page has its script");
    return html.slice(start + open.length, end);
}

test("the display panel's script parses", () => {
    const script = panelScript();
    assert.doesNotThrow(() => new Script(script), "a template-string escape broke the script");
    assert.ok(script.includes(String.raw`join('\n')`), "the rows are joined by a newline escape, not a line break");
});

test("the screen has its own context menu, whose Paste types the clipboard, in place of VS Code's", () => {
    const html = webviewHtml("NONCE");
    const match = /<canvas id="screen"[^>]*data-vscode-context='([^']*)'/.exec(html);
    assert.ok(match, "the screen names its context");
    assert.deepEqual(JSON.parse(match[1]), { webviewSection: "screen", preventDefaultContextMenuItems: true });
});

type Listener = (event: Record<string, unknown>) => void;

interface FakeImage { width: number; height: number; data: Uint8ClampedArray }

/** A stand-in for the canvas's 2D context, recording the pictures put on it. */
class Context2d {
    readonly created: FakeImage[] = [];
    readonly put: Uint8ClampedArray[] = [];
    readonly strokes: { style: string; path: string[] }[] = [];
    private path: string[] = [];
    strokeStyle = "";
    createImageData(width: number, height: number): FakeImage {
        const image = { width, height, data: new Uint8ClampedArray(width * height * 4) };
        this.created.push(image);
        return image;
    }
    putImageData(image: FakeImage): void { this.put.push(image.data.slice()); }
    beginPath(): void { this.path = []; }
    moveTo(x: number, y: number): void { this.path.push(`M${x},${y}`); }
    lineTo(x: number, y: number): void { this.path.push(`L${x},${y}`); }
    stroke(): void { this.strokes.push({ style: this.strokeStyle, path: this.path }); }
}

/** A stand-in for the few DOM pieces the panel's script uses, recording what it posts to the extension. */
class Element {
    readonly listeners = new Map<string, Listener[]>();
    readonly attributes = new Map<string, string>();
    readonly style: Record<string, string> = {};
    hidden = false;
    textContent = "";
    value = "";
    children: unknown[] = [];
    readonly classes = new Set<string>();
    readonly classList = {
        toggle: (name: string, on: boolean): void => { if (on) this.classes.add(name); else this.classes.delete(name); },
        contains: (name: string): boolean => this.classes.has(name)
    };
    width = 0;
    height = 0;
    clientWidth = 0;
    clientHeight = 0;
    getBoundingClientRect(): { left: number; top: number; width: number; height: number } {
        return { left: 0, top: 0, width: this.clientWidth, height: this.clientHeight };
    }
    offsetHeight = 0;
    constructor(readonly dataset: Record<string, string> = {}) {}
    addEventListener(type: string, listener: Listener): void { this.listeners.set(type, [...this.listeners.get(type) ?? [], listener]); }
    setAttribute(name: string, value: unknown): void { this.attributes.set(name, String(value)); }
    getAttribute(name: string): string | null { return this.attributes.get(name) ?? null; }
    focused = 0;
    focus(): void { this.focused++; }
    replaceChildren(...children: unknown[]): void { this.children = children; }
    appendChild(child: unknown): void { this.children.push(child); }
    readonly context = new Context2d();
    getContext(): Context2d { return this.context; }
    dispatch(type: string, event: Record<string, unknown> = {}): void {
        for (const listener of this.listeners.get(type) ?? []) listener({ preventDefault: () => undefined, stopPropagation: () => undefined, ...event });
    }
}

interface PanelWindow extends Element { innerHeight: number; devicePixelRatio: number }

/** The panel's document, with the pointer lock the mouse card uses. */
interface PanelDocument { pointerLockElement: Element | undefined; events: Element; activeElement: Element | undefined }

function loadPanel(state?: unknown, audioContext?: unknown, focusOnLoad = true): {
    posted: unknown[]; screen: Element; byId: Map<string, Element>; groups: Element[]; buttons: Element[]; codes: Element[]; latches: Element[]; taps: Element[]; window: PanelWindow;
    body: Element; saved: () => unknown; sharpSize: (machine: string, width: number, height: number, ratio: number) => unknown;
    document: PanelDocument; frames: (() => void)[];
} {
    const posted: unknown[] = [];
    const ids = ["hiresColors", "hiresColorsChoice", "screen", "display", "text", "status", "disk", "details", "overlay", "ctrl", "reset", "trs80-reset", "model3-reset", "model2-reset", "model2-repeat", "model100-reset", "kaypro-reset", "lisa-reset", "alto-reset", "coleco-reset", "adam-reset", "iigs-reset", "iigs-panel", "ti99-reset", "msx-reset", "spectrum-reset", "zx81-reset", "zx81-function", "zx81-graphics", "zx80-home", "jupiterace-reset", "spectrum-joystick", "cpc-reset", "cpc-joystick", "pc-reset", "pcjr-reset", "pc-joystick", "pcjr-joystick", "tandy-reset", "tandy-joystick", "apple1-reset", "apple1-clear", "coco-reset", "pet-reset", "vic20-reset", "c64-reset", "c128-reset", "shownDisplay", "joystick", "atari-joystick", "atari-help", "atari-functions", "msx-japanese", "msx-pause", "msx-piano", "ti99-joystick", "msx-joystick", "atarist-joystick", "atarist-reset", "altair-reset", "altair-clear", "imsai-reset", "imsai-clear", "sol-reset", "osi400-reset", "osi400-clear", "bbc-reset", "hint", "sound", "volume", "bezel", "scale", "speed", "tapeSpeed", "diskSpeed", "tapeSpeedChoice", "diskSpeedChoice", "mediaSpeedHelp", "off", "offName", "restart", "startMachine", "close", "basic", "screenType", "screenChoice", "mouseState", "frontPanel", "frontPanelButton"];
    const byId = new Map(ids.map(id => [id, new Element()]));
    byId.get("ctrl")?.setAttribute("aria-pressed", "false");
    (byId.get("frontPanel") as Element).hidden = true;
    const buttons = [new Element({ button: "0" }), new Element({ button: "1" })];
    const codes = [new Element({ code: "3" }), new Element({ code: "27" })];
    const taps = [new Element({ tap: "98" }), new Element({ tap: "68" })];
    const latches = [new Element({ latch: "REPEAT" }), new Element({ latch: "55" }), new Element({ latch: "58" })];
    const groups = [new Element({ machine: "apple2 apple3" }), new Element({ machine: "trs80-model1" }), new Element({ machine: "alto" }), new Element({ machine: "lisa alto-music" })];
    // A panel 1240 pixels wide with 900 left for the screen, at 100% display scaling: room for the IIe at 2x.
    const window: PanelWindow = Object.assign(new Element(), { innerHeight: 1000, devicePixelRatio: 1, AudioContext: audioContext });
    const body = new Element();
    body.offsetHeight = 1100;
    (byId.get("bezel") as Element).clientWidth = 1220;
    (byId.get("display") as Element).offsetHeight = 1000;
    const events = new Element();
    const frames: (() => void)[] = [];
    const document = {
        body,
        events,
        pointerLockElement: undefined as Element | undefined,
        exitPointerLock: (): void => {
            document.pointerLockElement = undefined;
            events.dispatch("pointerlockchange");
        },
        addEventListener: (type: string, listener: Listener) => events.addEventListener(type, listener),
        getElementById: (id: string) => byId.get(id),
        createElementNS: () => new Element(),
        activeElement: undefined as Element | undefined,
        querySelector: (selector: string) => buttons.find(button => selector === `[data-button="${button.dataset.button}"]`),
        querySelectorAll: (selector: string) =>
            selector === "[data-button]" ? buttons : selector === "[data-code]" ? codes : selector === "[data-latch]" ? latches : selector === "[data-tap]" ? taps : selector === "[data-machine]" ? groups : []
    };
    // Messages are copied out of the script's own realm, as postMessage does.
    const post = (message: unknown): number => posted.push(JSON.parse(JSON.stringify(message)));
    // The panel's state round-trips through JSON, as VS Code keeps it.
    let kept = state === undefined ? undefined : JSON.stringify(state);
    const getState = (): unknown => kept === undefined ? undefined : JSON.parse(kept);
    const setState = (value: unknown): void => { kept = JSON.stringify(value); };
    const screen = byId.get("screen") as Element & { requestPointerLock?: () => void };
    screen.requestPointerLock = () => {
        document.pointerLockElement = screen;
        events.dispatch("pointerlockchange");
    };
    const requestAnimationFrame = (callback: () => void): number => frames.push(callback);
    // A select's option, as the Screen menu builds them.
    const Option = class { constructor(readonly text: string, readonly value: string) {} };
    const context = createContext({ window, document, Buffer, Promise, requestAnimationFrame, setTimeout, Option, acquireVsCodeApi: () => ({ postMessage: post, getState, setState }) });
    // Node lacks Uint8Array.prototype.setFromBase64, which VS Code's Chromium has; this one behaves the same.
    new Script(`Uint8Array.prototype.setFromBase64 ??= function (text) {
        const bytes = Buffer.from(text, "base64");
        if (bytes.length > this.length) throw new SyntaxError("too long");
        this.set(bytes);
        return { read: text.length, written: bytes.length };
    };`).runInContext(context);
    new Script(panelScript(focusOnLoad)).runInContext(context);
    const sharpSize = context.sharpSize as (machine: string, width: number, height: number, ratio: number) => unknown;
    return { posted, screen, byId, groups, buttons, codes, latches, taps, window, body, saved: getState, sharpSize, document, frames };
}

test("with a mouse card, a click locks the pointer and the mouse moves the card's mouse", () => {
    const { posted, screen, window, document, frames, byId } = loadPanel();
    screen.clientWidth = 560;
    screen.clientHeight = 384;
    const frame = (mouse: number): Record<string, unknown> => ({
        machine: "apple2", rows: [""], cycles: 1, running: true, mouse,
        video: { width: 1, height: 1, pixelFormat: "rgba", pixels: Buffer.from([0, 0, 0, 255]).toString("base64") }
    });
    window.dispatch("message", { data: frame(0) });
    screen.dispatch("mousedown", { button: 0 });
    assert.equal(document.pointerLockElement, undefined, "without a mouse card a click only focuses the screen");
    const state = byId.get("mouseState") as Element;
    assert.equal(state.hidden, true, "no mouse card, no mouse strip");

    window.dispatch("message", { data: frame(4) });
    assert.equal(state.hidden, false);
    assert.match(state.textContent, /click the screen to capture/);
    posted.splice(0);
    screen.dispatch("mousedown", { button: 0 });
    assert.equal(document.pointerLockElement, screen, "the first click locks the pointer");
    assert.match(state.textContent, /captured .*press Esc to release/);
    assert.equal(state.classList.contains("captured"), true);
    assert.equal(byId.get("bezel")?.classList.contains("captured"), true, "the screen's border lights");
    assert.deepEqual(posted.splice(0), [], "and does not press the button");

    // 560 by 384 pixels show 280 by 192 dots: two pixels a dot, and movement goes once a frame.
    screen.dispatch("mousemove", { movementX: 5, movementY: -4 });
    screen.dispatch("mousemove", { movementX: 2, movementY: 0 });
    assert.deepEqual(posted.splice(0), []);
    frames.splice(0).forEach(callback => callback());
    assert.deepEqual(posted.splice(0), [{ mouse: { dx: 3, dy: -2 } }], "half a dot waits for the next movement");

    screen.dispatch("mousedown", { button: 0 });
    screen.dispatch("mouseup", { button: 0 });
    assert.deepEqual(posted.splice(0), [{ mouse: { pressed: true } }, { mouse: { pressed: false } }]);

    document.pointerLockElement = undefined;
    document.events.dispatch("pointerlockchange");
    assert.deepEqual(posted.splice(0), [{ mouse: { pressed: false } }], "letting go releases the button");
    assert.match(state.textContent, /click the screen to capture/, "the strip says how to capture it again");
    assert.equal(byId.get("bezel")?.classList.contains("captured"), false);
});

test("on the Lisa, a click locks the pointer and the mouse moves the Lisa's mouse by steps", () => {
    const { posted, screen, window, document, frames, byId } = loadPanel();
    screen.clientWidth = 960;
    screen.clientHeight = 728;
    window.dispatch("message", { data: {
        machine: "lisa", rows: [], cycles: 1, running: true,
        video: { width: 1, height: 1, pixelFormat: "rgba", pixels: Buffer.from([0, 0, 0, 255]).toString("base64") }
    } });
    const state = byId.get("mouseState") as Element;
    assert.equal(state.hidden, false, "the Lisa always has its mouse");
    assert.match(state.textContent, /^Lisa mouse · click the screen to capture/);
    screen.dispatch("mousedown", { button: 0 });
    assert.equal(document.pointerLockElement, screen);
    assert.match(state.textContent, /captured by the Lisa/);
    posted.splice(0);

    // 960 by 728 pixels show the Lisa's 720 dots, 480 steps, across and its 364 lines down: two pixels a step.
    screen.dispatch("mousemove", { movementX: 7, movementY: -4 });
    frames.splice(0).forEach(callback => callback());
    assert.deepEqual(posted.splice(0), [{ mouse: { dx: 3, dy: -2 } }]);
    screen.dispatch("mousedown", { button: 0 });
    assert.deepEqual(posted.splice(0), [{ mouse: { pressed: true } }]);
});

test("the Apple IIc's mouse is there unless its connector has a joystick, and moves by the picture's dots", () => {
    const { posted, screen, window, document, frames, byId } = loadPanel();
    screen.clientWidth = 1120;
    screen.clientHeight = 768;
    const frame = (mouse: boolean): Record<string, unknown> => ({
        machine: "apple2", model: "Apple IIc", rows: [""], cycles: 1, running: true, mouse,
        video: { width: 1, height: 1, pixelFormat: "rgba", pixels: Buffer.from([0, 0, 0, 255]).toString("base64") }
    });
    window.dispatch("message", { data: frame(false) });
    const state = byId.get("mouseState") as Element;
    assert.equal(state.hidden, true);
    window.dispatch("message", { data: frame(true) });
    assert.match(byId.get("hint")?.textContent ?? "", /Open\/Closed Apple/, "it has the IIe's keys");
    assert.match(state.textContent, /^Apple IIc mouse · click the screen to capture/);
    screen.dispatch("mousedown", { button: 0 });
    assert.equal(document.pointerLockElement, screen);
    assert.match(state.textContent, /captured by the Apple IIc/);
    posted.splice(0);

    // 1120 by 768 pixels show 560 by 192 dots.
    screen.dispatch("mousemove", { movementX: 7, movementY: -8 });
    frames.splice(0).forEach(callback => callback());
    assert.deepEqual(posted.splice(0), [{ mouse: { dx: 3, dy: -2 } }]);
});

test("the IBM PC's or the Tandy 1000's mouse is there when it is on the serial port, with two buttons", () => {
    const { posted, screen, window, document, frames, byId } = loadPanel();
    screen.clientWidth = 1408;
    screen.clientHeight = 960;
    const frame = (mouse: boolean, machine = "ibmpc"): Record<string, unknown> => ({
        machine, rows: [], cycles: 1, running: true, mouse,
        video: { width: 704, height: 480, pixelFormat: "rgba", pixels: Buffer.alloc(704 * 480 * 4).toString("base64") }
    });
    window.dispatch("message", { data: frame(false) });
    const state = byId.get("mouseState") as Element;
    assert.equal(state.hidden, true);
    window.dispatch("message", { data: frame(true) });
    assert.match(state.textContent, /^IBM PC mouse · click the screen to capture/);
    screen.dispatch("mousedown", { button: 0 });
    assert.equal(document.pointerLockElement, screen);
    posted.splice(0);
    screen.dispatch("mousemove", { movementX: 6, movementY: -4 });
    frames.splice(0).forEach(callback => callback());
    screen.dispatch("mousedown", { button: 2 });
    assert.deepEqual(posted.splice(0), [{ mouse: { dx: 3, dy: -2 } }, { mouse: { pressed: true, button: 2 } }]);
    window.dispatch("message", { data: frame(true, "tandy1000") });
    assert.match(state.textContent, /captured by the Tandy 1000/);
    screen.dispatch("mousedown", { button: 2 });
    assert.deepEqual(posted.splice(0), [{ mouse: { pressed: true, button: 2 } }]);
    window.dispatch("message", { data: frame(false, "tandy1000") });
    assert.equal(state.hidden, true);
});

test("the 1351 is a 64's or 128's mouse when the launch puts one in port 1, with two buttons, and leaves port 2 to the keys", () => {
    const { posted, screen, window, frames, byId } = loadPanel();
    screen.clientWidth = 806;
    screen.clientHeight = 470;
    const frame = (machine: string, mouse: boolean): Record<string, unknown> => ({
        machine, rows: [], cycles: 1, running: true, mouse,
        video: { width: 403, height: 235, pixelFormat: "rgba", pixels: Buffer.alloc(403 * 235 * 4).toString("base64") }
    });
    const state = byId.get("mouseState") as Element;
    for (const machine of ["c64", "c128"]) {
        window.dispatch("message", { data: frame(machine, false) });
        assert.equal(state.hidden, true);
        window.dispatch("message", { data: frame(machine, true) });
        assert.match(state.textContent, /^1351 mouse · click the screen to capture/);
    }
    screen.dispatch("mousedown", { button: 0 });
    assert.match(state.textContent, /^Mouse captured by the 1351/);
    posted.splice(0);
    screen.dispatch("mousemove", { movementX: 6, movementY: -4 });
    frames.splice(0).forEach(callback => callback());
    screen.dispatch("mousedown", { button: 2 });
    assert.deepEqual(posted.splice(0), [{ mouse: { dx: 3, dy: -2 } }, { mouse: { pressed: true, button: 2 } }]);

    // On the 128's 80 columns, the picture drawn is the one the pointer's movement is measured on.
    window.dispatch("message", { data: {
        ...frame("c128", true), startDisplay: "vdc",
        displays: [
            { id: "main", name: "40 columns", kind: "raster" },
            { id: "vdc", name: "80 columns", kind: "raster", rows: [], video: {
                width: 806, height: 235, pixelFormat: "rgba", pixels: Buffer.alloc(806 * 235 * 4).toString("base64")
            } }
        ]
    } });
    screen.dispatch("mousemove", { movementX: 6, movementY: -4 });
    frames.splice(0).forEach(callback => callback());
    assert.deepEqual(posted.splice(0), [{ mouse: { dx: 6, dy: -2 } }]);
    window.dispatch("message", { data: frame("c64", true) });
    const joystick = byId.get("joystick") as Element;
    joystick.dispatch("click");
    assert.match(joystick.textContent, /port 2/i);
    joystick.dispatch("click");
    assert.match(joystick.textContent, /off/i);
});

test("on the Macintosh, the mouse moves in dots, and the keys are held, with Ctrl as Command", () => {
    const { posted, screen, window, frames, byId } = loadPanel();
    screen.clientWidth = 1024;
    screen.clientHeight = 684;
    window.dispatch("message", { data: {
        machine: "mac512k", rows: [], cycles: 1, running: true,
        video: { width: 1, height: 1, pixelFormat: "rgba", pixels: Buffer.from([0, 0, 0, 255]).toString("base64") }
    } });
    assert.match((byId.get("mouseState") as Element).textContent, /^Macintosh mouse · click the screen to capture/);
    screen.dispatch("mousedown", { button: 0 });
    posted.splice(0);
    screen.dispatch("mousemove", { movementX: 7, movementY: -4 });
    frames.splice(0).forEach(callback => callback());
    assert.deepEqual(posted.splice(0), [{ mouse: { dx: 3, dy: -2 } }]);
    const key = (type: string, code: string, name: string, modifiers: Record<string, unknown> = {}): void => screen.dispatch(type,
        { key: name, code, ctrlKey: false, altKey: false, shiftKey: false, repeat: false, getModifierState: () => false, ...modifiers });
    const matrix = (code: number, pressed: boolean): unknown => ({ matrix: { key: String(code), pressed } });
    key("keydown", "ControlRight", "Control", { ctrlKey: true });
    key("keydown", "KeyQ", "q", { ctrlKey: true });
    key("keyup", "KeyQ", "q", { ctrlKey: true });
    key("keyup", "ControlRight", "Control");
    key("keydown", "AltLeft", "Alt", { altKey: true });
    key("keyup", "AltLeft", "Alt");
    assert.deepEqual(posted.splice(0),
        [matrix(0x37, true), matrix(0x0C, true), matrix(0x0C, false), matrix(0x37, false), matrix(0x3A, true), matrix(0x3A, false)]);
    key("keydown", "KeyP", "p", { ctrlKey: true });
    let kept = 0;
    key("keydown", "KeyP", "P", { ctrlKey: true, shiftKey: true, repeat: true, stopPropagation: () => { kept++; } });
    assert.equal(kept, 1, "a repeat of a key held isn't VS Code's");
    key("keyup", "KeyP", "P", { ctrlKey: true, shiftKey: true });
    assert.deepEqual(posted.splice(0), [matrix(0x23, true), matrix(0x23, false)], "P is let go with Ctrl and Shift down, as VS Code's own shortcut has them");
    key("keydown", "Numpad5", "5");
    key("keydown", "ArrowUp", "ArrowUp");
    key("keydown", "Escape", "Escape");
    assert.deepEqual(posted.splice(0), [{ code: 53 }], "the keypad types on a model without one, and it has no arrows or Escape");

    // The SE has them all, and a Control of its own.
    window.dispatch("message", { data: {
        machine: "macse", rows: [], cycles: 1, running: true,
        video: { width: 1, height: 1, pixelFormat: "rgba", pixels: Buffer.from([0, 0, 0, 255]).toString("base64") }
    } });
    posted.splice(0);
    for (const [code, held] of [["ControlLeft", 0x37], ["ControlRight", 0x36], ["Numpad5", 0x57], ["ArrowUp", 0x3E], ["Escape", 0x35]] as const) {
        key("keydown", code, code);
        key("keyup", code, code);
        assert.deepEqual(posted.splice(0), [matrix(held, true), matrix(held, false)], code);
    }
});

test("a Teletype's paper keeps its shape and its dots, and the wheel looks back along it", () => {
    const { posted, screen, window, byId, sharpSize } = loadPanel();
    const show = (width: number, height: number, paper?: boolean): void => {
        window.dispatch("message", { data: {
            machine: "altair", rows: [], cycles: 1, running: true, paper,
            video: { width, height, pixelFormat: "rgba", pixels: Buffer.alloc(width * height * 4, 255).toString("base64") }
        } });
        posted.splice(0);
    };

    show(640, 240);
    screen.dispatch("wheel", { deltaY: -100 });
    assert.deepEqual(posted, [], "the glass terminal has nothing to look back at");

    show(1275, 960, true);
    assert.equal((byId.get("display") as Element).style.aspectRatio, "1275/960");
    assert.deepEqual(JSON.parse(JSON.stringify(sharpSize("altair", 1300, 1000, 1))), { width: 1275, height: 960, scale: 1 });
    screen.dispatch("wheel", { deltaY: -100 });
    screen.dispatch("wheel", { deltaY: 100 });
    assert.deepEqual(posted, [{ lookBack: 3 }, { lookBack: -3 }]);
});

test("the Atari ST holds its keys by their scan codes, and its mouse has two buttons and moves in its frame's dots", () => {
    const { posted, screen, window, document, frames, byId, sharpSize } = loadPanel();
    const show = (width: number, height: number): void => {
        window.dispatch("message", { data: {
            machine: "atarist", rows: [], cycles: 1, running: true,
            video: { width, height, pixelFormat: "rgba", pixels: Buffer.alloc(width * height * 4, 255).toString("base64") }
        } });
        posted.splice(0);
    };
    const key = (type: string, code: string, name: string, modifiers: Record<string, unknown> = {}): void => screen.dispatch(type,
        { key: name, code, ctrlKey: false, altKey: false, shiftKey: false, repeat: false, getModifierState: () => false, ...modifiers });
    const matrix = (code: number, pressed: boolean): unknown => ({ matrix: { key: String(code), pressed } });

    show(832, 552);
    assert.equal((byId.get("display") as Element).style.aspectRatio, "832/552");
    assert.deepEqual(JSON.parse(JSON.stringify(sharpSize("atarist", 1700, 1200, 1))), { width: 1664, height: 1104, scale: 2 });
    for (const [code, scan] of [["KeyQ", 0x10], ["KeyP", 0x19], ["KeyA", 0x1E], ["KeyL", 0x26], ["KeyZ", 0x2C], ["KeyM", 0x32], ["Digit1", 2],
        ["Digit0", 0x0B], ["Enter", 0x1C], ["ControlRight", 0x1D], ["ShiftLeft", 0x2A], ["ShiftRight", 0x36], ["AltLeft", 0x38], ["AltRight", 0x38],
        ["CapsLock", 0x3A], ["Home", 0x47], ["ArrowUp", 0x48], ["ArrowDown", 0x50], ["PageDown", 0x61], ["PageUp", 0x62], ["Numpad7", 0x67],
        ["Numpad5", 0x6B], ["Numpad3", 0x6F], ["Numpad0", 0x70], ["NumpadEnter", 0x72]] as const) {
        key("keydown", code, code);
        key("keyup", code, code);
        assert.deepEqual(posted.splice(0), [matrix(scan, true), matrix(scan, false)], code);
    }
    key("keydown", "ShiftLeft", "Shift", { shiftKey: true });
    key("keydown", "Insert", "Insert", { shiftKey: true });
    assert.deepEqual(posted.splice(0), [matrix(0x2A, true), matrix(0x2A, false), { command: "paste" }], "the Shift is not the text's");

    // The keypad is a joystick in port 1, then in port 0, which the host has as 2.
    const joystick = byId.get("atarist-joystick") as Element;
    joystick.dispatch("click");
    assert.equal(joystick.textContent, "Joystick: port 1");
    key("keydown", "Numpad8", "8");
    key("keyup", "Numpad8", "8");
    assert.deepEqual(posted.splice(0), [{ joystick: { port: 1, up: true } }, { joystick: { port: 1 } }]);
    joystick.dispatch("click");
    assert.equal(joystick.textContent, "Joystick: port 0");
    key("keydown", "Numpad0", "0");
    assert.deepEqual(posted.splice(0), [{ joystick: { port: 1 } }, { joystick: { port: 2, fire: true } }]);
    joystick.dispatch("click");
    posted.splice(0);

    for (const [width, height] of [[832, 552], [640, 400]] as const) {
        show(width, height);
        screen.clientWidth = 2 * width;
        screen.clientHeight = 2 * height;
        screen.dispatch("mousedown", { button: 2 });
        assert.equal(document.pointerLockElement, undefined, "only the left button captures the pointer");
        screen.dispatch("mousedown", { button: 0 });
        assert.equal(document.pointerLockElement, screen);
        assert.match((byId.get("mouseState") as Element).textContent, /captured by the Atari ST/);
        posted.splice(0);
        screen.dispatch("mousemove", { movementX: 8, movementY: -4 });
        frames.splice(0).forEach(callback => callback());
        assert.deepEqual(posted.splice(0), [{ mouse: { dx: 4, dy: -2 } }]);
        for (const button of [0, 1, 2]) screen.dispatch("mousedown", { button, preventDefault: () => undefined });
        assert.deepEqual(posted.splice(0), [{ mouse: { pressed: true, button: 0 } }, { mouse: { pressed: true, button: 2 } }], "it has no middle button");
        document.pointerLockElement = undefined;
        document.events.dispatch("pointerlockchange");
        assert.deepEqual(posted.splice(0), [{ mouse: { pressed: false, button: 0 } }, { mouse: { pressed: false, button: 2 } }]);
    }
});

test("the Atari ST's Help, Undo and function keys are buttons, held long enough for its keyboard to read them", async () => {
    const { posted, taps, window } = loadPanel();
    window.dispatch("message", { data: { machine: "atarist", rows: [], cycles: 1, running: true } });
    posted.splice(0);
    taps[0]?.dispatch("click");
    assert.deepEqual(posted.splice(0), [{ matrix: { key: "98", pressed: true } }]);
    await new Promise(resolve => setTimeout(resolve, 150));
    assert.deepEqual(posted.splice(0), [{ matrix: { key: "98", pressed: false } }]);
    const bar = /<span class="keys" data-machine="atarist">([\s\S]*?)<\/span>/.exec(webviewHtml("NONCE"))?.[1] ?? "";
    for (const [scan, name] of [[0x62, "Help"], [0x61, "Undo"], [0x3B, "F1"], [0x44, "F10"]] as const) {
        assert.match(bar, new RegExp(`data-tap="${scan}"[^>]*>${name}<`), name);
    }
});

test("on the Alto, Home and the arrows hold the keyset's keys, and its keyboard's are typed", () => {
    const { posted, screen, window } = loadPanel();
    window.dispatch("message", { data: { machine: "alto", rows: [], cycles: 1, running: true } });
    posted.splice(0);
    const event = (code: string, key: string): Record<string, unknown> =>
        ({ code, key, ctrlKey: false, altKey: false, metaKey: false, shiftKey: false, getModifierState: () => false, preventDefault() { }, stopPropagation() { } });
    const keys = ["Home", "ArrowLeft", "ArrowUp", "ArrowRight", "ArrowDown"];
    for (const [place, code] of keys.entries()) {
        screen.dispatch("keydown", event(code, code));
        screen.dispatch("keydown", event(code, code));
        assert.deepEqual(posted.splice(0), [{ matrix: { key: String(place), pressed: true } }], "once, for all its repeats");
        screen.dispatch("keyup", event(code, code));
        assert.deepEqual(posted.splice(0), [{ matrix: { key: String(place), pressed: false } }]);
    }
    screen.dispatch("keydown", event("KeyA", "a"));
    assert.deepEqual(posted.splice(0), [{ code: 97 }]);
});

test("on the Alto, the sound controls show only with the music hardware", () => {
    const { groups, window } = loadPanel();
    const hidden = (frame: Record<string, unknown>): boolean[] => {
        window.dispatch("message", { data: { machine: "alto", rows: [], cycles: 1, running: true, ...frame } });
        return groups.slice(2).map(group => group.hidden);
    };
    assert.deepEqual(hidden({}), [false, true]);
    assert.deepEqual(hidden({ sound: "speaker" }), [false, false]);
    assert.deepEqual(hidden({ sound: "off" }), [false, false], "off, it can be turned on");
    assert.deepEqual(hidden({}), [false, true]);
});

test("on the Alto, the mouse moves in its display's points and its three buttons are the left, middle and right", () => {
    const { posted, screen, window, document, frames, byId } = loadPanel();
    screen.clientWidth = 1212;
    screen.clientHeight = 1616;
    window.dispatch("message", { data: {
        machine: "alto", rows: [], cycles: 1, running: true,
        video: { width: 1, height: 1, pixelFormat: "rgba", pixels: Buffer.from([0, 0, 0, 255]).toString("base64") }
    } });
    const state = byId.get("mouseState") as Element;
    assert.match(state.textContent, /^Alto mouse · click the screen to capture/);
    screen.dispatch("mousedown", { button: 2 });
    assert.equal(document.pointerLockElement, undefined, "only the left button captures the pointer");
    screen.dispatch("mousedown", { button: 0 });
    assert.equal(document.pointerLockElement, screen);
    assert.match(state.textContent, /captured by the Alto/);
    posted.splice(0);

    // 1212 by 1616 pixels show the Alto's 606 by 808 points: two pixels a point.
    screen.dispatch("mousemove", { movementX: 9, movementY: -4 });
    frames.splice(0).forEach(callback => callback());
    assert.deepEqual(posted.splice(0), [{ mouse: { dx: 4, dy: -2 } }]);
    for (const button of [0, 1, 2]) screen.dispatch("mousedown", { button, preventDefault: () => undefined });
    screen.dispatch("mouseup", { button: 1 });
    assert.deepEqual(posted.splice(0), [
        { mouse: { pressed: true, button: 0 } }, { mouse: { pressed: true, button: 1 } },
        { mouse: { pressed: true, button: 2 } }, { mouse: { pressed: false, button: 1 } }
    ]);

    document.pointerLockElement = undefined;
    document.events.dispatch("pointerlockchange");
    assert.deepEqual(posted.splice(0), [0, 1, 2].map(button => ({ mouse: { pressed: false, button } })),
        "letting go releases every button");
});

test("taking the mouse card out, or the session ending, gives the pointer back", () => {
    const { screen, window, document, byId } = loadPanel();
    screen.clientWidth = 560;
    screen.clientHeight = 384;
    const frame = (mouse: number): Record<string, unknown> => ({
        machine: "apple2", rows: [""], cycles: 1, running: true, mouse,
        video: { width: 1, height: 1, pixelFormat: "rgba", pixels: Buffer.from([0, 0, 0, 255]).toString("base64") }
    });
    const state = byId.get("mouseState") as Element;
    window.dispatch("message", { data: frame(4) });
    screen.dispatch("mousedown", { button: 0 });
    assert.equal(document.pointerLockElement, screen);

    window.dispatch("message", { data: frame(0) });
    assert.equal(document.pointerLockElement, undefined, "the card was taken out");
    assert.equal(state.hidden, true);
    assert.equal(byId.get("bezel")?.classList.contains("captured"), false);

    window.dispatch("message", { data: frame(4) });
    screen.dispatch("mousedown", { button: 0 });
    assert.equal(document.pointerLockElement, screen);
    window.dispatch("message", { data: { ended: { name: "IIe" } } });
    assert.equal(document.pointerLockElement, undefined, "the session ended");
    assert.equal(state.hidden, true);
    screen.dispatch("mousedown", { button: 0 });
    assert.equal(document.pointerLockElement, undefined, "an ended machine's last frame does not capture the mouse");
});

test("Screen follows the host's monitor, and the panel's choice is kept and sent to each new session", () => {
    const frame = (screen: string): Record<string, unknown> => ({
        machine: "apple2", rows: [""], cycles: 1, running: true, screen, screens: ["color", "white", "green", "amber"],
        video: { width: 1, height: 1, pixelFormat: "rgba", pixels: Buffer.from([0, 0, 0, 255]).toString("base64") }
    });
    const first = loadPanel();
    const select = first.byId.get("screenType") as Element;
    first.window.dispatch("message", { data: frame("amber") });
    assert.equal(select.value, "amber", "the launch's monitor shows");
    first.posted.splice(0);
    select.value = "green";
    select.dispatch("change");
    assert.deepEqual(first.posted.splice(0), [{ command: "screen", screen: "green" }]);
    assert.equal((first.saved() as { screen?: string }).screen, "green");

    // A later session starts in color: the panel sends its choice once, and the host's frames then agree.
    const later = loadPanel(first.saved());
    later.window.dispatch("message", { data: frame("color") });
    later.window.dispatch("message", { data: frame("color") });
    assert.deepEqual(later.posted.filter(message => (message as { command?: string }).command === "screen"), [{ command: "screen", screen: "green" }]);
    later.window.dispatch("message", { data: frame("green") });
    assert.equal((later.byId.get("screenType") as Element).value, "green");
});

test("Screen offers each machine's own monitors, and keeps a choice another machine lacks", () => {
    const frame = (machine: string, screen: string | undefined, screens: string[] | undefined): Record<string, unknown> => ({
        machine, rows: [""], cycles: 1, running: true, screen, screens,
        video: { width: 1, height: 1, pixelFormat: "rgba", pixels: Buffer.from([0, 0, 0, 255]).toString("base64") }
    });
    const screenCommands = (posted: unknown[]): unknown[] => posted.filter(message => (message as { command?: string }).command === "screen");
    const panel = loadPanel({ screen: "color" });
    const choice = panel.byId.get("screenChoice") as Element;
    const select = panel.byId.get("screenType") as Element;
    // The Apple-1's media is a cassette alone, with no disks.
    const apple1 = { ...frame("apple1", "green", ["green", "white", "amber"]), media: { cassette: { path: "basic.wav", recording: false, motor: true } } };
    panel.window.dispatch("message", { data: apple1 });
    assert.deepEqual(panel.posted.filter(message => "error" in (message as object)), [], "the frame draws without an error");
    assert.match((panel.byId.get("status") as Element).textContent, /Tape playing/);
    assert.equal(choice.hidden, false, "every machine has the menu");
    assert.deepEqual(select.children.map(option => (option as { value: string }).value), ["green", "white", "amber"], "a monochrome machine offers no color");
    assert.equal(select.value, "green", "a monochrome machine starts green");
    assert.deepEqual(screenCommands(panel.posted), [], "color is not asked of a machine without it");
    assert.equal((panel.saved() as { screen?: string }).screen, "color", "the choice is kept for the next machine that has it");

    select.value = "amber";
    select.dispatch("change");
    assert.deepEqual(screenCommands(panel.posted.splice(0)), [{ command: "screen", screen: "amber" }]);

    // A host too old to say leaves the menu out.
    panel.window.dispatch("message", { data: frame("trs80-model1", undefined, undefined) });
    assert.equal(choice.hidden, true);
});

test("Screen says how each monitor looks, and is left out with only one", () => {
    const panel = loadPanel();
    const select = panel.byId.get("screenType") as Element;
    const choice = panel.byId.get("screenChoice") as unknown as { title: string; hidden: boolean };
    const show = (machine: string, screen: string, screens: string[]): void => panel.window.dispatch("message", { data: {
        machine, rows: [""], cycles: 1, running: true, screen, screens,
        video: { width: 1, height: 1, pixelFormat: "rgba", pixels: Buffer.from([0, 0, 0, 255]).toString("base64") }
    } });
    show("apple2", "color", ["color", "composite", "tv", "rgb", "white", "green", "amber"]);
    const options = select.children as unknown as { title: string }[];
    assert.match(options[1].title, /Filled areas are solid colors/);
    assert.match(choice.title, /picture\.\n\n.*striped/);
    select.value = "rgb";
    select.dispatch("change");
    assert.match(choice.title, /no fringes/);

    // The same monitors on another machine look different.
    show("c64", "color", ["color", "tv", "white", "green", "amber"]);
    show("spectrum", "color", ["color", "white", "green", "amber"]);
    show("zx81", "white", ["white", "green", "amber"]);
    show("ibmpc", "color", ["color", "white", "green", "amber"]);
    assert.match(choice.title, /An RGB monitor: each pixel/);
    show("trs80-model100", "lcd", ["lcd"]);
    assert.equal(choice.hidden, true, "a liquid crystal panel");
    show("atarist", "white", ["white"]);
    assert.equal(choice.hidden, true, "the STacy's panel");
});

test("Screen offers an NTSC Atari its composite monitor, its default, before Color", () => {
    const panel = loadPanel();
    const select = panel.byId.get("screenType") as Element;
    panel.window.dispatch("message", { data: {
        machine: "atari800", model: "Atari 800", rows: [""], cycles: 1, running: true, screen: "composite",
        screens: ["composite", "color", "tv", "white", "green", "amber"],
        video: { width: 1, height: 1, pixelFormat: "rgba", pixels: Buffer.from([0, 0, 0, 255]).toString("base64") }
    } });
    const options = select.children as unknown as { text: string; value: string }[];
    assert.deepEqual(options.map(option => option.text), ["Color composite", "Color", "Color TV", "Black and white", "Green", "Amber"]);
    assert.equal(select.value, "composite");
});

test("Screen names a IIe's RGB monitor Color RGB, after Color", () => {
    const panel = loadPanel();
    const select = panel.byId.get("screenType") as Element;
    panel.window.dispatch("message", { data: {
        machine: "apple2", model: "Enhanced Apple IIe", rows: [""], cycles: 1, running: true, screen: "rgb",
        screens: ["color", "rgb", "white", "green", "amber"],
        video: { width: 1, height: 1, pixelFormat: "rgba", pixels: Buffer.from([0, 0, 0, 255]).toString("base64") }
    } });
    const options = select.children as unknown as { text: string; value: string }[];
    assert.deepEqual(options.map(option => option.text), ["Color", "Color RGB", "Black and white", "Green", "Amber"]);
    assert.equal(select.value, "rgb");
});

test("Screen names an Apple IIgs's color monitor Color RGB, and another machine's Color", () => {
    const panel = loadPanel();
    const select = panel.byId.get("screenType") as Element;
    const names = (machine: string): string[] => {
        panel.window.dispatch("message", { data: {
            machine, rows: [""], cycles: 1, running: true, screen: "color", screens: ["color", "white", "green", "amber"],
            video: { width: 1, height: 1, pixelFormat: "rgba", pixels: Buffer.from([0, 0, 0, 255]).toString("base64") }
        } });
        return (select.children as unknown as { text: string }[]).map(option => option.text);
    };
    assert.deepEqual(names("apple2gs"), ["Color RGB", "Black and white", "Green", "Amber"]);
    assert.equal(select.value, "color", "a launch still calls it color");
    assert.match((select.children as unknown as { title: string }[])[0].title, /^An RGB monitor/);
    assert.deepEqual(names("apple3"), ["Color", "Black and white", "Green", "Amber"]);
});

test("Hi-res colors shows on an Apple IIgs alone, and its choice is kept and sent", () => {
    const frame = (machine: string, hiresColors: string | undefined): Record<string, unknown> => ({
        machine, rows: [""], cycles: 1, running: true, screen: "color", screens: ["color", "composite"], hiresColors,
        video: { width: 1, height: 1, pixelFormat: "rgba", pixels: Buffer.from([0, 0, 0, 255]).toString("base64") }
    });
    const first = loadPanel();
    const choice = first.byId.get("hiresColorsChoice") as Element;
    const select = first.byId.get("hiresColors") as Element;
    first.window.dispatch("message", { data: frame("apple2", undefined) });
    assert.equal(choice.hidden, true);
    first.window.dispatch("message", { data: frame("apple2gs", "iigs") });
    assert.equal(choice.hidden, false);
    assert.equal(select.value, "iigs");
    first.posted.splice(0);
    select.value = "iie";
    select.dispatch("change");
    assert.deepEqual(first.posted.splice(0), [{ command: "hiresColors", hiresColors: "iie" }]);

    const later = loadPanel(first.saved());
    later.window.dispatch("message", { data: frame("apple2gs", "iigs") });
    later.window.dispatch("message", { data: frame("apple2gs", "iigs") });
    assert.deepEqual(later.posted.filter(message => (message as { command?: string }).command === "hiresColors"), [{ command: "hiresColors", hiresColors: "iie" }]);
    later.window.dispatch("message", { data: frame("apple2gs", "iie") });
    assert.equal((later.byId.get("hiresColors") as Element).value, "iie");
});

test("the panel sends control characters, the Apple keys and CONTROL-RESET", () => {
    const { posted, screen, byId, buttons } = loadPanel();
    const key = (key: string, extra: Record<string, unknown> = {}): void =>
        screen.dispatch("keydown", { key, code: "", ctrlKey: false, altKey: false, ...extra });

    key("c", { ctrlKey: true });
    key("[", { ctrlKey: true });
    key("Cancel", { ctrlKey: true });
    key("ñ");                   // not ASCII, and no machine's key: nothing is sent
    key("a");
    screen.dispatch("keydown", { key: "Alt", code: "AltLeft" });
    screen.dispatch("keyup", { key: "Alt", code: "AltLeft" });
    screen.dispatch("keydown", { key: "Alt", code: "AltRight" });
    assert.deepEqual(posted.splice(0), [
        { code: 3 }, { code: 27 }, { command: "reset" }, { code: 97 },
        { button: 0, pressed: true }, { button: 0, pressed: false }, { button: 1, pressed: true }
    ]);

    // A clicked Apple key stays down until clicked again.
    buttons[0].dispatch("click");
    assert.equal(buttons[0].getAttribute("aria-pressed"), "true");
    posted.splice(0);
    byId.get("ctrl")?.dispatch("click");
    key("g");
    assert.deepEqual(posted.splice(0), [{ code: 7 }], "the Ctrl button makes the next letter CONTROL-G");
    byId.get("reset")?.dispatch("click");
    assert.deepEqual(posted.splice(0), [{ command: "reset" }]);
});

test("the PET types PETSCII: STOP, HOME, the cursor keys, DEL and INST, and its key bar has Stop, Clr and Reset", () => {
    const { posted, screen, byId, window } = loadPanel();
    window.dispatch("message", { data: {
        machine: "pet", model: "pet2001-basic2", rows: [""], cycles: 1, running: true,
        speed: { setting: 1, accelerated: true, actual: 20, hertz: 20000000 },
        media: {
            cassette1: { path: "game.tap", mode: "playing", recording: false, motor: true }, cassette2: { path: null },
            disks: [
                { device: "disk8-0", path: "demo.d64", mounted: true, writeProtected: false, track: 18, motor: true },
                { device: "disk8-1", path: null, mounted: false, writeProtected: false, track: 1, motor: false }
            ]
        },
        video: { width: 1, height: 1, pixelFormat: "rgba", pixels: Buffer.from([0, 0, 0, 255]).toString("base64") }
    } });
    assert.deepEqual(posted.filter(message => "error" in (message as object)), [], "the frame draws without an error");
    assert.equal(byId.get("status")?.textContent, "Running · Fast tape · 20.00× · 20.00 MHz · Tape 1 playing · motor on");
    assert.equal(byId.get("disk")?.textContent, "Unit 8 drive 0 track 18 · motor on", "a 4040's drive by its unit and track");
    assert.equal(byId.get("display")?.style.aspectRatio, "320/200", "the PET's dots are square");
    assert.match(byId.get("hint")?.textContent ?? "", /^Esc: STOP · Home: HOME · Backspace: DEL · Insert: INST · Tab: TAB \(business keyboard\) · Ctrl\+F12: Reset/);
    posted.splice(0);
    for (const key of ["Escape", "Home", "ArrowLeft", "ArrowRight", "ArrowUp", "ArrowDown", "Backspace", "Delete", "Insert", "Enter", "a"]) {
        screen.dispatch("keydown", { key, code: "", ctrlKey: false, altKey: false, shiftKey: false });
    }
    assert.deepEqual(posted.splice(0).map(message => (message as { code: number }).code), [3, 19, 157, 29, 145, 17, 20, 20, 148, 13, 97]);
    byId.get("pet-reset")?.dispatch("click");
    assert.deepEqual(posted.splice(0), [{ command: "reset" }], "the reset switch");
});

test("the VIC-20 types PETSCII, shows its Datasette stopped and its drive by device, and its RESTORE codes pass to the host", () => {
    const { posted, screen, byId, window } = loadPanel();
    window.dispatch("message", { data: {
        machine: "vic20", standard: "pal", rows: [""], cycles: 1, running: true,
        speed: { setting: 1, accelerated: false, actual: 1, hertz: 1108404 },
        media: {
            cassette: { path: "game.tap", mode: "stopped", recording: false, motor: false },
            disks: [{ device: "disk8", path: "demo.d64", mounted: true, writeProtected: false, track: 18, motor: true }]
        },
        video: { width: 1, height: 1, pixelFormat: "rgba", pixels: Buffer.from([0, 0, 0, 255]).toString("base64") }
    } });
    assert.deepEqual(posted.filter(message => "error" in (message as object)), [], "the frame draws without an error");
    assert.equal(byId.get("status")?.textContent, "Running · 1.00× · 1.11 MHz · Tape stopped");
    assert.equal(byId.get("disk")?.textContent, "Device 8 track 18 · motor on", "a 1541 by its device and track");
    assert.equal(byId.get("display")?.style.aspectRatio, "4/3");
    assert.match(byId.get("hint")?.textContent ?? "", /^Esc: RUN\/STOP · Home: HOME/);
    posted.splice(0);
    for (const key of ["Escape", "Home", "ArrowLeft", "ArrowRight", "ArrowUp", "ArrowDown", "Backspace", "Insert", "Enter", "a"]) {
        screen.dispatch("keydown", { key, code: "", ctrlKey: false, altKey: false, shiftKey: false });
    }
    assert.deepEqual(posted.splice(0).map(message => (message as { code: number }).code), [3, 19, 157, 29, 145, 17, 20, 148, 13, 97]);
    // The key bar's buttons post their data-code, which the key bar's test reads; those above 255 pass the panel's check.
    const html = webviewHtml("NONCE");
    const bar = /<span class="keys" data-machine="vic20">([\s\S]*?)<\/span>/.exec(html)?.[1] ?? "";
    for (const code of [256, 257, 258]) {
        assert.match(bar, new RegExp(`data-code="${code}"`));
        assert.equal(panelKeyCode({ code }), code, "the key bar's RESTORE keys pass to the host");
    }
    byId.get("vic20-reset")?.dispatch("click");
    assert.deepEqual(posted.splice(0), [{ command: "reset" }], "the reset switch");
});

test("the Apple IIgs holds its keys by their codes, latches Open Apple and Option, and follows Caps Lock", () => {
    const { posted, screen, byId, latches, window, document, frames } = loadPanel(undefined, undefined, true);
    screen.clientWidth = 1408;
    screen.clientHeight = 960;
    window.dispatch("message", { data: {
        machine: "apple2gs", rows: [], cycles: 1, running: true,
        video: { width: 1, height: 1, pixelFormat: "rgba", pixels: Buffer.from([0, 0, 0, 255]).toString("base64") }
    } });
    assert.match(byId.get("hint")?.textContent ?? "", /Open Apple/);
    posted.splice(0);
    let caps = false;
    const key = (type: string, code: string, name = "", modifiers: Record<string, unknown> = {}): void => screen.dispatch(type,
        { key: name, code, ctrlKey: false, altKey: false, shiftKey: false, repeat: false, getModifierState: () => caps, ...modifiers });
    const matrix = (code: number, pressed: boolean): unknown => ({ matrix: { key: String(code), pressed } });

    // Open Apple-Q by Left Alt, and both Shift keys, which the machine reads as one.
    key("keydown", "AltLeft", "Alt", { altKey: true });
    key("keydown", "KeyQ", "q", { altKey: true });
    key("keyup", "KeyQ", "q", { altKey: true });
    key("keyup", "AltLeft", "Alt");
    key("keydown", "ShiftLeft", "Shift", { shiftKey: true });
    key("keydown", "ShiftRight", "Shift", { shiftKey: true });
    key("keyup", "ShiftLeft", "Shift", { shiftKey: true });
    key("keyup", "ShiftRight", "Shift");
    assert.deepEqual(posted.splice(0),
        [matrix(0x37, true), matrix(0x0C, true), matrix(0x0C, false), matrix(0x37, false), matrix(0x38, true), matrix(0x38, false)]);

    // Caps Lock is down while the host's is on, whichever key says so.
    caps = true;
    key("keydown", "CapsLock", "CapsLock");
    key("keyup", "CapsLock", "CapsLock");
    caps = false;
    key("keydown", "Digit1", "1");
    key("keyup", "Digit1", "1");
    assert.deepEqual(posted.splice(0), [matrix(0x39, true), matrix(0x39, false), matrix(0x12, true), matrix(0x12, false)]);

    // A latched Open Apple stays down through Left Alt.
    latches[1].dispatch("click");
    assert.equal(latches[1].getAttribute("aria-pressed"), "true");
    key("keydown", "AltLeft", "Alt", { altKey: true });
    key("keyup", "AltLeft", "Alt");
    latches[1].dispatch("click");
    assert.deepEqual(posted.splice(0), [matrix(0x37, true), matrix(0x37, false)]);
    latches[2].dispatch("click");
    latches[2].dispatch("click");
    assert.deepEqual(posted.splice(0), [matrix(0x3a, true), matrix(0x3a, false)]);

    // The mouse moves in the frame's 704 dots across and 240 lines down.
    screen.dispatch("mousedown", { button: 0 });
    assert.equal(document.pointerLockElement, screen);
    assert.match(byId.get("mouseState")?.textContent ?? "", /captured by the Apple IIgs/);
    screen.dispatch("mousemove", { movementX: 5, movementY: -4 });
    frames.splice(0).forEach(callback => callback());
    assert.deepEqual(posted.splice(0), [{ mouse: { dx: 2, dy: -1 } }]);
});

test("the Model II holds its keys on its keyboard's matrix while they are down, and Alt or the Repeat button holds REPEAT", () => {
    const { posted, screen, byId, latches, window } = loadPanel();
    window.dispatch("message", { data: {
        machine: "trs80-model2", rows: [""], cycles: 1, running: true,
        video: { width: 1, height: 1, pixelFormat: "rgba", pixels: Buffer.from([0, 0, 0, 255]).toString("base64") }
    } });
    assert.deepEqual(posted.filter(message => "error" in (message as object)), [], "the frame draws without an error");
    assert.match(byId.get("hint")?.textContent ?? "", /Alt or the Repeat button: REPEAT/);
    posted.splice(0);
    const key = (type: string, code: string, name = "", modifiers: Record<string, boolean> = {}): void =>
        screen.dispatch(type, { key: name, code, ctrlKey: false, altKey: false, shiftKey: false, repeat: false, ...modifiers });
    const matrix = (name: string, pressed: boolean): unknown => ({ matrix: { key: name, pressed } });

    // A key held with REPEAT: the browser's own repeats are not sent, as the keyboard's ROM repeats it.
    key("keydown", "AltLeft", "Alt", { altKey: true });
    key("keydown", "KeyA", "a", { altKey: true });
    key("keydown", "KeyA", "a", { altKey: true, repeat: true });
    key("keyup", "KeyA", "a", { altKey: true });
    key("keyup", "AltLeft", "Alt");
    assert.deepEqual(posted.splice(0), [matrix("REPEAT", true), matrix("A", true), matrix("A", false), matrix("REPEAT", false)]);

    // SHIFT and CTRL are keys of their own; both Ctrl keys hold CTRL until the last is let go.
    key("keydown", "ShiftRight", "Shift", { shiftKey: true });
    key("keydown", "Digit2", "@", { shiftKey: true });
    key("keyup", "Digit2", "@", { shiftKey: true });
    key("keyup", "ShiftRight", "Shift");
    key("keydown", "ControlLeft", "Control", { ctrlKey: true });
    key("keydown", "ControlRight", "Control", { ctrlKey: true });
    key("keyup", "ControlLeft", "Control", { ctrlKey: true });
    key("keyup", "ControlRight", "Control");
    assert.deepEqual(posted.splice(0), [
        matrix("Right SHIFT", true), matrix("2", true), matrix("2", false), matrix("Right SHIFT", false),
        matrix("CTRL", true), matrix("CTRL", false)
    ]);

    // The Repeat button holds REPEAT until it is clicked again, Alt meanwhile changing nothing.
    const repeat = latches[0];
    repeat.dispatch("click");
    assert.equal(repeat.getAttribute("aria-pressed"), "true");
    key("keydown", "AltRight", "Alt", { altKey: true });
    key("keyup", "AltRight", "Alt");
    repeat.dispatch("click");
    assert.equal(repeat.getAttribute("aria-pressed"), "false");
    assert.deepEqual(posted.splice(0), [matrix("REPEAT", true), matrix("REPEAT", false)]);

    // A key the Model II has no place for types its character; the keys held let go when the panel loses focus.
    key("keydown", "Backslash", "\\");
    key("keydown", "KeyB", "b");
    key("keydown", "Numpad7", "7");
    window.dispatch("blur");
    assert.deepEqual(posted.splice(0), [{ code: 92 }, matrix("B", true), matrix("Keypad 7", true), matrix("B", false), matrix("Keypad 7", false)]);
    key("keyup", "KeyB", "b");
    assert.deepEqual(posted.splice(0), [], "a key let go after the blur sends nothing more");

    // Ctrl+F12 still resets.
    key("keydown", "F12", "F12", { ctrlKey: true });
    assert.deepEqual(posted.splice(0), [{ command: "reset" }]);

    // A session ending lets the Repeat button and the keys held up, so the next session starts with them up.
    repeat.dispatch("click");
    key("keydown", "KeyC", "c");
    window.dispatch("message", { data: { ended: { name: "Model II" } } });
    assert.equal(repeat.getAttribute("aria-pressed"), "false");
    key("keyup", "KeyC", "c");
    assert.deepEqual(posted.splice(0), [matrix("REPEAT", true), matrix("C", true)], "nothing goes to the ended session");
    // Repeat clicked while the machine is off comes up again with the next session's first frame.
    repeat.dispatch("click");
    window.dispatch("message", { data: {
        machine: "trs80-model2", rows: [""], cycles: 1, running: true,
        video: { width: 1, height: 1, pixelFormat: "rgba", pixels: Buffer.from([0, 0, 0, 255]).toString("base64") }
    } });
    assert.equal(repeat.getAttribute("aria-pressed"), "false", "the restarted machine's REPEAT is up");
    key("keydown", "KeyC", "c");
    key("keyup", "KeyC", "c");
    assert.deepEqual(posted.splice(0).filter(message => "matrix" in (message as object)),
        [matrix("REPEAT", true), matrix("REPEAT", false), matrix("C", true), matrix("C", false)],
        "REPEAT, clicked while off, is let go as the new session's first frame comes, which the extension passes on only "
        + "if it reached that session; keys go to the new session as usual");

    // A key held down while the machine is off, which may reach a session that has just started, is let go as that
    // session's first frame comes; its own release then sends nothing more.
    window.dispatch("message", { data: { ended: { name: "Model II" } } });
    key("keydown", "KeyG", "g");
    window.dispatch("message", { data: {
        machine: "trs80-model2", rows: [""], cycles: 1, running: true,
        video: { width: 1, height: 1, pixelFormat: "rgba", pixels: Buffer.from([0, 0, 0, 255]).toString("base64") }
    } });
    key("keyup", "KeyG", "g");
    assert.deepEqual(posted.splice(0).filter(message => "matrix" in (message as object)), [matrix("G", true), matrix("G", false)]);

    // The extension moving the screen to another session, which lets go of the keys held on the one it left, lets
    // the screen's keys and Repeat button up too.
    repeat.dispatch("click");
    assert.equal(repeat.getAttribute("aria-pressed"), "true");
    key("keydown", "KeyE", "e");
    posted.splice(0);
    window.dispatch("message", { data: { matrixReleased: true } });
    assert.equal(repeat.getAttribute("aria-pressed"), "false");
    assert.deepEqual(posted.splice(0), [matrix("E", false), matrix("REPEAT", false)],
        "each key still held is let go, for the extension to pass on if it went down on the new session");
    key("keyup", "KeyE", "e");
    assert.deepEqual(posted.splice(0), [], "E's release went with the others");

    // A key held after that, as the new session's frame shows another Model II model, is still held, and goes up.
    key("keydown", "KeyF", "f");
    window.dispatch("message", { data: {
        machine: "trs80-model2", model: "Model 16", rows: [""], cycles: 1, running: true,
        video: { width: 1, height: 1, pixelFormat: "rgba", pixels: Buffer.from([0, 0, 0, 255]).toString("base64") }
    } });
    key("keyup", "KeyF", "f");
    assert.deepEqual(posted.splice(0).filter(message => "matrix" in (message as object)), [matrix("F", true), matrix("F", false)]);

    // Another machine coming in lets the Repeat button and the keys held up, sending nothing to it.
    repeat.dispatch("click");
    key("keydown", "KeyD", "d");
    posted.splice(0);
    window.dispatch("message", { data: {
        machine: "trs80-model1", rows: [""], cycles: 1, running: true,
        video: { width: 1, height: 1, pixelFormat: "rgba", pixels: Buffer.from([0, 0, 0, 255]).toString("base64") }
    } });
    assert.equal(repeat.getAttribute("aria-pressed"), "false");
    key("keyup", "KeyD", "d");
    assert.deepEqual(posted.filter(message => "matrix" in (message as object)), []);

    // The extension passes on a key's name and whether it is down, and nothing else.
    assert.deepEqual(panelMatrixKey({ matrix: { key: "A", pressed: true, extra: 1 } }), { key: "A", pressed: true });
    assert.equal(panelMatrixKey({ matrix: { key: "A" } }), undefined);
    assert.equal(panelMatrixKey({ matrix: { key: "", pressed: true } }), undefined);
    assert.equal(panelMatrixKey({ code: 3 }), undefined);
});

test("the 64 types PETSCII, shows its PAL frame's shape, and the numeric keypad is its joystick while Joystick names a port", () => {
    const { posted, screen, byId, window } = loadPanel();
    window.dispatch("message", { data: {
        machine: "c64", standard: "pal", rows: [""], cycles: 1, running: true,
        video: { width: 384, height: 272, pixelFormat: "rgba", pixels: Buffer.alloc(384 * 272 * 4).toString("base64") }
    } });
    assert.deepEqual(posted.filter(message => "error" in (message as object)), [], "the frame draws without an error");
    assert.equal(byId.get("display")?.style.aspectRatio, "384/272", "PAL's 384 dots by 272 lines, square");
    assert.match(byId.get("hint")?.textContent ?? "", /Numpad: joystick/);
    posted.splice(0);
    for (const key of ["Escape", "Home", "ArrowLeft", "Backspace", "Insert", "Enter", "a"]) {
        screen.dispatch("keydown", { key, code: "", ctrlKey: false, altKey: false, shiftKey: false });
    }
    assert.deepEqual(posted.splice(0).map(message => (message as { code: number }).code), [3, 19, 157, 20, 148, 13, 97]);

    // With Joystick off, the keypad types; on, it is port 2's stick, then port 1's.
    const keypad = (type: string, code: string, key = code.replace("Numpad", "")): void =>
        screen.dispatch(type, { key, code, ctrlKey: false, altKey: false, shiftKey: false, repeat: false });
    keypad("keydown", "Numpad8");
    assert.deepEqual(posted.splice(0), [{ code: 56 }], "off, the keypad types 8");
    const joystick = byId.get("joystick") as Element;
    joystick.dispatch("click");
    assert.equal(joystick.textContent, "Joystick: port 2");
    assert.deepEqual(posted.splice(0), []);
    keypad("keydown", "Numpad9");
    keypad("keydown", "Numpad0");
    keypad("keyup", "Numpad9");
    assert.deepEqual(posted.splice(0), [
        { joystick: { port: 2, up: true, right: true } },
        { joystick: { port: 2, up: true, right: true, fire: true } },
        { joystick: { port: 2, fire: true } }
    ]);
    joystick.dispatch("click");
    assert.equal(joystick.textContent, "Joystick: port 1");
    assert.deepEqual(posted.splice(0), [{ joystick: { port: 2 } }], "changing port lets go of the old one's switches");
    joystick.dispatch("click");
    assert.equal(joystick.textContent, "Joystick: off");
    assert.deepEqual(posted.splice(0), [{ joystick: { port: 1 } }]);

    // The extension passes on only a port and the switches held.
    assert.deepEqual(panelJoystick({ joystick: { port: 2, up: true, fire: "yes" } }), { port: 2, up: true, down: false, left: false, right: false, fire: false });
    assert.deepEqual(panelJoystick({ joystick: { port: 1, fire2: true } }), { port: 1, up: false, down: false, left: false, right: false, fire: false, fire2: true }, "the ColecoVision's right button");
    assert.equal(panelJoystick({ joystick: { port: 3 } }), undefined);
    assert.equal(panelJoystick({ code: 3 }), undefined);
    byId.get("c64-reset")?.dispatch("click");
    assert.deepEqual(posted.splice(0), [{ command: "reset" }], "the reset switch");

    // A keypad key held as another machine comes in sends nothing when it is let go, nor when the panel loses focus.
    joystick.dispatch("click");
    keypad("keydown", "Numpad8");
    assert.deepEqual(posted.splice(0), [{ joystick: { port: 2, up: true } }]);
    window.dispatch("message", { data: { machine: "pet", rows: [""], cycles: 1, running: true } });
    posted.splice(0);
    keypad("keyup", "Numpad8");
    window.dispatch("blur");
    assert.deepEqual(posted.filter(message => "joystick" in (message as object)), [], "no joystick request reaches the PET");
});

test("the page focuses its screen as it loads only when asked, and when the panel gains the focus", () => {
    assert.equal(loadPanel().screen.focused, 1, "a running machine's page gives its screen the keyboard as it loads");
    const { screen, window, document, body, byId } = loadPanel(undefined, undefined, false);
    assert.equal(screen.focused, 0, "a stopped machine's page leaves the focus where it is");
    document.activeElement = body;
    window.dispatch("focus");
    assert.equal(screen.focused, 1, "a click on the panel's tab gives the screen the keyboard");
    document.activeElement = byId.get("speed");
    window.dispatch("focus");
    assert.equal(screen.focused, 1, "a control in the page keeps the keyboard");
});

test("the PET's key bar has Stop and Clr, the shifted HOME", () => {
    const html = webviewHtml("NONCE");
    const bar = /<span class="keys" data-machine="pet">([\s\S]*?)<\/span>/.exec(html)?.[1] ?? "";
    assert.match(bar, /data-code="3"[^>]*>Stop</);
    assert.match(bar, /data-code="147"[^>]*>Clr</);
    assert.match(bar, /id="pet-reset"[^>]*>Reset</);
    assert.match(html, /data-machine="apple2 apple3 coco dragon pet vic20 c64 c128 bbc atari800 atarist kaypro2 lisa mac128k mac512k macplus macse colecovision adam ti99-4a msx spectrum jupiterace cpc ibmpc pcjr tandy1000 apple2gs alto-music"/, "the machines with sound, the Lisa among them, have the Sound button");
});

test("the VIC-20's key bar has RUN/STOP, RESTORE alone and with RUN/STOP, CLR, HOME, the Commodore key and f1-f8", () => {
    const html = webviewHtml("NONCE");
    const bar = /<span class="keys" data-machine="vic20">([\s\S]*?)<\/span>/.exec(html)?.[1] ?? "";
    assert.match(bar, /data-code="3"[^>]*>Run\/Stop</);
    assert.match(bar, /data-code="256"[^>]*>Restore</);
    assert.match(bar, /data-code="257"[^>]*>Stop\+Restore</);
    assert.match(bar, /data-code="147"[^>]*>Clr</);
    assert.match(bar, /data-code="19"[^>]*>Home</);
    assert.match(bar, /data-code="258"[^>]*>C= Shift</);
    const keys = [...bar.matchAll(/data-code="(\d+)"[^>]*>f(\d)</g)].map(match => [Number(match[2]), Number(match[1])]);
    assert.deepEqual(keys.sort((a, b) => a[0] - b[0]).map(key => key[1]), [133, 137, 134, 138, 135, 139, 136, 140], "f1-f8 in PETSCII");
    assert.match(bar, /id="vic20-reset"[^>]*>Reset</);
});

test("only the Atari XL and XE have a HELP key, and the 1200XL function keys", () => {
    const { byId, window } = loadPanel();
    const hidden = (model: string, id = "atari-help"): boolean => {
        window.dispatch("message", { data: {
            machine: "atari800", model, rows: [""], cycles: 1, running: true,
            video: { width: 1, height: 1, pixelFormat: "rgba", pixels: "AAAAAA==" }
        } });
        return (byId.get(id) as Element).hidden;
    };
    assert.deepEqual(["Atari 800", "Atari 600XL", "Atari 130XE", "Atari 1200XL", "Atari 400"].map(model => hidden(model)), [true, false, false, false, true]);
    assert.deepEqual(["Atari 800", "Atari 1200XL", "Atari 800XL"].map(model => hidden(model, "atari-functions")), [true, false, true]);
});

test("the Atari's numeric keypad is a joystick, from port 1, and with a light pen the pointer is the pen", () => {
    const { posted, screen, byId, window, frames } = loadPanel();
    const frame = (lightPen: boolean): void => window.dispatch("message", { data: {
        machine: "atari800", model: "Atari 800", rows: [""], cycles: 1, running: true, lightPen,
        video: { width: 1, height: 1, pixelFormat: "rgba", pixels: "AAAAAA==" }
    } });
    frame(false);
    posted.splice(0);
    const joystick = byId.get("atari-joystick") as Element;
    joystick.dispatch("click");
    assert.equal(joystick.textContent, "Joystick: port 1");
    screen.dispatch("keydown", { key: "4", code: "Numpad4" });
    screen.dispatch("keyup", { key: "4", code: "Numpad4" });
    joystick.dispatch("click");
    assert.equal(joystick.textContent, "Joystick: port 2");
    joystick.dispatch("click");
    assert.equal(joystick.textContent, "Joystick: off");
    assert.deepEqual(posted.splice(0), [
        { joystick: { port: 1, left: true } }, { joystick: { port: 1 } }, { joystick: { port: 1 } }, { joystick: { port: 2 } }
    ]);

    screen.clientWidth = 400;
    screen.clientHeight = 200;
    const flush = (): void => { for (const callback of frames.splice(0)) callback(); };
    flush();
    posted.splice(0);
    screen.dispatch("mousemove", { clientX: 100, clientY: 100 });
    flush();
    assert.deepEqual(posted.splice(0), [], "joysticks leave the pointer alone");
    frame(true);
    flush();
    posted.splice(0);
    screen.dispatch("mousemove", { clientX: 50, clientY: 50 });
    screen.dispatch("mousemove", { clientX: 100, clientY: 100 });
    assert.deepEqual(posted, [], "at most once a frame");
    flush();
    screen.dispatch("mousedown", { button: 0, clientX: 200, clientY: 100 });
    window.dispatch("mouseup", { button: 0 });
    screen.dispatch("mousemove", { clientX: 390, clientY: 100 });
    screen.dispatch("mouseleave");
    flush();
    assert.deepEqual(posted.splice(0), [
        { pen: { x: 0.25, y: 0.5 } }, { pen: { x: 0.5, y: 0.5, pressed: true } }, { pen: { pressed: false } }, { pen: { lifted: true } }
    ], "a movement still waiting as the pointer leaves is dropped");

    // The extension passes on only a place in the picture, that the pen is lifted, and its button.
    assert.deepEqual(panelPen({ pen: { x: 0.5, y: 1, pressed: true, other: 1 } }), { x: 0.5, y: 1, pressed: true });
    assert.deepEqual(panelPen({ pen: { lifted: true, x: 0, y: 0 } }), { lifted: true });
    assert.equal(panelPen({ pen: { x: 2, y: 0 } }), undefined);
    assert.equal(panelPen({ code: 3 }), undefined);
});

test("with a KoalaPad the pointer is its stylus and the mouse buttons its two, whatever the machine", () => {
    const { posted, screen, byId, window, frames } = loadPanel();
    const frame = (machine: string, koalaPad: boolean): void => window.dispatch("message", { data: {
        machine, model: "", rows: [""], cycles: 1, running: true, koalaPad, mouse: 4,
        video: { width: 1, height: 1, pixelFormat: "rgba", pixels: "AAAAAA==" }
    } });
    const flush = (): void => { for (const callback of frames.splice(0)) callback(); };
    screen.clientWidth = 400;
    screen.clientHeight = 200;
    for (const machine of ["apple2", "apple2gs", "c64"]) {
        frame(machine, true);
        flush();
        posted.splice(0);
        screen.dispatch("mousemove", { clientX: 50, clientY: 50 });
        screen.dispatch("mousemove", { clientX: 100, clientY: 100 });
        assert.deepEqual(posted, [], "at most once a frame");
        flush();
        screen.dispatch("mousedown", { button: 0, clientX: 200, clientY: 100 });
        screen.dispatch("mousedown", { button: 1, clientX: 200, clientY: 100 });
        screen.dispatch("mousedown", { button: 2, clientX: 400, clientY: 200 });
        window.dispatch("mouseup", { button: 0 });
        screen.dispatch("mousemove", { clientX: 390, clientY: 100 });
        screen.dispatch("mouseleave");
        flush();
        window.dispatch("mouseup", { button: 2 });
        window.dispatch("mouseup", { button: 2 });
        assert.deepEqual(posted.splice(0), [
            { koalaPad: { x: 0.25, y: 0.5 } }, { koalaPad: { x: 0.5, y: 0.5, left: true } }, { koalaPad: { x: 1, y: 1, right: true } },
            { koalaPad: { left: false } }, { koalaPad: { lifted: true } }, { koalaPad: { right: false } }
        ], `${machine}: a button let go off the picture is let go, and a mouse card leaves the pointer to the pad`);
    }

    let prevented = 0;
    const menu = { preventDefault: () => { prevented++; } };
    screen.dispatch("contextmenu", menu);
    assert.equal(prevented, 1, "the right button is the pad's");
    frame("c64", false);
    flush();
    posted.splice(0);
    screen.dispatch("contextmenu", menu);
    screen.dispatch("mousemove", { clientX: 100, clientY: 100 });
    screen.dispatch("mousedown", { button: 2, clientX: 100, clientY: 100 });
    flush();
    assert.equal(prevented, 1);
    assert.deepEqual(posted.filter(message => typeof message === "object" && message !== null && "koalaPad" in message), [], "without one, nothing");

    // The pad has port 1, so the keypad's joystick is port 2's or none.
    frame("c64", true);
    const joystick = byId.get("joystick") as Element;
    joystick.dispatch("click");
    assert.equal(joystick.textContent, "Joystick: port 2");
    joystick.dispatch("click");
    assert.equal(joystick.textContent, "Joystick: off");

    // The extension passes on only a place on the pad, that the stylus is lifted, and the buttons.
    assert.deepEqual(panelKoalaPad({ koalaPad: { x: 0, y: 1, left: true, right: false, other: 1 } }), { x: 0, y: 1, left: true, right: false });
    assert.deepEqual(panelKoalaPad({ koalaPad: { lifted: true, x: 0, y: 0 } }), { lifted: true });
    for (const input of [{ koalaPad: { x: 2, y: 0 } }, { koalaPad: { x: 0.5 } }, { koalaPad: null }, { pen: { x: 0, y: 0 } }, 3]) {
        assert.equal(panelKoalaPad(input), undefined);
    }
});

test("the 64's key bar has the VIC-20's keys, Joystick and Freeze", () => {
    const html = webviewHtml("NONCE");
    const bar = /<span class="keys" data-machine="c64">([\s\S]*?)<\/span>/.exec(html)?.[1] ?? "";
    for (const [code, label] of [[3, "Run\\/Stop"], [256, "Restore"], [257, "Stop\\+Restore"], [147, "Clr"], [19, "Home"], [258, "C= Shift"]]) {
        assert.match(bar, new RegExp(`data-code="${code}"[^>]*>${label}<`));
    }

    const keys = [...bar.matchAll(/data-code="(\d+)"[^>]*>f(\d)</g)].map(match => [Number(match[2]), Number(match[1])]);
    assert.deepEqual(keys.sort((a, b) => a[0] - b[0]).map(key => key[1]), [133, 137, 134, 138, 135, 139, 136, 140], "f1-f8 in PETSCII");
    assert.match(bar, /id="joystick"[^>]*>Joystick: off</);
    assert.match(bar, /data-code="259"[^>]*>Freeze</);
    assert.match(bar, /id="c64-reset"[^>]*>Reset</);
});

test("the Model I's Reset button, Ctrl+Break and Ctrl+F12 press its reset", () => {
    const { posted, screen, byId, window } = loadPanel();
    // A frame without pixels reports an error, but still switches the key bar to the Model I's keys.
    window.dispatch("message", { data: { machine: "trs80-model1" } });
    posted.splice(0);
    byId.get("trs80-reset")?.dispatch("click");
    screen.dispatch("keydown", { key: "Pause", code: "Pause", ctrlKey: true, altKey: false });
    screen.dispatch("keydown", { key: "F12", code: "F12", ctrlKey: true, altKey: false });
    screen.dispatch("keydown", { key: "F12", code: "F12", ctrlKey: false, altKey: false });
    assert.deepEqual(posted.splice(0), [{ command: "reset" }, { command: "reset" }, { command: "reset" }], "F12 alone does not reset");
});

test("a frame without pixels keeps the last picture, which is decoded into one kept image", () => {
    const { posted, screen, window } = loadPanel();
    const frame = (pixels?: Uint8Array): Record<string, unknown> => ({
        machine: "trs80-model1", rows: ["READY"], cycles: 1, running: true,
        video: { width: 2, height: 1, pixelFormat: "rgba", ...(pixels ? { pixels: Buffer.from(pixels).toString("base64") } : {}) }
    });
    window.dispatch("message", { data: frame() });
    assert.equal(screen.context.put.length, 0, "nothing to show before the first picture");
    window.dispatch("message", { data: frame(Uint8Array.of(1, 2, 3, 255, 4, 5, 6, 255)) });
    window.dispatch("message", { data: frame() });
    window.dispatch("message", { data: frame(Uint8Array.of(9, 9, 9, 255, 8, 8, 8, 255)) });
    assert.deepEqual(screen.context.put.map(data => [...data]), [
        [1, 2, 3, 255, 4, 5, 6, 255], [9, 9, 9, 255, 8, 8, 8, 255]
    ]);
    assert.equal(screen.context.created.length, 1, "the image is made once and kept");
    assert.deepEqual([screen.width, screen.height], [2, 1]);

    // A picture of the wrong size is reported, not drawn.
    window.dispatch("message", { data: frame(Uint8Array.of(1, 2, 3, 4)) });
    assert.deepEqual(posted.splice(0), [{ error: "Incorrect RGBA frame size from the debug host." }]);
    assert.equal(screen.context.put.length, 2);
});

test("resuming without new pixels clears the stopped beam overlay once", () => {
    const { screen, window, byId } = loadPanel();
    (byId.get("overlay") as Element & { checked: boolean }).checked = true;
    const video = { width: 2, height: 1, pixelFormat: "rgba", pixels: "AAAAAAAAAAA=", beam: { scanline: 0, column: 30 } };
    window.dispatch("message", { data: { machine: "apple2", rows: [""], running: false, video } });
    const withoutPixels = { width: 2, height: 1, pixelFormat: "rgba", beam: video.beam };
    window.dispatch("message", { data: { machine: "apple2", rows: [""], running: true, video: withoutPixels } });
    window.dispatch("message", { data: { machine: "apple2", rows: [""], running: true, video: withoutPixels } });
    assert.equal(screen.context.put.length, 2);
});

test("a Videoterm's picture has no beam overlay, which is the Apple's", () => {
    const { screen, window, byId } = loadPanel();
    (byId.get("overlay") as Element & { checked: boolean }).checked = true;
    const beam = { scanline: 0, column: 30 };
    const pixels = Buffer.alloc(720 * 4).toString("base64");
    const video = { width: 720, height: 1, pixelFormat: "rgba", beam };
    window.dispatch("message", { data: { machine: "apple2", rows: [""], running: false, video: { ...video, pixels } } });
    window.dispatch("message", { data: { machine: "apple2", rows: [""], running: true, video } });
    assert.equal(screen.context.put.length, 1, "no overlay to clear");
});

test("the screen keeps the machine's keys from VS Code, and lets the debugger's and the Command Palette's through", () => {
    const { posted, screen } = loadPanel();
    const press = (key: string, extra: Record<string, unknown> = {}): boolean => {
        let stopped = false;
        screen.dispatch("keydown", { key, code: "", ctrlKey: false, shiftKey: false, altKey: false, metaKey: false,
            stopPropagation: () => { stopped = true; }, ...extra });
        return stopped;
    };
    assert.equal(press("p", { ctrlKey: true }), true, "Ctrl+P is CONTROL-P, not Quick Open");
    assert.equal(press("a"), true);
    assert.equal(press("Escape"), true);
    assert.equal(press("Alt", { code: "AltLeft", altKey: true }), true, "Alt is Open Apple, not the menu bar");
    assert.equal(press("F12", { ctrlKey: true }), true, "Ctrl+F12 is reset");
    assert.deepEqual(posted.splice(0), [{ code: 16 }, { code: 97 }, { code: 27 }, { button: 0, pressed: true }, { command: "reset" }]);

    assert.equal(press("F5"), false, "F5 continues the debugger");
    assert.equal(press("F10", { shiftKey: true }), false);
    assert.equal(press("F12"), false);
    assert.equal(press("P", { ctrlKey: true, shiftKey: true }), false, "Ctrl+Shift+P opens the Command Palette");
    assert.equal(press("p", { metaKey: true }), false, "Cmd shortcuts are VS Code's on a Mac");
    assert.deepEqual(posted, [], "keys left to VS Code reach the machine as nothing");

    let released = false;
    screen.dispatch("keyup", { key: "a", code: "KeyA", stopPropagation: () => { released = true; } });
    assert.equal(released, true, "a kept key's release is kept too");
});

test("stopped, the beam shows as a cross on the picture, and in blanking as a dimmer marker at its edge", () => {
    const { screen, window, byId } = loadPanel();
    byId.get("overlay")?.setAttribute("checked", "");
    (byId.get("overlay") as Element & { checked: boolean }).checked = true;
    const at = (scanline: number, column: number): { style: string; path: string[] } | undefined => {
        screen.context.strokes.length = 0;
        window.dispatch("message", { data: {
            machine: "apple2", rows: [""], cycles: 1, running: false,
            video: { width: 560, height: 192, pixelFormat: "rgba", pixels: Buffer.alloc(560 * 192 * 4).toString("base64"),
                beam: { scanline, column, cycleInFrame: 0, horizontalBlank: column < 25, verticalBlank: scanline >= 192 } }
        } });
        return screen.context.strokes[0];
    };
    assert.deepEqual(at(100, 45), { style: "#ff4040", path: ["M280,100", "L294,100", "M287,97", "L287,103"] });
    assert.deepEqual(at(0, 7), { style: "rgba(255,64,64,0.6)", path: ["M0.5,0", "L0.5,3.5", "M0.5,0.5", "L8,0.5"] },
        "horizontal blanking: the left edge of the line, as at the power-on stop");
    assert.deepEqual(at(200, 45), { style: "rgba(255,64,64,0.6)", path: ["M284,191.5", "L290,191.5", "M287,191.5", "L287,183.5"] },
        "vertical blanking: the bottom edge, under the column");
    assert.deepEqual(at(230, 3)?.path, ["M-2.5,191.5", "L3.5,191.5", "M0.5,191.5", "L0.5,183.5"], "both: the bottom-left corner");

    (byId.get("overlay") as Element & { checked: boolean }).checked = false;
    assert.equal(at(100, 45), undefined, "with Beam overlay off, nothing is drawn");
});

test("Beam overlay shows on the IIe running or stopped, starts off, and is kept with the panel's state", () => {
    const first = loadPanel();
    const overlay = first.byId.get("overlay") as Element & { checked: boolean };
    const details = first.byId.get("details") as Element;
    assert.equal(overlay.checked, false, "off by default");
    const frame = (machine: string, running: boolean): Record<string, unknown> => ({
        machine, rows: [""], cycles: 1, running,
        video: { width: 2, height: 1, pixelFormat: "rgba", pixels: "AAAAAAAAAAA=", beam: { scanline: 0, column: 30 } }
    });
    first.window.dispatch("message", { data: frame("apple2", true) });
    assert.equal(details.hidden, false, "shown while the IIe runs");
    first.window.dispatch("message", { data: frame("trs80-model1", false) });
    assert.equal(details.hidden, true, "the Model I has no beam");

    overlay.checked = true;
    overlay.dispatch("change");
    assert.deepEqual(first.saved(), { overlay: true });
    const again = loadPanel(first.saved());
    assert.equal((again.byId.get("overlay") as Element & { checked: boolean }).checked, true);
});

test("sharp scales are whole physical pixels per dot, in the screen's shape, as large as fit", () => {
    const { sharpSize, window, byId } = loadPanel();
    const size = (machine: string, width: number, height: number, ratio: number): unknown =>
        JSON.parse(JSON.stringify(sharpSize(machine, width, height, ratio)));
    assert.deepEqual(size("apple2", 1200, 900, 1), { width: 1120, height: 768, scale: 2 });
    assert.deepEqual(size("apple2", 2000, 500, 1), { width: 560, height: 384, scale: 1 }, "the height limits it");
    assert.deepEqual(size("apple2", 1200, 900, 1.5), { width: 1120, height: 768, scale: 3 },
        "at 150% display scaling, 3x is 1680x1152 physical pixels");
    assert.deepEqual(size("trs80-model1", 1000, 900, 1), { width: 768, height: 576, scale: 1 }, "Model I dots are 2 by 3");
    assert.deepEqual(size("pet", 1300, 900, 1), { width: 1280, height: 800, scale: 2 }, "the PET's 320x200 square dots, doubled at 1x");
    assert.deepEqual(size("vic20", 1300, 1000, 1), { width: 1200, height: 992, scale: 2 }, "the VIC-20's dots three wide by two tall");
    assert.deepEqual(size("c64", 1600, 1000, 1), { width: 1536, height: 940, scale: 2 }, "the 64's NTSC dots doubled, square");
    // The first NTSC VIC-II's frame has a line fewer, which its frame's size says.
    window.dispatch("message", { data: {
        machine: "c64", standard: "ntsc", rows: [""], cycles: 1, running: false,
        video: { width: 384, height: 234, pixelFormat: "rgba", pixels: Buffer.alloc(384 * 234 * 4).toString("base64") }
    } });
    assert.deepEqual(size("c64", 1600, 1000, 1), { width: 1536, height: 936, scale: 2 }, "the 6567R56A's 234 lines");
    assert.equal(byId.get("display")?.style.aspectRatio, "384/234", "its shape, square dots");
    assert.deepEqual(size("ibmpc", 1600, 1000, 1), { width: 1408, height: 960, scale: 2 }, "the PC's color displays");
    // A VGA's frame has its mode's size: 640x480 and text of 720x400, each with its border.
    const vga = (width: number, height: number): void => window.dispatch("message", { data: {
        machine: "ibmpc", model: "IBM PC with VGA", rows: [""], cycles: 1, running: false,
        video: { width, height, pixelFormat: "rgba", pixels: Buffer.alloc(width * height * 4).toString("base64") }
    } });
    vga(656, 496);
    assert.deepEqual(size("ibmpc", 1400, 1000, 1), { width: 1312, height: 992, scale: 2 }, "square dots");
    assert.deepEqual(size("ibmpc", 1400, 900, 1), { width: 656, height: 496, scale: 1 }, "the height limits it");
    vga(738, 414);
    assert.deepEqual(size("ibmpc", 1480, 1300, 1), { width: 1476, height: 1242, scale: 2 }, "2 by 3 is nearest to 4:3");
    assert.deepEqual(size("ibmpc", 1480, 900, 1), { width: 1476, height: 828, scale: 2 }, "2 by 2 when 2 by 3 is too tall");
    assert.deepEqual(size("ibmpc", 1000, 700, 1.5), { width: 984, height: 828 / 1.5, scale: 2 }, "whole physical pixels");
    assert.equal(size("ibmpc", 700, 400, 1), null, "too small for 1x");
    vga(738, 362);
    assert.deepEqual(size("ibmpc", 1200, 800, 1), { width: 738, height: 724, scale: 1 }, "350 lines are 1 by 2");
    vga(704, 414);
    assert.deepEqual(size("ibmpc", 800, 600, 1), { width: 704, height: 414, scale: 1 }, "a program's mode as wide as a CGA's frame");
    // The EGA's monochrome display has 752x382 dots, 2 wide by 3 tall.
    window.dispatch("message", { data: {
        machine: "ibmpc", rows: [""], cycles: 1, running: false,
        video: { width: 752, height: 382, pixelFormat: "rgba", pixels: Buffer.alloc(752 * 382 * 4).toString("base64") }
    } });
    assert.deepEqual(size("ibmpc", 1600, 1200, 1), { width: 1504, height: 1146, scale: 1 });
    // The MSX2's PAL frame has its 284 dots and 294 lines twice; the MSX's is the TMS9918A's.
    assert.deepEqual(size("msx", 1300, 1000, 1), { width: 1120, height: 864, scale: 2 });
    window.dispatch("message", { data: {
        machine: "msx", model: "NMS 8250", rows: [""], cycles: 1, running: false,
        video: { width: 568, height: 588, pixelFormat: "rgba", pixels: Buffer.alloc(568 * 588 * 4).toString("base64") }
    } });
    assert.deepEqual(size("msx", 1300, 1000, 1), { width: 852, height: 588, scale: 1 }, "dots three wide by two tall");
    // An NTSC MSX2+'s has 243 lines, twice, of square dots.
    window.dispatch("message", { data: {
        machine: "msx", model: "FS-A1WX", rows: [""], cycles: 1, running: false,
        video: { width: 568, height: 486, pixelFormat: "rgba", pixels: Buffer.alloc(568 * 486 * 4).toString("base64") }
    } });
    assert.deepEqual(size("msx", 1300, 1000, 1), { width: 1136, height: 972, scale: 2 }, "square dots");
    assert.match((byId.get("sound") as Element & { title: string }).title, /AY-3-8910 and YM2413 sound/);
    // A PAL VIC-20's frame says so, and its 224x296 frame sizes larger.
    window.dispatch("message", { data: {
        machine: "vic20", standard: "pal", rows: [""], cycles: 1, running: false,
        video: { width: 1, height: 1, pixelFormat: "rgba", pixels: Buffer.from([0, 0, 0, 255]).toString("base64") }
    } });
    assert.deepEqual(size("vic20", 1400, 1200, 1), { width: 1344, height: 1184, scale: 2 }, "PAL's 224x296 frame");
    // The IMSAI's VIO-C has a narrower frame than its terminal.
    assert.deepEqual(size("imsai", 1300, 1000, 1), { width: 1280, height: 960, scale: 2 }, "the terminal's 640x480");
    window.dispatch("message", { data: {
        machine: "imsai", rows: [""], cycles: 1, running: false,
        video: { width: 560, height: 240, pixelFormat: "rgba", pixels: Buffer.alloc(560 * 240 * 4).toString("base64") }
    } });
    assert.deepEqual(size("imsai", 1300, 1000, 1), { width: 1120, height: 960, scale: 2 }, "the VIO-C's lines twice each");
    assert.equal(size("trs80-model1", 700, 900, 1), null, "too small for 1x");
});

test("a 64 that changes VIC-II on NTSC sizes its screen again for the new chip's lines", () => {
    const { window, byId } = loadPanel();
    const frame = (lines: number): Record<string, unknown> => ({ data: {
        machine: "c64", standard: "ntsc", rows: [""], cycles: 1, running: true,
        video: { width: 384, height: lines, pixelFormat: "rgba", pixels: Buffer.alloc(384 * lines * 4).toString("base64") }
    } });
    const display = byId.get("display") as Element;
    window.dispatch("message", frame(235));
    const r8 = display.style.height;
    window.dispatch("message", frame(234));
    assert.notEqual(display.style.height, r8, "the 6567R56A's 234 lines size the screen afresh");
    assert.equal(display.style.height, `${234 * Number.parseInt(r8, 10) / 235}px`, "at the same whole scale");
});

test("a VGA whose program sets another mode sizes its screen again", () => {
    const { window, byId } = loadPanel();
    const display = byId.get("display") as Element;
    const size = (width: number, height: number, machine = "ibmpc"): unknown[] => {
        window.dispatch("message", { data: {
            machine, model: "with VGA", rows: [""], cycles: 1, running: true,
            video: { width, height, pixelFormat: "rgba", pixels: Buffer.alloc(width * height * 4).toString("base64") }
        } });
        return [display.style.width, display.style.height];
    };
    const text = size(738, 414);
    assert.deepEqual(size(656, 496), ["656px", "496px"], "640x480 with its border");
    assert.deepEqual(size(738, 414), text, "text again");
    assert.deepEqual(size(738, 414, "tandy1000"), text, "in a Tandy 1000 SX too");
    assert.deepEqual(size(656, 496, "tandy1000"), ["656px", "496px"]);
});

test("Scale starts sharp, sizes the screen, follows resizing, and keeps Fit with the panel's state", () => {
    const first = loadPanel();
    const display = first.byId.get("display") as Element;
    const scale = first.byId.get("scale") as Element;
    assert.deepEqual([display.style.width, display.style.height, scale.textContent], ["1120px", "768px", "Scale: sharp (2x)"]);

    (first.byId.get("bezel") as Element).clientWidth = 600;
    first.window.dispatch("resize");
    assert.deepEqual([display.style.width, scale.textContent], ["560px", "Scale: sharp (1x)"]);
    (first.byId.get("bezel") as Element).clientWidth = 400;
    first.window.dispatch("resize");
    assert.deepEqual([display.style.width, scale.textContent], ["", "Scale: sharp (too small, fits)"]);

    scale.dispatch("click");
    assert.deepEqual([display.style.width, display.style.height, scale.textContent], ["", "", "Scale: fit"]);
    assert.deepEqual(first.saved(), { scale: "fit" });
    assert.equal((loadPanel(first.saved()).byId.get("scale") as Element).textContent, "Scale: fit");
});

test("Speed asks the host for a speed, follows the host's setting, and the status line shows the measured speed", () => {
    const { posted, byId, window } = loadPanel();
    const speed = byId.get("speed") as Element & { value: string };
    speed.value = "4";
    speed.dispatch("change");
    speed.value = "max";
    speed.dispatch("change");
    assert.deepEqual(posted.splice(0), [{ command: "speed", speed: 4 }, { command: "speed", speed: "max" }]);

    const frame = (setting: number | string, actual: number | null, hertz: number | null): Record<string, unknown> => ({
        machine: "trs80-model1", rows: [""], cycles: 1, running: true, speed: { setting, actual, hertz },
        video: { width: 2, height: 1, pixelFormat: "rgba", pixels: "AAAAAAAAAAA=" }
    });
    window.dispatch("message", { data: frame(2, 1.998, 3544620) });
    assert.equal(speed.value, "2", "the host's setting shows");
    assert.equal(byId.get("status")?.textContent, "Running · 2.00× · 3.54 MHz");
    window.dispatch("message", { data: frame("max", 38.4, 68124672) });
    assert.equal(byId.get("status")?.textContent, "Running · Max · 38.40× · 68.12 MHz");
    window.dispatch("message", { data: frame(1, null, null) });
    assert.equal(byId.get("status")?.textContent, "Running", "nothing measured yet");
});

test("Tape and disk speeds follow the host and report Skip fallback without losing the selection", () => {
    const { posted, byId, window } = loadPanel();
    const disk = byId.get("diskSpeed") as Element & { value: string };
    const frame = (mediaSpeed: Record<string, unknown>, accelerated: boolean, machine = "apple2"): Record<string, unknown> => ({
        machine, rows: [""], cycles: 1, running: true, mediaSpeed,
        speed: { setting: 1, accelerated, actual: accelerated ? 13.9 : 1, hertz: accelerated ? 14184728 : 1020484 },
        video: { width: 2, height: 1, pixelFormat: "rgba", pixels: "AAAAAAAAAAA=", beam: { scanline: 0, column: 30 } }
    });
    window.dispatch("message", { data: frame({ tape: null, disk: "normal" }, false) });
    assert.equal(disk.value, "normal", "the host's setting shows");
    assert.equal(byId.get("tapeSpeedChoice")?.hidden, true);
    assert.equal(byId.get("status")?.textContent, "Running · 1.00× · 1.02 MHz");
    window.dispatch("message", { data: frame({ tape: "fast", disk: "skip", diskFallback: true }, true) });
    assert.equal(byId.get("tapeSpeedChoice")?.hidden, false);
    assert.equal(disk.value, "skip");
    assert.match(byId.get("status")?.textContent ?? "", /Disk: Fast \(Skip not supported\)/);

    window.dispatch("message", { data: {
        ...frame({ tape: null, disk: "skip", boot: { kind: "disk", requested: "skip", effective: "fast" } }, false),
        running: false
    } });
    assert.match(byId.get("status")?.textContent ?? "", /Disk: Fast \(Skip not supported\)/);

    posted.splice(0);
    disk.value = "fast";
    disk.dispatch("change");
    assert.deepEqual(posted, [{ command: "mediaSpeed", kind: "disk", mode: "fast" }]);
});

test("the volume starts at 50%, is kept with the panel's state and is restored", () => {
    const first = loadPanel();
    const volume = first.byId.get("volume") as Element & { value: string };
    assert.equal(volume.value, "50");
    volume.value = "25";
    volume.dispatch("input");
    assert.deepEqual(first.saved(), { volume: 0.25 });
    const again = loadPanel(first.saved());
    assert.equal((again.byId.get("volume") as Element & { value: string }).value, "25");
});

test("the Sound button cycles the modes, the Mockingboard's only while it is in, and audio without Web Audio is ignored", () => {
    const { posted, byId, window } = loadPanel();
    const sound = byId.get("sound") as Element;
    sound.dispatch("click");
    sound.dispatch("click");
    assert.deepEqual(posted.splice(0), [{ command: "sound", mode: "off" }, { command: "sound", mode: "speaker" }],
        "without the Mockingboard there is off and the speaker");
    assert.equal(sound.textContent, "Sound: speaker (click the screen to hear it)", "the speaker is the default");

    // A frame says the Mockingboard is in, and the button offers it.
    const frame = (mockingboard: boolean, mode: string): Record<string, unknown> => ({
        machine: "apple2", rows: [""], cycles: 1, running: false, sound: mode, mockingboard,
        video: { width: 2, height: 1, pixelFormat: "rgba", pixels: "AAAAAAAAAAA=", beam: { scanline: 0, column: 30 } }
    });
    window.dispatch("message", { data: frame(true, "speaker") });
    sound.dispatch("click");
    sound.dispatch("click");
    sound.dispatch("click");
    assert.deepEqual(posted.splice(0), [
        { command: "sound", mode: "mockingboard" }, { command: "sound", mode: "off" }, { command: "sound", mode: "speaker" }
    ]);

    // Taking the card out leaves the speaker, as the host says.
    window.dispatch("message", { data: frame(false, "speaker") });
    sound.dispatch("click");
    assert.deepEqual(posted.splice(0), [{ command: "sound", mode: "off" }]);

    // A frame carries the host's mode; a chunk of audio with no Web Audio to play it changes nothing.
    window.dispatch("message", { data: { audio: { rate: 48000, channels: 1, samples: "AAA=" } } });
    assert.deepEqual(posted, []);
});

test("Ctrl+V is CONTROL-V, Shift+Insert pastes, and pasted text goes to the machine to type", () => {
    const { posted, screen } = loadPanel();
    const press = (key: string, extra: Record<string, unknown> = {}): boolean => {
        let stopped = false;
        screen.dispatch("keydown", { key, code: "", ctrlKey: false, shiftKey: false, altKey: false, metaKey: false,
            stopPropagation: () => { stopped = true; }, ...extra });
        return stopped;
    };
    assert.equal(press("v", { ctrlKey: true }), true, "Ctrl+V stays with the screen");
    assert.equal(press("Insert", { shiftKey: true }), true);
    assert.deepEqual(posted.splice(0), [{ code: 22 }, { command: "paste" }],
        "Ctrl+V types CONTROL-V; for Shift+Insert the extension reads the clipboard");

    let prevented = false;
    const paste = (text: string): void => screen.dispatch("paste", {
        clipboardData: { getData: (type: string) => type === "text/plain" ? text : "" },
        preventDefault: () => { prevented = true; }
    });
    paste("10 PRINT “HI”\r\nRUN\r\n");
    paste("");
    assert.equal(prevented, true);
    assert.deepEqual(posted, [{ command: "paste", text: "10 PRINT “HI”\r\nRUN\r\n" }], "the host makes keys of it; nothing is pasted for no text");
});

test("the Apple III has Solid Apple, and the Sound tooltip mentions Mockingboard only on Apple II", () => {
    const { posted, screen, byId, buttons, window } = loadPanel();
    const frame = (machine: string, extra: Record<string, unknown> = {}): Record<string, unknown> => ({
        machine, rows: [""], cycles: 1, running: false, sound: "speaker", ...extra,
        video: { width: 2, height: 1, pixelFormat: "rgba", pixels: "AAAAAAAAAAA=", beam: { scanline: 0, column: 30 } }
    });
    // After an Apple II with the Mockingboard in, the Apple III's frame, which names none, takes it away.
    const sound = byId.get("sound") as Element & { title: string };
    window.dispatch("message", { data: frame("apple2", { mockingboard: true }) });
    assert.match(sound.title, /Mockingboard/);
    window.dispatch("message", { data: frame("apple3") });
    assert.deepEqual(buttons.map(button => button.textContent), ["Open Apple", "Solid Apple"]);
    assert.match((byId.get("hint") as Element).textContent, /Open\/Solid Apple/);
    assert.doesNotMatch(sound.title, /Mockingboard/);

    sound.dispatch("click");
    sound.dispatch("click");
    screen.dispatch("keydown", { key: "Alt", code: "AltRight", ctrlKey: false, altKey: true });
    buttons[0].dispatch("click");
    assert.deepEqual(posted.splice(0), [
        { command: "sound", mode: "off" }, { command: "sound", mode: "speaker" },
        { button: 1, pressed: true }, { button: 0, pressed: true }
    ]);
    window.dispatch("message", { data: frame("bbc") });
    assert.doesNotMatch(sound.title, /Mockingboard/);
});

// Web Audio as Chromium runs it: a context runs only once the page has had a click or key. Made before then
// it starts suspended, and resuming it waits for one.
function fakeAudio(): { made: () => number; activate: () => void; Context: unknown } {
    let made = 0;
    let activated = false;
    const waiting: (() => void)[] = [];
    class Context {
        state = activated ? "running" : "suspended";
        onstatechange: (() => void) | undefined;
        currentTime = 0;
        destination = {};
        constructor() { made++; }
        createGain(): unknown { return { gain: { value: 1 }, connect: () => undefined }; }
        resume(): Promise<void> {
            const run = (): void => {
                this.state = "running";
                this.onstatechange?.();
            };

            if (activated) { run(); } else { waiting.push(run); }
            return Promise.resolve();
        }
    }

    return {
        made: () => made,
        activate: () => {
            activated = true;
            waiting.splice(0).forEach(run => run());
        },
        Context
    };
}

test("the sound hint clears when a click starts the audio, paused or running", () => {
    // Paused: no audio has come, so the click makes the context, which starts out running.
    const paused = fakeAudio();
    const first = loadPanel(undefined, paused.Context);
    const firstSound = first.byId.get("sound") as Element;
    paused.activate();
    first.screen.dispatch("pointerdown");
    assert.equal(paused.made(), 1);
    assert.equal(firstSound.textContent, "Sound: speaker", "the context made by the click runs");

    // Running: audio came first and made a suspended context, which the click resumes.
    const running = fakeAudio();
    const second = loadPanel(undefined, running.Context);
    const secondSound = second.byId.get("sound") as Element;
    second.window.dispatch("message", { data: { audio: { rate: 48000, channels: 1, samples: "AAA=" } } });
    assert.equal(running.made(), 1);
    assert.equal(secondSound.textContent, "Sound: speaker (click the screen to hear it)", "nothing has been clicked");
    running.activate();
    second.screen.dispatch("pointerdown");
    assert.equal(secondSound.textContent, "Sound: speaker", "the resumed context runs");
});

test("the key bar names the II and II Plus's game-port buttons and the IIe's Apple keys", () => {
    const { byId, buttons, window } = loadPanel();
    const frame = (model: string): Record<string, unknown> => ({
        machine: "apple2", model, rows: [""], cycles: 1, running: false,
        video: { width: 2, height: 1, pixelFormat: "rgba", pixels: "AAAAAAAAAAA=", beam: { scanline: 0, column: 30 } }
    });
    window.dispatch("message", { data: frame("Apple II Plus") });
    assert.deepEqual(buttons.map(button => button.textContent), ["Button 0", "Button 1"]);
    assert.match(byId.get("hint")?.textContent ?? "", /Left\/Right Alt: buttons 0\/1/);
    window.dispatch("message", { data: frame("Enhanced Apple IIe") });
    assert.deepEqual(buttons.map(button => button.textContent), ["Open Apple", "Closed Apple"]);
    assert.match(byId.get("hint")?.textContent ?? "", /Open\/Closed Apple/);
});

test("the BASIC button shows while the machine's BASIC can be edited, and asks to open the program", () => {
    const { byId, window, posted } = loadPanel();
    const basic = byId.get("basic") as Element;
    basic.hidden = true;
    window.dispatch("message", { data: { basic: true } });
    assert.equal(basic.hidden, false);
    basic.dispatch("click");
    assert.deepEqual(posted.at(-1), { command: "basic" });
    window.dispatch("message", { data: { basic: false } });
    assert.equal(basic.hidden, true);
});

test("when the session ends the panel says the machine is off and offers Restart, Start Machine and Close", () => {
    const { byId, window, posted } = loadPanel();
    const off = byId.get("off") as Element;
    off.hidden = true;
    const frame = {
        machine: "apple2", model: "Apple II Plus", rows: [""], cycles: 1, running: true,
        video: { width: 2, height: 1, pixelFormat: "rgba", pixels: "AAAAAAAAAAA=", beam: { scanline: 0, column: 30 } }
    };
    window.dispatch("message", { data: frame });
    window.dispatch("message", { data: { basic: true } });
    window.dispatch("message", { data: { ended: { name: "Apple II Plus (Retrocore)" } } });
    assert.equal(off.hidden, false);
    assert.equal(byId.get("offName")?.textContent, "Apple II Plus (Retrocore)");
    assert.equal(byId.get("basic")?.hidden, true, "an ended machine has no program to open");
    assert.equal(byId.get("status")?.textContent, "Stopped");
    for (const id of ["restart", "startMachine", "close"]) {
        byId.get(id)?.dispatch("click");
        assert.deepEqual(posted.at(-1), { command: id });
    }

    // The next session's first frame brings the machine back.
    window.dispatch("message", { data: frame });
    assert.equal(off.hidden, true);
});

test("the BBC Micro types £ and SHIFT LOCK, and Shift with BREAK is SHIFT-BREAK", () => {
    const { posted, screen, byId, window } = loadPanel();
    window.dispatch("message", { data: {
        machine: "bbc", rows: [""], cycles: 1, running: true,
        video: { width: 1, height: 1, pixelFormat: "rgba", pixels: Buffer.from([0, 0, 0, 255]).toString("base64") }
    } });
    posted.splice(0);
    for (const key of ["£", "ScrollLock", "End", "`"]) {
        screen.dispatch("keydown", { key, code: "", ctrlKey: false, altKey: false, shiftKey: false });
    }
    assert.deepEqual(posted.splice(0).map(message => (message as { code: number }).code), [96, 140, 135, 96], "£ is &60, as ` is");
    screen.dispatch("keydown", { key: "F12", code: "", ctrlKey: true, altKey: false, shiftKey: true, preventDefault: () => {} });
    byId.get("bbc-reset")?.dispatch("click", { shiftKey: true });
    byId.get("bbc-reset")?.dispatch("click", { shiftKey: false });
    assert.deepEqual(posted.splice(0), [{ command: "reset", shift: true }, { command: "reset", shift: true }, { command: "reset" }]);
});

test("the Atari's keys are ATASCII, its BREAK and console keys are above 127, and Ctrl+F12 turns it off and on", () => {
    const { posted, screen, byId, window, sharpSize } = loadPanel();
    window.dispatch("message", { data: {
        machine: "atari800", model: "Atari 800", rows: [""], cycles: 1, running: false, sound: "speaker",
        media: { disks: [{ drive: 0, mounted: true, cylinder: 3, selected: true }] },
        video: { width: 2, height: 1, pixelFormat: "rgba", pixels: "AAAAAAAAAAA=" }
    } });
    posted.splice(0);
    for (const key of ["Enter", "Escape", "Backspace", "Tab", "Home", "ArrowUp", "ArrowDown", "ArrowLeft", "ArrowRight", "Pause", "a"]) {
        screen.dispatch("keydown", { key, code: "", ctrlKey: false, altKey: false });
    }
    screen.dispatch("keydown", { key: "F12", code: "F12", ctrlKey: true, altKey: false });
    assert.deepEqual(posted.splice(0), [
        { code: 13 }, { code: 27 }, { code: 126 }, { code: 127 }, { code: 125 }, { code: 28 }, { code: 29 }, { code: 30 },
        { code: 31 }, { code: 243 }, { code: 97 }, { command: "reset" }
    ]);
    assert.match((byId.get("hint") as Element).textContent, /Pause: BREAK · Numpad: joystick · Ctrl\+F12: Power cycle/);
    assert.equal((byId.get("disk") as Element).textContent, "D1: cylinder 3 · selected", "the Atari's drives are D1: to D4:");
    assert.deepEqual(JSON.parse(JSON.stringify(sharpSize("atari800", 1600, 1000, 1))), { width: 1504, height: 960, scale: 2 },
        "376 dots by 240 lines, each two by two at 1x");

    const html = webviewHtml("NONCE");
    const bar = html.slice(html.indexOf('<span class="keys" data-machine="atari800">'));
    for (const [code, name] of [[240, "Start"], [241, "Select"], [242, "Option"], [243, "Break"], [244, "System Reset"], [245, "Help"]] as const) {
        assert.match(bar.slice(0, bar.indexOf("</span>")), new RegExp(`data-code="${code}"[^>]*>${name}<`), name);
    }
    assert.match(html, /data-machine="apple2 apple3 coco dragon pet vic20 c64 c128 bbc atari800 atarist kaypro2 lisa mac128k mac512k macplus macse colecovision adam ti99-4a msx spectrum jupiterace cpc ibmpc pcjr tandy1000 apple2gs alto-music"/, "the Atari has the Sound button");
});

test("the Adam's keys that type nothing are 128 plus their place in its matrix, and its smart keys are buttons", () => {
    const { posted, screen, byId, window } = loadPanel();
    window.dispatch("message", { data: {
        machine: "adam", rows: [""], cycles: 1, running: true,
        video: { width: 1, height: 1, pixelFormat: "rgba", pixels: Buffer.from([0, 0, 0, 255]).toString("base64") }
    } });
    posted.splice(0);
    for (const key of ["Enter", "Escape", "ArrowUp", "ArrowLeft", "Insert", "Home", "PageUp", "Delete", "End", "PageDown", "CapsLock", "a"]) {
        screen.dispatch("keydown", { key, code: "", ctrlKey: false, altKey: false, shiftKey: false });
    }
    assert.deepEqual(posted.splice(0).map(message => (message as { code: number }).code),
        [13, 27, 192, 195, 189, 190, 191, 197, 198, 199, 216, 97], "MAME's keys for MOVE/COPY, STORE/GET, CLEAR, INSERT, PRINT, DELETE and LOCK");
    assert.match((byId.get("hint") as Element).textContent, /Insert: MOVE\/COPY/);
    byId.get("adam-reset")?.dispatch("click", { shiftKey: false });
    assert.deepEqual(posted.splice(0), [{ command: "reset" }]);

    const html = webviewHtml("NONCE");
    const bar = html.slice(html.indexOf('<span class="keys" data-machine="adam">'));
    for (const [code, name] of [[129, "I"], [134, "VI"], [128, "Wild Card"], [135, "Undo"], [224, "Home"], [216, "Lock"]] as const) {
        assert.match(bar.slice(0, bar.indexOf("</span>")), new RegExp(`data-code="${code}"[^>]*>${name}<`), name);
    }
});

test("the MSX types its BIOS's codes, F1 to F10 and STOP, and its key bar has the rest", () => {
    const { posted, screen, byId, window } = loadPanel();
    window.dispatch("message", { data: {
        machine: "msx", rows: [""], cycles: 1, running: true,
        video: { width: 1, height: 1, pixelFormat: "rgba", pixels: Buffer.from([0, 0, 0, 255]).toString("base64") }
    } });
    posted.splice(0);
    for (const key of ["Enter", "a", "Escape", "Tab", "Backspace", "Delete", "Insert", "Home", "End", "Pause", "ArrowRight", "ArrowLeft", "ArrowUp", "ArrowDown"]) {
        screen.dispatch("keydown", { key, code: "", ctrlKey: false, altKey: false, shiftKey: false });
    }
    assert.deepEqual(posted.splice(0).map(message => (message as { code: number }).code),
        [13, 97, 27, 9, 8, 127, 18, 11, 24, 139, 28, 29, 30, 31]);
    assert.match((byId.get("hint") as Element).textContent, /Pause: STOP/);
    const joystick = byId.get("msx-joystick") as Element;
    joystick.dispatch("click");
    assert.equal(joystick.textContent, "Joystick: port 1");
    screen.dispatch("keydown", { key: "8", code: "Numpad8" });
    assert.deepEqual(posted.splice(0), [{ joystick: { port: 1, up: true } }]);
    byId.get("msx-reset")?.dispatch("click", { shiftKey: false });
    assert.deepEqual(posted.splice(0), [{ command: "reset" }]);

    const html = webviewHtml("NONCE");
    const bar = html.slice(html.indexOf('<span class="keys" data-machine="msx">'));
    for (const [code, name] of [[139, "Stop"], [3, "Break"], [24, "Select"], [12, "Cls"], [140, "Caps"], [129, "F1"], [138, "F10"]] as const) {
        assert.match(bar.slice(0, bar.indexOf('id="msx-reset"')), new RegExp(`data-code="${code}"[^>]*>${name}<`), name);
    }
});

test("only the Panasonics have the kana, Execute and Cancel keys", () => {
    const { posted, screen, byId, window } = loadPanel();
    const show = (model: string): void => window.dispatch("message", { data: {
        machine: "msx", model, rows: [""], cycles: 1, running: true,
        video: { width: 1, height: 1, pixelFormat: "rgba", pixels: "AAAAAA==" }
    } });
    show("NMS 8250");
    assert.equal((byId.get("msx-japanese") as Element).hidden, true);
    assert.equal((byId.get("msx-pause") as Element).hidden, true);
    show("FS-A1ST");
    assert.equal((byId.get("msx-japanese") as Element).hidden, false);
    assert.equal((byId.get("msx-pause") as Element).hidden, false);
    assert.match((byId.get("sound") as Element & { title: string }).title, /AY-3-8910, YM2413 and PCM sound/);
    show("FS-A1WX");
    assert.equal((byId.get("msx-japanese") as Element).hidden, false);
    assert.equal((byId.get("msx-pause") as Element).hidden, true);
    posted.splice(0);
    for (const key of ["PageDown", "PageUp"]) {
        screen.dispatch("keydown", { key, code: "", ctrlKey: false, altKey: false, shiftKey: false });
    }
    assert.deepEqual(posted.splice(0).map(message => (message as { code: number }).code), [143, 144]);

    const html = webviewHtml("NONCE");
    const keys = html.slice(html.indexOf('<span id="msx-japanese"'));
    for (const [code, name] of [[141, "Kana"], [142, "Romaji"], [143, "Execute"], [144, "Cancel"]] as const) {
        assert.match(keys.slice(0, keys.indexOf("</span>")), new RegExp(`data-code="${code}"[^>]*>${name}<`), name);
    }
    assert.match(html, /<button id="msx-pause" data-code="145"/);
});

test("the CX5M's Piano button has the keys play its music keyboard", () => {
    const { posted, screen, byId, window } = loadPanel();
    const show = (model: string, musicKeyboard: boolean): void => window.dispatch("message", { data: {
        machine: "msx", model, musicKeyboard, rows: [""], cycles: 1, running: true,
        video: { width: 1, height: 1, pixelFormat: "rgba", pixels: "AAAAAA==" }
    } });
    const press = (key: string, code: string, type = "keydown", ctrlKey = false): unknown[] => {
        posted.splice(0);
        screen.dispatch(type, { key, code, ctrlKey, altKey: false, shiftKey: false });
        return posted.splice(0);
    };
    const piano = byId.get("msx-piano") as Element;
    show("SVI-728", false);
    assert.equal(piano.hidden, true);
    show("CX5M", true);
    assert.equal(piano.hidden, false);
    assert.match((byId.get("sound") as Element & { title: string }).title, /YM2149 and YM2151 sound/);
    assert.deepEqual(press("q", "KeyQ"), [{ code: 113 }], "typed until the button is on");
    press("q", "KeyQ", "keyup");
    piano.dispatch("click");
    assert.equal(piano.getAttribute("aria-pressed"), "true");
    for (const [code, note] of [["KeyZ", "12"], ["KeyM", "23"], ["Slash", "28"], ["KeyQ", "24"], ["Digit2", "25"], ["BracketRight", "43"]] as const) {
        assert.deepEqual(press("x", code), [{ matrix: { key: note, pressed: true } }], code);
        assert.deepEqual(press("x", code, "keyup"), [{ matrix: { key: note, pressed: false } }], code);
    }
    assert.deepEqual(press("c", "KeyC", "keydown", true), [{ code: 3 }], "Ctrl+C is the computer's");
    press("c", "KeyC", "keyup");
    press("c", "KeyC");
    assert.deepEqual(press("c", "KeyC", "keydown", true), [], "a repeat of the note isn't Ctrl+C");
    press("c", "KeyC", "keyup");
    press("z", "KeyZ");
    piano.dispatch("click");
    assert.deepEqual(posted.splice(0), [{ matrix: { key: "12", pressed: false } }], "turning it off lets go");
    piano.dispatch("click");
    show("CX5M", false);
    assert.equal(piano.hidden, true, "a session without the FM unit");
    assert.match((byId.get("sound") as Element & { title: string }).title, /YM2149 sound/);
    assert.equal(piano.getAttribute("aria-pressed"), "false");
    assert.deepEqual(press("q", "KeyQ"), [{ code: 113 }]);
    press("q", "KeyQ", "keyup");
    show("CX5M", true);
    assert.equal(piano.hidden, false);
});

test("a held keypad direction stays down as a machine's frames arrive with its joysticks' state", () => {
    const { posted, screen, byId, window } = loadPanel();
    const frame = () => window.dispatch("message", { data: {
        machine: "c64", rows: [""], cycles: 1, running: true, joysticks: { port1: 0 },
        video: { width: 1, height: 1, pixelFormat: "rgba", pixels: Buffer.from([0, 0, 0, 255]).toString("base64") }
    } });
    frame();
    (byId.get("joystick") as Element).dispatch("click");
    screen.dispatch("keydown", { key: "8", code: "Numpad8" });
    frame();
    posted.splice(0);
    screen.dispatch("keydown", { key: "5", code: "Numpad5" });
    const { joystick } = posted.at(-1) as { joystick: Record<string, unknown> };
    assert.equal(joystick.fire, true);
    assert.equal(joystick.up, true, "the direction is still held");
});

test("the Spectrum types its keys that have no character, and its key bar has them", () => {
    const { posted, screen, byId, window, sharpSize } = loadPanel();
    window.dispatch("message", { data: {
        machine: "spectrum", rows: [""], cycles: 1, running: true,
        video: { width: 1, height: 1, pixelFormat: "rgba", pixels: Buffer.from([0, 0, 0, 255]).toString("base64") }
    } });
    posted.splice(0);
    for (const key of ["£", "Enter", "a", "Escape", "Home", "Tab", "Backspace", "Insert", "End", "ArrowRight", "ArrowLeft", "ArrowUp", "ArrowDown"]) {
        screen.dispatch("keydown", { key, code: "", ctrlKey: false, altKey: false, shiftKey: false });
    }
    assert.deepEqual(posted.splice(0).map(message => (message as { code: number }).code),
        [96, 13, 97, 3, 27, 139, 8, 136, 129, 28, 29, 30, 31]);
    assert.match((byId.get("hint") as Element).textContent, /Esc: BREAK/);
    (byId.get("spectrum-joystick") as Element).dispatch("click");
    screen.dispatch("keydown", { key: "5", code: "Numpad5" });
    assert.deepEqual(posted.splice(0), [{ joystick: { port: 1, fire: true } }]);
    byId.get("spectrum-reset")?.dispatch("click", { shiftKey: false });
    assert.deepEqual(posted.splice(0), [{ command: "reset" }]);
    // An interface with one joystick has no port 2, and the button goes with the last interface.
    const joystick = byId.get("spectrum-joystick") as Element;
    const plug = (joysticks: number) => window.dispatch("message", { data: {
        machine: "spectrum", rows: [""], cycles: 2, running: true, joysticks,
        video: { width: 1, height: 1, pixelFormat: "rgba", pixels: Buffer.from([0, 0, 0, 255]).toString("base64") }
    } });
    plug(1);
    joystick.dispatch("click");
    assert.equal(joystick.textContent, "Joystick: off");
    plug(2);
    joystick.dispatch("click");
    joystick.dispatch("click");
    assert.equal(joystick.textContent, "Joystick: port 2");
    plug(0);
    assert.equal(joystick.hidden, true);
    assert.equal(joystick.textContent, "Joystick: off", "its port is gone");
    assert.doesNotMatch((byId.get("hint") as Element).textContent, /joystick/);
    posted.splice(0);
    assert.deepEqual({ ...sharpSize("spectrum", 1000, 700, 1) as object }, { width: 704, height: 592, scale: 1 }, "square dots, doubled");

    const html = webviewHtml("NONCE");
    const bar = html.slice(html.indexOf('<span class="keys" data-machine="spectrum">'));
    for (const [code, name] of [[3, "Break"], [27, "Edit"], [139, "Extend Mode"], [136, "Graphics"], [129, "Caps Lock"], [130, "True Video"], [131, "Inv Video"]] as const) {
        assert.match(bar.slice(0, bar.indexOf("</span>")), new RegExp(`data-code="${code}"[^>]*>${name}<`), name);
    }
});

test("the ZX81 types its keys that have no character, and the ZX80's differ", () => {
    const { posted, screen, byId, window, sharpSize } = loadPanel();
    const show = (model: string, height: number) => window.dispatch("message", { data: {
        machine: "zx81", model, rows: [""], cycles: 1, running: true,
        video: { width: 1, height, pixelFormat: "rgba", pixels: Buffer.alloc(4 * height, 255).toString("base64") }
    } });
    show("Sinclair ZX81", 288);
    posted.splice(0);
    for (const key of ["£", "Enter", "a", "Escape", "Home", "Tab", "Backspace", "Insert", "ArrowRight", "ArrowLeft", "ArrowUp", "ArrowDown"]) {
        screen.dispatch("keydown", { key, code: "", ctrlKey: false, altKey: false, shiftKey: false });
    }
    assert.deepEqual(posted.splice(0).map(message => (message as { code: number }).code),
        [96, 13, 97, 3, 27, 129, 8, 128, 28, 29, 30, 31]);
    const hidden = () => ["zx81-function", "zx81-graphics", "zx80-home"].map(id => (byId.get(id) as Element).hidden);
    assert.deepEqual(hidden(), [false, false, true]);
    assert.match((byId.get("hint") as Element).textContent, /Tab: FUNCTION/);
    assert.deepEqual({ ...sharpSize("zx81", 1000, 700, 1) as object }, { width: 640, height: 576, scale: 1 }, "square dots, doubled");
    show("Timex Sinclair 1000", 240);
    assert.deepEqual({ ...sharpSize("zx81", 1000, 700, 1) as object }, { width: 640, height: 480, scale: 1 }, "60 Hz has fewer lines");
    show("Sinclair ZX80", 288);
    assert.deepEqual(hidden(), [true, true, false]);
    assert.match((byId.get("hint") as Element).textContent, /Insert: HOME/);
    posted.splice(0);
    byId.get("zx81-reset")?.dispatch("click", { shiftKey: false });
    assert.deepEqual(posted.splice(0), [{ command: "reset" }]);
});

test("the Jupiter Ace types its keys that have no character, and its key bar has them", () => {
    const { posted, screen, byId, window, sharpSize } = loadPanel();
    window.dispatch("message", { data: {
        machine: "jupiterace", model: "Jupiter Ace", rows: [""], cycles: 1, running: true,
        video: { width: 1, height: 1, pixelFormat: "rgba", pixels: Buffer.from([0, 0, 0, 255]).toString("base64") }
    } });
    posted.splice(0);
    for (const key of ["£", "Enter", "a", "Escape", "Home", "End", "Tab", "Backspace", "Delete", "Insert", "ArrowRight", "ArrowLeft", "ArrowUp", "ArrowDown"]) {
        screen.dispatch("keydown", { key, code: "", ctrlKey: false, altKey: false, shiftKey: false });
    }
    assert.deepEqual(posted.splice(0).map(message => (message as { code: number }).code),
        [96, 13, 97, 3, 128, 129, 130, 8, 8, 131, 28, 29, 30, 31]);
    assert.match((byId.get("hint") as Element).textContent, /Tab: INVERSE VIDEO/);
    assert.deepEqual({ ...sharpSize("jupiterace", 1000, 700, 1) as object }, { width: 640, height: 576, scale: 1 }, "square dots, doubled");
    byId.get("jupiterace-reset")?.dispatch("click", { shiftKey: false });
    assert.deepEqual(posted.splice(0), [{ command: "reset" }]);
    const page = webviewHtml("NONCE");
    const bar = page.slice(page.indexOf('data-machine="jupiterace"'));
    for (const [code, name] of [[3, "Break"], [128, "Delete Line"], [130, "Inverse Video"], [131, "Graphics"], [129, "Caps Lock"]]) {
        assert.match(bar.slice(0, bar.indexOf("</span>")), new RegExp(`data-code="${code}"[^>]*>${name}<`), String(name));
    }
});

test("the CPC types its keys that have no character, and its key bar has them", () => {
    const { posted, screen, byId, window, sharpSize } = loadPanel();
    window.dispatch("message", { data: {
        machine: "cpc", model: "Amstrad CPC 6128", rows: [""], cycles: 1, running: true,
        video: { width: 1, height: 1, pixelFormat: "rgba", pixels: Buffer.from([0, 0, 0, 255]).toString("base64") }
    } });
    posted.splice(0);
    for (const key of ["£", "Enter", "a", "Escape", "Home", "Tab", "Backspace", "Delete", "Insert", "End", "ArrowRight", "ArrowLeft", "ArrowUp", "ArrowDown"]) {
        screen.dispatch("keydown", { key, code: "", ctrlKey: false, altKey: false, shiftKey: false });
    }
    assert.deepEqual(posted.splice(0).map(message => (message as { code: number }).code),
        [163, 13, 97, 27, 139, 9, 8, 127, 138, 140, 28, 29, 30, 31]);
    assert.match((byId.get("hint") as Element).textContent, /Insert: COPY/);
    (byId.get("cpc-joystick") as Element).dispatch("click");
    screen.dispatch("keydown", { key: "5", code: "Numpad5" });
    assert.deepEqual(posted.splice(0), [{ joystick: { port: 1, fire: true } }]);
    byId.get("cpc-reset")?.dispatch("click", { shiftKey: false });
    assert.deepEqual(posted.splice(0), [{ command: "reset" }]);
    assert.deepEqual({ ...sharpSize("cpc", 1000, 700, 1) as object }, { width: 768, height: 544, scale: 1 }, "each line twice");

    const html = webviewHtml("NONCE");
    const bar = html.slice(html.indexOf('<span class="keys" data-machine="cpc">'));
    for (const [code, name] of [[27, "Esc"], [128, "f0"], [137, "f9"], [138, "Copy"], [139, "Enter"], [140, "Caps Lock"]] as const) {
        assert.match(bar.slice(0, bar.indexOf("</span>")), new RegExp(`data-code="${code}"[^>]*>${name}<`), name);
    }
});

test("the IBM PC holds its keys by their scan codes, and Ctrl+Break is its own", () => {
    const { posted, screen, byId, window } = loadPanel();
    window.dispatch("message", { data: {
        machine: "ibmpc", model: "IBM PC", rows: [""], cycles: 1, running: true,
        video: { width: 1, height: 1, pixelFormat: "rgba", pixels: Buffer.from([0, 0, 0, 255]).toString("base64") }
    } });
    posted.splice(0);
    for (const [code, scan] of [["KeyA", "30"], ["Digit0", "11"], ["ArrowUp", "200"], ["Backslash", "43"], ["NumpadAdd", "78"], ["Numpad0", "82"]] as const) {
        screen.dispatch("keydown", { key: "x", code });
        screen.dispatch("keyup", { key: "x", code });
        assert.deepEqual(posted.splice(0), [{ matrix: { key: scan, pressed: true } }, { matrix: { key: scan, pressed: false } }], code);
    }
    screen.dispatch("keydown", { key: "Cancel", code: "Pause", ctrlKey: true, altKey: false });
    assert.deepEqual(posted.splice(0), [{ matrix: { key: "197", pressed: true } }], "Ctrl+Break is Ctrl and Pause");
    screen.dispatch("keyup", { key: "Cancel", code: "Pause", ctrlKey: true, altKey: false });
    posted.splice(0);
    const joystick = byId.get("pc-joystick") as Element;
    joystick.dispatch("click");
    assert.equal(joystick.textContent, "Joystick: port 1");
    screen.dispatch("keydown", { key: "8", code: "Numpad8" });
    assert.deepEqual(posted.splice(0), [{ joystick: { port: 1, up: true } }]);
    byId.get("pc-reset")?.dispatch("click", { shiftKey: false });
    assert.deepEqual(posted.splice(0), [{ command: "reset" }]);

    const html = webviewHtml("NONCE");
    const bar = html.slice(html.indexOf('<span class="keys" data-machine="ibmpc">'));
    for (const [code, name] of [[70, "Scroll Lock"], [59, "F1"], [68, "F10"]] as const) {
        assert.match(bar.slice(0, bar.indexOf("</span>")), new RegExp(`data-tap="${code}"[^>]*>${name}<`), name);
    }
});

test("the PCjr holds its keys by a PC's scan codes, and its key bar has Fn and the function keys", () => {
    const { posted, screen, byId, window } = loadPanel();
    window.dispatch("message", { data: {
        machine: "pcjr", model: "IBM PCjr", rows: [""], cycles: 1, running: true,
        video: { width: 1, height: 1, pixelFormat: "rgba", pixels: Buffer.from([0, 0, 0, 255]).toString("base64") }
    } });
    posted.splice(0);
    screen.dispatch("keydown", { key: "Cancel", code: "Pause", ctrlKey: true, altKey: false });
    assert.deepEqual(posted.splice(0), [{ matrix: { key: "197", pressed: true } }], "Ctrl+Break doesn't reset it");
    screen.dispatch("keyup", { key: "Cancel", code: "Pause", ctrlKey: true, altKey: false });
    posted.splice(0);
    const joystick = byId.get("pcjr-joystick") as Element;
    joystick.dispatch("click");
    assert.equal(joystick.textContent, "Joystick: port 1");
    byId.get("pcjr-reset")?.dispatch("click", { shiftKey: false });
    assert.deepEqual(posted.splice(0), [{ command: "reset" }]);

    const html = webviewHtml("NONCE");
    const bar = html.slice(html.indexOf('<span class="keys" data-machine="pcjr">'));
    assert.match(bar.slice(0, bar.indexOf("</span>")), /data-latch="84"[^>]*>Fn</);
    for (const [code, name] of [[59, "F1"], [68, "F10"]] as const) {
        assert.match(bar.slice(0, bar.indexOf("</span>")), new RegExp(`data-tap="${code}"[^>]*>${name}<`), name);
    }
});

test("the Tandy 1000 holds its keys by their scan codes, and its key bar has the function keys", () => {
    const { posted, screen, byId, window } = loadPanel();
    window.dispatch("message", { data: {
        machine: "tandy1000", model: "Tandy 1000", rows: [""], cycles: 1, running: true,
        video: { width: 1, height: 1, pixelFormat: "rgba", pixels: Buffer.from([0, 0, 0, 255]).toString("base64") }
    } });
    posted.splice(0);
    for (const [code, scan] of [["KeyA", "30"], ["ArrowUp", "41"], ["Backslash", "71"], ["Pause", "84"], ["Numpad0", "82"]] as const) {
        screen.dispatch("keydown", { key: "x", code });
        screen.dispatch("keyup", { key: "x", code });
        assert.deepEqual(posted.splice(0), [{ matrix: { key: scan, pressed: true } }, { matrix: { key: scan, pressed: false } }], code);
    }
    screen.dispatch("keydown", { key: "Cancel", code: "Pause", ctrlKey: true, altKey: false });
    assert.deepEqual(posted.splice(0), [{ matrix: { key: "84", pressed: true } }], "Ctrl+Break is the Tandy's own");
    screen.dispatch("keyup", { key: "Cancel", code: "Pause", ctrlKey: true, altKey: false });
    posted.splice(0);
    assert.match((byId.get("hint") as Element).textContent, /Pause: BREAK .*: keypad 7 and 2/);
    const joystick = byId.get("tandy-joystick") as Element;
    joystick.dispatch("click");
    assert.equal(joystick.textContent, "Joystick: port 1");
    screen.dispatch("keydown", { key: "8", code: "Numpad8" });
    assert.deepEqual(posted.splice(0), [{ joystick: { port: 1, up: true } }]);
    byId.get("tandy-reset")?.dispatch("click", { shiftKey: false });
    assert.deepEqual(posted.splice(0), [{ command: "reset" }]);

    const html = webviewHtml("NONCE");
    const bar = html.slice(html.indexOf('<span class="keys" data-machine="tandy1000">'));
    for (const [code, name] of [[84, "Break"], [59, "F1"], [68, "F10"], [89, "F11"], [90, "F12"]] as const) {
        assert.match(bar.slice(0, bar.indexOf("</span>")), new RegExp(`data-tap="${code}"[^>]*>${name}<`), name);
    }
});

test("the TI-99/4A types its characters and FCTN keys, and its key bar has the rest and power cycles it", () => {
    const { posted, screen, byId, window } = loadPanel();
    window.dispatch("message", { data: {
        machine: "ti99-4a", rows: [""], cycles: 1, running: true,
        video: { width: 1, height: 1, pixelFormat: "rgba", pixels: Buffer.from([0, 0, 0, 255]).toString("base64") }
    } });
    posted.splice(0);
    for (const key of ["Enter", "a", "A", "Escape", "Delete", "Insert", "Tab", "Backspace", "ArrowLeft", "ArrowRight", "ArrowDown", "ArrowUp", "Home"]) {
        screen.dispatch("keydown", { key, code: "", ctrlKey: false, altKey: false, shiftKey: key === "A" });
    }
    assert.deepEqual(posted.splice(0).map(message => (message as { code: number }).code),
        [13, 97, 65, 130, 131, 132, 129, 136, 136, 137, 138, 139, 142]);
    assert.match((byId.get("hint") as Element).textContent, /Esc: CLEAR/);

    // The Joystick button makes the numeric keypad joystick 1, then 2, then types with it again.
    const joystick = byId.get("ti99-joystick") as Element;
    joystick.dispatch("click");
    assert.equal(joystick.textContent, "Joystick: port 1");
    screen.dispatch("keydown", { key: "9", code: "Numpad9" });
    joystick.dispatch("click");
    assert.equal(joystick.textContent, "Joystick: port 2");
    screen.dispatch("keydown", { key: "0", code: "Numpad0" });
    joystick.dispatch("click");
    screen.dispatch("keydown", { key: "9", code: "Numpad9" });
    assert.deepEqual(posted.splice(0), [
        { joystick: { port: 1, up: true, right: true } }, { joystick: { port: 1 } },
        { joystick: { port: 2, fire: true } }, { joystick: { port: 2 } }, { code: 57 }
    ]);
    byId.get("ti99-reset")?.dispatch("click", { shiftKey: false });
    assert.deepEqual(posted.splice(0), [{ command: "reset" }]);
});

test("the panel's keys reach the machine up to code 340, for the BBC Micro's and Atari's keys, RESTORE, Freeze, the 128's keys, and the Sol's physical keys", () => {
    for (const code of [0, 13, 127, 0x8B, 0x8F, 0x80, 0x89, 240, 244, 255, 256, 257, 258, 259, 260, 268, 271, 284, 285, 304, 318, 340]) {
        assert.equal(panelKeyCode({ code }), code);
    }

    // Every key bar button's code goes through.
    const codes = [...webviewHtml("NONCE").matchAll(/data-code="(\d+)"/g)].map(match => Number(match[1]));
    assert.ok(codes.includes(259), "the 64's Freeze is among the key bars' codes");
    assert.ok(codes.includes(318), "the Sol's Local key is among the key bars' codes");
    for (const code of codes) assert.equal(panelKeyCode({ code }), code, `data-code ${code}`);

    assert.ok(codes.includes(285), "the 128's 40/80 is among the key bars' codes");
    for (const input of [{ code: 341 }, { code: -1 }, { code: 1.5 }, { code: "A" }, { button: 0 }, null, 13]) {
        assert.equal(panelKeyCode(input), undefined);
    }
});

test("the Sol maps Table 7-4 special keys, shows its key bar, and ignores numpad keys on Sol-10", () => {
    const { posted, screen, byId, window } = loadPanel();
    const show = (model: string): void => window.dispatch("message", { data: {
        machine: "sol", model, rows: [""], cycles: 1, running: true,
        video: { width: 576, height: 208, pixelFormat: "rgba", pixels: Buffer.alloc(576 * 208 * 4).toString("base64") }
    } });

    show("Sol-20");
    assert.equal(byId.get("display")?.style.aspectRatio, "4/3");
    assert.match(byId.get("hint")?.textContent ?? "", /Home: HOME · Page Up: CLEAR · End: MODE · Insert: LOAD/);
    posted.splice(0);

    for (const [key, extra] of [
        ["Enter", {}], ["Tab", {}], ["Escape", {}], ["Backspace", {}], ["Delete", {}],
        ["Home", {}], ["End", {}], ["PageUp", {}], ["Insert", {}],
        ["ArrowLeft", {}], ["ArrowRight", {}], ["ArrowUp", {}], ["ArrowDown", {}],
        ["5", { location: 3 }]
    ] as const) {
        screen.dispatch("keydown", { key, code: "", ctrlKey: false, altKey: false, shiftKey: false, ...extra });
    }

    assert.deepEqual(posted.splice(0).map(message => (message as { code: number }).code), [
        13, 9, 27, 127, 127, 0x8E, 0x80, 0x8B, 0x8C, 0x81, 0x93, 0x97, 0x9A, 53
    ]);

    show("Sol-10");
    posted.splice(0);
    screen.dispatch("keydown", { key: "5", code: "Numpad5", location: 3, ctrlKey: false, altKey: false, shiftKey: false });
    assert.deepEqual(posted.splice(0), [], "the 70-key Sol-10 has no numeric keypad");
    screen.dispatch("keydown", { key: "5", code: "Digit5", location: 0, ctrlKey: false, altKey: false, shiftKey: false });
    assert.deepEqual(posted.splice(0), [{ code: 53 }], "top-row digits still type on Sol-10");

    byId.get("sol-reset")?.dispatch("click", { shiftKey: false });
    assert.deepEqual(posted.splice(0), [{ command: "reset" }]);
});

test("the 128's panel shows one of its two screens, as its monitor's switch picks, starting on the launch's", () => {
    const { window, byId, screen } = loadPanel();
    const pixel = (red: number): string => Buffer.from([red, 0, 0, 255]).toString("base64");
    const frame = (main: string | undefined, vdc: string | undefined, startDisplay = "vdc"): Record<string, unknown> => ({
        machine: "c128", rows: ["forty"], cycles: 1, running: true, startDisplay,
        video: { width: 1, height: 1, pixelFormat: "rgba", ...(main === undefined ? {} : { pixels: main }) },
        displays: [
            { id: "main", name: "40 columns", kind: "raster" },
            { id: "vdc", name: "80 columns", kind: "raster", rows: ["eighty"], video: { width: 2, height: 1, pixelFormat: "rgba", ...(vdc === undefined ? {} : { pixels: vdc }) } }
        ]
    });
    const two = Buffer.from([7, 0, 0, 255, 8, 0, 0, 255]).toString("base64");
    window.dispatch("message", { data: frame(pixel(1), two) });
    const button = byId.get("shownDisplay") as Element;
    assert.equal(button.hidden, false, "a machine with two displays has the switch");
    assert.equal(button.textContent, "Display: 80 columns", "the launch's 80 columns come up first");
    assert.equal(screen.width, 2, "the VDC's picture is drawn");
    assert.deepEqual([...screen.context.put.at(-1) ?? []], [7, 0, 0, 255, 8, 0, 0, 255]);
    assert.equal(byId.get("text")?.textContent, "eighty");
    assert.equal(byId.get("display")?.style.aspectRatio, "4/3");

    // A running frame that leaves out the 40-column picture still switches to it: the newest one kept is drawn.
    window.dispatch("message", { data: frame(undefined, undefined) });
    button.dispatch("click");
    assert.equal(button.textContent, "Display: 40 columns");
    assert.equal(screen.width, 1);
    assert.deepEqual([...screen.context.put.at(-1) ?? []], [1, 0, 0, 255]);
    assert.equal(byId.get("text")?.textContent, "forty");

    // The panel's choice stays over the frame's.
    window.dispatch("message", { data: frame(pixel(2), two) });
    assert.equal(button.textContent, "Display: 40 columns");
    assert.deepEqual([...screen.context.put.at(-1) ?? []], [2, 0, 0, 255]);

    // A launch that starts on the other display starts there again, whatever was picked before.
    window.dispatch("message", { data: frame(pixel(4), two, "main") });
    assert.equal(button.textContent, "Display: 40 columns");
    window.dispatch("message", { data: frame(pixel(4), two, "vdc") });
    assert.equal(button.textContent, "Display: 80 columns");

    // A machine with one display has no switch.
    window.dispatch("message", { data: { machine: "c64", rows: [""], cycles: 1, running: true, video: { width: 1, height: 1, pixelFormat: "rgba", pixels: pixel(3) } } });
    assert.equal(button.hidden, true);
});

test("a front panel is drawn once from its layout, its lights follow each frame, and its switches go to the host", () => {
    const { byId, posted, window, saved } = loadPanel();
    const front = byId.get("frontPanel") as Element;
    const button = byId.get("frontPanelButton") as Element;
    const frame = (panel: unknown, running = true): Record<string, unknown> =>
        ({ machine: "imsai", running, panel, rows: [], video: { width: 1, height: 1, pixels: "AAAAAA==", pixelFormat: "rgba" } });
    const show = (data: unknown): void => window.dispatch("message", { data });
    const layout = {
        name: "IMSAI 8080", width: 200, height: 100, background: "#241014", style: "paddle",
        lights: [{ name: "A0", x: 10, y: 10 }, { name: "D0", x: 30, y: 10 }],
        switches: [
            { id: "a1", x: 40, y: 50, up: "A1", down: "", color: "blue", bit: 1, rest: null },
            { id: "run", x: 90, y: 50, up: "RUN", down: "STOP", color: "red", bit: null, rest: null },
            { id: "power", x: 150, y: 50, up: "", down: "OFF", color: "red", bit: null, rest: null }
        ],
        texts: [{ text: "RUN", x: 90, y: 20, size: 12, centered: true, bold: false, dark: false, spacing: 0 }], bars: [], bands: [], shapes: [], frame: 0
    };
    const children = (element: unknown): Element[] => (element as Element).children as Element[];
    const label = (element: Element): string | null => element.getAttribute("aria-label");

    show({ ...frame(undefined), machine: "apple2" });
    assert.equal(front.hidden, true, "a machine without a panel shows none");
    assert.equal(button.hidden, true);

    show(frame({ lights: [255, 0], switches: 2 }));
    show(frame({ lights: [255, 0], switches: 2 }));
    const sent = (): unknown[] => posted.filter(message => !Object.hasOwn(message as object, "error"));
    assert.deepEqual(sent(), [{ command: "panelLayout" }], "the layout is asked for once");
    show({ panelLayout: layout, machine: "altair" });
    assert.equal(front.children.length, 0, "a layout that comes after the screen moved to another machine is not drawn");
    show({ panelLayout: layout, machine: "imsai" });
    const svg = children(front)[0];
    const groups = children(svg);
    const glow = (light: number): string | null => children(groups.filter(group => children(group).length === 5 && children(group)[0].textContent !== "")[light])[3].getAttribute("opacity");
    assert.equal(glow(0), "1");
    assert.equal(glow(1), "0");
    show(frame({ lights: [0, 64], switches: 0 }));
    assert.equal(glow(0), "0");
    assert.ok(Number(glow(1)) > 0.5 && Number(glow(1)) < 0.6, "a light on a quarter of the time looks about half as bright");

    const pushes = groups.flatMap(group => children(group)).filter(element => label(element) !== null);
    assert.deepEqual(pushes.map(label), ["Switch A1", "RUN", "STOP", "OFF"]);
    assert.equal(pushes[0].getAttribute("aria-checked"), "false");
    posted.length = 0;
    pushes[0].dispatch("click");
    show(frame({ lights: [0, 64], switches: 2 }));
    assert.equal(pushes[0].getAttribute("aria-checked"), "true", "the switch goes up once the host says so");
    pushes[0].dispatch("click");
    pushes[1].dispatch("click");
    pushes[2].dispatch("keydown", { key: "Enter" });
    pushes[2].dispatch("keydown", { key: "Tab" });
    assert.deepEqual(sent(), [["a1", true], ["a1", false], ["run", true], ["run", false]].map(([id, up]) => ({ panelSwitch: { id, up } })));

    show({ ended: { name: "IMSAI" } });
    assert.equal(glow(1), "0", "the lights go out with the machine");
    button.dispatch("click");
    assert.equal(front.hidden, true);
    assert.deepEqual(saved(), { frontPanelHidden: true });
    button.dispatch("click");
    assert.equal(front.hidden, false);
    assert.equal(glow(1), "0", "a machine that is off stays dark as its panel is shown again");

    // The panel's room goes back to the picture with a machine that has none.
    show(frame({ lights: [0, 64], switches: 0 }));
    (byId.get("scale") as Element).dispatch("click");
    const display = byId.get("display") as Element;
    assert.notEqual(display.style.width, "", "the picture leaves the panel room");
    show({ ...frame(undefined), machine: "apple2" });
    assert.equal(display.style.width, "");
});

test("only a switch's id and which way it goes pass from the page to retro/panel", () => {
    assert.deepEqual(panelSwitch({ panelSwitch: { id: "a15", up: true, more: 1 } }), { switch: "a15", up: true });
    for (const input of [undefined, {}, { panelSwitch: null }, { panelSwitch: { id: "a15" } }, { panelSwitch: { id: "A 15", up: true } }, { panelSwitch: { id: 3, up: true } }]) {
        assert.equal(panelSwitch(input), undefined);
    }
});
