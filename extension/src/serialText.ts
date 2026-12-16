// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// What a serial port's terminal does with text, without VS Code: what is typed goes to the port as its line would
// carry it, and what the port sends is shown as a glass teletype would show it.

/**
 * What typing in the terminal sends: VS Code's Backspace (DEL) goes as the BS a terminal's backspace sends; the rest
 * as typed, Enter's CR among it. The debug host turns line endings into CR and leaves out characters with no byte.
 */
export function terminalInput(typed: string): string {
    return typed.replace(/\x7f/g, "\b");
}

/** Where a terminal's display is between the port's chunks: whether the last character shown was a CR. */
export interface TerminalOutputState {
    afterCr: boolean;
}

/**
 * What the port sent, as the terminal shows it. Bit 7 is ignored, as a 7-bit terminal ignores it, so a sender of
 * seven data bits read as eight still shows. CR starts a new line, and an LF after it is the same line end; a lone LF
 * starts one too. BS, TAB and BEL do what they do; other controls are left out, as are DEL and NUL.
 */
export function terminalOutput(bytes: Uint8Array, state: TerminalOutputState): string {
    let shown = "";
    for (const byte of bytes) {
        const code = byte & 0x7f;
        const afterCr = state.afterCr;
        state.afterCr = code === 0x0d;
        if (code === 0x0d) shown += "\r\n";
        else if (code === 0x0a) shown += afterCr ? "" : "\r\n";
        else if (code === 0x08 || code === 0x09 || code === 0x07) shown += String.fromCharCode(code);
        else if (code >= 0x20 && code < 0x7f) shown += String.fromCharCode(code);
    }

    return shown;
}

/** A serial port as the terminal's command picks one: its id and name, and why it takes nothing, if it does not. */
export interface SerialPortChoice {
    id: string;
    name: string;
    refusal: string | null | undefined;
}

/**
 * The ports Open Serial Terminal offers, in the order it offers them: the ones that can take what is typed, the last
 * listed first, as a port on a card or pak comes after the machine's own, then those that cannot. With one that can,
 * it opens without asking.
 */
export function terminalChoices(ports: SerialPortChoice[]): SerialPortChoice[] {
    const ready = ports.filter(port => !port.refusal).reverse();
    return [...ready, ...ports.filter(port => port.refusal)];
}
