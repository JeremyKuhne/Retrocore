// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import * as assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import * as path from "node:path";
import { after, before, test } from "node:test";
import { loadWASM, OnigScanner, OnigString } from "vscode-oniguruma";
import { IGrammar, INITIAL, parseRawGrammar, Registry, StateStack } from "vscode-textmate";

const file = path.resolve(__dirname, "../..", "syntaxes", "forth.tmLanguage.json");
let grammar: IGrammar;
let registry: Registry;

before(async () => {
    await loadWASM(readFileSync(require.resolve("vscode-oniguruma/release/onig.wasm")));
    registry = new Registry({
        onigLib: Promise.resolve({
            createOnigScanner: patterns => new OnigScanner(patterns),
            createOnigString: text => new OnigString(text)
        }),
        loadGrammar: async name => name === "source.retrocore-forth"
            ? parseRawGrammar(readFileSync(file, "utf8"), "forth.tmLanguage.json")
            : null
    });
    const loaded = await registry.loadGrammar("source.retrocore-forth");
    if (loaded === null) throw new Error("The FORTH grammar was not loaded.");
    grammar = loaded;
});

after(() => registry?.dispose());

// The scopes of the first character of the nth occurrence of value, after the lines before it.
function scopes(lines: string[], value: string, occurrence = 0): string[] {
    let state: StateStack = INITIAL;
    for (const line of lines.slice(0, -1)) state = grammar.tokenizeLine(line, state).ruleStack;
    const text = lines[lines.length - 1];
    let start = -1;
    for (let count = 0; count <= occurrence; count++) start = text.indexOf(value, start + 1);
    assert.notEqual(start, -1, `Missing ${value} in ${text}`);
    const token = grammar.tokenizeLine(text, state).tokens.find(item => item.startIndex <= start && item.endIndex > start);
    return token?.scopes ?? [];
}

function assertScope(text: string, value: string, expected: string, occurrence = 0): void {
    const found = scopes([text], value, occurrence);
    assert.equal(found[found.length - 1], expected, `${value} in ${text}`);
}

test("FORTH's words, names, text and numbers have their scopes", () => {
    const line = ": SQUARE ( n -- n ) dup * .\" DUP it\" ; \\ DUP";
    assertScope(line, ":", "keyword.other.forth.retrocore");
    assertScope(line, "SQUARE", "entity.name.function.forth.retrocore");
    assertScope(line, "n --", "comment.block.forth.retrocore");
    assertScope(line, "dup", "support.function.forth.retrocore");
    assertScope(line, ".\"", "support.function.forth.retrocore");
    assertScope(line, "DUP", "string.quoted.double.forth.retrocore");
    assertScope(line, ";", "keyword.other.forth.retrocore");
    assertScope(line, "DUP", "comment.line.backslash.forth.retrocore", 1);
    assertScope("0 VARIABLE SUM", "SUM", "entity.name.function.forth.retrocore");
    assertScope("ASCII ; EMIT", ";", "constant.character.forth.retrocore");
    assertScope("10 0 DO I . LOOP", "LOOP", "keyword.control.forth.retrocore");
    assertScope("-300 1.5E-3 0FF", "-300", "constant.numeric.forth.retrocore");
    assertScope("-300 1.5E-3 0FF", "1.5E-3", "constant.numeric.forth.retrocore");
    assertScope("-300 1.5E-3 0FF", "0FF", "constant.numeric.forth.retrocore");
});

test("Only spaces end a word", () => {
    assertScope("DUP-IT 2DUP (X) A\\B", "DUP-IT", "source.retrocore-forth");
    assertScope("DUP-IT 2DUP (X) A\\B", "2DUP", "source.retrocore-forth");
    assertScope("DUP-IT 2DUP (X) A\\B", "(X)", "source.retrocore-forth");
    assertScope("DUP-IT 2DUP (X) A\\B", "A\\B", "source.retrocore-forth");
    assertScope("*/MOD", "*/MOD", "support.function.forth.retrocore");
});

test("A line ends its comment and text", () => {
    const found = scopes(["( open", ".\" open", "DUP"], "DUP");
    assert.equal(found[found.length - 1], "support.function.forth.retrocore");
});
