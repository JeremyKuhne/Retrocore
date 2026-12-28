// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import * as assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import * as path from "node:path";
import { after, before, test } from "node:test";
import { loadWASM, OnigScanner, OnigString } from "vscode-oniguruma";
import { INITIAL, IGrammar, parseRawGrammar, Registry } from "vscode-textmate";

const syntaxes = path.resolve(__dirname, "../..", "syntaxes");
const grammars = new Map<string, IGrammar>();
let registry: Registry;

before(async () => {
    await loadWASM(readFileSync(require.resolve("vscode-oniguruma/release/onig.wasm")));
    const files: Record<string, string> = {
        "source.retrocore-applesoft": "applesoft.tmLanguage.json",
        "source.retrocore-level2": "level2.tmLanguage.json",
        "source.retrocore-level1": "level1.tmLanguage.json",
        "source.retrocore-integer": "integer.tmLanguage.json",
        "source.retrocore-business": "business.tmLanguage.json",
        "source.retrocore-colorbasic": "colorbasic.tmLanguage.json",
        "source.retrocore-dragonbasic": "dragonbasic.tmLanguage.json",
        "source.retrocore-mbasic": "mbasic.tmLanguage.json",
        "source.retrocore-model100": "model100.tmLanguage.json",
        "source.retrocore-cbmbasic": "cbmbasic.tmLanguage.json",
        "source.retrocore-basic7": "basic7.tmLanguage.json",
        "source.retrocore-bbcbasic": "bbcbasic.tmLanguage.json",
        "source.retrocore-atari": "atari.tmLanguage.json",
        "source.retrocore-smartbasic": "smartbasic.tmLanguage.json",
        "source.retrocore-tibasic": "tibasic.tmLanguage.json",
        "source.retrocore-tiextendedbasic": "tiextendedbasic.tmLanguage.json",
        "source.retrocore-altair4k": "altair4k.tmLanguage.json",
        "source.retrocore-altair8k": "altair8k.tmLanguage.json",
        "source.retrocore-altairextended": "altairextended.tmLanguage.json",
        "source.retrocore-altairdisk": "altairdisk.tmLanguage.json",
        "source.retrocore-msx": "msx.tmLanguage.json",
        "source.retrocore-spectrum": "spectrum.tmLanguage.json",
        "source.retrocore-zx81": "zx81.tmLanguage.json",
        "source.retrocore-locomotive": "locomotive.tmLanguage.json"
    };
    registry = new Registry({
        onigLib: Promise.resolve({
            createOnigScanner: patterns => new OnigScanner(patterns),
            createOnigString: text => new OnigString(text)
        }),
        loadGrammar: async name => name in files
            ? parseRawGrammar(readFileSync(path.join(syntaxes, files[name]), "utf8"), files[name])
            : null
    });
    for (const name of Object.keys(files)) {
        const loaded = await registry.loadGrammar(name);
        if (loaded === null) throw new Error(`${name} was not loaded.`);
        grammars.set(name.replace("source.retrocore-", ""), loaded);
    }
});

after(() => registry?.dispose());

// The scopes of the first character of the nth occurrence of value.
function scopes(dialect: string, text: string, value: string, occurrence = 0): string[] {
    let start = -1;
    for (let count = 0; count <= occurrence; count++) start = text.indexOf(value, start + 1);
    assert.notEqual(start, -1, `Missing ${value} in ${text}`);
    const grammar = grammars.get(dialect);
    if (grammar === undefined) throw new Error(dialect);
    const token = grammar.tokenizeLine(text, INITIAL).tokens.find(item => item.startIndex <= start && item.endIndex > start);
    return token?.scopes ?? [];
}

const has = (list: string[], prefix: string): boolean => list.some(scope => scope.startsWith(prefix));

test("BASIC finds reserved words where the ROM does, inside names too", () => {
    const line = "30 IF SCORE > 5 THEN 100";
    assert.ok(has(scopes("applesoft", line, "30"), "entity.name.label.line-number"));
    assert.ok(has(scopes("applesoft", line, "IF"), "keyword.control"));
    assert.ok(has(scopes("applesoft", line, "OR"), "keyword.operator"), "OR inside SCORE");
    assert.ok(has(scopes("applesoft", line, "S"), "variable.other"));
    assert.ok(has(scopes("level2", "10 INPUT A", "INPUT"), "keyword.other"), "INPUT, not INP then UT");
    assert.ok(has(scopes("level2", "10 GO TO 20", "GO"), "keyword.control"));
    assert.ok(has(scopes("applesoft", "10 X = ATN(1) + A TO B", "ATN"), "support.function"));
});

test("Model 100 BASIC has its own words, as its ROM's table does", () => {
    assert.ok(has(scopes("model100", "10 CALL 63012", "CALL"), "keyword"), "CALL, a Model 100 statement");
    assert.ok(has(scopes("model100", "10 PRINT TIME$;DATE$", "DATE$"), "support.function"), "DATE$, as Level II's TIME$");
    assert.ok(has(scopes("model100", "10 GO TO 20", "GO"), "keyword.control"));
    assert.ok(has(scopes("model100", "10 A=1 'note", "'note"), "comment"));
    assert.ok(!has(scopes("level2", "10 CALL 63012", "CALL"), "keyword"), "Level II has no CALL");
});

test("Level I finds its words cut short with a period, and runs REM and DATA to the line's end", () => {
    assert.ok(has(scopes("level1", "10 P. \"HI\"", "P."), "keyword.other"), "P. is PRINT");
    assert.ok(has(scopes("level1", "20 GOS. 100", "GOS."), "keyword.control"), "GOS. is GOSUB");
    assert.ok(has(scopes("level1", "30 A=RND(6)", "RND"), "support.function"));
    assert.ok(has(scopes("level1", "40 A$=\"X\"", "A$"), "variable.other"));
    assert.ok(has(scopes("level1", "50 D. 1:PRINT", "PRINT"), "string.unquoted.data"), "D. is DATA, to the line's end");
    assert.ok(has(scopes("level1", "60 REM A:PRINT", "PRINT"), "comment.line"));
});

test("Integer BASIC's names run to any length, and MOD and # are operators", () => {
    const line = "20 IF COUNT MOD 2 # 0 THEN GOSUB 100";
    assert.ok(has(scopes("integer", line, "IF"), "keyword.control"));
    assert.ok(has(scopes("integer", line, "MOD"), "keyword.operator"));
    assert.ok(has(scopes("integer", line, "#"), "keyword.operator"));
    assert.ok(has(scopes("integer", line, "GOSUB"), "keyword.control"));
    assert.ok(has(scopes("integer", "30 SCORE=SCORE+1", "SC"), "variable.other"));
    assert.ok(has(scopes("integer", "40 A$(1,3)=\"XYZ\"", "A$"), "variable.other"));
});

test("Business BASIC finds reserved words only between separators", () => {
    const line = "20 IF PRINTER.COUNT& DIV 2 THEN GOSUB 100 ELSE PRINT FNA(2);MID$(B$,1,1)";
    assert.ok(has(scopes("business", line, "IF"), "keyword.control"));
    assert.ok(has(scopes("business", line, "PRINTER"), "variable.other"), "PRINT inside PRINTER");
    assert.ok(!has(scopes("business", line, "COUNT"), "keyword"), "the name holds a dot and ends in &");
    assert.ok(has(scopes("business", line, "DIV"), "keyword.operator"));
    assert.ok(has(scopes("business", line, "THEN"), "keyword.control"));
    assert.ok(has(scopes("business", line, "ELSE"), "keyword.control"));
    assert.ok(has(scopes("business", line, "PRINT", 1), "keyword.other"));
    assert.ok(has(scopes("business", line, "FN"), "support.function"), "FN before its name");
    assert.ok(has(scopes("business", line, "MID$("), "support.function"));
    assert.ok(has(scopes("business", "30 X=EXFN.SUM(1)", "EXFN."), "support.function"));
    assert.ok(has(scopes("business", "40 ! A NOTE", "NOTE"), "comment.line"));
    assert.ok(has(scopes("business", "50 REMARK=1", "REMARK"), "variable.other"), "REM needs a separator after it");
});

test("Color BASIC finds words only in capitals and never inside a name", () => {
    const line = "120 IFA=BTHEN10";
    assert.ok(has(scopes("colorbasic", line, "IF"), "keyword.control"));
    assert.ok(has(scopes("colorbasic", line, "A"), "variable.other"));
    assert.ok(has(scopes("colorbasic", line, "THEN"), "variable.other"), "THEN after B is part of the name BTHEN10");
    assert.ok(has(scopes("colorbasic", "30 IF SCORE > 5 THEN 100", "OR"), "variable.other"), "OR inside SCORE");
    assert.ok(!has(scopes("colorbasic", "40 print", "print"), "keyword"), "lowercase is not crunched");
    assert.ok(has(scopes("colorbasic", "50 GOSUB 100", "GO"), "keyword.control"));
    assert.ok(has(scopes("colorbasic", "50 GOSUB 100", "SUB"), "keyword.control"));
    assert.ok(has(scopes("colorbasic", "60 PRINT HEX$(255);STRING$(3,\"*\")", "HEX$"), "support.function"));
    assert.ok(has(scopes("colorbasic", "70 A=1 'NOTE", "NOTE"), "comment.line"));
    // The CoCo 3's Super Extended BASIC: its commands before every function, so LOCATE is not LOC and ATE.
    assert.ok(has(scopes("colorbasic", "80 LOCATE 1,2:WIDTH 80", "LOCATE"), "keyword.other"));
    // ERR and BRK are commands here, the second word of ON ERR GOTO and ON BRK GOTO, not MBASIC's ERR function.
    assert.ok(has(scopes("colorbasic", "90 ON ERR GOTO 100", "ERR"), "keyword.control"));
    assert.ok(has(scopes("colorbasic", "95 ON BRK GOTO 100", "BRK"), "keyword.control"));
    assert.ok(has(scopes("mbasic", "10 PRINT ERR", "ERR"), "support.function"), "MBASIC's ERR is still a function");
    assert.ok(has(scopes("colorbasic", "100 PRINT ERNO;ERLIN", "ERLIN"), "support.function"));
});

test("The Dragon's BASIC has DragonDOS's words and finds them as Color BASIC does", () => {
    const line = "10 ERROR GOTO 100:DSKINIT 1:PRINT ERL";
    assert.ok(has(scopes("dragonbasic", line, "ERROR"), "keyword.control"));
    assert.ok(has(scopes("dragonbasic", line, "GO"), "keyword.control"));
    assert.ok(has(scopes("dragonbasic", line, "DSKINIT"), "keyword.other"));
    assert.ok(has(scopes("dragonbasic", line, "ERL"), "support.function"));
    assert.ok(has(scopes("dragonbasic", "15 T=TIMER", "TIMER"), "support.function"));
    assert.ok(has(scopes("dragonbasic", "20 IFA=BTHEN10", "THEN"), "variable.other"), "THEN is part of BTHEN10");
    assert.ok(!has(scopes("dragonbasic", "30 WIDTH 40", "WIDTH"), "keyword"), "WIDTH is the CoCo 3's");
});

test("BBC BASIC finds words only in capitals, keeps small letters in names, and runs DATA to the line's end", () => {
    assert.ok(has(scopes("bbcbasic", "10 PRINT LEFT$(A$,2)", "PRINT"), "keyword.other"));
    assert.ok(has(scopes("bbcbasic", "10 PRINT LEFT$(A$,2)", "LEFT$("), "support.function"));
    assert.ok(has(scopes("bbcbasic", "20 FOR I%=1 TO 3", "FOR"), "keyword.control"));
    assert.ok(has(scopes("bbcbasic", "30 my_name%=2", "my_name%"), "variable.other"), "a name with small letters and _");
    assert.ok(!has(scopes("bbcbasic", "40 print", "print"), "keyword"), "lowercase is not tokenised");
    assert.ok(has(scopes("bbcbasic", "50 DATA 1,2:PRINT", "PRINT"), "string.unquoted.data"), "DATA runs to the end of the line");
    assert.ok(has(scopes("bbcbasic", "60 REM a note", "note"), "comment.line"));
    for (const name of ["COUNTER", "TIMER", "ENDING"]) {
        assert.ok(has(scopes("bbcbasic", `70 ${name}=1`, name), "variable.other"), `${name} is a name: its word is conditional`);
    }
    assert.ok(has(scopes("bbcbasic", "80 PRINT COUNT", "COUNT"), "keyword"), "COUNT alone is still a word");
    // PROC and FN take the whole name after them, keywords and all.
    assert.ok(has(scopes("bbcbasic", "90 PROCREM:PRINT 1", "PRINT"), "keyword.other"), "PROCREM is a name, not a remark");
    assert.ok(has(scopes("bbcbasic", "90 PROCREM:PRINT 1", "REM"), "entity.name.function"));
    assert.ok(has(scopes("bbcbasic", "100 X=FNTIME", "TIME"), "entity.name.function"), "FNTIME names a function");
    // Abbreviations: letters and a full stop are the first word in the table's order that starts with them.
    assert.ok(has(scopes("bbcbasic", "110 P. \"HELLO\"", "P."), "keyword.other"), "P. is PRINT");
    assert.ok(has(scopes("bbcbasic", "120 D. 1,2:PRINT", "PRINT"), "string.unquoted.data"), "D. is DATA, to the line's end");
    assert.ok(has(scopes("bbcbasic", "130 PR.\"HI\"", "PR."), "keyword.other"));
    assert.ok(has(scopes("bbcbasic", "135 PRINT &DEF", "DEF"), "constant.numeric"), "&DEF is a number, not DEF");
    assert.ok(has(scopes("bbcbasic", "135 X=&BEEF", "BEEF"), "constant.numeric"), "&BEEF is a number, not a name");
    // An abbreviated PROC takes its name too, so PRO.REM calls REM rather than starting a remark.
    assert.ok(has(scopes("bbcbasic", "140 PRO.REM:PRINT 1", "PRINT"), "keyword.other"), "PRO.REM is a call, not a remark");
    assert.ok(has(scopes("bbcbasic", "140 PRO.REM:PRINT 1", "REM"), "entity.name.function"));
    // A * where a statement starts is the MOS's to the line's end, as the tokeniser leaves it; elsewhere it multiplies.
    assert.ok(has(scopes("bbcbasic", "150 *KEY 0 LIST:RUN|M", "RUN"), "string.unquoted.command"), "a * command's words are not BASIC's");
    assert.ok(has(scopes("bbcbasic", "160 *LOAD SCREEN 7C00", "LOAD"), "string.unquoted.command"));
    assert.ok(has(scopes("bbcbasic", "170 IF A THEN *CAT", "CAT"), "string.unquoted.command"), "THEN starts a statement");
    assert.ok(has(scopes("bbcbasic", "180 X=1:*FX 15", "FX"), "string.unquoted.command"), "so does a colon");
    assert.ok(has(scopes("bbcbasic", "190 PRINT 5 *LEN A$", "LEN"), "support.function"), "a * in an expression multiplies");
    assert.ok(has(scopes("bbcbasic", "195 PRINT myTHEN *LEN A$", "LEN"), "support.function"), "myTHEN is one name");
    assert.ok(has(scopes("bbcbasic", "196 IF 1 TH. *KEY 0 PRINT:RUN|M", "RUN"), "string.unquoted.command"), "TH. is THEN");
    // A conditional word's abbreviation is not taken before a name character either, and @% is a name.
    assert.ok(!has(scopes("bbcbasic", "200 PRINT COU.X", "COU."), "keyword"), "COU.X is no COUNT");
    assert.ok(has(scopes("bbcbasic", "210 @%=&90A", "@%"), "variable.other"));
});

// The scopes of the first character of the nth occurrence of value on one of several lines, tokenized in turn so a
// rule such as the assembler's carries from line to line.
function linesScopes(dialect: string, lines: string[], line: number, value: string, occurrence = 0): string[] {
    const grammar = grammars.get(dialect);
    if (grammar === undefined) throw new Error(dialect);
    let stack = INITIAL;
    for (let index = 0; index < line; index++) stack = grammar.tokenizeLine(lines[index], stack).ruleStack;
    const text = lines[line];
    let start = -1;
    for (let count = 0; count <= occurrence; count++) start = text.indexOf(value, start + 1);
    assert.notEqual(start, -1, `Missing ${value} in ${text}`);
    const token = grammar.tokenizeLine(text, stack).tokens.find(item => item.startIndex <= start && item.endIndex > start);
    return token?.scopes ?? [];
}

test("BBC BASIC's assembler, from [ to ], highlights its mnemonics, registers, labels and comments", () => {
    const program = [
        "30 [OPT pass",
        "40 .loop LDA dest,X:STA &71,Y \\ copy X: INX",
        "50 lda (dest),Y:ASL A:ROR count:ORA #1 ; set A",
        "60 EQUB 1:BNE loop",
        "65 ASL ADDR:LDA &70,XX:INY",
        "66 . done RTS back:LDY &70,x junk:STX &71,y:EQUb 1",
        "67 LDAdest:RTSfoo:.restart:.install LDX &70,y",
        "70 ]:NEXT:X=LDA+1"
    ];
    const at = (line: number, value: string, occurrence = 0) => linesScopes("bbcbasic", program, line, value, occurrence);
    assert.ok(has(at(0, "OPT"), "keyword.other.mnemonic"));
    assert.ok(has(at(0, "pass"), "variable.other"), "an operand's names are BASIC's");
    assert.ok(has(at(1, "40"), "entity.name.label.line-number"), "the assembler goes on to the next line");
    assert.ok(has(at(1, "loop"), "entity.name.label"));
    assert.ok(has(at(1, "LDA"), "keyword.other.mnemonic"), "after a label");
    assert.ok(has(at(1, "X"), "variable.language.register"));
    assert.ok(has(at(1, "Y"), "variable.language.register"));
    assert.ok(has(at(1, "copy"), "comment.line.assembler"));
    assert.ok(has(at(1, "INX"), "keyword.other.mnemonic"), "a colon ends a comment");
    assert.ok(has(at(2, "lda"), "keyword.other.mnemonic"), "in small letters too");
    assert.ok(has(at(2, "A", 1), "variable.language.register"), "ASL A is the accumulator");
    assert.ok(has(at(2, "count"), "variable.other"));
    assert.ok(has(at(2, "ORA"), "keyword.other.mnemonic"), "ORA, not OR then A");
    assert.ok(has(at(2, "set"), "comment.line.assembler"), "; after an operand");
    assert.ok(has(at(3, "EQUB"), "keyword.other.mnemonic"));
    assert.ok(has(at(3, "loop"), "variable.other"));
    assert.ok(has(at(4, "A", 1), "variable.language.register"), "ASL ADDR is ASL A");
    assert.ok(has(at(4, "DDR"), "comment.line.assembler"), "the rest of the statement is skipped");
    assert.ok(has(at(4, "XX"), "variable.language.register"));
    assert.ok(has(at(4, "X:"), "comment.line.assembler"), "after the register too");
    assert.ok(has(at(4, "INY"), "keyword.other.mnemonic"), "a colon ends what is skipped");
    assert.ok(has(at(5, "done"), "entity.name.label"));
    assert.ok(has(at(5, "RTS"), "keyword.other.mnemonic"), "after a label");
    assert.ok(has(at(5, "back"), "comment.line.assembler"), "an implied instruction reads nothing after it");
    assert.ok(has(at(5, "LDY"), "keyword.other.mnemonic"));
    assert.ok(has(at(5, "x"), "variable.language.register"), "LDY takes its register in either case");
    assert.ok(has(at(5, "junk"), "comment.line.assembler"));
    assert.ok(has(at(5, "y"), "variable.language.register"), "so does STX");
    assert.ok(!has(at(5, "EQUb"), "keyword.other.mnemonic"), "EQU takes a capital letter");
    assert.ok(has(at(6, "LDA"), "keyword.other.mnemonic"), "the first three letters, whatever follows them");
    assert.ok(has(at(6, "dest"), "variable.other"), "LDAdest is LDA dest");
    assert.ok(has(at(6, "RTS"), "keyword.other.mnemonic"));
    assert.ok(has(at(6, "foo"), "comment.line.assembler"));
    assert.ok(has(at(6, "start"), "entity.name.label"), "a label is read whole, STA inside it or not");
    assert.ok(has(at(6, "stall"), "entity.name.label"));
    assert.ok(has(at(6, "LDX"), "keyword.other.mnemonic"), "after a label read whole");
    assert.ok(has(at(6, "y"), "variable.language.register"));
    assert.ok(!has(scopes("bbcbasic", "10 [ASL ABS(x)", "ABS"), "variable.language.register"), "ABS is a keyword, not the accumulator");
    assert.ok(!has(scopes("bbcbasic", "10 [ROL AB.(x)", "AB."), "variable.language.register"), "nor its abbreviation");
    assert.ok(has(scopes("bbcbasic", "10 [ROL A", "A"), "variable.language.register"), "A alone is");
    assert.ok(has(at(7, "]"), "punctuation.section.assembler.end"));
    assert.ok(has(at(7, "NEXT"), "keyword.control"), "BASIC again after ]");
    assert.ok(has(at(7, "LDA"), "variable.other"), "outside the assembler LDA is a name");
    assert.ok(!has(at(7, "NEXT"), "meta") && !has(at(7, "LDA"), "keyword.other.mnemonic"));
    assert.ok(has(scopes("bbcbasic", "10 PRINT LDA", "LDA"), "variable.other"), "no [, no assembler");
});

test("MBASIC finds reserved words only set apart from names", () => {
    const line = "20 WHILE PRINTER.COUNT% MOD 2 = 0 XOR A \\ 3: PRINT FNA(2);USR1(0);MID$(B$,1,1): WEND";
    assert.ok(has(scopes("mbasic", line, "WHILE"), "keyword.control"));
    assert.ok(has(scopes("mbasic", line, "PRINTER"), "variable.other"), "PRINT inside PRINTER");
    assert.ok(!has(scopes("mbasic", line, "COUNT"), "keyword"), "the name holds a dot and ends in %");
    assert.ok(has(scopes("mbasic", line, "MOD"), "keyword.operator"));
    assert.ok(has(scopes("mbasic", line, "XOR"), "keyword.operator"));
    assert.ok(has(scopes("mbasic", "50 REMAIN=1:PRINT REMAIN", "REMAIN"), "variable.other"), "REM needs a separator after it");
    assert.ok(has(scopes("mbasic", "60 X=1 ' A NOTE", "NOTE"), "comment.line"), "an apostrophe is a remark");
    assert.ok(has(scopes("mbasic", "70 REM A NOTE", "NOTE"), "comment.line"));
    assert.ok(has(scopes("mbasic", line, "\\"), "keyword.operator"));
    assert.ok(has(scopes("mbasic", line, "PRINT", 1), "keyword.other"));
    assert.ok(has(scopes("mbasic", line, "FN"), "support.function"), "FN before its name");
    assert.ok(has(scopes("mbasic", line, "USR"), "support.function"), "USR before its number");
    assert.ok(has(scopes("mbasic", line, "MID$("), "support.function"));
    assert.ok(has(scopes("mbasic", line, "WEND"), "keyword.control"));
    assert.ok(has(scopes("mbasic", "30 FORI=1TO 9", "FORI"), "variable.other"), "FOR must be set apart");
    assert.ok(has(scopes("mbasic", "40 A=1 'NOTE", "NOTE"), "comment.line"));
});

test("PET BASIC highlights its own words, BASIC 4's disk commands too, but not in strings, DATA or REM", () => {
    assert.ok(has(scopes("cbmbasic", "10 INPUT#1,A$", "INPUT#"), "keyword"), "INPUT# is one word");
    assert.ok(has(scopes("cbmbasic", "20 DOPEN#2,\"DATA\",D0", "DOPEN"), "keyword"));
    assert.ok(has(scopes("cbmbasic", "30 DIRECTORY D0", "DIRECTORY"), "keyword"));
    assert.ok(has(scopes("cbmbasic", "40 PRINT \"DIRECTORY\"", "DIRECTORY"), "string.quoted"));
    assert.ok(has(scopes("cbmbasic", "50 DATA DOPEN, 2: END", "DOPEN"), "string.unquoted.data"));
    assert.ok(has(scopes("cbmbasic", "50 DATA DOPEN, 2: END", "END"), "keyword.control"), "a colon ends DATA");
    assert.ok(has(scopes("cbmbasic", "60 REM DIRECTORY", "DIRECTORY"), "comment.line"));
});

test("BASIC 7.0 highlights its own words, one byte or two, but not in strings or REM", () => {
    assert.ok(has(scopes("basic7", "10 DO WHILE A<5", "WHILE"), "keyword"), "WHILE is one of BASIC 7.0's two-byte words");
    assert.ok(has(scopes("basic7", "20 GRAPHIC 1,1", "GRAPHIC"), "keyword"));
    assert.ok(has(scopes("basic7", "30 X=POINTER(A$)", "POINTER"), "keyword"), "a two-byte function");
    assert.ok(has(scopes("basic7", "40 DIRECTORY", "DIRECTORY"), "keyword"), "BASIC 7.0's own DIRECTORY");
    assert.ok(has(scopes("basic7", "50 SLOW: FAST", "FAST"), "keyword"));
    assert.ok(!has(scopes("cbmbasic", "50 SLOW: FAST", "FAST"), "keyword"), "FAST is BASIC 7.0's alone");
    assert.ok(has(scopes("basic7", "60 PRINT \"GRAPHIC\"", "GRAPHIC"), "string.quoted"));
    assert.ok(has(scopes("basic7", "70 REM GRAPHIC", "GRAPHIC"), "comment.line"));
});

test("Atari BASIC finds statement names where statements start, and operator and function words outside names", () => {
    const line = "10 IF X=1 THEN PRINT TOTAL:NOTE 1,A,B";
    assert.ok(has(scopes("atari", line, "10"), "entity.name.label.line-number"));
    assert.ok(has(scopes("atari", line, "IF"), "keyword.control"));
    assert.ok(has(scopes("atari", line, "THEN"), "keyword.control"));
    assert.ok(has(scopes("atari", line, "PRINT"), "keyword.other"), "a statement after THEN");
    assert.ok(has(scopes("atari", line, "TOTAL"), "variable.other"), "TO inside TOTAL");
    assert.ok(has(scopes("atari", line, "NOTE"), "keyword.other"), "a statement after a colon");
    assert.ok(has(scopes("atari", "20 X=NOTE1+1", "NOTE1"), "variable.other"), "NOT inside NOTE1, and NOTE is no statement here");
    assert.ok(has(scopes("atari", "30 PRINTER=1", "PRINT"), "keyword.other"), "PRINTER=1 is PRINT ER=1");
    assert.ok(has(scopes("atari", "30 PRINTER=1", "ER"), "variable.other"));
    assert.ok(has(scopes("atari", "40 PR.\"HI\":G.10", "PR."), "keyword.other"), "an abbreviated statement");
    assert.ok(has(scopes("atari", "40 PR.\"HI\":G.10", "G."), "keyword.control"), "G. is GOTO");
    assert.ok(has(scopes("atari", "50 FOR I=1 TO 10 STEP 2", "FOR"), "keyword.control"));
    assert.ok(has(scopes("atari", "50 FOR I=1 TO 10 STEP 2", "TO"), "keyword.control"));
    assert.ok(has(scopes("atari", "50 FOR I=1 TO 10 STEP 2", "STEP"), "keyword.control"));
    assert.ok(has(scopes("atari", "60 FOR I=1TO10", "TO"), "keyword.control"), "after a number BASIC wants an operator");
    assert.ok(has(scopes("atari", "70 X=PEEK(712) AND NOT Y", "PEEK"), "support.function"));
    assert.ok(has(scopes("atari", "70 X=PEEK(712) AND NOT Y", "AND"), "keyword.operator"));
    assert.ok(has(scopes("atari", "70 X=PEEK(712) AND NOT Y", "NOT"), "keyword.operator"));
    assert.ok(has(scopes("atari", "80 A$=STR$(5)", "STR$"), "support.function"));
    assert.ok(has(scopes("atari", "90 ON X GOTO 100,200", "GOTO"), "keyword.control"), "GOTO in ON");
    assert.ok(has(scopes("atari", "100 GO TO 10", "GO TO"), "keyword.control"));
    assert.ok(has(scopes("atari", "110 ? \"HI\"", "?"), "keyword.other"), "? is PRINT");
    assert.ok(has(scopes("atari", "120 X=1:REM A:PRINT", "PRINT"), "comment.line"), "REM runs to the end of the line");
    assert.ok(has(scopes("atari", "130 . A NOTE", "NOTE"), "comment.line"), "a dot alone is REM");
    assert.ok(has(scopes("atari", "140 DATA 1,2:PRINT", "PRINT"), "string.unquoted.data"), "DATA runs to the end of the line");
    assert.ok(has(scopes("atari", "150 COLOR 1:PLOT 5,5:DRAWTO 10,10", "DRAWTO"), "keyword.other"));
    assert.ok(has(scopes("atari", "    PRINT \"NO NUMBER\"", "PRINT"), "keyword.other"), "a line with no number");
});

test("TI BASIC finds its words only as whole words", () => {
    const line = "10 IF SCORE>1 THEN 20 ELSE 30";
    assert.ok(has(scopes("tibasic", line, "10"), "entity.name.label.line-number"));
    assert.ok(has(scopes("tibasic", line, "IF"), "keyword.control"));
    assert.ok(has(scopes("tibasic", line, "SCORE"), "variable.other"));
    assert.ok(has(scopes("tibasic", line, "ELSE"), "keyword.control"));
    assert.ok(has(scopes("tibasic", "20 GO TO 10", "GO"), "keyword.control"));
    assert.ok(has(scopes("tibasic", "20 GO TO 10", "TO"), "keyword.control"));
    assert.ok(has(scopes("tibasic", "20 GOSUB 10", "GOSUB"), "keyword.control"));
    assert.ok(has(scopes("tibasic", "30 THENCE=1", "THENCE"), "variable.other"));
    assert.ok(has(scopes("tibasic", "30 PRINT_=1", "PRINT_"), "variable.other"), "_ is a name's");
    assert.ok(has(scopes("tibasic", "30 TO$=\"A\"", "TO$"), "variable.other"), "a word and $ is a name");
    assert.ok(has(scopes("tibasic", "30 @X=1", "@X"), "variable.other"), "a name may start with @");
    assert.ok(has(scopes("tibasic", "30 A[1]=1", "A[1]"), "variable.other"), "brackets are a name's");
    assert.ok(has(scopes("tibasic", "30 PRINT @X", "@X"), "variable.other"), "and is one where it is read");
    assert.ok(has(scopes("tibasic", "GOTO @again", "@again"), "entity.name.label"));
    assert.ok(has(scopes("tibasic", "GOTO @again", "GOTO"), "keyword.control"));
    assert.ok(has(scopes("tibasic", "ON X GO SUB 10,@again", "@again"), "entity.name.label"));
    assert.ok(has(scopes("tibasic", "IF A THEN @one ELSE @two", "@two"), "entity.name.label"));
    assert.ok(has(scopes("tibasic", "IF A THEN @one ELSE @two", "ELSE"), "keyword.control"));
    assert.ok(has(scopes("tibasic", "30 X=1e5", "e5"), "variable.other"), "only a capital E is an exponent's");
    assert.ok(has(scopes("tibasic", "30 FOR I=1TO 9", "TO"), "keyword.control"), "a number ends at a letter");
    assert.ok(has(scopes("tibasic", "30 A$=B$&SEG$(C$,1,2)", "&"), "keyword.operator"), "& is no remark");
    assert.ok(has(scopes("tibasic", "30 A$=B$&SEG$(C$,1,2)", "SEG$"), "support.function"));
    assert.ok(has(scopes("tibasic", "30 CALL SCREEN(3)", "CALL"), "keyword.other"));
    assert.ok(has(scopes("tibasic", "30 CALL SCREEN(3)", "SCREEN"), "entity.name.function"));
    assert.ok(has(scopes("tibasic", "30 REMARK=1", "REMARK"), "variable.other"));
    assert.ok(has(scopes("tibasic", "30 REM hi", "hi"), "comment.line"));
    assert.ok(has(scopes("tibasic", "30 DATA A:B", "B"), "string.unquoted.data"), "DATA is all of its line");
    assert.ok(has(scopes("tibasic", "30 LIST=1", "LIST"), "variable.other"), "a command is no word of a program's");
});

test("SmartBASIC finds its words only as whole words", () => {
    const line = "10 IF SCORE>1 THEN PRINT TOTAL:GOTO 20";
    assert.ok(has(scopes("smartbasic", line, "10"), "entity.name.label.line-number"));
    assert.ok(has(scopes("smartbasic", line, "IF"), "keyword.control"));
    assert.ok(has(scopes("smartbasic", line, "SCORE"), "variable.other"), "OR inside SCORE");
    assert.ok(has(scopes("smartbasic", line, "THEN"), "keyword.control"));
    assert.ok(has(scopes("smartbasic", line, "PRINT"), "keyword.other"));
    assert.ok(has(scopes("smartbasic", line, "TOTAL"), "variable.other"), "TO inside TOTAL");
    assert.ok(has(scopes("smartbasic", line, "GOTO"), "keyword.control"));
    assert.ok(has(scopes("smartbasic", "20 GO TO 10", "GO"), "variable.other"), "GOTO is one word");
    assert.ok(has(scopes("smartbasic", "30 FORI=1TO 9", "FORI"), "variable.other"), "FOR must be set apart");
    assert.ok(has(scopes("smartbasic", "30 FORI=1TO 9", "TO"), "keyword.control"), "a number ends at a letter");
    assert.ok(has(scopes("smartbasic", "35 IF X=1THEN 60", "THEN"), "keyword.control"));
    assert.ok(has(scopes("smartbasic", "35 A1TO=2", "A1TO"), "variable.other"), "a name's digits are part of it");
    assert.ok(has(scopes("smartbasic", "36 PRINT.5", "PRINT"), "keyword.other"), "a full stop ends a word");
    assert.ok(has(scopes("smartbasic", "37 X=USR1(2)", "USR1"), "variable.other"), "USR1 is a name");
    assert.ok(has(scopes("smartbasic", "38 PRINT 1D2", "D2"), "variable.other"), "no D exponent");
    assert.ok(has(scopes("smartbasic", "10REM hi", "hi"), "comment.line"), "REM right after the line number");
    assert.ok(has(scopes("smartbasic", "40 A$=LEFT$(B$,2)+CHR$(65)", "LEFT$"), "support.function"));
    assert.ok(has(scopes("smartbasic", "40 A$=LEFT$(B$,2)+CHR$(65)", "CHR$"), "support.function"));
    assert.ok(has(scopes("smartbasic", "50 N%=ERRNUM(0)", "N%"), "variable.other"));
    assert.ok(has(scopes("smartbasic", "50 N%=ERRNUM(0)", "ERRNUM"), "support.function"));
    assert.ok(has(scopes("smartbasic", "55 PRINT TAB(5);SPC(2)", "TAB"), "support.function"));
    assert.ok(has(scopes("smartbasic", "55 PRINT TAB(5);SPC(2)", "SPC"), "support.function"));
    assert.ok(has(scopes("smartbasic", "60 ONERR GOTO 100", "ONERR"), "keyword.control"));
    assert.ok(has(scopes("smartbasic", "70 DEF FNA(X)=X*2:Y=FNA(3)", "FNA", 1), "support.function"), "FN before its name");
    assert.ok(has(scopes("smartbasic", "80 X=1:REM A:PRINT", "PRINT"), "comment.line"), "REM runs to the end of the line");
    assert.ok(has(scopes("smartbasic", "90 REMAIN=1", "REMAIN"), "variable.other"), "REM needs a separator after it");
    assert.ok(has(scopes("smartbasic", "100 & HELLO:PRINT", "PRINT"), "comment.line"), "& keeps the rest of the line");
    assert.ok(has(scopes("smartbasic", "110 DATA 1,2:PRINT", "PRINT"), "keyword.other"), "a colon ends DATA");
    assert.ok(has(scopes("smartbasic", "120 ? \"HI\"", "?"), "keyword.other"), "? is PRINT");
    assert.ok(has(scopes("smartbasic", "130 HCOLOR = 3:HPLOT 0,0 TO 9,9", "HPLOT"), "keyword.other"));
    assert.ok(has(scopes("smartbasic", "140 PR #1:IN #0", "PR"), "keyword.other"));
    assert.ok(has(scopes("smartbasic", "150 X=PEEK(5) AND NOT Y", "AND"), "keyword.operator"));
    assert.ok(has(scopes("smartbasic", "150 X=PEEK(5) AND NOT Y", "NOT"), "keyword.operator"));
});

test("BASIC labels have label scopes", () => {
    assert.ok(has(scopes("applesoft", "loop:", "loop"), "entity.name.label"));
    assert.ok(has(scopes("level2", "  @done", "@done"), "entity.name.label"));
    assert.ok(has(scopes("applesoft", "    GOSUB @done", "@done"), "entity.name.label"));
});

test("BASIC remarks, strings, DATA and escapes have their scopes", () => {
    assert.ok(has(scopes("applesoft", "10 REM HELLO: PRINT", "PRINT"), "comment.line"), "REM runs to the end of the line");
    assert.ok(has(scopes("level2", "10 A=1 'note", "note"), "comment.line"));
    assert.ok(has(scopes("applesoft", "10 PRINT \"GOTO {CTRL-D}\"", "GOTO"), "string.quoted"));
    assert.ok(has(scopes("applesoft", "10 PRINT \"{CTRL-D}CATALOG\"", "{CTRL-D}"), "constant.character.escape"));
    assert.ok(has(scopes("applesoft", "10 DATA 1, PRINT: END", "PRINT"), "string.unquoted.data"));
    assert.ok(has(scopes("applesoft", "10 DATA 1, PRINT: END", "END"), "keyword.control"), "a colon ends DATA");
});

test("TI Extended BASIC has statements between ::, ! remarks and subprograms", () => {
    const line = "10 IF SCORE>1 THEN PRINT \"HI\":: GOTO 30 ELSE A=PI ! PRINT :: X";
    assert.ok(has(scopes("tiextendedbasic", line, "IF"), "keyword.control"));
    assert.ok(has(scopes("tiextendedbasic", line, "SCORE"), "variable.other"));
    assert.ok(has(scopes("tiextendedbasic", line, "PRINT"), "keyword.other"));
    assert.ok(has(scopes("tiextendedbasic", line, "::"), "punctuation.separator.statement"));
    assert.ok(has(scopes("tiextendedbasic", line, "GOTO"), "keyword.control"));
    assert.ok(has(scopes("tiextendedbasic", line, "PI"), "support.function"));
    assert.ok(has(scopes("tiextendedbasic", line, "!"), "comment.line"));
    assert.ok(has(scopes("tiextendedbasic", line, "PRINT", 1), "comment.line"), "! is a remark to the line's end");
    assert.ok(has(scopes("tiextendedbasic", "20 PRINT \"A!\":B", "B"), "variable.other"), "a ! in a string is its text");
    assert.ok(has(scopes("tiextendedbasic", "20 PRINT A:B", ":"), "punctuation.separator"));
    assert.ok(!has(scopes("tiextendedbasic", "20 PRINT A:B", ":"), "punctuation.separator.statement"), ": is PRINT's");
    assert.ok(has(scopes("tiextendedbasic", "20 ON ERROR @wrong", "@wrong"), "entity.name.label"));
    assert.ok(has(scopes("tiextendedbasic", "20 RETURN @again", "@again"), "entity.name.label"));
    assert.ok(has(scopes("tiextendedbasic", "20 PRINT USING @form:A", "@form"), "entity.name.label"));
    assert.ok(has(scopes("tiextendedbasic", "20 PRINT USING @form:A", "USING"), "keyword.other"));
    assert.ok(has(scopes("tiextendedbasic", "20 PRINT USING 100:A", "A"), "variable.other"));
    assert.ok(has(scopes("tiextendedbasic", "20 PRINT USING @F$:A", "@F$"), "variable.other"), "a string has the format");
    assert.ok(has(scopes("tiextendedbasic", "20 IF A THEN @X=5 ELSE @X$=\"A\"", "@X"), "variable.other"), "THEN takes a statement");
    assert.ok(has(scopes("tiextendedbasic", "20 IF A THEN @X=5 ELSE @X$=\"A\"", "@X$"), "variable.other"));
    assert.ok(has(scopes("tiextendedbasic", "20 IF A THEN @one ELSE @two", "@one"), "entity.name.label"));
    assert.ok(has(scopes("tiextendedbasic", "20 IF A THEN @one ELSE @two ! X", "@two"), "entity.name.label"));
    assert.ok(has(scopes("tiextendedbasic", "20 RESTORE @one", "RESTORE"), "keyword.other"));
    assert.ok(has(scopes("tiextendedbasic", "20 ON A GO SUB 100,@two", "@two"), "entity.name.label"));
    assert.ok(has(scopes("tiextendedbasic", "20 GO SUB draw", "SUB"), "keyword.control"));
    assert.ok(has(scopes("tiextendedbasic", "20 GO SUB draw", "draw"), "variable.other"), "as in GOSUB draw");
    assert.ok(has(scopes("tiextendedbasic", "20 RUN \"DSK1.A\"", "RUN"), "keyword.control"));
    assert.ok(has(scopes("tiextendedbasic", "30 IMAGE ## :: ! X", "X"), "string.unquoted.data"), "IMAGE is all of its line");
    assert.ok(has(scopes("tiextendedbasic", "30 DATA A::B", "B"), "string.unquoted.data"), "DATA is too");
    assert.ok(has(scopes("tiextendedbasic", "30 CALL DRAW_1(3)", "DRAW_1"), "entity.name.function"));
    assert.ok(has(scopes("tiextendedbasic", "30 SUB DRAW_1(X)", "SUB"), "keyword.control"));
    assert.ok(has(scopes("tiextendedbasic", "30 SUB DRAW_1(X)", "DRAW_1"), "entity.name.function"));
    assert.ok(has(scopes("tiextendedbasic", "30 GO SUB 100", "SUB"), "keyword.control"));
    assert.ok(has(scopes("tiextendedbasic", "30 SUBEND", "SUBEND"), "keyword.control"));
    assert.ok(has(scopes("tiextendedbasic", "30 SUBENDS=1", "SUBENDS"), "variable.other"));
    assert.ok(has(scopes("tiextendedbasic", "30 A$=RPT$(\"*\",MAX(1,2))", "RPT$"), "support.function"));
    assert.ok(has(scopes("tiextendedbasic", "30 A$=RPT$(\"*\",MAX(1,2))", "MAX"), "support.function"));
    assert.ok(has(scopes("tiextendedbasic", "30 LIST=1", "LIST"), "keyword.other"), "a command is no name here");
});

test("MSX BASIC's words are found in names, as its ROM finds them", () => {
    assert.ok(has(scopes("msx", "10 SCREEN 1:SPRITE$(0)=A$", "SCREEN"), "keyword.other"));
    assert.ok(has(scopes("msx", "10 SCREEN 1:SPRITE$(0)=A$", "A$"), "variable.other"));
    assert.ok(has(scopes("msx", "20 A$=STRING$(3,65)", "STRING$"), "support.function"), "not STRIG or TO");
    assert.ok(has(scopes("msx", "20 A=STICK(0)", "STICK"), "support.function"));
    assert.ok(has(scopes("msx", "20 SCORE=1", "OR"), "keyword.operator"));
    assert.ok(has(scopes("msx", "20 A=&HDEF", "&HDEF"), "constant.numeric"), "not DEF");
    assert.ok(has(scopes("msx", "20 GOTO 10 'NOTE", "'NOTE"), "comment"));
});

test("Spectrum BASIC's words stand alone, with or without their spaces", () => {
    assert.ok(has(scopes("spectrum", "10 GO TO 20", "GO TO"), "keyword.control"));
    assert.ok(has(scopes("spectrum", "10 goto 20", "goto"), "keyword.control"));
    assert.ok(has(scopes("spectrum", "10 LET total=1", "total"), "variable.other"), "not TO");
    assert.ok(has(scopes("spectrum", "10 LET a$=INKEY$", "INKEY$"), "support.function"), "not IN");
    assert.ok(has(scopes("spectrum", "10 DEF FN a(x)=x", "DEF FN"), "keyword.other"));
    assert.ok(has(scopes("spectrum", "10 FOR a=1TO 9", "TO"), "keyword.control"));
    assert.ok(has(scopes("spectrum", "10 OPEN #4,\"p\"", "OPEN #"), "keyword.other"));
    assert.ok(has(scopes("spectrum", "10 DATA 1,SIN x,\"a\"", "SIN"), "support.function"), "DATA has expressions");
    assert.ok(!has(scopes("spectrum", "10 PRINT 'a", "'"), "comment"), "' starts a new line");
    assert.ok(has(scopes("spectrum", "10 REM GO TO", "GO TO"), "comment"));
});

test("ZX81 BASIC's words stand alone, ** among them", () => {
    assert.ok(has(scopes("zx81", "10 GOTO 20", "GOTO"), "keyword.control"));
    assert.ok(has(scopes("zx81", "10 LET TOTAL=1", "TOTAL"), "variable.other"), "not TO");
    assert.ok(has(scopes("zx81", "10 LET A=RND**2", "RND"), "support.function"));
    assert.ok(has(scopes("zx81", "10 LET A=RND**2", "**"), "keyword.operator"));
    assert.ok(has(scopes("zx81", "10 LET A$=INKEY$", "INKEY$"), "support.function"));
    assert.ok(has(scopes("zx81", "10 UNPLOT 1,2", "UNPLOT"), "keyword.other"), "not PLOT");
    assert.ok(has(scopes("zx81", "10 LET DATA=1", "DATA"), "variable.other"), "it has no DATA");
    assert.ok(has(scopes("zx81", "10 REM GOTO", "GOTO"), "comment"));
});

test("Locomotive BASIC's words stand alone, and its names, numbers and commands are its own", () => {
    assert.ok(has(scopes("locomotive", "10 GO TO 20", "GO TO"), "keyword.control"));
    assert.ok(has(scopes("locomotive", "10 goto 20", "goto"), "keyword.control"));
    assert.ok(has(scopes("locomotive", "10 total.to%=1", "total.to%"), "variable.other"), "not TO");
    assert.ok(has(scopes("locomotive", "10 a$=INKEY$", "INKEY$"), "support.function"), "not INKEY");
    assert.ok(has(scopes("locomotive", "10 a=FNsquare(3)", "FN"), "support.function"));
    assert.ok(has(scopes("locomotive", "10 FOR a=1TO 9", "TO"), "keyword.control"));
    assert.ok(has(scopes("locomotive", "10 ON ERROR GOTO 0", "ON ERROR GOTO 0"), "keyword.control"));
    assert.ok(has(scopes("locomotive", "10 ON ERROR GOTO 100", "100"), "constant.numeric"));
    assert.ok(has(scopes("locomotive", "10 a=&BB06+&X101", "&BB06"), "constant.numeric.hex"));
    assert.ok(has(scopes("locomotive", "10 a=&BB06+&X101", "&X101"), "constant.numeric.hex"));
    assert.ok(has(scopes("locomotive", "10 |DIR,\"*.BAS\"", "|DIR"), "entity.name.function"));
    assert.ok(has(scopes("locomotive", "10 DATA GOTO,1:PRINT", "GOTO"), "string.unquoted.data"));
    assert.ok(has(scopes("locomotive", "10 a=1 'NOTE", "'NOTE"), "comment"));
});

test("Altair BASIC's versions color the words and names each has", () => {
    const line = "10 FOR I=1 TO 3:PRINT A1:NEXT I";
    for (const dialect of ["altair4k", "altair8k", "altairextended", "altairdisk"]) {
        assert.ok(has(scopes(dialect, line, "FOR"), "keyword.control"), dialect);
        assert.ok(has(scopes(dialect, line, "PRINT"), "keyword.other"), dialect);
        assert.ok(has(scopes(dialect, line, "A1"), "variable.other"), dialect);
    }

    assert.ok(has(scopes("altair8k", "20 A$=CHR$(7)", "CHR$"), "support.function"));
    assert.ok(!has(scopes("altair4k", "20 A$=CHR$(7)", "CHR$"), "support.function"), "4K BASIC has no strings");
    assert.ok(has(scopes("altair8k", "20 OUT 1,2", "OUT"), "keyword.other"));
    assert.ok(has(scopes("altairextended", "20 B#=STRING$(3,65)", "STRING$"), "support.function"), "not ST and RING$");
    assert.ok(has(scopes("altairextended", "20 B%=C MOD 2", "MOD"), "keyword.operator"));
    assert.ok(has(scopes("altairdisk", "20 MOUNT 0", "MOUNT"), "keyword.other"));
    assert.ok(has(scopes("altairdisk", "20 A=DSKF(0)", "DSKF"), "support.function"));
    assert.ok(!has(scopes("altairextended", "20 MOUNT 0", "MOUNT"), "keyword.other"), "Extended BASIC has no files");
    assert.ok(has(scopes("altairdisk", "20 A=1 'NOTE", "'NOTE"), "comment"));
});
