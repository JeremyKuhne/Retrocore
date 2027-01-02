// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// The machine's display panel. Its script is a template string: a backslash escape meant for the script must be
// written doubled, or it becomes the character itself; display.test.ts checks that the script parses.

import { frontPanelScript, frontPanelStyle } from "./panel";

/**
 * The key code in a message from the display panel, or undefined for another message: a whole number from 0 to 340,
 * since the BBC Micro's COPY, cursor and function keys and the Atari's START, SELECT, OPTION, BREAK and SYSTEM RESET
 * have codes above 127, the VIC-20's, the 64's and the 128's RESTORE, RUN/STOP with RESTORE, and SHIFT with the
 * Commodore key are 256-258, the 64's and the 128's freezer button is 259, the 128's own keys are 260-285 (ESC, ALT, HELP, CAPS
 * LOCK and 40/80 among them), and the Sol's physical keys (SolKey) span 256-340.
 * The debug host refuses a code above its machine's own largest.
 */
export function panelKeyCode(input: unknown): number | undefined {
    return typeof input === "object" && input !== null && "code" in input && typeof input.code === "number"
        && Number.isInteger(input.code) && input.code >= 0 && input.code <= 340 ? input.code : undefined;
}

/**
 * A key the screen holds down or lets go: the Model II's by its name, for trs80m2/key, or the Apple IIgs's or the
 * Macintosh's by its Apple Desktop Bus code in decimal, for apple2gs/key or mac/key, or the ST's, the IBM PC's or the Tandy 1000's scan code, for atarist/key,
 * ibmpc/key or tandy1000/key, or the Alto's
 * keyset key by its place, for alto/keyset; and whether it is down.
 */
export interface PanelMatrixKey { key: string; pressed: boolean }

/**
 * A held key in a message from the display panel, as the screen holds it while its key is down and a button, such as
 * the Model II's Repeat, while it is latched, or undefined for another message.
 */
export function panelMatrixKey(input: unknown): PanelMatrixKey | undefined {
    if (typeof input !== "object" || input === null || !("matrix" in input)) return undefined;
    const matrix = input.matrix;
    if (typeof matrix !== "object" || matrix === null) return undefined;
    const { key, pressed } = matrix as Record<string, unknown>;
    return typeof key === "string" && key.length > 0 && key.length <= 16 && typeof pressed === "boolean" ? { key, pressed } : undefined;
}

/**
 * A control port's joystick as the display panel's keys hold it, for retro/joystick: on a ColecoVision, fire is the
 * left button and fire2, given only while held, the right.
 */
export interface PanelJoystick { port: 1 | 2; up: boolean; down: boolean; left: boolean; right: boolean; fire: boolean; fire2?: true }

/**
 * The 64's, the Ataris', the TI-99/4A's, the MSX's, the Spectrum's, the CPC's or the PCs' joystick in a message from the display panel, as the numeric
 * keypad holds it while the Joystick button names a port, or undefined for another message: a port, 1 or 2,
 * and each switch, held when true.
 */
export function panelJoystick(input: unknown): PanelJoystick | undefined {
    if (typeof input !== "object" || input === null || !("joystick" in input)) return undefined;
    const stick = input.joystick;
    if (typeof stick !== "object" || stick === null || !("port" in stick) || (stick.port !== 1 && stick.port !== 2)) return undefined;
    const held = (name: string): boolean => (stick as Record<string, unknown>)[name] === true;
    const joystick: PanelJoystick = { port: stick.port, up: held("up"), down: held("down"), left: held("left"), right: held("right"), fire: held("fire") };
    if (held("fire2")) joystick.fire2 = true;
    return joystick;
}

/** The Atari's light pen as the display panel's pointer holds it, for atari/pen. */
export interface PanelPen { x?: number; y?: number; lifted?: true; pressed?: boolean }

/**
 * The Atari's light pen in a message from the display panel, or undefined for another message: where it touches the
 * picture, each of x and y from 0 to 1, or that it is lifted, and its button when that changed.
 */
export function panelPen(input: unknown): PanelPen | undefined {
    if (typeof input !== "object" || input === null || !("pen" in input)) return undefined;
    const pen = input.pen;
    if (typeof pen !== "object" || pen === null) return undefined;
    const { x, y, lifted, pressed } = pen as Record<string, unknown>;
    const fraction = (value: unknown): value is number => typeof value === "number" && value >= 0 && value <= 1;
    const result: PanelPen = {};
    if (lifted === true) result.lifted = true;
    else if (fraction(x) && fraction(y)) Object.assign(result, { x, y });
    if (typeof pressed === "boolean") result.pressed = pressed;
    return Object.keys(result).length === 0 ? undefined : result;
}

/** The KoalaPad as the display panel's pointer holds it, for retro/koalaPad. */
export interface PanelKoalaPad { x?: number; y?: number; lifted?: true; left?: boolean; right?: boolean }

/**
 * The KoalaPad in a message from the display panel, or undefined for another message: where its stylus touches it, each
 * of x and y from 0 to 1, or that it is lifted, and each of its buttons when that changed.
 */
export function panelKoalaPad(input: unknown): PanelKoalaPad | undefined {
    if (typeof input !== "object" || input === null || !("koalaPad" in input)) return undefined;
    const pad = input.koalaPad;
    if (typeof pad !== "object" || pad === null) return undefined;
    const { x, y, lifted, left, right } = pad as Record<string, unknown>;
    const fraction = (value: unknown): value is number => typeof value === "number" && value >= 0 && value <= 1;
    const result: PanelKoalaPad = {};
    if (lifted === true) result.lifted = true;
    else if (fraction(x) && fraction(y)) Object.assign(result, { x, y });
    if (typeof left === "boolean") result.left = left;
    if (typeof right === "boolean") result.right = right;
    return Object.keys(result).length === 0 ? undefined : result;
}

/**
 * The display panel's page, with its script allowed by the nonce. With focusOnLoad, the page gives its screen the
 * keyboard as it loads, which in a webview also takes VS Code's focus; without it, the panel opens behind whatever has
 * the focus, as a stopped machine's must. Either way the screen takes the keyboard when it is clicked, and when the
 * panel gains VS Code's focus, as a click on its tab gives it, unless a control in the page has it.
 */
export function webviewHtml(nonce: string, focusOnLoad = true): string {
    return `<!doctype html><html><head>
<meta charset="utf-8">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; script-src 'nonce-${nonce}'">
<style>
[hidden]{display:none!important}
body{margin:0;padding:12px;background:var(--vscode-editor-background);color:var(--vscode-foreground);font-family:var(--vscode-font-family);font-size:var(--vscode-font-size)}
.bezel{position:relative;background:#0a0d0a;border:1px solid var(--vscode-contrastBorder,var(--vscode-panel-border,#3c3c3c));border-radius:6px;padding:10px}
.bezel:focus-within{border-color:var(--vscode-focusBorder)}
.display{aspect-ratio:280/192;width:100%;margin:0 auto}canvas{display:block;image-rendering:pixelated;width:100%;height:100%;outline:none}pre{display:none}
.keys{display:flex;flex-wrap:wrap;gap:4px;align-items:center}
#keybar{margin-top:10px;padding-top:8px;border-top:1px solid var(--vscode-panel-border)}
.end{margin-left:auto}
button{font-family:inherit;font-size:12px;line-height:18px;padding:2px 8px;border-radius:2px;cursor:pointer;border:1px solid var(--vscode-button-border,transparent);background:var(--vscode-button-secondaryBackground);color:var(--vscode-button-secondaryForeground)}
button:hover{background:var(--vscode-button-secondaryHoverBackground)}
button:focus-visible{outline:1px solid var(--vscode-focusBorder);outline-offset:1px}
button[aria-pressed=true]{background:var(--vscode-button-background);color:var(--vscode-button-foreground)}
button[aria-pressed=true]:hover{background:var(--vscode-button-hoverBackground)}
.strip{display:flex;justify-content:space-between;align-items:flex-start;gap:8px;margin-top:8px;padding-top:6px;border-top:1px solid var(--vscode-panel-border);color:var(--vscode-descriptionForeground);font-family:var(--vscode-editor-font-family);font-size:12px}
.tools{display:flex;gap:8px;align-items:center}
.strip label{display:flex;gap:4px;align-items:center;white-space:nowrap;font-family:var(--vscode-font-family)}
select{font-family:inherit;font-size:12px;padding:1px 4px;border-radius:2px;background:var(--vscode-dropdown-background);color:var(--vscode-dropdown-foreground);border:1px solid var(--vscode-dropdown-border,transparent)}
.speed{display:flex;gap:4px;align-items:center;font-size:12px}
.volume{display:flex;gap:4px;align-items:center;font-size:12px}.volume input{width:80px;accent-color:var(--vscode-button-background)}
.off{position:absolute;inset:0;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:8px;border-radius:6px;background:rgba(0,0,0,0.72);color:#e0e0e0;text-align:center}
.off .title{font-size:16px;font-weight:600}
.off .name{font-size:12px;color:#b0b0b0}
.hint{margin-top:4px;font-size:11px;color:var(--vscode-descriptionForeground)}
.bezel.captured{border-color:var(--vscode-focusBorder);box-shadow:0 0 0 1px var(--vscode-focusBorder)}
.mouse{margin-top:6px;padding:3px 8px;border-radius:2px;font-size:12px;border:1px solid var(--vscode-panel-border);color:var(--vscode-descriptionForeground)}
.mouse.captured{background:var(--vscode-button-background);color:var(--vscode-button-foreground);border-color:var(--vscode-focusBorder)}
${frontPanelStyle}</style></head>
<body><div class="bezel" id="bezel"><div class="display" id="display"><canvas id="screen" tabindex="0" aria-label="Machine display" data-vscode-context='{"webviewSection":"screen","preventDefaultContextMenuItems":true}'></canvas></div>
<div class="off" id="off" hidden role="status"><div class="title">Machine off</div><div class="name" id="offName"></div>
<div class="keys"><button id="restart" title="Restart the debug session">Restart</button>
<button id="startMachine" title="Start another machine">Start Machine…</button>
<button id="close" title="Close display panel">Close</button></div></div></div>
<div class="mouse" id="mouseState" role="status" hidden></div>
<div id="frontPanel" hidden></div>
<div class="keys" id="keybar">
<span class="keys" data-machine="apple2 apple3">
<button id="ctrl" aria-pressed="false" title="Latch Control for the next key (or hold Ctrl)">Ctrl</button>
<button data-code="3" title="Send Ctrl+C">Ctrl-C</button>
<button id="reset" title="Control-Reset (Ctrl+F12 or Ctrl+Break; hold Open Apple to reboot)">Ctrl-Reset</button>
<button data-code="27" title="Escape (Esc)">Esc</button>
<button data-button="0" aria-pressed="false" title="Latch Open Apple (or hold Left Alt)">Open Apple</button>
<button data-button="1" aria-pressed="false" title="Latch Closed Apple (or hold Right Alt)">Closed Apple</button>
</span>
<span class="keys" data-machine="apple2gs">
<button data-code="27" title="Escape (Esc)">Esc</button>
<button data-latch="55" aria-pressed="false" title="Latch Open Apple (or hold Left Alt)">Open Apple</button>
<button data-latch="58" aria-pressed="false" title="Latch Option (or hold Right Alt)">Option</button>
<button id="iigs-panel" title="Open the Control Panel (Open Apple-Control-Esc)">Control Panel</button>
<button id="iigs-reset" title="Control-Reset (Ctrl+F12 or Ctrl+Break; hold Open Apple to reboot)">Ctrl-Reset</button>
</span>
<span class="keys" data-machine="trs80-model1">
<button data-code="1" title="Break (Esc)">Break</button>
<button data-code="31" title="Clear (Home)">Clear</button>
<button id="trs80-reset" title="Reset (Ctrl+F12 or Ctrl+Break)">Reset</button>
</span>
<span class="keys" data-machine="trs80-model3">
<button data-code="1" title="Break (Esc)">Break</button>
<button data-code="31" title="Clear (Home)">Clear</button>
<button id="model3-reset" title="Reset (Ctrl+F12 or Ctrl+Break)">Reset</button>
</span>
<span class="keys" data-machine="trs80-model2">
<button data-code="3" title="Break (Esc)">Break</button>
<button data-code="0" title="Hold">Hold</button>
<button data-code="1" title="F1">F1</button>
<button data-code="2" title="F2">F2</button>
<button data-latch="REPEAT" aria-pressed="false" title="Toggle key repeat (or hold Alt)">Repeat</button>
<button id="model2-reset" title="Reset (Ctrl+F12 or Ctrl+Break)">Reset</button>
</span>
<span class="keys" data-machine="trs80-model100">
<button data-code="128" title="F1">F1</button><button data-code="129" title="F2">F2</button><button data-code="130" title="F3">F3</button><button data-code="131" title="F4">F4</button><button data-code="132" title="F5">F5</button><button data-code="133" title="F6">F6</button><button data-code="134" title="F7">F7</button><button data-code="135" title="F8">F8</button>
<button data-code="136" title="Toggle function key labels">Label</button>
<button data-code="137" title="Print screen">Print</button>
<button data-code="138" title="Paste from Model 100 buffer">Paste</button>
<button data-code="139" title="Pause (Pause)">Pause</button>
<button data-code="140" title="Send BREAK">Break</button>
<button data-code="141" title="Latch GRPH for the next key">Grph</button>
<button data-code="142" title="Latch CODE for the next key">Code</button>
<button data-code="143" title="Latch NUM keypad for the next key">Num</button>
<button id="model100-reset" title="Reset (Ctrl+F12 or Ctrl+Break)">Reset</button>
</span>
<span class="keys" data-machine="kaypro2">
<button data-code="27" title="Escape (Esc)">Esc</button>
<button id="kaypro-reset" title="Reset (Ctrl+F12 or Ctrl+Break)">Reset</button>
</span>
<span class="keys" data-machine="lisa mac128k mac512k macplus macse">
<button id="lisa-reset" title="Reset (Ctrl+F12 or Ctrl+Break)">Reset</button>
</span>
<span class="keys" data-machine="alto">
<button id="alto-reset" title="Boot (Ctrl+F12 or Ctrl+Break)">Boot</button>
</span>
<span class="keys" data-machine="colecovision">
<button id="coleco-reset" title="Reset (Ctrl+F12 or Ctrl+Break)">Reset</button>
</span>
<span class="keys" data-machine="atarist">
<button data-tap="98" title="Help (Page Up)">Help</button>
<button data-tap="97" title="Undo (Page Down)">Undo</button>
<button data-tap="59" title="F1">F1</button>
<button data-tap="60" title="F2">F2</button>
<button data-tap="61" title="F3">F3</button>
<button data-tap="62" title="F4">F4</button>
<button data-tap="63" title="F5">F5</button>
<button data-tap="64" title="F6">F6</button>
<button data-tap="65" title="F7">F7</button>
<button data-tap="66" title="F8">F8</button>
<button data-tap="67" title="F9">F9</button>
<button data-tap="68" title="F10">F10</button>
<button id="atarist-joystick" aria-pressed="false" title="Cycle keypad joystick: Off, Port 1, Port 0 (the mouse's). Numpad arrows and corners move; 0, 5, or Enter fires.">Joystick: off</button>
<button id="atarist-reset" title="Reset (Ctrl+F12 or Ctrl+Break)">Reset</button>
</span>
<span class="keys" data-machine="ti99-4a">
<button data-code="130" title="CLEAR, FCTN 4, or SHIFT C on the 99/4 (Esc)">Clear</button>
<button data-code="135" title="ERASE, FCTN 3, or SHIFT T on the 99/4">Erase</button>
<button data-code="129" title="AID, FCTN 7, or SHIFT A on the 99/4 (Tab)">Aid</button>
<button data-code="134" title="REDO, FCTN 8, or SHIFT R on the 99/4">Redo</button>
<button data-code="142" title="BEGIN, FCTN 5, or SHIFT W on the 99/4 (Home)">Begin</button>
<button data-code="140" title="PROC'D, FCTN 6, or SHIFT V on the 99/4">Proc'd</button>
<button data-code="143" title="BACK, FCTN 9, or SHIFT Z on the 99/4">Back</button>
<button id="ti99-joystick" aria-pressed="false" title="Cycle keypad joystick: Off, Port 1, Port 2. Numpad arrows and corners move; 0, 5, or Enter fires.">Joystick: off</button>
<button id="ti99-reset" title="Power cycle (Ctrl+F12 or Ctrl+Break)">Power Cycle</button>
</span>
<span class="keys" data-machine="msx">
<button data-code="139" title="STOP, which pauses a BASIC program (Pause)">Stop</button>
<button data-code="3" title="CTRL+STOP, which breaks a BASIC program (Ctrl+C)">Break</button>
<button data-code="24" title="SELECT (End)">Select</button>
<button data-code="12" title="CLS, which clears the screen">Cls</button>
<button data-code="140" title="CAPS LOCK, which stays on until it is pressed again">Caps</button>
<span id="msx-japanese" hidden><button data-code="141" title="The kana key, which stays on until it is pressed again: keys type the kana on them. In the word processor, it changes between hiragana and katakana">Kana</button>
<button data-code="142" title="SHIFT and the kana key: letters spell kana, until it is pressed again">Romaji</button>
<button data-code="143" title="Execute, of the built-in programs (Page Down)">Execute</button>
<button data-code="144" title="Cancel, of the built-in programs (Page Up)">Cancel</button></span>
<button id="msx-piano" aria-pressed="false" title="Play the music keyboard with the keys, until it is pressed again: Z to / are the white keys from the C below middle C, and Q to ] from middle C, with the black ones in the rows above" hidden>Piano</button>
<button id="msx-pause" data-code="145" title="The PAUSE key, which stops the machine until it is pressed again" hidden>Pause</button>
<button data-code="129" title="F1">F1</button><button data-code="130" title="F2">F2</button>
<button data-code="131" title="F3">F3</button><button data-code="132" title="F4">F4</button>
<button data-code="133" title="F5">F5</button><button data-code="134" title="F6">F6</button>
<button data-code="135" title="F7">F7</button><button data-code="136" title="F8">F8</button>
<button data-code="137" title="F9">F9</button><button data-code="138" title="F10">F10</button>
<button id="msx-joystick" aria-pressed="false" title="Cycle keypad joystick: Off, Port 1, Port 2. Numpad arrows and corners move; 0, 5, or Enter fires.">Joystick: off</button>
<button id="msx-reset" title="Reset (Ctrl+F12 or Ctrl+Break)">Reset</button>
</span>
<span class="keys" data-machine="spectrum">
<button data-code="3" title="BREAK, which stops a BASIC program (Esc)">Break</button>
<button data-code="27" title="EDIT, which brings a line down to change (Home)">Edit</button>
<button data-code="139" title="EXTEND MODE, for the words above and below the keys (Tab)">Extend Mode</button>
<button data-code="136" title="GRAPHICS, for the shapes on the digits, on and off (Insert)">Graphics</button>
<button data-code="129" title="CAPS LOCK (End)">Caps Lock</button>
<button data-code="130" title="TRUE VIDEO">True Video</button>
<button data-code="131" title="INV VIDEO">Inv Video</button>
<button id="spectrum-joystick" aria-pressed="false" title="Cycle keypad joystick: Off, Port 1, Port 2 (the Sinclair interface's second). Numpad arrows and corners move; 0, 5, or Enter fires.">Joystick: off</button>
<button id="spectrum-reset" title="Reset (Ctrl+F12 or Ctrl+Break)">Reset</button>
</span>
<span class="keys" data-machine="zx81">
<button data-code="3" title="BREAK, the SPACE key, which stops a BASIC program (Esc)">Break</button>
<button data-code="27" title="EDIT, which brings a line down to change (Home)">Edit</button>
<button id="zx81-function" data-code="129" title="FUNCTION, for the words below the keys (Tab)">Function</button>
<button id="zx81-graphics" data-code="128" title="GRAPHICS, for the shapes on the keys, on and off (Insert)">Graphics</button>
<button id="zx80-home" data-code="128" title="HOME, which moves the line cursor to the start (Insert)" hidden>Home</button>
<button id="zx81-reset" title="Reset (Ctrl+F12 or Ctrl+Break)">Reset</button>
</span>
<span class="keys" data-machine="jupiterace">
<button data-code="3" title="BREAK, which stops a word (Esc)">Break</button>
<button data-code="128" title="DELETE LINE, which clears the line being typed (Home)">Delete Line</button>
<button data-code="130" title="INVERSE VIDEO, on and off (Tab)">Inverse Video</button>
<button data-code="131" title="GRAPHICS, for the shapes on the digits, on and off (Insert)">Graphics</button>
<button data-code="129" title="CAPS LOCK, on and off (End)">Caps Lock</button>
<button id="jupiterace-reset" title="Reset (Ctrl+F12 or Ctrl+Break)">Reset</button>
</span>
<span class="keys" data-machine="cpc">
<button data-code="27" title="ESC, which pauses a BASIC program, and breaks it when pressed again">Esc</button>
<button data-code="128" title="Function key f0">f0</button><button data-code="129" title="Function key f1">f1</button>
<button data-code="130" title="Function key f2">f2</button><button data-code="131" title="Function key f3">f3</button>
<button data-code="132" title="Function key f4">f4</button><button data-code="133" title="Function key f5">f5</button>
<button data-code="134" title="Function key f6">f6</button><button data-code="135" title="Function key f7">f7</button>
<button data-code="136" title="Function key f8">f8</button><button data-code="137" title="Function key f9">f9</button>
<button data-code="138" title="COPY, which copies the character at the copy cursor (Insert)">Copy</button>
<button data-code="139" title="The small ENTER key (Home)">Enter</button>
<button data-code="140" title="CAPS LOCK (End)">Caps Lock</button>
<button id="cpc-joystick" aria-pressed="false" title="Cycle keypad joystick: Off, Port 1, Port 2. Numpad arrows and corners move; 0, 5, or Enter fires.">Joystick: off</button>
<button id="cpc-reset" title="Reset (Ctrl+F12 or Ctrl+Break)">Reset</button>
</span>
<span class="keys" data-machine="ibmpc">
<button data-tap="70" title="Scroll Lock (on 83 keys also by your Pause key, and Break with Ctrl)">Scroll Lock</button>
<button data-tap="59" title="F1">F1</button><button data-tap="60" title="F2">F2</button>
<button data-tap="61" title="F3">F3</button><button data-tap="62" title="F4">F4</button>
<button data-tap="63" title="F5">F5</button><button data-tap="64" title="F6">F6</button>
<button data-tap="65" title="F7">F7</button><button data-tap="66" title="F8">F8</button>
<button data-tap="67" title="F9">F9</button><button data-tap="68" title="F10">F10</button>
<button id="pc-joystick" aria-pressed="false" title="Cycle keypad joystick: Off, Port 1, Port 2. Numpad arrows and corners move; 0, 5, or Enter fires.">Joystick: off</button>
<button id="pc-reset" title="Reset (Ctrl+F12)">Reset</button>
</span>
<span class="keys" data-machine="pcjr">
<button data-latch="84" aria-pressed="false" title="Latch Fn: with it a digit is F1 to F10, B is Break, P is PrtSc, and the arrows are Home, End, Pg Up and Pg Dn">Fn</button>
<button data-tap="59" title="F1 (Fn+1)">F1</button><button data-tap="60" title="F2 (Fn+2)">F2</button>
<button data-tap="61" title="F3 (Fn+3)">F3</button><button data-tap="62" title="F4 (Fn+4)">F4</button>
<button data-tap="63" title="F5 (Fn+5)">F5</button><button data-tap="64" title="F6 (Fn+6)">F6</button>
<button data-tap="65" title="F7 (Fn+7)">F7</button><button data-tap="66" title="F8 (Fn+8)">F8</button>
<button data-tap="67" title="F9 (Fn+9)">F9</button><button data-tap="68" title="F10 (Fn+0)">F10</button>
<button id="pcjr-joystick" aria-pressed="false" title="Cycle keypad joystick: Off, Port 1, Port 2. Numpad arrows and corners move; 0, 5, or Enter fires.">Joystick: off</button>
<button id="pcjr-reset" title="Reset (Ctrl+F12)">Reset</button>
</span>
<span class="keys" data-machine="tandy1000">
<button data-tap="84" title="BREAK (Pause; Ctrl+Pause stops a program)">Break</button>
<button data-tap="70" title="HOLD (Scroll Lock)">Hold</button>
<button data-tap="55" title="PRINT (Print Screen)">Print</button>
<button data-tap="59" title="F1">F1</button><button data-tap="60" title="F2">F2</button>
<button data-tap="61" title="F3">F3</button><button data-tap="62" title="F4">F4</button>
<button data-tap="63" title="F5">F5</button><button data-tap="64" title="F6">F6</button>
<button data-tap="65" title="F7">F7</button><button data-tap="66" title="F8">F8</button>
<button data-tap="67" title="F9">F9</button><button data-tap="68" title="F10">F10</button>
<button data-tap="89" title="F11">F11</button><button data-tap="90" title="F12">F12</button>
<button id="tandy-joystick" aria-pressed="false" title="Cycle keypad joystick: Off, Port 1, Port 2. Numpad arrows and corners move; 0, 5, or Enter fires.">Joystick: off</button>
<button id="tandy-reset" title="Reset (Ctrl+F12)">Reset</button>
</span>
<span class="keys" data-machine="adam">
<button data-code="27" title="Escape/WP (Esc)">Esc</button>
<button data-code="129" title="Smart Key I">I</button><button data-code="130" title="Smart Key II">II</button>
<button data-code="131" title="Smart Key III">III</button><button data-code="132" title="Smart Key IV">IV</button>
<button data-code="133" title="Smart Key V">V</button><button data-code="134" title="Smart Key VI">VI</button>
<button data-code="128" title="Wild Card">Wild Card</button>
<button data-code="135" title="Undo">Undo</button>
<button data-code="224" title="Home">Home</button>
<button data-code="216" title="Lock (Caps Lock)">Lock</button>
<button id="adam-reset" title="Reset (Ctrl+F12 or Ctrl+Break)">Reset</button>
</span>
<span class="keys" data-machine="apple1">
<button data-code="27" title="Escape (Esc)">Esc</button>
<button id="apple1-reset" title="Reset (Ctrl+F12 or Ctrl+Break)">Reset</button>
<button id="apple1-clear" title="Clear screen">Clear Screen</button>
</span>
<span class="keys" data-machine="altair">
<button data-code="27" title="Escape (Esc)">Esc</button>
<button id="altair-reset" title="Reset (Ctrl+F12 or Ctrl+Break)">Reset</button>
<button id="altair-clear" title="Clear screen (^Z)">Clear Screen</button>
</span>
<span class="keys" data-machine="imsai">
<button data-code="27" title="Escape (Esc)">Esc</button>
<button id="imsai-reset" title="Reset (Ctrl+F12 or Ctrl+Break)">Reset</button>
<button id="imsai-clear" title="Clear screen (^Z)">Clear Screen</button>
</span>
<span class="keys" data-machine="sol">
<button data-code="128" title="MODE SELECT ($80)">Mode</button>
<button data-code="139" title="CLEAR ($8B)">Clear</button>
<button data-code="142" title="HOME ($8E)">Home</button>
<button data-code="140" title="LOAD ($8C)">Load</button>
<button data-code="271" title="BREAK (spacing pulse on serial line)">Break</button>
<button data-code="318" title="Toggle LOCAL loopback">Local</button>
<button data-code="304" title="Toggle UPPER CASE">Upper Case</button>
<button id="sol-reset" title="Reset (Ctrl+F12 or Ctrl+Break)">Reset</button>
</span>
<span class="keys" data-machine="osi400">
<button data-code="27" title="Escape (Esc)">Esc</button>
<button id="osi400-reset" title="Reset (Ctrl+F12 or Ctrl+Break)">Reset</button>
<button id="osi400-clear" title="Clear screen (^Z)">Clear Screen</button>
</span>
<span class="keys" data-machine="bbc">
<button data-code="27" title="Escape (Esc)">Escape</button>
<button data-code="135" title="Copy character under cursor (End)">Copy</button>
<button data-code="140" title="Shift Lock (Scroll Lock)">Shift Lock</button>
<button data-code="240" title="f0">f0</button><button data-code="241" title="f1">f1</button><button data-code="242" title="f2">f2</button><button data-code="243" title="f3">f3</button><button data-code="244" title="f4">f4</button><button data-code="245" title="f5">f5</button><button data-code="246" title="f6">f6</button><button data-code="247" title="f7">f7</button><button data-code="248" title="f8">f8</button><button data-code="249" title="f9">f9</button>
<button id="bbc-reset" title="Break (Ctrl+F12 or Ctrl+Break; Shift+Ctrl+F12 boots disk)">Break</button>
</span>
<span class="keys" data-machine="atari800">
<button data-code="240" title="Start">Start</button>
<button data-code="241" title="Select">Select</button>
<button data-code="242" title="Option">Option</button>
<button data-code="243" title="Break (Pause)">Break</button>
<button data-code="244" title="System Reset (warm reset; Ctrl+F12 for cold power cycle)">System Reset</button>
<button id="atari-help" data-code="245" title="Help" hidden>Help</button>
<span id="atari-functions" hidden><button data-code="246" title="F1 (cursor up)">F1</button><button data-code="247" title="F2 (cursor down)">F2</button><button data-code="248" title="F3 (cursor left)">F3</button><button data-code="249" title="F4 (cursor right)">F4</button></span>
<button id="atari-joystick" aria-pressed="false" title="Cycle keypad joystick: Off, Port 1, Port 2; with a KoalaPad, only Port 2. Numpad arrows and corners move; 0, 5, or Enter fires.">Joystick: off</button>
</span>
<span class="keys" data-machine="coco dragon">
<button data-code="1" title="Break (Esc)">Break</button>
<button data-code="31" title="Clear (Home)">Clear</button>
<button id="coco-reset" title="Reset (Ctrl+F12 or Ctrl+Break)">Reset</button>
</span>
<span class="keys" data-machine="pet">
<button data-code="3" title="Stop (Esc)">Stop</button>
<button data-code="147" title="Clear screen">Clr</button>
<button id="pet-reset" title="Reset (Ctrl+F12 or Ctrl+Break)">Reset</button>
</span>
<span class="keys" data-machine="vic20">
<button data-code="3" title="Run/Stop (Esc)">Run/Stop</button>
<button data-code="256" title="Restore (NMI)">Restore</button>
<button data-code="257" title="Run/Stop + Restore (warm reset)">Stop+Restore</button>
<button data-code="147" title="Clear screen">Clr</button>
<button data-code="19" title="Home (Home)">Home</button>
<button data-code="258" title="Switch character set (Shift+Commodore)">C= Shift</button>
<button data-code="133" title="f1">f1</button><button data-code="137" title="f2 (Shift+f1)">f2</button>
<button data-code="134" title="f3">f3</button><button data-code="138" title="f4 (Shift+f3)">f4</button>
<button data-code="135" title="f5">f5</button><button data-code="139" title="f6 (Shift+f5)">f6</button>
<button data-code="136" title="f7">f7</button><button data-code="140" title="f8 (Shift+f7)">f8</button>
<button id="vic20-reset" title="Reset (Ctrl+F12 or Ctrl+Break)">Reset</button>
</span>
<span class="keys" data-machine="c64">
<button data-code="3" title="Run/Stop (Esc)">Run/Stop</button>
<button data-code="256" title="Restore (NMI)">Restore</button>
<button data-code="257" title="Run/Stop + Restore (warm reset)">Stop+Restore</button>
<button data-code="147" title="Clear screen">Clr</button>
<button data-code="19" title="Home (Home)">Home</button>
<button data-code="258" title="Switch character set (Shift+Commodore)">C= Shift</button>
<button data-code="133" title="f1">f1</button><button data-code="137" title="f2 (Shift+f1)">f2</button>
<button data-code="134" title="f3">f3</button><button data-code="138" title="f4 (Shift+f3)">f4</button>
<button data-code="135" title="f5">f5</button><button data-code="139" title="f6 (Shift+f5)">f6</button>
<button data-code="136" title="f7">f7</button><button data-code="140" title="f8 (Shift+f7)">f8</button>
<button id="joystick" aria-pressed="false" title="Cycle keypad joystick: Off, Port 2, Port 1; with a KoalaPad or a 1351 mouse, only Port 2. Numpad arrows and corners move; 0, 5, or Enter fires.">Joystick: off</button>
<button data-code="259" title="Press freezer cartridge button (if installed)">Freeze</button>
<button id="c64-reset" title="Reset (Ctrl+F12 or Ctrl+Break)">Reset</button>
</span>
<span class="keys" data-machine="c128">
<button data-code="3" title="Run/Stop (Esc)">Run/Stop</button>
<button data-code="256" title="Restore (NMI)">Restore</button>
<button data-code="257" title="Run/Stop + Restore (warm reset)">Stop+Restore</button>
<button data-code="268" title="The 128's ESC key">ESC</button>
<button data-code="276" title="The 128's ALT key">ALT</button>
<button data-code="260" title="HELP">HELP</button>
<button data-code="271" title="LINE FEED">Line Feed</button>
<button data-code="283" title="NO SCROLL">No Scroll</button>
<button data-code="284" title="CAPS LOCK: locks down until pressed again">Caps Lock</button>
<button data-code="285" title="40/80 DISPLAY: locks down until pressed again; the screen editor reads it at reset">40/80</button>
<button data-code="147" title="Clear screen">Clr</button>
<button data-code="19" title="Home (Home)">Home</button>
<button data-code="258" title="Switch character set (Shift+Commodore)">C= Shift</button>
<button data-code="133" title="f1">f1</button><button data-code="137" title="f2 (Shift+f1)">f2</button>
<button data-code="134" title="f3">f3</button><button data-code="138" title="f4 (Shift+f3)">f4</button>
<button data-code="135" title="f5">f5</button><button data-code="139" title="f6 (Shift+f5)">f6</button>
<button data-code="136" title="f7">f7</button><button data-code="140" title="f8 (Shift+f7)">f8</button>
<button data-code="259" title="Press freezer cartridge button (if installed)">Freeze</button>
<button id="c128-reset" title="Reset (Ctrl+F12 or Ctrl+Break)">Reset</button>
</span>
<button id="frontPanelButton" hidden aria-pressed="true" title="Show or hide the machine's front panel">Front Panel</button>
<span class="keys end">
<button id="shownDisplay" hidden title="Switch the monitor between the machine's screens">Display</button>
<button id="basic" hidden title="Open BASIC program in editor (saving writes back to memory)">BASIC program</button>
<label class="speed" title="Emulation speed. Audio plays only at 1×.">Speed <select id="speed" aria-label="Speed">
<option value="1">1×</option><option value="2">2×</option><option value="4">4×</option><option value="8">8×</option><option value="max">Max</option>
</select></label>
</span>
<span class="keys" data-machine="apple2 apple3 coco dragon pet vic20 c64 c128 bbc atari800 atarist kaypro2 lisa mac128k mac512k macplus macse colecovision adam ti99-4a msx spectrum jupiterace cpc ibmpc pcjr tandy1000 apple2gs alto-music">
<button id="sound" title="Audio output">Sound: speaker</button>
<label class="volume" title="Audio volume">Volume <input id="volume" type="range" min="0" max="100" step="1" value="50" aria-label="Volume"></label>
</span>
</div>
<div class="strip"><div><div id="status"></div><div id="disk"></div></div>
<span class="tools">
<button id="scale" title="Sharp uses integer pixel scaling. Fit fills the panel width.">Scale: sharp</button>
<label class="speed" id="screenChoice" hidden title="The monitor that shows the picture.">Screen <select id="screenType" aria-label="Screen">
<option value="color">Color</option><option value="composite">Color composite</option><option value="tv">Color TV</option><option value="rgb">Color RGB</option><option value="white">Black and white</option><option value="green">Green</option><option value="amber">Amber</option>
</select></label>
<label class="speed" id="hiresColorsChoice" hidden title="The IIgs's own hi-res colors, or a IIe's brighter ones, whose blue and orange are lighter.">Hi-res colors <select id="hiresColors" aria-label="Hi-res colors">
<option value="iigs">Apple IIgs</option><option value="iie">Apple IIe</option>
</select></label>
<label class="speed" id="tapeSpeedChoice" hidden title="Accelerate or skip supported tape operations.">Tape speed <select id="tapeSpeed" aria-label="Tape speed">
<option value="normal">Normal</option><option value="fast">Fast</option><option value="skip">Skip</option>
</select></label>
<label class="speed" id="diskSpeedChoice" hidden title="Accelerate or skip supported disk operations.">Disk speed <select id="diskSpeed" aria-label="Disk speed">
<option value="normal">Normal</option><option value="fast">Fast</option><option value="skip">Skip</option>
</select></label>
<button id="mediaSpeedHelp" hidden title="Open media speed documentation">Media speed help</button>
<label id="details" title="Show video beam position when paused"><input id="overlay" type="checkbox"> Beam overlay</label>
</span></div>
<div class="hint" id="hint"></div>
<pre id="text"></pre>
<script nonce="${nonce}">
const api=acquireVsCodeApi();
window.addEventListener('error',event=>api.postMessage({error:event.message}));
const screen=document.getElementById('screen');
let lastFrame;
const isMac=name=>name==='mac128k'||name==='mac512k'||name==='macplus'||name==='macse';
// The IIe's 560 dots span its 280-dot-wide picture, and a Videoterm's 720 fill a 4:3 screen; the Model I's 384x192 and the Color Computer's picture, with its
// border, fill a 4:3 screen. The PET's 320x200 dots are square, and the Atari's 376 dots by 240
// lines fill 4:3, as the VIC-20's 200 dots by 248 lines (224 by 296 on PAL) do. The 64's 384 dots by its frame's lines
// (235 on the 6567R8, 234 on the 6567R56A, 272 on PAL), its picture and borders, are shown square, as PAL's nearly
// are; NTSC's are narrower on a TV. The Atari ST's frame, 832 by 552 dots in color with its border and 640 by 400 in
// monochrome, is as wide and tall as it is drawn. The Lisa's 720x364 dots are two-thirds as wide as tall, 1440/1092; the Macintosh's 512x342 are square.
const aspect={'jupiterace':'320/288','apple2gs':'4/3','lisa':'1440/1092','mac128k':'512/342','mac512k':'512/342','macplus':'512/342','macse':'512/342','alto':'606/808','vic20':'4/3','apple2':'280/192','apple3':'280/192','trs80-model1':'4/3','trs80-model3':'4/3','trs80-model2':'4/3','kaypro2':'4/3','trs80-model100':'240/64','apple1':'280/192','coco':'4/3','dragon':'4/3','altair':'4/3','imsai':'4/3','sol':'4/3','osi400':'4/3','pet':'320/200','bbc':'704/576','atari800':'4/3','colecovision':'4/3','adam':'4/3','ti99-4a':'4/3','msx':'4/3','spectrum':'352/296','cpc':'768/544','ibmpc':'4/3','pcjr':'4/3','tandy1000':'4/3'};
// The picture is kept between frames: a running frame whose picture has not changed carries no pixels. The pixels
// decode straight into the kept ImageData, and the canvas is resized only when the picture's size changes.
let image;
let imageBytes;
let paintedOverlay=false;
// Speed: the setting the debug host keeps to, and while running what it measures, such as 1.00× · 1.02 MHz.
const speedSelect=document.getElementById('speed');
speedSelect.addEventListener('change',()=>{
    api.postMessage({command:'speed',speed:speedSelect.value==='max'?'max':Number(speedSelect.value)});
    screen.focus();
});
function speedText(frame){
    const speed=frame.speed;
    if(!speed||typeof speed.actual!=='number')return [];
    // Accelerated is the Model I's, Apple-1's, Color Computer's, Dragon's, PET's, VIC-20's or Atari's fast cassette or the IIe's
    // fast disk, running flat out while the media moves.
    const tapes=['trs80-model1','trs80-model3','apple1','coco','dragon','pet','vic20','bbc','atari800','sol'];
    const fast=speed.accelerated===true?[frame.mediaSpeed?(frame.mediaSpeed.tape!==null&&frame.mediaSpeed.disk!==null?'Fast media':frame.mediaSpeed.tape!==null?'Fast tape':'Fast disk'):tapes.includes(frame.machine)?'Fast tape':'Fast disk']:[];
    return [...(speed.setting==='max'?['Max']:[]),...fast,speed.actual.toFixed(2)+'×',(speed.hertz/1e6).toFixed(2)+' MHz'];
}
const mediaSpeedKinds=['tape','disk'];
for(const kind of mediaSpeedKinds){
    const select=document.getElementById(kind+'Speed');
    select.addEventListener('change',()=>{api.postMessage({command:'mediaSpeed',kind,mode:select.value});screen.focus();});
}
const mediaSpeedHelp=document.getElementById('mediaSpeedHelp');
mediaSpeedHelp.addEventListener('click',()=>api.postMessage({command:'mediaSpeedHelp'}));
function mediaSpeedText(frame){
    const media=frame.mediaSpeed;
    if(!media)return [];
    const boot=media.boot;
    const parts=mediaSpeedKinds.filter(kind=>media[kind+'Fallback']).map(kind=>(kind==='tape'?'Tape':'Disk')+': Fast (Skip not supported)');
    if(!frame.running&&boot?.requested==='skip'){
        const label=boot.kind==='tape'?'Tape':'Disk';
        const result=boot.effective==='skip'?'Skip':'Fast (Skip not supported)';
        const text=label+': '+result;
        if(!parts.includes(text))parts.push(text);
    }
    return parts;
}
// A machine with more than one display, as the 128 with its 40-column and 80-column screens, shows one at a time, as
// its monitor's switch picks: the panel's choice, else the one the frame says it starts on. Each display's newest
// pixels are kept, since a running frame leaves out a picture that has not changed, so switching shows the other
// display's picture at once. The choice lasts while the machine and the display it starts on stay the same.
let chosenDisplay;
let chosenFor;
let drawnDisplay='main';
const displayPixels={};
function shownDisplay(frame){
    const startsOn=frame.machine+' '+frame.startDisplay;
    if(chosenFor!==startsOn){chosenDisplay=undefined;chosenFor=startsOn;}
    const entries=Array.isArray(frame.displays)?frame.displays:[];
    if(typeof frame.video?.pixels==='string')displayPixels.main=frame.video.pixels;
    for(const entry of entries.slice(1))if(typeof entry?.video?.pixels==='string')displayPixels[entry.id]=entry.video.pixels;
    const wanted=chosenDisplay??frame.startDisplay??'main';
    const entry=wanted==='main'?undefined:entries.slice(1).find(candidate=>candidate?.id===wanted);
    const button=document.getElementById('shownDisplay');
    button.hidden=entries.length<2;
    if(entries.length>1)button.textContent='Display: '+(entry?.name??entries[0].name);
    const id=entry?.id??'main';
    let video=entry?entry.video:frame.video;
    if(id!==drawnDisplay&&typeof video?.pixels!=='string'&&typeof displayPixels[id]==='string')video={...video,pixels:displayPixels[id]};
    drawnDisplay=id;
    return {video,rows:entry?.rows??frame.rows,other:entry!==undefined};
}
document.getElementById('shownDisplay').addEventListener('click',()=>{
    const entries=Array.isArray(lastFrame?.displays)?lastFrame.displays:[];
    if(entries.length<2)return;
    const index=entries.findIndex(entry=>entry?.id===drawnDisplay);
    chosenDisplay=entries[(index+1)%entries.length].id;
    draw(lastFrame);
    layout();
    screen.focus();
});
function draw(frame){
    const shown=shownDisplay(frame);
    const video=shown.video;
    if(frame.speed&&document.activeElement!==speedSelect)speedSelect.value=String(frame.speed.setting);
    let hasMediaSpeed=false;
    for(const kind of mediaSpeedKinds){
        const select=document.getElementById(kind+'Speed');
        const value=frame.mediaSpeed?.[kind];
        const supported=typeof value==='string';
        document.getElementById(kind+'SpeedChoice').hidden=!supported;
        if(!supported)continue;
        hasMediaSpeed=true;
        if(document.activeElement!==select)select.value=value;
    }
    mediaSpeedHelp.hidden=!hasMediaSpeed;
    if(!video||video.pixelFormat!=='rgba'||!(video.width>0)||!(video.height>0)){
        api.postMessage({error:'The display needs an updated debug host and an RGBA frame.'});return;
    }
    const iie=frame.machine==='apple2';
    const running=frame.running===true;
    // The 128's VDC picture, 640 dots by 200 lines, fills a 4:3 monitor.
    document.getElementById('display').style.aspectRatio=shown.other?'4/3'
        :frame.machine==='zx81'?'320/'+(frame.video?.height??288)
        :frame.machine==='c64'||frame.machine==='c128'?'384/'+c64Lines(frame)
        :frame.machine==='atarist'||frame.paper===true?video.width+'/'+video.height
        :frame.machine==='apple2'&&video.width===720?'4/3'
        :aspect[frame.machine]??aspect['apple2'];
    document.getElementById('text').textContent=shown.rows.join('\\n');
    const ctx=screen.getContext('2d');
    const sized=image!==undefined&&image.width===video.width&&image.height===video.height;
    if(typeof video.pixels==='string'){
        if(!sized){
            screen.width=video.width;screen.height=video.height;
            image=ctx.createImageData(video.width,video.height);
            imageBytes=new Uint8Array(image.data.buffer,image.data.byteOffset,image.data.byteLength);
        }
        const {written}=imageBytes.setFromBase64(video.pixels);
        if(written!==imageBytes.length){api.postMessage({error:'Incorrect RGBA frame size from the debug host.'});return;}
    }else if(!sized){
        return;
    }
    // The beam is the Apple's, not a Videoterm's.
    const beamOverlay=iie&&video.width!==720&&!running&&document.getElementById('overlay').checked;
    if(typeof video.pixels==='string'||paintedOverlay||beamOverlay)ctx.putImageData(image,0,0);
    paintedOverlay=false;
    // While running, positions change every frame; they matter once stopped.
    document.getElementById('details').hidden=!iie;
    if(frame.machine==='apple3'){
        const drives=frame.disk?frame.disk.drives.filter(drive=>drive.mounted||drive.motor).map(drive=>'.D'+drive.drive
            +' track '+drive.track.toFixed(0)+(drive.motor?' · motor on':'')):[];
        document.getElementById('status').textContent=[running?'Running':frame.cycles+' cycles'].concat(running?speedText(frame):[],mediaSpeedText(frame)).join(' · ');
        document.getElementById('disk').textContent=drives.join(' | ');
        return;
    }
    if(!iie){
        const media=frame.media;
        // The Apple-1 has a cassette and no disks; the VIC-20's and the 64's one Datasette has keys, as the PET's have.
        const cassette=media?.cassette;
        const state=cassette?.recording?'recording':cassette?.mode===undefined||cassette.mode==='playing'?'playing':'stopped';
        const tape=cassette?.path?['Tape '+state+(cassette.motor?' · motor on':'')]:[];
        // The PET's two Datasettes, each with its keys: stopped, playing or recording.
        for(const port of [1,2]){
            const deck=media?.['cassette'+port];
            if(!deck?.path)continue;
            tape.push('Tape '+port+' '+(deck.recording?'recording':deck.mode==='playing'?'playing':'stopped')+(deck.motor?' · motor on':''));
        }
        // The Atari's drives are D1: to D4:, numbered from 0 like the others'.
        const drive=disk=>frame.machine==='atari800'?'D'+(disk.drive+1)+':':'D'+disk.drive;
        // The TRS-80s name a drive and its cylinder; the PET's 4040 and 2040 name a unit's drive, as disk8-0, and a track,
        // and the drives on the VIC-20's, the 64's and the 128's serial bus their device, as disk8.
        const diskLabel=disk=>typeof disk.device==='string'
            ?disk.device.replace(/^disk(\\d+)-(\\d)$/,'Unit $1 drive $2').replace(/^disk(\\d+)$/,'Device $1')+' track '+(Number.isInteger(disk.track)?disk.track:disk.track.toFixed(1))+(disk.motor?' · motor on':'')
            :drive(disk)+' cylinder '+disk.cylinder+(disk.selected?' · selected':'');
        const disks=media?.disks?media.disks.filter(disk=>disk.mounted).map(diskLabel):[];
        document.getElementById('status').textContent=[running?'Running':frame.cycles+' cycles'].concat(running?speedText(frame):[],mediaSpeedText(frame),tape).join(' · ');
        document.getElementById('disk').textContent=disks.join(' | ');
        return;
    }
    const beam=video.beam;
    if(running){
        const motors=frame.disk?frame.disk.drives.filter(drive=>drive.motor).map(drive=>(drive.name??'D'+drive.drive)+' track '+drive.track.toFixed(0)):[];
        document.getElementById('status').textContent=['Running'].concat(speedText(frame),mediaSpeedText(frame),motors).join(' · ');
        document.getElementById('disk').textContent='';
        return;
    }
    if(beamOverlay){drawBeam(ctx,beam);paintedOverlay=true;}
    document.getElementById('status').textContent=frame.cycles+' cycles · line '+beam.scanline+' · column '+beam.column
        +' · frame cycle '+beam.cycleInFrame+(beam.verticalBlank?' · VBL':beam.horizontalBlank?' · HBL':'')
        +mediaSpeedText(frame).map(text=>' · '+text).join('');
    if(frame.disk){
        document.getElementById('disk').textContent=frame.disk.drives.map(drive=>(drive.name??'D'+drive.drive)
            +': track '+drive.track.toFixed(2)+(drive.bitCount===undefined?'':' · bit '+drive.bitPosition+'/'+drive.bitCount)
            +' · motor '+(drive.motor?'on':'off')+(drive.writeProtected?' · locked':' · unlocked')
            +(drive.dirty?' · changed':'')).join(' | ');
    }
}
// A red cross where the beam is drawing. In blanking the beam is off the picture, so a dimmer marker points in
// from the edge it waits beside: the left of its line in horizontal blanking (columns 0-24 come before the line's
// picture), the bottom in vertical blanking (lines 192-261 come after the picture's last).
function drawBeam(ctx,beam){
    const x=(beam.column-25)*14+7;
    ctx.beginPath();
    if(!beam.horizontalBlank&&!beam.verticalBlank){
        ctx.strokeStyle='#ff4040';
        ctx.moveTo(x-7,beam.scanline);ctx.lineTo(x+7,beam.scanline);
        ctx.moveTo(x,beam.scanline-3);ctx.lineTo(x,beam.scanline+3);
    }else if(!beam.verticalBlank){
        ctx.strokeStyle='rgba(255,64,64,0.6)';
        // Kept whole inside the picture, as at line 0 where the power-on stop is.
        const y=beam.scanline+0.5;
        ctx.moveTo(0.5,Math.max(0,y-3));ctx.lineTo(0.5,Math.min(screen.height,y+3));
        ctx.moveTo(0.5,y);ctx.lineTo(8,y);
    }else{
        const bottom=screen.height-0.5;
        const at=beam.horizontalBlank?0.5:x;
        ctx.strokeStyle='rgba(255,64,64,0.6)';
        ctx.moveTo(at-3,bottom);ctx.lineTo(at+3,bottom);
        ctx.moveTo(at,bottom);ctx.lineTo(at,bottom-8);
    }
    ctx.stroke();
}
window.addEventListener('message',event=>{
    if(event.data&&event.data.audio){play(event.data.audio);return;}
    // The screen moved to another session, which let go of the keys held on the one it left. A key sent
    // down as it moved went to the new one, so each still held is let go too: the extension passes on only those the
    // new session has down.
    if(event.data&&event.data.matrixReleased){letGoHeld();return;}
    if(event.data&&typeof event.data.basic==='boolean'){document.getElementById('basic').hidden=!event.data.basic;return;}
    if(event.data&&event.data.ended){showOff(event.data.ended);return;}
    if(event.data&&event.data.panelLayout){showPanel(event.data);return;}
    // A new session's first frame: the keys held and latched come up. A key sent down after the session started, before
    // this frame came, went down on it, so each is let go: the extension passes on only those it has down.
    if(!off.hidden)letGoHeld();
    off.hidden=true;
    // A VIC-20 that changes standard changes its frame's size too, and a 64 whose VIC-II changes its frame's lines.
    const changed=lastFrame?.machine!==event.data?.machine||lastFrame?.model!==event.data?.model||lastFrame?.standard!==event.data?.standard
        ||typeof lastFrame?.sound!==typeof event.data?.sound||lastFrame?.musicKeyboard!==event.data?.musicKeyboard
        ||(event.data?.machine==='spectrum'&&lastFrame?.joysticks!==event.data.joysticks)
        ||((event.data?.machine==='c64'||event.data?.machine==='c128')&&c64Lines(lastFrame)!==c64Lines(event.data))
        ||(event.data?.machine==='imsai'&&lastFrame?.video?.width!==event.data.video?.width);
    // A program that sets a VGA's mode changes the frame's size, and nothing about the keys, as an Altair's Teletype does.
    const resized=(event.data?.machine==='ibmpc'||event.data?.machine==='tandy1000'||event.data?.machine==='altair')
        &&(lastFrame?.video?.width!==event.data.video?.width||lastFrame?.video?.height!==event.data.video?.height);
    lastFrame=event.data;draw(lastFrame);
    // A frame without it, as the Apple III's or the Color Computer's, is a machine with no Mockingboard.
    mockingboard=lastFrame?.mockingboard===true;
    if(typeof lastFrame?.sound==='string')showSound(lastFrame.sound);
    syncScreen(lastFrame);
    syncHiresColors(lastFrame);
    showMouse();
    if(changed)showKeys();
    else if(resized)layout();
    drawPanel(lastFrame);
});
// The monitor: the panel's choice, kept with its state, wins over the launch's, and is sent again to each new session
// whose machine has that monitor. The menu offers the machine's own monitors, so no color on a monochrome machine.
const screenSelect=document.getElementById('screenType');
const screenNames={color:'Color',composite:'Color composite',tv:'Color TV',rgb:'Color RGB',white:'Black and white',green:'Green',amber:'Amber'};
// An Apple IIgs's color monitor is its RGB one. Retrocore Desktop gives the same names (DebugScreens.DisplayName), which a test checks.
const screenName=(machine,name)=>machine==='apple2gs'&&name==='color'?screenNames.rgb:screenNames[name];
// How the machine's picture looks on a monitor, as Retrocore Desktop says it (DebugScreens.Describe), which a test checks.
function screenDetail(machine,name,screens){
    const apple2=machine==='apple2',color=screens.includes('color'),composite=screens.includes('composite');
    switch(name){
        case 'color':return apple2?'Each hi-res dot in its own color. Sharp, but filled areas look striped.'
            :machine==='apple3'?'As Color composite, but filled hi-res areas in Apple II emulation look striped.'
            :machine==='apple2gs'||machine==='ibmpc'||machine==='pcjr'||machine==='tandy1000'?'An RGB monitor: each pixel in its own color, with sharp edges.'
            :machine==='coco'&&composite?'Sharp, with fine patterns colored a pair of dots at a time.'
            :'Each pixel in its own color, with sharp edges.';
        case 'composite':return machine==='apple2gs'?'Color RGB, with the fine stripes of Super Hi-Res blended into solid colors. Text stays sharp.'
            :machine==='apple3'?'Filled hi-res areas in Apple II emulation are solid colors, and text stays sharp.'
            :machine==='c64'?'Two colors on alternate lines blend into one, as on any PAL set, and text stays sharp.'
            :apple2?'Filled areas are solid colors, and text stays sharp.'
            :'Fine patterns become solid colors, as many games expect, and text stays sharp.';
        case 'tv':return composite&&machine!=='apple2gs'?'A television of the time: softer, with colored fringes.'
            :machine==='c128'?'A television of the time, for the 40 columns: softer, with colors that run into their neighbors.'
            :'A television of the time: softer, with colors that run into their neighbors.';
        case 'rgb':return 'An RGB monitor: solid colors, exact edges and no fringes.';
    }
    if(apple2)return 'A monochrome monitor. Every dot is sharp, which is best for 80 columns and double hi-res text.';
    if(name==='white')return color?'A black and white monitor: colors become shades of gray.':'A black and white screen.';
    if(name==='green')return color?'A green monitor: colors become shades of green.':'A green screen.';
    return color?'An amber monitor: colors become shades of amber.':'An amber screen.';
}
let offeredScreens='';
let offeredTo='';
function showScreenDetail(){
    document.getElementById('screenChoice').title='The monitor that shows the picture.\\n\\n'+screenDetail(offeredTo,screenSelect.value,offeredScreens.split(','));
}
const chosenScreen=()=>api.getState?.()?.screen;
if(typeof chosenScreen()==='string')screenSelect.value=chosenScreen();
let sentScreen;
screenSelect.addEventListener('change',()=>{
    api.setState?.({...(api.getState?.()??{}),screen:screenSelect.value});
    sentScreen=screenSelect.value;
    showScreenDetail();
    api.postMessage({command:'screen',screen:screenSelect.value});
    screen.focus();
});
function syncScreen(frame){
    const choice=document.getElementById('screenChoice');
    const screens=(Array.isArray(frame?.screens)?frame.screens:[frame?.screen]).filter(name=>name in screenNames);
    // A machine shown on its own panel, as the Model 100 and the STacy are, has nothing to choose.
    choice.hidden=typeof frame?.screen!=='string'||screens.length<2;
    if(choice.hidden)return;
    const machine=String(frame.machine??'apple2');
    if(screens.join()!==offeredScreens||machine!==offeredTo){
        offeredScreens=screens.join();
        offeredTo=machine;
        screenSelect.replaceChildren(...screens.map(name=>{
            const option=new Option(screenName(machine,name),name);
            option.title=screenDetail(machine,name,screens);
            return option;
        }));
        screenSelect.value=frame.screen;
    }
    const wanted=chosenScreen();
    if(typeof wanted==='string'&&wanted!==frame.screen&&screens.includes(wanted)){
        if(sentScreen!==wanted){sentScreen=wanted;api.postMessage({command:'screen',screen:wanted});}
        return;
    }
    sentScreen=undefined;
    if(document.activeElement!==screenSelect)screenSelect.value=frame.screen;
    showScreenDetail();
}
// Whose colors an Apple IIgs's hi-res has, kept and sent as the monitor is.
const hiresColorsSelect=document.getElementById('hiresColors');
const chosenHiresColors=()=>api.getState?.()?.hiresColors;
let sentHiresColors;
hiresColorsSelect.addEventListener('change',()=>{
    sentHiresColors=hiresColorsSelect.value;
    api.setState?.({...(api.getState?.()??{}),hiresColors:sentHiresColors});
    api.postMessage({command:'hiresColors',hiresColors:sentHiresColors});
    screen.focus();
});
function syncHiresColors(frame){
    const shown=frame?.hiresColors;
    document.getElementById('hiresColorsChoice').hidden=typeof shown!=='string';
    if(typeof shown!=='string')return;
    const wanted=chosenHiresColors();
    if(typeof wanted==='string'&&wanted!==shown){
        if(sentHiresColors!==wanted){sentHiresColors=wanted;api.postMessage({command:'hiresColors',hiresColors:wanted});}
        return;
    }
    sentHiresColors=undefined;
    if(document.activeElement!==hiresColorsSelect)hiresColorsSelect.value=shown;
}
// Sound plays through Web Audio, which only starts after a click or key in the panel. Chunks are queued back to
// back a little ahead of the clock; one that would queue too far ahead, as when running faster than real time, is
// dropped rather than letting the delay grow.
const soundModes=['off','speaker','mockingboard'];
// Whether the Mockingboard is in slot 4: without it, the Sound button offers only off and the speaker.
let mockingboard=false;
const availableSounds=()=>mockingboard?soundModes:soundModes.filter(mode=>mode!=='mockingboard');
const soundLabels={off:'Sound: off',speaker:'Sound: speaker',mockingboard:'Sound: speaker + Mockingboard'};
let soundMode='speaker';
let audio;
let gain;
let audioTime=0;
// The volume, 0 to 1, kept with the panel's state so it survives the panel being hidden and shown.
const saved=api.getState?.();
let volume=typeof saved?.volume==='number'?saved.volume:0.5;
const volumeInput=document.getElementById('volume');
volumeInput.value=String(Math.round(volume*100));
volumeInput.addEventListener('input',()=>{
    volume=Number(volumeInput.value)/100;
    if(gain)gain.gain.value=volume;
    api.setState?.({...(api.getState?.()??{}),volume});
});
function showSound(mode){
    soundMode=mode;
    const button=document.getElementById('sound');
    button.textContent=soundLabels[mode]+(mode!=='off'&&audio?.state!=='running'?' (click the screen to hear it)':'');
}
function startAudio(){
    const Context=window.AudioContext;
    if(!Context)return;
    if(!audio){
        // A context made during a click or key starts out running; one made earlier starts suspended and runs
        // once a click or key resumes it. Either way the Sound button's hint follows its state.
        audio=new Context();
        audio.onstatechange=()=>showSound(soundMode);
        gain=audio.createGain();gain.gain.value=volume;gain.connect(audio.destination);
    }
    if(audio.state==='suspended')audio.resume().catch(()=>{});
    showSound(soundMode);
}
function play(chunk){
    if(!window.AudioContext)return;
    if(!audio)startAudio();
    if(!audio||audio.state!=='running')return;
    const bytes=atob(chunk.samples);
    const frames=Math.floor(bytes.length/(2*chunk.channels));
    if(frames===0)return;
    const buffer=audio.createBuffer(chunk.channels,frames,chunk.rate);
    for(let channel=0;channel<chunk.channels;channel++){
        const data=buffer.getChannelData(channel);
        for(let i=0;i<frames;i++){
            const at=(i*chunk.channels+channel)*2;
            const value=bytes.charCodeAt(at)|(bytes.charCodeAt(at+1)<<8);
            data[i]=(value>=32768?value-65536:value)/32768;
        }
    }
    const now=audio.currentTime;
    if(audioTime<now+0.02)audioTime=now+0.06;
    if(audioTime>now+0.3)return;
    const source=audio.createBufferSource();
    source.buffer=buffer;source.connect(gain??audio.destination);source.start(audioTime);
    audioTime+=buffer.duration;
}
document.getElementById('sound').addEventListener('click',()=>{
    startAudio();
    const modes=availableSounds();
    const mode=modes[(modes.indexOf(soundMode)+1)%modes.length];
    showSound(mode);
    api.postMessage({command:'sound',mode});
});
screen.addEventListener('pointerdown',()=>{if(soundMode!=='off')startAudio();});
// The wheel looks back along a Teletype's paper, three lines a notch.
screen.addEventListener('wheel',event=>{
    if(lastFrame?.paper!==true||event.deltaY===0)return;
    event.preventDefault();
    api.postMessage({lookBack:event.deltaY<0?3:-3});
},{passive:false});
// Beam overlay is off until ticked, and kept with the panel's state like the volume.
const overlay=document.getElementById('overlay');
overlay.checked=saved?.overlay===true;
overlay.addEventListener('change',()=>{
    api.setState?.({...(api.getState?.()??{}),overlay:overlay.checked});
    if(lastFrame)draw(lastFrame);
});
// The 64's frame's lines, as a frame gives them: 235, the 6567R8's, for a frame that gives none.
const c64Lines=frame=>Number.isInteger(frame?.video?.height)&&frame.video.height>0?frame.video.height:235;
// The 64's, the Ataris', the TI's, the MSX's, the Spectrum's, the CPC's or the PCs' joystick on the numeric keypad, by key code, while the Joystick button names a port:
// the keys held now, sent whole to retro/joystick at each change.
let joystickPort=0;
const stickKeys={Numpad8:['up'],Numpad2:['down'],Numpad4:['left'],Numpad6:['right'],Numpad7:['up','left'],Numpad9:['up','right'],
    Numpad1:['down','left'],Numpad3:['down','right'],Numpad0:['fire'],Numpad5:['fire'],NumpadEnter:['fire']};
// The ColecoVision's first controller on the arrows, Space or Z (the left fire button) and X (the right); its
// keypad's digits, * and # are typed.
const colecoKeys={ArrowUp:['up'],ArrowDown:['down'],ArrowLeft:['left'],ArrowRight:['right'],Space:['fire'],KeyZ:['fire'],
    KeyX:['fire2']};
const stickHeld=new Set();
const stickKey=event=>machine()==='c64'||machine()==='atari800'||machine()==='atarist'||machine()==='ti99-4a'||machine()==='msx'||machine()==='spectrum'||machine()==='cpc'||machine()==='ibmpc'||machine()==='pcjr'||machine()==='tandy1000'?joystickPort!==0&&event.code in stickKeys
    :machine()==='colecovision'&&event.code in colecoKeys;
function sendStick(){
    const coleco=machine()==='colecovision';
    const state={port:coleco?1:joystickPort};
    for(const code of stickHeld)for(const name of (coleco?colecoKeys:stickKeys)[code])state[name]=true;
    api.postMessage({joystick:state});
}
// The Model II's keys by their place on the keyboard, held on its matrix while they are down, so that the keyboard's
// own ROM finds them, as REPEAT needs: the letters, digits and punctuation, the keypad, the arrows, ENTER, BACKSPACE,
// TAB, BREAK (Escape), SHIFT, CTRL, CAPS (Caps Lock) and REPEAT (Alt). Other keys type their character.
const model2Keys={Space:'SPACE',Enter:'ENTER',Backspace:'BACKSPACE',Tab:'TAB',Escape:'BREAK',ArrowLeft:'Left',ArrowRight:'Right',
    ArrowUp:'Up',ArrowDown:'Down',Minus:'-',Equal:'=',BracketLeft:'[',BracketRight:']',Semicolon:';',Quote:"'",Comma:',',
    Period:'.',Slash:'/',NumpadDecimal:'Keypad .',NumpadEnter:'Keypad ENTER',ShiftLeft:'SHIFT',ShiftRight:'Right SHIFT',
    ControlLeft:'CTRL',ControlRight:'CTRL',CapsLock:'CAPS',AltLeft:'REPEAT',AltRight:'REPEAT'};
for(let i=0;i<26;i++)model2Keys['Key'+String.fromCharCode(65+i)]=String.fromCharCode(65+i);
for(let i=0;i<10;i++){model2Keys['Digit'+i]=String(i);model2Keys['Numpad'+i]='Keypad '+i;}
// The Apple IIgs's keys by their place on the keyboard, as its Apple Desktop Bus codes, held on its keyboard while they
// are down, so that Open Apple (Left Alt) and Option (Right Alt) work with any key and with the mouse. Caps Lock is a
// switch, which follows the host's.
const iigsKeys={Space:'49',Enter:'36',Backspace:'51',Delete:'51',Tab:'48',Escape:'53',ArrowLeft:'59',ArrowRight:'60',ArrowDown:'61',
    ArrowUp:'62',ShiftLeft:'56',ShiftRight:'56',ControlLeft:'54',ControlRight:'54',AltLeft:'55',AltRight:'58',Minus:'27',Equal:'24',
    BracketLeft:'33',BracketRight:'30',Semicolon:'41',Quote:'39',Backslash:'42',Comma:'43',Period:'47',Slash:'44',Backquote:'50',
    NumpadDecimal:'65',NumpadMultiply:'67',NumpadAdd:'69',NumLock:'71',NumpadDivide:'75',NumpadEnter:'76',NumpadSubtract:'78',
    NumpadEqual:'81'};
[0,11,8,2,14,3,5,4,34,38,40,37,46,45,31,35,12,15,1,17,32,9,13,7,16,6].forEach((code,i)=>{iigsKeys['Key'+String.fromCharCode(65+i)]=String(code);});
[29,18,19,20,21,23,22,26,28,25].forEach((code,i)=>{iigsKeys['Digit'+i]=String(code);});
[82,83,84,85,86,87,88,89,91,92].forEach((code,i)=>{iigsKeys['Numpad'+i]=String(code);});
const iigsCapsLock='57';
// The Macintosh's keys, by the same codes: Command is Ctrl, whose shortcuts are the host's own, Option either Alt, and the
// SE's Control Right Ctrl. Only the Plus and the SE have the arrow keys and the keypad, and only the SE Escape; a key that
// a model doesn't have types its character, if it has one.
const macSEKeys={...iigsKeys,ControlLeft:'55',AltLeft:'58'};
const macPlusKeys={...macSEKeys,ControlRight:'55'};
delete macPlusKeys.Escape;
const macKeys=Object.fromEntries(Object.entries(macPlusKeys).filter(([,code])=>Number(code)<59));
let iigsCaps=false;
// The Atari ST's keys by their place on a United States keyboard, as the scan codes its own sends. Either Alt is
// Alternate, Page Up Help and Page Down Undo, and Caps Lock a key like the others, which TOS turns over; F1-F10 are the
// buttons, as VS Code keeps them.
const stKeys={Escape:'1',Minus:'12',Equal:'13',Backspace:'14',Tab:'15',BracketLeft:'26',BracketRight:'27',Enter:'28',ControlLeft:'29',
    ControlRight:'29',Semicolon:'39',Quote:'40',Backquote:'41',ShiftLeft:'42',Backslash:'43',Comma:'51',Period:'52',Slash:'53',
    ShiftRight:'54',AltLeft:'56',AltRight:'56',Space:'57',CapsLock:'58',Home:'71',ArrowUp:'72',NumpadSubtract:'74',ArrowLeft:'75',
    ArrowRight:'77',NumpadAdd:'78',ArrowDown:'80',Insert:'82',Delete:'83',IntlBackslash:'96',PageDown:'97',PageUp:'98',
    NumpadParenLeft:'99',NumpadParenRight:'100',NumpadDivide:'101',NumpadMultiply:'102',NumpadDecimal:'113',NumpadEnter:'114'};
['QWERTYUIOP','ASDFGHJKL','ZXCVBNM'].forEach((row,i)=>{[...row].forEach((letter,j)=>{stKeys['Key'+letter]=String([16,30,44][i]+j);});});
[11,2,3,4,5,6,7,8,9,10].forEach((code,i)=>{stKeys['Digit'+i]=String(code);});
[112,109,110,111,106,107,108,103,104,105].forEach((code,i)=>{stKeys['Numpad'+i]=String(code);});
// The Tandy 1000's keys by their names, as the scan codes its keyboard sends. Its backslash and accent are the keypad's 7
// and 2, where NUM LOCK makes them digits; End and the Page keys are the keypad's 1, 9 and 3, Pause BREAK and Scroll Lock
// HOLD. F1-F12 are the buttons, as VS Code keeps them.
const tandyKeys={Escape:'1',Minus:'12',Equal:'13',Backspace:'14',Tab:'15',BracketLeft:'26',BracketRight:'27',Enter:'28',
    ControlLeft:'29',ControlRight:'29',Semicolon:'39',Quote:'40',ArrowUp:'41',ShiftLeft:'42',ArrowLeft:'43',Comma:'51',Period:'52',
    Slash:'53',ShiftRight:'54',PrintScreen:'55',AltLeft:'56',AltRight:'56',Space:'57',CapsLock:'58',NumLock:'69',ScrollLock:'70',
    ArrowDown:'74',ArrowRight:'78',Delete:'83',Pause:'84',Insert:'85',NumpadDecimal:'86',NumpadEnter:'87',Home:'88',
    Backslash:'71',PageUp:'73',End:'79',Backquote:'80',PageDown:'81'};
['QWERTYUIOP','ASDFGHJKL','ZXCVBNM'].forEach((row,i)=>{[...row].forEach((letter,j)=>{tandyKeys['Key'+letter]=String([16,30,44][i]+j);});});
[11,2,3,4,5,6,7,8,9,10].forEach((code,i)=>{tandyKeys['Digit'+i]=String(code);});
[82,79,80,81,75,76,77,71,72,73].forEach((code,i)=>{tandyKeys['Numpad'+i]=String(code);});
// The IBM PC's keys by their names, as the scan codes its keyboard sends, or the PCjr's keys for them. The keys that only the 101-key keyboard of
// a PC XT of 1986 has are 128 more than an older key's code. For the other machines the debug host makes them that one, the keypad's for the cursor
// keys, Home, End, the Page keys, Insert and Delete, where Num Lock makes them digits, and Pause Scroll Lock, which is Break with Ctrl.
const pcKeys={Escape:'1',Minus:'12',Equal:'13',Backspace:'14',Tab:'15',BracketLeft:'26',BracketRight:'27',Enter:'28',
    ControlLeft:'29',ControlRight:'157',Semicolon:'39',Quote:'40',Backquote:'41',ShiftLeft:'42',Backslash:'43',Comma:'51',
    Period:'52',Slash:'53',ShiftRight:'54',PrintScreen:'183',AltLeft:'56',AltRight:'184',Space:'57',CapsLock:'58',NumLock:'69',
    ScrollLock:'70',Pause:'197',Home:'199',ArrowUp:'200',PageUp:'201',ArrowLeft:'203',ArrowRight:'205',End:'207',ArrowDown:'208',
    PageDown:'209',Insert:'210',Delete:'211',NumpadMultiply:'55',NumpadSubtract:'74',NumpadAdd:'78',NumpadDecimal:'83',
    NumpadEnter:'156',NumpadDivide:'181'};
for(const code of Object.keys(tandyKeys))if(/^(Key|Digit|Numpad[0-9])/.test(code))pcKeys[code]=tandyKeys[code];
// The Alto's keyset, five keys under the left hand, by place from the left, on keys that type nothing on the Alto: Home and
// the arrows, which in Maze War turn around, turn left, go forward, turn right and back up. The keyboard's own are typed.
const altoKeys={Home:'0',ArrowLeft:'1',ArrowUp:'2',ArrowRight:'3',ArrowDown:'4'};
// The CX5M's music keyboard, played while its Piano button is on: Z to the slash are the white keys from the C below middle
// C, 24, and Q to the right bracket those from middle C, with the black ones in the rows above them.
const musicKeys={};
['KeyZ','KeyS','KeyX','KeyD','KeyC','KeyV','KeyG','KeyB','KeyH','KeyN','KeyJ','KeyM','Comma','KeyL','Period','Semicolon','Slash']
    .forEach((code,i)=>{musicKeys[code]=String(12+i);});
['KeyQ','Digit2','KeyW','Digit3','KeyE','KeyR','Digit5','KeyT','Digit6','KeyY','Digit7','KeyU','KeyI','Digit9','KeyO','Digit0','KeyP',
    'BracketLeft','Equal','BracketRight'].forEach((code,i)=>{musicKeys[code]=String(24+i);});
// The machines with keys that are held while they are down, rather than typed.
const heldKeys={'trs80-model2':model2Keys,'apple2gs':iigsKeys,'mac128k':macKeys,'mac512k':macKeys,'macplus':macPlusKeys,
    'macse':macSEKeys,'atarist':stKeys,'ibmpc':pcKeys,'pcjr':pcKeys,'tandy1000':tandyKeys,'alto':altoKeys,'msx':musicKeys};
// The machines whose Caps Lock is a switch at that code.
const locksCaps=()=>machine()==='apple2gs'||isMac(machine());
// The names of the keys held down now, by key code, and of those the buttons latch.
const held=new Map();
const latched=new Set();
const piano=document.getElementById('msx-piano');
const playsMusic=()=>piano.getAttribute('aria-pressed')==='true';
// With Ctrl or Alt an MSX's key is the computer's, but not the repeats of a note that was down before them.
const heldKey=event=>machine() in heldKeys&&event.code in heldKeys[machine()]&&((machine()==='msx'&&held.has(event.code))
    ||((machine()!=='msx'||(playsMusic()&&!event.ctrlKey&&!event.altKey))&&ctrl.getAttribute('aria-pressed')!=='true'));
function hold(name,pressed){api.postMessage({matrix:{key:name,pressed}});}
const isHeld=name=>latched.has(name)||[...held.values()].includes(name);
function pressHeld(code){
    const name=heldKeys[machine()][code];
    const down=isHeld(name);
    held.set(code,name);
    if(!down)hold(name,true);
}
// Lets go of a key unless another key held, or a latched button, still holds it.
function releaseHeld(code){
    const name=held.get(code);
    held.delete(code);
    if(!isHeld(name))hold(name,false);
}
function releaseAllHeld(){for(const code of [...held.keys()])releaseHeld(code);}
// The Apple IIgs's or the Macintosh's Caps Lock is down while the host's is on, which every key says.
function followCapsLock(event){
    if(!locksCaps())return;
    const on=event.getModifierState('CapsLock');
    if(on!==iigsCaps){iigsCaps=on;hold(iigsCapsLock,on);}
}
// Forgets the keys held and unlatches the buttons, sending nothing.
function forgetHeld(){
    held.clear();latched.clear();iigsCaps=false;
    for(const button of document.querySelectorAll('[data-latch]'))button.setAttribute('aria-pressed','false');
}
// Lets go of every key held and every latched button, sending each release: the extension passes on only those the
// session shown has down, so a key that went down on it as the screen moved or a session started does not stay down. A
// key still physically down comes back with the host's next auto-repeat.
function letGoHeld(){
    for(const name of new Set([...held.values(),...latched,...(iigsCaps?[iigsCapsLock]:[])]))hold(name,false);
    forgetHeld();
}
piano.addEventListener('click',()=>{releaseAllHeld();piano.setAttribute('aria-pressed',String(!playsMusic()));screen.focus();});
// Each machine's codes for its special keys: the Model I and Color Computer have arrows, CLEAR (Home) and BREAK
// (Escape).
const keys={
    'apple2':{Enter:13,Backspace:8,ArrowLeft:8,ArrowRight:21,ArrowUp:11,ArrowDown:10,Escape:27,Tab:9,Delete:127},
    'apple3':{Enter:13,Backspace:8,ArrowLeft:8,ArrowRight:21,ArrowUp:11,ArrowDown:10,Escape:27,Tab:9,Delete:127},
    'trs80-model1':{Enter:13,Backspace:8,ArrowLeft:8,ArrowRight:9,ArrowUp:11,ArrowDown:10,Home:31,Escape:1},
    'trs80-model3':{Enter:13,Backspace:8,ArrowLeft:8,ArrowRight:9,ArrowUp:11,ArrowDown:10,Home:31,Escape:1},
    // The Model II's keyboard sends ASCII, with its arrows as $1C-$1F and BREAK as $03.
    'trs80-model2':{Enter:13,Backspace:8,Tab:9,ArrowLeft:28,ArrowRight:29,ArrowUp:30,ArrowDown:31,Escape:3},
    // The Model 100's keys are ASCII, with its arrows as the codes its ROM gives them, $1C-$1F (right, left, up,
    // down), and PAUSE/BREAK as 139 (with SHIFT, BREAK, 140); its function keys are the buttons, as F1-F11 stay
    // with VS Code.
    'trs80-model100':{Enter:13,Backspace:8,Tab:9,Escape:27,ArrowRight:28,ArrowLeft:29,ArrowUp:30,ArrowDown:31,Pause:139},
    // The Kaypro II's keyboard sends ASCII, with its arrows as $F1-$F4; it has no BREAK.
    'kaypro2':{Enter:13,Backspace:8,Tab:9,Escape:27,Delete:127,ArrowUp:0xF1,ArrowDown:0xF2,ArrowLeft:0xF3,ArrowRight:0xF4},
    // The Lisa's keyboard has Return, Backspace and Tab, and no Escape or arrow keys.
    'lisa':{Enter:13,Backspace:8,Tab:9},
    // The Macintosh's has the same ones, the Plus's the arrow keys too, and the SE's also Escape; its Command is Ctrl,
    // below.
    'mac128k':{Enter:13,Backspace:8,Tab:9},
    'mac512k':{Enter:13,Backspace:8,Tab:9},
    'macplus':{Enter:13,Backspace:8,Tab:9,ArrowLeft:28,ArrowRight:29,ArrowUp:30,ArrowDown:31},
    'macse':{Enter:13,Backspace:8,Tab:9,Escape:27,ArrowLeft:28,ArrowRight:29,ArrowUp:30,ArrowDown:31},
    // The Atari ST's are typed only when a key comes without its place.
    'atarist':{Enter:13,Backspace:8,Tab:9,Escape:27,Delete:127},
    'ibmpc':{Enter:13,Backspace:8,Tab:9,Escape:27,Delete:127},
    'pcjr':{Enter:13,Backspace:8,Tab:9,Escape:27,Delete:127},
    'tandy1000':{Enter:13,Backspace:8,Tab:9,Escape:27,Delete:127},
    // The Alto types ASCII: Return, BS, TAB, ESC and DEL are keys of its own.
    'alto':{Enter:13,Backspace:8,Tab:9,Escape:27,Delete:127},
    // The Adam's keys that type no character are 128 plus their place in its matrix, as MAME maps a PC's keys to
    // them: Insert MOVE/COPY, Home STORE/GET, Page Up CLEAR, Delete INSERT, End PRINT, Page Down DELETE and Caps Lock
    // LOCK; its smart keys, WILD CARD, UNDO and HOME are the buttons, as F1-F11 stay with VS Code.
    'adam':{Enter:13,Backspace:8,Tab:9,Escape:27,ArrowUp:192,ArrowRight:193,ArrowDown:194,ArrowLeft:195,Insert:189,Home:190,
        PageUp:191,Delete:197,End:198,PageDown:199,CapsLock:216},
    // The TI-99/4A's FCTN keys are 128 plus the BASIC keyboard's codes: Tab AID, the Editor's tab, Esc CLEAR, Delete
    // DEL, Insert INS, Backspace the left arrow and Home BEGIN.
    'ti99-4a':{Enter:13,Tab:129,Escape:130,Delete:131,Insert:132,Backspace:136,ArrowLeft:136,ArrowRight:137,ArrowDown:138,
        ArrowUp:139,Home:142},
    // The MSX's are its BIOS's codes, SELECT's 24 among them, 139 for STOP, and the Panasonics' 143 Execute and 144 Cancel.
    'msx':{PageDown:143,PageUp:144,Enter:13,Tab:9,Escape:27,Backspace:8,Delete:127,Insert:18,Home:11,End:24,Pause:139,ArrowRight:28,ArrowLeft:29,ArrowUp:30,
        ArrowDown:31},
    // The Spectrum's are its typing's, whose keys without a character start at 128: Tab EXTEND MODE, Insert GRAPHICS
    // and End CAPS LOCK; Esc is BREAK, Home EDIT, and £ the ROM's code for it.
    'spectrum':{'£':96,Enter:13,Backspace:8,Delete:8,Escape:3,Home:27,Tab:139,Insert:136,End:129,ArrowRight:28,ArrowLeft:29,ArrowUp:30,
        ArrowDown:31},
    // The ZX81's are its typing's: Insert GRAPHICS, HOME on a ZX80, and Tab FUNCTION, which that doesn't have.
    'zx81':{'£':96,Enter:13,Backspace:8,Delete:8,Escape:3,Home:27,Tab:129,Insert:128,ArrowRight:28,ArrowLeft:29,ArrowUp:30,
        ArrowDown:31},
    // The Jupiter Ace's are its typing's: Home DELETE LINE, End CAPS LOCK, Tab INVERSE VIDEO and Insert GRAPHICS.
    'jupiterace':{'£':96,Enter:13,Backspace:8,Delete:8,Escape:3,Home:128,End:129,Tab:130,Insert:131,ArrowRight:28,ArrowLeft:29,
        ArrowUp:30,ArrowDown:31},
    // The CPC's are its typing's, whose keys without a character start at 128, the function keys: Insert COPY, Home the
    // small ENTER and End CAPS LOCK; £ is its Latin-1 code.
    'cpc':{'£':163,Enter:13,Tab:9,Escape:27,Backspace:8,Delete:127,Insert:138,Home:139,End:140,ArrowRight:28,ArrowLeft:29,ArrowUp:30,
        ArrowDown:31},
    // The Apple-1's back arrow is the underscore, which the Monitor takes as a backspace.
    'apple1':{Enter:13,Backspace:95,ArrowLeft:95,Escape:27},
    'coco':{Enter:13,Backspace:8,ArrowLeft:8,ArrowRight:9,ArrowUp:11,ArrowDown:10,Home:31,Escape:1},
    'dragon':{Enter:13,Backspace:8,ArrowLeft:8,ArrowRight:9,ArrowUp:11,ArrowDown:10,Home:31,Escape:1},
    // The BBC Micro's DELETE is 127, and its cursor keys and COPY are the MOS's codes &88-&8B and &87.
    // SHIFT LOCK is the keyboard's &8C, and £ its own key, SHIFT with _, whose code &60 the BBC shows as £.
    'bbc':{Enter:13,Backspace:127,Delete:127,Tab:9,Escape:27,End:135,ArrowLeft:136,ArrowRight:137,ArrowDown:138,ArrowUp:139,ScrollLock:140,'£':96},
    // The Atari types ATASCII: BACK S is $7E, TAB $7F, CLEAR $7D and the cursor keys $1C-$1F; BREAK, above 127, is
    // held rather than typed.
    'atari800':{Enter:13,Escape:27,Backspace:126,Tab:127,Home:125,ArrowUp:28,ArrowDown:29,ArrowLeft:30,ArrowRight:31,Pause:243},
    // The Altair's ADM-3A, as the IMSAI's terminal, sends ASCII, with its arrows as ^H, ^L, ^K and ^J.
    'altair':{Enter:13,Backspace:8,Tab:9,Escape:27,Delete:127,ArrowLeft:8,ArrowRight:12,ArrowUp:11,ArrowDown:10},
    'imsai':{Enter:13,Backspace:8,Tab:9,Escape:27,Delete:127,ArrowLeft:8,ArrowRight:12,ArrowUp:11,ArrowDown:10},
    // The Sol's capacitive keyboard encodes its special keys with bit 7 set (Sol Systems Manual, Table 7-4).
    'sol':{Enter:13,Tab:9,Escape:27,Backspace:127,Delete:127,Home:0x8E,End:0x80,PageUp:0x8B,Insert:0x8C,ArrowLeft:0x81,ArrowRight:0x93,ArrowUp:0x97,ArrowDown:0x9A},
    // The Model 400's terminal is the same ADM-3A.
    'osi400':{Enter:13,Backspace:8,Tab:9,Escape:27,Delete:127,ArrowLeft:8,ArrowRight:12,ArrowUp:11,ArrowDown:10},
    // The PET's keys are PETSCII: DEL 20, INST 148, the cursor keys 157, 29, 145 and 17, HOME 19 and STOP 3; Tab is
    // the business keyboard's TAB, which the graphics keyboard lacks.
    'pet':{Enter:13,Backspace:20,Delete:20,Insert:148,ArrowLeft:157,ArrowRight:29,ArrowUp:145,ArrowDown:17,Home:19,Escape:3,Tab:9},
    // The 64's are the VIC-20's.
    'c64':{Enter:13,Backspace:20,Delete:20,Insert:148,ArrowLeft:157,ArrowRight:29,ArrowUp:145,ArrowDown:17,Home:19,Escape:3},
    // The 128's are the 64's, with its own TAB.
    'c128':{Enter:13,Backspace:20,Delete:20,Insert:148,ArrowLeft:157,ArrowRight:29,ArrowUp:145,ArrowDown:17,Home:19,Escape:3,Tab:263},
    // The VIC-20's are PETSCII too, as the PET's are; it has no TAB.
    'vic20':{Enter:13,Backspace:20,Delete:20,Insert:148,ArrowLeft:157,ArrowRight:29,ArrowUp:145,ArrowDown:17,Home:19,Escape:3}
};
const hints={
    'apple2':'Ctrl+Letter: control char · Left/Right Alt: Open/Closed Apple · Ctrl+F12: Control-Reset',
    'trs80-model1':'Esc: BREAK · Home: CLEAR · Ctrl+F12: Reset',
    'trs80-model3':'Esc: BREAK · Home: CLEAR · Ctrl+F12: Reset',
    'apple2gs':'Left/Right Alt: Open Apple/Option · Alt with Ctrl+F12: reboot · Ctrl+F12: Control-Reset',
    'trs80-model2':'Esc: BREAK · Caps Lock: CAPS · Alt or the Repeat button: REPEAT · Ctrl+F12: Reset',
    'kaypro2':'Ctrl+Letter: control char · Esc: ESC · Ctrl+F12: Reset',
    'lisa':'Ctrl+F12: Reset',
    'mac128k':'Ctrl: Command · Alt: Option · Ctrl+F12: Reset',
    'mac512k':'Ctrl: Command · Alt: Option · Ctrl+F12: Reset',
    'macplus':'Ctrl: Command · Alt: Option · Ctrl+F12: Reset',
    'macse':'Left Ctrl: Command · Right Ctrl: Control · Alt: Option · Esc: ESC · Ctrl+F12: Reset',
    'alto':'Click the screen for the mouse: left, middle and right buttons are red, yellow and blue · Home and the arrows: the keyset · Ctrl+Letter: control char (Ctrl+J: Line Feed) · Ctrl+F12: Boot',
    'trs80-model100':'Pause: PAUSE · Buttons: F1–F8, LABEL, PRINT, PASTE, BREAK, GRPH/CODE/NUM · Ctrl+F12: Reset',
    'apple3':'Ctrl+Letter: control char · Left/Right Alt: Open/Solid Apple · Ctrl+F12: Control-Reset',
    'apple1':'Backspace: _ · Esc: ESC · Ctrl+F12: Reset · Uppercase only',
    'coco':'Esc: BREAK · Home: CLEAR · Ctrl+F12: Reset',
    'dragon':'Esc: BREAK · Home: CLEAR · Ctrl+F12: Reset',
    'bbc':'Esc: ESCAPE · End: COPY · Scroll Lock: SHIFT LOCK · Buttons: f0–f9 · Ctrl+F12: Break · Ctrl+Shift+F12: Shift-Break',
    'altair':'Ctrl+Letter: control char · Arrows: ^H/^J/^K/^L · Ctrl+F12: Reset',
    'imsai':'Ctrl+Letter: control char · Arrows: ^H/^J/^K/^L · Ctrl+F12: Reset',
    'sol':'Ctrl+Letter: control char · Backspace/Delete: DEL · Home: HOME · Page Up: CLEAR · End: MODE · Insert: LOAD · Arrows: cursor keys · Ctrl+F12: Reset',
    'osi400':'Ctrl+Letter: control char · Arrows: ^H/^J/^K/^L · Ctrl+F12: Reset',
    'pet':'Esc: STOP · Home: HOME · Backspace: DEL · Insert: INST · Tab: TAB (business keyboard) · Ctrl+F12: Reset',
    'c64':'Esc: RUN/STOP · Home: HOME · Backspace: DEL · Insert: INST · Numpad: joystick · Ctrl+F12: Reset',
    'c128':'Esc: RUN/STOP · Tab: TAB · Home: HOME · Backspace: DEL · Insert: INST · Buttons: ESC, ALT, HELP, 40/80 · Ctrl+F12: Reset',
    'vic20':'Esc: RUN/STOP · Home: HOME · Backspace: DEL · Insert: INST · Ctrl+F12: Reset',
    'atari800':'Esc: ESC · Backspace: BACK S · Home: CLEAR · Pause: BREAK · Numpad: joystick · Ctrl+F12: Power cycle',
    'atarist':'Page Up: Help · Page Down: Undo · Home: Clr Home · Alt: Alternate · Buttons: F1–F10 · Numpad: keypad or joystick · Ctrl+F12: Reset',
    'ibmpc':'Ctrl+Pause: Break · Ctrl+Num Lock, or on 101 keys only Pause: Pause · Buttons: F1–F10 · Numpad: keypad or joystick · Shift+Insert: paste · Ctrl+F12: Reset',
    'pcjr':'Ctrl+Pause: Break · Ctrl+Num Lock: Pause · Buttons: Fn, F1–F10 · Numpad: keypad or joystick · Shift+Insert: paste · Ctrl+F12: Reset',
    'tandy1000':'Pause: BREAK · Scroll Lock: HOLD · Backslash and accent: keypad 7 and 2 · Buttons: F1–F12 · Numpad: keypad or joystick · Ctrl+F12: Reset',
    'adam':'Insert: MOVE/COPY · Home: STORE/GET · Page Up: CLEAR · Delete: INSERT · End: PRINT · Page Down: DELETE · Caps Lock: LOCK · Ctrl+F12: Reset',
    'ti99-4a':'Esc: CLEAR · Delete: DEL · Insert: INS · Tab: AID · Home: BEGIN · Ctrl+Letter: CTRL · Numpad: joystick · Ctrl+F12: Power cycle',
    'msx':'Pause: STOP · Ctrl+C: CTRL+STOP · End: SELECT · Home: HOME · Insert: INS · Ctrl+Letter: CTRL · Numpad: joystick · Ctrl+F12: Reset',
    'cpc':'Esc: ESC · Delete: CLR · Insert: COPY · Home: small ENTER · End: CAPS LOCK · Numpad: joystick · Ctrl+F12: Reset',
    'zx81':'Esc: BREAK · Home: EDIT · Tab: FUNCTION · Insert: GRAPHICS · Ctrl+F12: Reset',
    'jupiterace':'Esc: BREAK · Home: DELETE LINE · Tab: INVERSE VIDEO · Insert: GRAPHICS · End: CAPS LOCK · Ctrl+F12: Reset',
    'spectrum':'Esc: BREAK · Home: EDIT · Tab: EXTEND MODE · Insert: GRAPHICS · End: CAPS LOCK · Numpad: joystick · Ctrl+F12: Reset',
    'colecovision':'Arrows: joystick · Space/Z: left fire · X: right fire · 0–9, *, #: keypad · Ctrl+F12: Reset',
};
// The II and II Plus have no Apple keys: the same buttons are the game port's push buttons 0 and 1, and the keyboard
// types only capitals.
const boardHint='Ctrl+Letter: control char · Left/Right Alt: buttons 0/1 · Ctrl+F12: Reset · Uppercase only';
// The ZX80 has neither FUNCTION nor GRAPHICS, but a HOME.
const zx80Hint='Esc: BREAK · Home: EDIT · Insert: HOME · Ctrl+F12: Reset';
// The TI-99/4 has no CTRL key, and types only capitals.
const ti994Hint='Esc: CLEAR · Delete: DEL · Insert: INS · Tab: AID · Home: BEGIN · Numpad: joystick · Ctrl+F12: Power cycle · Uppercase only';
const machine=()=>lastFrame?.machine??'apple2';
const board=()=>machine()==='apple2'&&typeof lastFrame?.model==='string'&&!/II[ce]/.test(lastFrame.model);
const ctrl=document.getElementById('ctrl');
// Sharp scaling: each dot a whole number of physical pixels across and down, keeping the screen's shape. The IIe's
// rows are twice as tall as its dots are wide (560x384 at 1x); the Model I's dots are 2 wide by 3 tall on its 4:3
// screen (768x576); the CoCo 1 and 2's 320x240 frame doubles to 640x480, and the CoCo 3's 704 dots by 249 lines
// show its lines twice over, about 4:3; the PET's 320x200 doubles to 640x400, and the
// Atari's 376 dots by 240 lines to 752x480, a little wider than 4:3. The VIC-20's dots are three wide by two tall,
// 600x496 on NTSC and 672x592 on PAL, a little narrower than its 4:3 TV. The 64's dots double, square (and the 128's VIC-IIe's): 768x470 on
// NTSC's 6567R8, 768x468 on its 6567R56A and 768x544 on PAL, twice the frame's lines. The Lisa's dots are 2 wide by
// 3 tall, 1440x1092; the Macintosh's are square; the ColecoVision's 280x216 frame doubles to 560x432, a little
// narrower than 4:3; the Apple IIgs's 704x240, with its border, shows each line twice, as the 560x240 of the IMSAI's
// VIO-C does. A panel smaller than the
// machine's size fits the picture instead. Sizes are in CSS pixels for the display's scaling, ratio physical pixels
// to each.
const sharpBase={'jupiterace':[640,576],'vic20':[600,496],'vic20pal':[672,592],'apple2':[560,384],'videoterm':[720,432],'apple3':[560,384],'trs80-model1':[768,576],'trs80-model3':[640,480],'trs80-model2':[640,576],'kaypro2':[560,480],'trs80-model100':[720,192],'apple1':[560,384],'coco':[640,480],'coco3':[704,498],'dragon':[640,480],'altair':[640,480],'imsai':[640,480],'imsaivio':[560,480],'sol':[576,416],'osi400':[640,480],'pet':[640,400],'bbc':[704,576],'atari800':[752,480],'lisa':[1440,1092],'mac128k':[512,342],'mac512k':[512,342],'macplus':[512,342],'macse':[512,342],'alto':[606,808],'apple2gs':[704,480],'colecovision':[560,432],'adam':[560,432],'ti99-4a':[560,432],'msx':[560,432],'spectrum':[704,592],'cpc':[768,544],'ibmpc':[704,480],'pcjr':[704,480],'tandy1000':[704,480]};
// A VGA, in an IBM PC or a Tandy 1000 SX, has a frame of its mode's size, a dot to a pixel and a line to a row; the other
// adapters' are 704 dots by 480 lines, or 752 by 382 with a monochrome display. Each dot is a whole number of pixels
// across, as many as fit, and the whole number down that is nearest to a 4:3 screen. Where that number is rounded up and
// too tall, the one below serves when it is less than a third off.
function vgaSize(w,h,width,height,ratio){
    for(let across=Math.floor(width/w);across>=1;across--){
        const shape=across*w*3/(h*4);
        for(const down of [Math.round(shape),Math.floor(shape)])
            if(down*3>shape*2&&down*h<=height)return {width:w*across/ratio,height:h*down/ratio,scale:across};
    }
    return null;
}
function sharpSize(machine,width,height,ratio){
    const key=machine==='coco'&&typeof lastFrame?.model==='string'&&lastFrame.model.endsWith('3')?'coco3'
        :machine==='imsai'&&lastFrame?.video?.width===560?'imsaivio'
        :machine==='apple2'&&lastFrame?.video?.width===720?'videoterm'
        :machine==='vic20'&&lastFrame?.standard==='pal'?'vic20pal':machine;
    // The 128's VDC picture, 640 dots by 200 lines, shows each line twice. The IBM PC's monochrome display has 752 dots by
    // 382 lines, each dot 2 wide by 3 tall on its 4:3 screen. The MSX2's 284 dots by 294 lines are a PAL TV's, 3 wide by 2
    // tall as the VIC-20's are; its frame has each twice, for the screens with 512 dots and interlace.
    // An NTSC MSX2+'s 284 dots by 243 lines are square, as the MSX's are.
    const frame=lastFrame?.video;
    if((machine==='ibmpc'||machine==='tandy1000')&&lastFrame?.machine===machine&&frame?.width>0
        &&!(frame.width===704&&frame.height===480)&&!(frame.width===752&&frame.height===382))
        return vgaSize(frame.width,frame.height,width*ratio,height*ratio,ratio);
    const [w,h]=machine==='altair'&&lastFrame?.paper===true?[frame?.width??1275,frame?.height??960]
        :machine==='atarist'?[lastFrame?.video?.width??832,lastFrame?.video?.height??552]
        :machine==='ibmpc'&&lastFrame?.video?.width===752?[1504,1146]
        :machine==='msx'&&lastFrame?.video?.width===568?(lastFrame.video.height===588?[852,588]:[568,lastFrame.video.height])
        :machine==='c128'&&drawnDisplay!=='main'?[640,400]
        :machine==='c64'||machine==='c128'?[768,c64Lines(lastFrame)*2]:machine==='zx81'?[640,(lastFrame?.video?.height??288)*2]:sharpBase[key]??sharpBase['apple2'];
    const scale=Math.floor(Math.min(width*ratio/w,height*ratio/h));
    return scale>=1?{width:w*scale/ratio,height:h*scale/ratio,scale}:null;
}
// Sharp is the default and kept with the panel's state. Too small a panel for even 1x falls back to filling it.
let scaleMode=saved?.scale==='fit'?'fit':'sharp';
${frontPanelScript}function layout(){
    const display=document.getElementById('display');
    const bezel=document.getElementById('bezel');
    const others=document.body.offsetHeight-display.offsetHeight;
    const size=scaleMode==='sharp'
        ?sharpSize(machine(),bezel.clientWidth-20,window.innerHeight-others,window.devicePixelRatio||1)
        :null;
    // A Teletype's paper is larger than most panels have room for, and its type would lose dots.
    document.getElementById('screen').style.imageRendering=lastFrame?.paper===true&&!size?'auto':'';
    // A front panel leaves less room, so with it the picture that fills the width shrinks to show both, though to no
    // less than 320 pixels high.
    const room=(size||frontPanel.hidden)?0:Math.max(320,window.innerHeight-others);
    display.style.width=size?size.width+'px':room?Math.min(bezel.clientWidth-20,Math.floor(room*4/3))+'px':'';
    display.style.height=size?size.height+'px':'';
    const button=document.getElementById('scale');
    button.textContent=scaleMode==='sharp'?'Scale: sharp'+(size?' ('+size.scale+'x)':' (too small, fits)'):'Scale: fit';
}
document.getElementById('scale').addEventListener('click',()=>{
    scaleMode=scaleMode==='sharp'?'fit':'sharp';
    api.setState?.({...(api.getState?.()??{}),scale:scaleMode});
    layout();screen.focus();
});
window.addEventListener('resize',layout);
// Moving to a monitor with other display scaling changes the physical pixels per CSS pixel.
function watchRatio(){
    if(!window.matchMedia)return;
    window.matchMedia('(resolution: '+(window.devicePixelRatio||1)+'dppx)').addEventListener('change',()=>{layout();watchRatio();},{once:true});
}
watchRatio();
function showKeys(){
    layout();
    // Keypad keys held as the machine, its model, its standard or a 64's VIC-II changed are not sent again: their keyup
    // may not be the 64's. A machine changes only as the screen moves to another session: moving to a machine whose
    // keys are not held, the keys held and the latched buttons come up with nothing sent, as the extension let go of
    // them on the session the screen left. On a machine whose keys are held they stay: those were let go as the screen
    // moved (matrixReleased) or the session's first frame came, and any held since went down on this one.
    stickHeld.clear();
    if(!(machine() in heldKeys))forgetHeld();
    // An Alto has the sound controls only with the music hardware.
    const music=machine()==='alto'&&typeof lastFrame?.sound==='string';
    for(const group of document.querySelectorAll('[data-machine]')){
        const machines=group.dataset.machine.split(' ');
        group.hidden=!machines.includes(machine())&&!(music&&machines.includes('alto-music'));
    }
    // The terminal clears itself. The IMSAI's VIO-C is memory, which only a program clears.
    document.getElementById('imsai-clear').hidden=machine()==='imsai'&&lastFrame?.video?.width===560;
    // Only the XL and XE have a HELP key, and only the 1200XL F1 to F4.
    const xl=machine()==='atari800'&&/X[LE]$/.test(lastFrame?.model??'');
    document.getElementById('atari-help').hidden=!xl;
    document.getElementById('atari-functions').hidden=!(xl&&lastFrame.model==='Atari 1200XL');
    const zx80=machine()==='zx81'&&lastFrame?.model==='Sinclair ZX80';
    document.getElementById('zx81-function').hidden=zx80;
    document.getElementById('zx81-graphics').hidden=zx80;
    document.getElementById('zx80-home').hidden=!zx80;
    // Only the Panasonics' keyboards are Japanese.
    document.getElementById('msx-japanese').hidden=lastFrame?.model!=='FS-A1WX'&&lastFrame?.model!=='FS-A1ST';
    document.getElementById('msx-pause').hidden=lastFrame?.model!=='FS-A1ST';
    // Only the CX5M has a music keyboard, on its FM unit.
    piano.hidden=!(machine()==='msx'&&lastFrame?.musicKeyboard===true);
    if(piano.hidden&&playsMusic()){releaseAllHeld();piano.setAttribute('aria-pressed','false');}
    const hint=board()?boardHint:machine()==='ti99-4a'&&lastFrame?.model==='TI-99/4'?ti994Hint:zx80?zx80Hint:(hints[machine()]??'');
    // A Spectrum's interface has one joystick, two or none.
    document.getElementById('spectrum-joystick').hidden=lastFrame?.joysticks===0;
    if(joystickPort>lastFrame?.joysticks){joystickPort=0;nameJoysticks();}
    document.getElementById('hint').textContent=(lastFrame?.joysticks===0?hint.replace(' · Numpad: joystick',''):hint)+' · Right-click or Shift+Insert: Paste · F1–F11 and Ctrl+Shift+P stay with VS Code';
    // The Apple keys' buttons name what they are on this model: the Apple III's second is Solid Apple, and its
    // CONTROL-RESET has no Open Apple variant, nor its sound a Mockingboard.
    const three=machine()==='apple3';
    const names=board()?['Button 0','Button 1']:three?['Open Apple','Solid Apple']:['Open Apple','Closed Apple'];
    document.getElementById('reset').title=three?'Control-Reset (Ctrl+F12 or Ctrl+Break)'
        :'Control-Reset (Ctrl+F12 or Ctrl+Break; hold Open Apple to reboot)';
    document.getElementById('sound').title=three?'Audio output (speaker and DAC)'
        :machine()==='apple2'?'Audio output (speaker, plus Mockingboard when in slot 4)'
        :machine()==='pet'?'Audio output (user port speaker)'
        :machine()==='c64'||machine()==='c128'?'Audio output (SID sound)'
        :machine()==='apple2gs'?'Audio output (speaker and Ensoniq 5503)'
        :machine()==='kaypro2'?'Audio output (keyboard speaker)'
        :machine()==='lisa'||isMac(machine())?'Audio output (speaker)'
        :machine()==='alto'?'Audio output (digital-to-analog converter)'
        :machine()==='vic20'?'Audio output (VIC sound)'
        :machine()==='colecovision'||machine()==='adam'?'Audio output (SN76489A sound)'
        :machine()==='ti99-4a'?'Audio output (SN76489 sound)'
        :machine()==='msx'?'Audio output ('+(/^CX5M/.test(lastFrame?.model??'')?'YM2149'+(lastFrame.musicKeyboard?' and YM2151':''):'AY-3-8910')+(lastFrame?.model==='FS-A1WX'?' and YM2413':lastFrame?.model==='FS-A1ST'?', YM2413 and PCM':'')+' sound and key click)'
        :machine()==='spectrum'?'Audio output (loudspeaker, and from the 128 on the AY-3-8912)'
        :machine()==='cpc'?'Audio output (AY-3-8912, in stereo)'
        :machine()==='ibmpc'?'Audio output (speaker, and a sound card if there is one)'
        :machine()==='pcjr'?'Audio output (SN76496, timer and cassette sound)'
        :machine()==='tandy1000'?'Audio output (SN76489 and timer, and a sound card if there is one)'
        :machine()==='atarist'?'Audio output (YM2149 and STE sampled sound)'
        :'Audio output';
    for(const button of [0,1]){
        const element=document.querySelector('[data-button="'+button+'"]');
        if(!element)continue;
        element.textContent=names[button];
        element.title='Latch '+names[button]+' (or hold '+(button===0?'Left':'Right')+' Alt)';
    }
}
// Open and Closed Apple are buttons the IIe reads while they are down: held by Alt, or latched by their buttons.
const apple={0:{held:false,latched:false},1:{held:false,latched:false}};
function setApple(button){
    const state=apple[button];
    document.querySelector('[data-button="'+button+'"]').setAttribute('aria-pressed',String(state.held||state.latched));
    api.postMessage({button:Number(button),pressed:state.held||state.latched});
}
function send(code){
    if(ctrl.getAttribute('aria-pressed')==='true'){
        if(code>=97&&code<=122)code-=32;
        if(code>=64&&code<=95)code&=31;
        ctrl.setAttribute('aria-pressed','false');
    }
    api.postMessage({code});
}
// VS Code acts on every key that bubbles up to the panel's window, so the screen stops the keys the machine takes
// there. Function keys (the debugger's) and Ctrl+Shift+P still go to VS Code, as does Cmd on a Mac.
function forVsCode(event){
    if(event.metaKey)return true;
    if(/^F\\d+$/.test(event.key))return !(event.ctrlKey&&event.key==='F12');
    return event.ctrlKey&&event.shiftKey&&event.key.toUpperCase()==='P';
}
screen.addEventListener('keydown',event=>{
    // The repeats of a key held are not VS Code's, as P's would be once Shift joins Ctrl.
    if(!held.has(event.code)&&forVsCode(event))return;
    event.stopPropagation();
    if(soundMode!=='off')startAudio();
    if(stickKey(event)){
        if(!event.repeat){stickHeld.add(event.code);sendStick();}
        event.preventDefault();return;
    }
    if(machine()==='apple2'||machine()==='apple3'){
        if(event.code==='AltLeft'||event.code==='AltRight'){
            const button=event.code==='AltLeft'?0:1;
            if(!apple[button].held){apple[button].held=true;setApple(button);}
            event.preventDefault();return;
        }
    }
    // Ctrl+F12 for keyboards without Break, which some laptops lack or hide behind Fn.
    // With Shift, the BBC Micro's SHIFT-BREAK. The IBM PC's, the PCjr's and the Tandy 1000's own keyboards have
    // Ctrl+Break, which stops a program.
    const breaks=machine()!=='ibmpc'&&machine()!=='pcjr'&&machine()!=='tandy1000'&&(event.key==='Cancel'||(event.ctrlKey&&event.key==='Pause'));
    if(breaks||(event.ctrlKey&&event.key==='F12')){
        api.postMessage(event.shiftKey?{command:'reset',shift:true}:{command:'reset'});event.preventDefault();return;
    }
    // Shift+Insert pastes, as the screen's Paste menu item does: the extension types the clipboard's text. Ctrl+V is
    // CONTROL-V, like any other Ctrl letter.
    if(event.shiftKey&&event.key==='Insert'){
        // The Shift held for it is not part of the text that the machine's keyboard types.
        if(locksCaps()||machine()==='atarist'||machine()==='ibmpc'||machine()==='pcjr'||machine()==='tandy1000')releaseAllHeld();
        api.postMessage({command:'paste'});event.preventDefault();return;
    }
    followCapsLock(event);
    // The keys held on the machine's own keyboard until they are let go; the browser's repeats are not its own.
    if(heldKey(event)){
        if(!held.has(event.code))pressHeld(event.code);
        event.preventDefault();return;
    }
    if(locksCaps()&&event.code==='CapsLock'){event.preventDefault();return;}
    // CONTROL with @, a letter or [ \\ ] ^ _ is that character less 64.
    if(event.ctrlKey&&!event.altKey&&event.key.length===1){
        const upper=event.key.toUpperCase().charCodeAt(0);
        // The Macintosh's shortcuts are Command's: Command with a letter is $80 and the letter's place, for a key
        // that comes without its own place.
        if(isMac(machine())){
            if(upper>=65&&upper<=90){api.postMessage({code:128+(upper&31)});event.preventDefault();}
            return;
        }
        if(upper>=64&&upper<=95){api.postMessage({code:upper&31});event.preventDefault();}
        return;
    }
    // The 70-key Sol-10 has no numeric keypad.
    if(machine()==='sol'&&(lastFrame?.model==='Sol-10'||lastFrame?.model==='sol10')&&event.location===3){event.preventDefault();return;}
    const special=keys[machine()]??keys['apple2'];
    // A typed character is ASCII; a special key's code can be above it, as the Kaypro II's arrows and the BBC's COPY,
    // cursor and function keys are, so a character such as ñ cannot press f1. The Dragon 200-E has keys for ñ and other
    // Spanish letters, by their Latin-1 codes; the other Dragons ignore them.
    const mapped=event.key in special;
    let code=mapped?special[event.key]:event.key.length===1?event.key.charCodeAt(0):-1;
    if(code>=0&&code<(mapped||machine()==='dragon'?256:128)){send(code);event.preventDefault();}
});
screen.addEventListener('keyup',event=>{
    // A key held comes up though it is VS Code's by now, as P is once Shift joins Ctrl.
    if(!held.has(event.code)&&forVsCode(event))return;
    event.stopPropagation();
    if(stickKey(event)){stickHeld.delete(event.code);sendStick();event.preventDefault();return;}
    followCapsLock(event);
    if(held.has(event.code)){releaseHeld(event.code);event.preventDefault();return;}
    if(!(machine() in heldKeys)&&(event.code==='AltLeft'||event.code==='AltRight')){
        const button=event.code==='AltLeft'?0:1;
        apple[button].held=false;setApple(button);event.preventDefault();
    }
});
// Text pasted by VS Code, as with Cmd+V on a Mac, is typed through the machine's keyboard,
// a key at a time as the program reads them.
screen.addEventListener('paste',event=>{
    const text=event.clipboardData?.getData('text/plain');
    event.preventDefault();
    if(text)api.postMessage({command:'paste',text});
});
// A key released while the panel lacks focus never sends its keyup, so a held Apple key or joystick lets go here.
window.addEventListener('blur',()=>{
    for(const button of [0,1])if(apple[button].held){apple[button].held=false;setApple(button);}
    if(stickHeld.size!==0){stickHeld.clear();sendStick();}
    releaseAllHeld();
});
// A key a button latches, as the Model II's REPEAT and the Apple IIgs's Open Apple, held down until it is clicked again.
for(const button of document.querySelectorAll('[data-latch]')){
    button.addEventListener('click',()=>{
        const name=button.dataset.latch;
        const down=isHeld(name);
        if(!latched.delete(name))latched.add(name);
        button.setAttribute('aria-pressed',String(latched.has(name)));
        if(isHeld(name)!==down)hold(name,!down);
        screen.focus();
    });
}
// Keys a button presses together, held long enough for the keyboard to be read.
function tap(names){
    const chord=names.filter(name=>!isHeld(name));
    for(const name of chord)hold(name,true);
    setTimeout(()=>{for(const name of chord.reverse())if(!isHeld(name))hold(name,false);},100);
    screen.focus();
}
// Open Apple-Control-Esc, which the host's own shortcuts can take first.
document.getElementById('iigs-panel').addEventListener('click',()=>tap(['55','54','53']));
for(const button of document.querySelectorAll('[data-tap]'))button.addEventListener('click',()=>tap([button.dataset.tap]));
// The 64's, the Ataris', the TI's, the MSX's, the Spectrum's, the CPC's and the PCs' joystick buttons: off, then the port most games read, 2 on the 64 and 1 on the
// others, then the other, which the ST names 0. Changing port lets go of the old one's switches.
const joystickButtons=[['joystick',2],['atari-joystick',1],['atarist-joystick',1],['ti99-joystick',1],['msx-joystick',1],['spectrum-joystick',1],['cpc-joystick',1],['pc-joystick',1],['pcjr-joystick',1],['tandy-joystick',1]].map(([id,first])=>({id,button:document.getElementById(id),first}));
function nameJoysticks(){
    for(const {id,button} of joystickButtons){
        button.textContent='Joystick: '+(joystickPort===0?'off':'port '+(joystickPort===2&&id==='atarist-joystick'?0:joystickPort));
        button.setAttribute('aria-pressed',String(joystickPort!==0));
    }
}
for(const {button,first} of joystickButtons)button.addEventListener('click',()=>{
    const old=joystickPort;
    stickHeld.clear();
    if(old!==0)api.postMessage({joystick:{port:old}});
    // A KoalaPad or a 1351 has port 1 to itself, and most of the Spectrum's interfaces have one joystick.
    joystickPort=koalaPad()||cbmMouse()?old===2?0:2:old===0?first:old===first&&lastFrame?.joysticks!==1?3-first:0;
    nameJoysticks();
    screen.focus();
});
for(const button of document.querySelectorAll('[data-button]')){
    button.addEventListener('click',()=>{const state=apple[button.dataset.button];state.latched=!state.latched;setApple(button.dataset.button);screen.focus();});
}
for(const button of document.querySelectorAll('[data-code]')){
    button.addEventListener('click',()=>{api.postMessage({code:Number(button.dataset.code)});screen.focus();});
}
ctrl.addEventListener('click',()=>{ctrl.setAttribute('aria-pressed',String(ctrl.getAttribute('aria-pressed')!=='true'));screen.focus();});
for(const id of ['reset','trs80-reset','model3-reset','model2-reset','iigs-reset','model100-reset','kaypro-reset','lisa-reset','alto-reset','coleco-reset','adam-reset','ti99-reset','msx-reset','spectrum-reset','zx81-reset','jupiterace-reset','cpc-reset','apple1-reset','coco-reset','pet-reset','vic20-reset','c64-reset','c128-reset','altair-reset','imsai-reset','sol-reset','osi400-reset','bbc-reset','atarist-reset','pc-reset','pcjr-reset','tandy-reset']){
    document.getElementById(id).addEventListener('click',event=>{api.postMessage(event.shiftKey?{command:'reset',shift:true}:{command:'reset'});screen.focus();});
}
for(const id of ['apple1-clear','altair-clear','imsai-clear','osi400-clear']){
    document.getElementById(id).addEventListener('click',()=>{api.postMessage({command:'clearScreen'});screen.focus();});
}
// The session ended: the last picture stays, dimmed, with ways to go on. The next session's first frame hides it.
const off=document.getElementById('off');
function showOff(ended){
    document.getElementById('offName').textContent=typeof ended.name==='string'?ended.name:'';
    document.getElementById('basic').hidden=true;
    document.getElementById('status').textContent='Stopped';
    off.hidden=false;
    showMouse();
    // The machine is gone: its keys and the latched buttons come up, with nothing to send them to.
    forgetHeld();
    darkenPanel();
    // A layout asked for as the session ended never comes.
    panelAsked=undefined;
}
for(const id of ['restart','startMachine','close']){
    document.getElementById(id).addEventListener('click',()=>api.postMessage({command:id}));
}
document.getElementById('basic').addEventListener('click',()=>api.postMessage({command:'basic'}));
// The mouse card, or the Lisa's or the Macintosh's mouse: a click on the screen locks the pointer to it, so the mouse moves the
// machine's mouse and its left button is the machine's; Escape lets go. Movement goes at most once a frame, in the
// card's picture's 280 by 192 dots, or in the Lisa's mouse's steps, each about one and a half of its 720 dots
// across and one of its 364 lines down, as the Office System moves its pointer, or in the Macintosh's or the Alto's display's points,
// the Alto's three buttons being the left, middle and right, or in the dots of the Apple IIc's, the Apple IIgs's, the Atari ST's or the IBM PC's frame, or Commodore's 1351's machine's,
// the last three's two buttons being the left and right.
let mouseX=0,mouseY=0,mouseQueued=false;
// A machine that has ended keeps its last frame, but no longer its mouse.
const lisaMouse=()=>off.hidden&&lastFrame?.machine==='lisa';
// The Alto's mouse has three buttons: the left, middle and right are its red, yellow and blue.
const altoMouse=()=>off.hidden&&lastFrame?.machine==='alto';
const stMouse=()=>off.hidden&&lastFrame?.machine==='atarist';
// The IBM PC's or the Tandy 1000's mouse is there when the launch puts one on the serial port.
const pcMouse=()=>off.hidden&&(lastFrame?.machine==='ibmpc'||lastFrame?.machine==='tandy1000')&&lastFrame?.mouse===true;
// Commodore's 1351, which the 64's or 128's launch puts in port 1.
const cbmMouse=()=>off.hidden&&(lastFrame?.machine==='c64'||lastFrame?.machine==='c128')&&lastFrame?.mouse===true;
const iigsMouse=()=>off.hidden&&lastFrame?.machine==='apple2gs';
// The Apple IIc's mouse is there unless its connector has a joystick or a KoalaPad.
const iicMouse=()=>off.hidden&&lastFrame?.machine==='apple2'&&lastFrame?.mouse===true;
const macMouse=()=>off.hidden&&isMac(lastFrame?.machine);
// A KoalaPad was asked for, so it has the pointer rather than a mouse card or the Apple IIgs's mouse.
const koalaPad=()=>off.hidden&&lastFrame?.koalaPad===true;
const mouseCard=()=>!koalaPad()&&(lisaMouse()||macMouse()||altoMouse()||iigsMouse()||iicMouse()||stMouse()||pcMouse()||cbmMouse()||off.hidden&&lastFrame?.machine==='apple2'&&lastFrame?.mouse>0);
const mouseLocked=()=>document.pointerLockElement===screen;
function sendMouse(){
    mouseQueued=false;
    const dx=Math.trunc(mouseX),dy=Math.trunc(mouseY);
    mouseX-=dx;mouseY-=dy;
    if(dx||dy)api.postMessage({mouse:{dx,dy}});
}
// The buttons of the machine's mouse, as the pointer's events number them.
const mouseButtons=()=>altoMouse()?[0,1,2]:stMouse()||pcMouse()||cbmMouse()?[0,2]:[0];
const hasButtons=()=>mouseButtons().length>1;
const mouseButton=event=>mouseButtons().includes(event.button)?event.button:-1;
screen.addEventListener('mousedown',event=>{
    if(!mouseCard()||mouseButton(event)<0)return;
    if(!mouseLocked()){if(event.button===0)Promise.resolve(screen.requestPointerLock()).catch(()=>{});return;}
    if(hasButtons())event.preventDefault();
    api.postMessage({mouse:hasButtons()?{pressed:true,button:mouseButton(event)}:{pressed:true}});
});
screen.addEventListener('mouseup',event=>{
    if(!mouseLocked()||mouseButton(event)<0)return;
    api.postMessage({mouse:hasButtons()?{pressed:false,button:mouseButton(event)}:{pressed:false}});
});
screen.addEventListener('contextmenu',event=>{if(koalaPad()||mouseLocked()&&hasButtons())event.preventDefault();});
screen.addEventListener('mousemove',event=>{
    if(!mouseLocked()||!mouseCard()||!screen.clientWidth||!screen.clientHeight)return;
    const [across,down]=altoMouse()?[606,808]:lisaMouse()?[480,364]:macMouse()?[512,342]:iigsMouse()?[704,240]:iicMouse()?[560,192]
        :stMouse()||pcMouse()||cbmMouse()?[screen.width,screen.height]:[280,192];
    mouseX+=event.movementX*across/screen.clientWidth;
    mouseY+=event.movementY*down/screen.clientHeight;
    if(!mouseQueued){mouseQueued=true;requestAnimationFrame(sendMouse);}
});
document.addEventListener('pointerlockchange',()=>{
    if(!mouseLocked()&&hasButtons())for(const button of mouseButtons())api.postMessage({mouse:{pressed:false,button}});
    else if(!mouseLocked()&&mouseCard())api.postMessage({mouse:{pressed:false}});
    showMouse();
});
// The Atari's light pen, when the launch puts one in port 1: the pointer is where it touches the picture and its left
// button is the pen's, at most once a frame, and off the picture the pen is lifted. The KoalaPad is the same but that
// the picture stands for the pad, whose two buttons are the pointer's left and right.
const lightPen=()=>off.hidden&&lastFrame?.machine==='atari800'&&lastFrame?.lightPen===true;
let penAt,penQueued=false,penPressed=false;
const padHeld={left:false,right:false};
const padButton=event=>event.button===0?'left':event.button===2?'right':undefined;
function sendPen(){
    penQueued=false;
    if(penAt===undefined)return;
    if(koalaPad())api.postMessage({koalaPad:penAt});
    else if(lightPen())api.postMessage({pen:penAt});
}
function penPlace(event){
    const box=screen.getBoundingClientRect();
    if(!box.width||!box.height)return undefined;
    const x=(event.clientX-box.left)/box.width,y=(event.clientY-box.top)/box.height;
    return x>=0&&x<=1&&y>=0&&y<=1?{x,y}:undefined;
}
screen.addEventListener('mousedown',event=>{
    const button=koalaPad()?padButton(event):undefined;
    if(button!==undefined){
        padHeld[button]=true;
        api.postMessage({koalaPad:{...penPlace(event),[button]:true}});
        return;
    }
    if(!lightPen()||event.button!==0)return;
    penPressed=true;
    api.postMessage({pen:{...penPlace(event),pressed:true}});
});
// Anywhere, as the pointer can leave the screen with the button down.
window.addEventListener('mouseup',event=>{
    const button=padButton(event);
    if(button!==undefined&&padHeld[button]){
        padHeld[button]=false;
        api.postMessage({koalaPad:{[button]:false}});
    }
    if(!penPressed||event.button!==0)return;
    penPressed=false;
    api.postMessage({pen:{pressed:false}});
});
screen.addEventListener('mousemove',event=>{
    if(!lightPen()&&!koalaPad())return;
    penAt=penPlace(event);
    if(!penQueued){penQueued=true;requestAnimationFrame(sendPen);}
});
screen.addEventListener('mouseleave',()=>{
    penAt=undefined;
    if(koalaPad())api.postMessage({koalaPad:{lifted:true}});
    else if(lightPen())api.postMessage({pen:{lifted:true}});
});
// Whether the mouse card has the pointer, and how to give it or take it back: a strip under the screen, and the
// screen's border, which lights while the pointer is captured.
function showMouse(){
    const state=document.getElementById('mouseState');
    const card=mouseCard();
    // Without a card to drive, as when it is taken out or the session ends, the pointer is the user's again.
    if(!card&&mouseLocked()){
        mouseX=mouseY=0;
        document.exitPointerLock?.();
    }

    const captured=card&&mouseLocked();
    state.hidden=!card;
    state.classList.toggle('captured',captured);
    document.getElementById('bezel').classList.toggle('captured',captured);
    if(!card)return;
    const owner=lisaMouse()?'the Lisa':macMouse()?'the Macintosh':altoMouse()?'the Alto':iigsMouse()?'the Apple IIgs':iicMouse()?'the '+lastFrame.model:stMouse()?'the Atari ST':pcMouse()?lastFrame.machine==='ibmpc'?'the IBM PC':'the Tandy 1000':cbmMouse()?'the 1351':'the mouse card in slot '+lastFrame.mouse;
    const text=captured
        ?'Mouse captured by '+owner+' · press Esc to release it'
        :(lisaMouse()?'Lisa mouse':macMouse()?'Macintosh mouse':altoMouse()?'Alto mouse':iigsMouse()?'Apple IIgs mouse':iicMouse()?lastFrame.model+' mouse':stMouse()?'Atari ST mouse':pcMouse()?lastFrame.machine==='ibmpc'?'IBM PC mouse':'Tandy 1000 mouse':cbmMouse()?'1351 mouse':'Mouse card in slot '+lastFrame.mouse)
            +' · click the screen to capture the mouse';
    if(state.textContent!==text)state.textContent=text;
}
showKeys();
// When VS Code gives the panel its focus, as a click on its tab does, the screen takes the keyboard unless a control in
// the page has it: the keys only reach the machine from the screen.
window.addEventListener('focus',()=>{if(document.activeElement===document.body||document.activeElement===null)screen.focus();});
${focusOnLoad ? "screen.focus();" : ""}
</script></body></html>`;
}
