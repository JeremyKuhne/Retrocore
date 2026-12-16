// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import { test } from "node:test";
import * as assert from "node:assert/strict";
import { terminalChoices, terminalInput, terminalOutput } from "../serialText";

test("typing sends Backspace as BS and the rest as typed", () => {
    assert.equal(terminalInput("AT\r"), "AT\r");
    assert.equal(terminalInput("AB\x7f\x7fC"), "AB\b\bC");
    assert.equal(terminalInput("line one\nline two\r\n"), "line one\nline two\r\n", "the host turns line endings into CR");
});

test("what the port sends shows a line end for CR, CR LF or LF, ignores bit 7, and leaves out other controls", () => {
    const state = { afterCr: false };
    const show = (...bytes: number[]): string => terminalOutput(Uint8Array.from(bytes), state);
    assert.equal(show(...Buffer.from("OK\r\nNEXT\nLAST\r")), "OK\r\nNEXT\r\nLAST\r\n");
    assert.equal(show(0x0a, 0x41), "A", "an LF in the next chunk after a CR is the same line end");
    assert.equal(show(0x0d, 0x0d), "\r\n\r\n", "two CRs are two line ends");
    assert.equal(show(0xc8, 0xc9), "HI", "a sender of seven bits read as eight still shows");
    assert.equal(show(0x08, 0x09, 0x07), "\b\t\x07");
    assert.equal(show(0x00, 0x1b, 0x0c, 0x7f, 0x5a), "Z");
});

test("Open Serial Terminal offers the ports that take what is typed first, the last listed first", () => {
    const serial = { id: "serial", name: "Serial I/O", refusal: null };
    const pak = { id: "rs232", name: "RS-232 Pak", refusal: null };
    const printer = { id: "serial", name: "Serial I/O", refusal: "a printer's cable" };
    assert.deepEqual(terminalChoices([serial, pak]).map(port => port.id), ["rs232", "serial"]);
    assert.deepEqual(terminalChoices([printer, pak]), [pak, printer]);
    assert.deepEqual(terminalChoices([printer]), [printer]);
    assert.deepEqual(terminalChoices([]), []);
});
