// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import * as assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import * as path from "node:path";
import { after, before, test } from "node:test";
import { loadWASM, OnigScanner, OnigString } from "vscode-oniguruma";
import { IGrammar, INITIAL, parseRawGrammar, Registry, StateStack } from "vscode-textmate";

const file = path.resolve(__dirname, "../..", "syntaxes", "bcpl.tmLanguage.json");
let grammar: IGrammar;
let registry: Registry;

before(async () => {
    await loadWASM(readFileSync(require.resolve("vscode-oniguruma/release/onig.wasm")));
    registry = new Registry({
        onigLib: Promise.resolve({
            createOnigScanner: patterns => new OnigScanner(patterns),
            createOnigString: text => new OnigString(text)
        }),
        loadGrammar: async name => name === "source.retrocore-bcpl"
            ? parseRawGrammar(readFileSync(file, "utf8"), "bcpl.tmLanguage.json")
            : null
    });
    const loaded = await registry.loadGrammar("source.retrocore-bcpl");
    if (loaded === null) throw new Error("The BCPL grammar was not loaded.");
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

test("BCPL's words, names and constants have their scopes", () => {
    assertScope("let Main() be Ws(\"Hi*N\") // let", "let", "keyword.other.bcpl.retrocore");
    assertScope("let Main() be Ws(\"Hi*N\") // let", "Main", "entity.name.function.bcpl.retrocore");
    assertScope("let Main() be Ws(\"Hi*N\") // let", "be", "keyword.control.bcpl.retrocore");
    assertScope("let Main() be Ws(\"Hi*N\") // let", "*N", "constant.character.escape.bcpl.retrocore");
    assertScope("let Main() be Ws(\"Hi*N\") // let", "let", "comment.line.double-slash.bcpl.retrocore", 1);
    assertScope("if n eq #177 then x = $a", "eq", "keyword.operator.word.bcpl.retrocore");
    assertScope("if n eq #177 then x = $a", "#177", "constant.numeric.bcpl.retrocore");
    assertScope("if n eq #177 then x = $a", "$a", "constant.character.bcpl.retrocore");
    assertScope("x = 12b3", "12b3", "constant.numeric.bcpl.retrocore");
});

test("A name isn't a word it holds, and case matters", () => {
    assertScope("letter = Let", "letter", "source.retrocore-bcpl");
    assertScope("letter = Let", "Let", "source.retrocore-bcpl");
});

test("A comment's slashes in a string, and a quote as a character, begin nothing", () => {
    assertScope("Ws(\"a//b\"); n = 1", "n", "source.retrocore-bcpl");
    assertScope("c = $\"; n = 1", "n", "source.retrocore-bcpl");
});
