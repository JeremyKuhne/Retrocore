// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import * as assert from "node:assert/strict";
import { test } from "node:test";
import { labelLine } from "../labelLine";

const source = [
    "; retrocore: style=strict",
    "Start:",
    "    jsr Count",
    "",
    ";; Counts down.",
    ".proc Count",
    "    ldx #3",
    "",
    "    ;; One pass.",
    "    Loop:",
    "    ; Step.",
    "    dex",
    "    bne Loop",
    "    Done: rts",
    ".endproc"
].join("\r\n");

test("a launch breakpoint's label is found at column 0", () => {
    assert.equal(labelLine(source, "Start"), 2);
    assert.equal(labelLine(source, "start"), 2);
});

test("a launch breakpoint's label is found indented inside a routine", () => {
    assert.equal(labelLine(source, "Loop"), 11);
    assert.equal(labelLine(source, "Done"), 13);
});

test("a launch breakpoint's label that isn't defined is not found", () => {
    assert.equal(labelLine(source, "Count"), undefined);
    assert.equal(labelLine(source, "Missing"), undefined);
});
