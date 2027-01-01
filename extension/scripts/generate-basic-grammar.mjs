// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// Generates the BASIC grammars from the reserved word tables in Retrocore.Basic, which a test checks against the
// ROMs. Each dialect's words are tried in token order at every position, as the ROM's tokenizer tries them, so a
// word inside a name (OR in SCORE) is highlighted where BASIC finds it. Business BASIC takes a word only between
// separators, so its words are highlighted only there, as are MBASIC's, which must be set apart from names, and
// SmartBASIC's and the TI BASICs', which take a whole word and then look it up. Atari
// BASIC takes a statement's name only where a statement starts (atariGrammar says how).

import { readFileSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { writeGenerated } from "./generated-file.mjs";

const extension = resolve(dirname(fileURLToPath(import.meta.url)), "..");
const library = resolve(extension, "..", "src", "Retrocore.Basic");

// A table's words, without the placeholders Business BASIC's and MBASIC's lists keep empty, and C#'s escapes undone.
function keywords(file, field = "s_keywords") {
    const source = readFileSync(resolve(library, file), "utf8");
    const table = new RegExp(`${field}\\s*=\\s*\\[([\\s\\S]*?)\\];`).exec(source);
    if (table === null) throw new Error(`No ${field} table in ${file}.`);
    return [...table[1].matchAll(/"((?:[^"\\]|\\.)*)"/g)].map(match => match[1].replace(/\\(.)/g, "$1"))
        .filter(word => word.length > 0);
}

const flow = new Set(["END", "FOR", "NEXT", "GOTO", "RUN", "IF", "GOSUB", "RETURN", "STOP", "ON", "THEN", "TO", "STEP",
    "ELSE", "ONERR", "RESUME", "POP", "CONT", "ERROR", "GO", "SUB", "WHILE", "WEND"]);
const operators = new Set(["+", "-", "*", "/", "^", "[", "AND", "OR", "NOT", ">", "=", "<", "MOD", "DIV", "#", "<>", ">=",
    "<=", "XOR", "EQV", "IMP", "\\"]);
const functions = new Set(["SGN", "INT", "ABS", "USR", "FRE", "PDL", "POS", "SQR", "RND", "LOG", "EXP", "COS", "SIN",
    "TAN", "ATN", "PEEK", "LEN", "VAL", "ASC", "INP", "CVI", "CVS", "CVD", "EOF", "LOC", "LOF", "CINT", "CSNG", "CDBL",
    "FIX", "ERL", "ERR", "MEM", "POINT", "VARPTR", "INSTR", "FN", "SCRN", "RNDX", "HPOS", "VPOS", "ERRLIN", "KBD",
    "EXFN.", "EXFN%.", "LPOS", "LPEEK", "BUTTON", "HPOINT", "ERNO", "ERLIN"]);

const escape = text => text.replace(/[\\^$.*+?()[\]{}|]/g, "\\$&");

// A word as the tokenizer matches it: GOTO may have spaces between GO and TO; AppleSoft's AT is not taken before N
// (ATN) or O (A TO).
function pattern(word) {
    if (word === "GOTO") return "G\\s*O\\s*T\\s*O";
    if (word === "AT") return "AT(?![NnOo])";
    return escape(word);
}

// A Business BASIC or MBASIC word, which needs a separator before it, and after it too unless it ends in one, as ( or
// . does; FN is taken before its function's name, as in FNA(2), and MBASIC's USR before its number, as in USR1(X).
// An operator needs no separator.
const before = "(?<![A-Za-z0-9.])";
const after = "(?![A-Za-z0-9.])";
// SmartBASIC's words are written as they are (literal): its GOTO is one word, so GO TO is not GOTO. A word there is
// letters, then letters and digits, so a number's digits or a full stop may be next to one, as in 1TO or PRINT.5; a
// name such as A1TO is matched whole by the name pattern at its first letter, before TO could be. Only FN is taken
// before a name (FNA); USR1 is a name.
const smartWord = ["(?<![A-Za-z])", "(?![A-Za-z0-9])"];
// TI BASIC's are literal too, and any character of a name's belongs to the word, and $ at its end: PRINT_ and TO$ are
// names. GO TO is two of its words, as GO SUB is.
const tiWord = ["(?<![A-Za-z@\\[\\]\\\\_])", "(?![A-Za-z0-9@\\[\\]\\\\_$])"];
const tiName = "[A-Za-z@\\[\\]\\\\_][A-Za-z0-9@\\[\\]\\\\_]*";
// Spectrum BASIC's and ZX81 BASIC's stand alone as SmartBASIC's do, $ after them included, and a space in one may be left out or be more.
const spectrumWord = ["(?<![A-Za-z])", "(?![A-Za-z0-9$])"];
// Locomotive BASIC's may have a $ after them, but not a full stop, which names hold.
const locomotiveWord = ["(?<![A-Za-z.])", "(?![A-Za-z0-9.])"];
const spacedPattern = (word, [wordBefore, wordAfter]) => `${/^[A-Z]/.test(word) ? wordBefore : ""}${escape(word).replaceAll(" ", "\\s*")}${/[A-Z0-9]$/.test(word) && !(word === "FN" && wordAfter === locomotiveWord[1]) ? wordAfter : ""}`;
function separated(word, literal = null) {
    if (literal === spectrumWord || literal === locomotiveWord) return spacedPattern(word, literal);
    if (literal !== null) {
        const [wordBefore, wordAfter] = literal;
        if (!/^[A-Za-z]/.test(word)) return escape(word);
        return word === "FN" ? `${wordBefore}FN` : `${wordBefore}${escape(word)}${/[A-Za-z0-9]$/.test(word) ? wordAfter : ""}`;
    }

    if (!/^[A-Za-z]/.test(word)) return pattern(word);
    return /[A-Za-z0-9$]$/.test(word) && word !== "FN" && word !== "USR" ? `${before}${pattern(word)}${after}` : `${before}${pattern(word)}`;
}

// TI BASIC's or Extended BASIC's words from a token up, without the separators and the ! of a remark.
function tiWords(file, first) {
    const source = readFileSync(resolve(library, file), "utf8");
    const table = /s_words\s*=\s*\[([\s\S]*?)\];/.exec(source);
    if (table === null) throw new Error(`No s_words in ${file}.`);
    return [...table[1].matchAll(/\("([^"]+)", 0x([0-9A-F]{2})\)/g)]
        .filter(match => parseInt(match[2], 16) >= first && !/^(?:[:;,()!]|::)$/.test(match[1]))
        .map(match => match[1]);
}

// BBC BASIC's keyword table: each word in the order the tokeniser searches it, which a test checks against the ROM,
// the conditional ones, which are not words when a name character follows, as in COUNTER or TIMER, and those a
// name follows, PROC and FN, which take the whole name after them, as in PROCREM.
function bbcKeywords() {
    const source = readFileSync(resolve(library, "BbcBasicDialect.cs"), "utf8");
    const table = /s_table\s*=\s*\[([\s\S]*?)\];/.exec(source);
    if (table === null) throw new Error("No s_table in BbcBasicDialect.cs.");
    const entries = [...table[1].matchAll(/\("([^"]+)", [^,]+, ([^)]+)\)/g)];
    return {
        words: entries.map(match => match[1]),
        conditional: new Set(entries.filter(match => /\bConditional\b/.test(match[2])).map(match => match[1])),
        nameFollows: new Set(entries.filter(match => /\bNameFollows\b/.test(match[2])).map(match => match[1])),
        abbreviations: abbreviations(entries.map(match => match[1]))
    };
}

// BBC BASIC II's assembler mnemonics, from the table in the SDK's source of the ROM, OPT and EQU among them.
function bbcMnemonics() {
    const source = readFileSync(resolve(extension, "..", "src", "Retrocore.Machines.Acorn", "Roms", "Basic", "Assembler.asm"), "utf8");
    const mnemonics = [...source.matchAll(/^\s*MNEMONIC part, "([A-Z]{3})"/gm)].map(match => match[1]);
    if (mnemonics.length !== 58) throw new Error(`Assembler.asm has ${mnemonics.length} mnemonics, not 58.`);
    return mnemonics;
}

// BBC BASIC's abbreviations, as its tokeniser finds them: letters then a full stop stand for the first word in the
// table's order that starts with those letters, so P. is PRINT's only if no word before it starts with P. Each word
// gets the prefixes shorter than itself that no word before it took.
function abbreviations(words) {
    const taken = new Set();
    const result = new Map();
    for (const word of words) {
        const prefixes = [];
        for (let length = 1; length < word.length; length++) {
            const prefix = word.slice(0, length);
            if (taken.has(prefix)) continue;
            taken.add(prefix);
            prefixes.push(prefix);
        }

        if (prefixes.length !== 0) result.set(word, prefixes);
    }

    return result;
}

// Integer BASIC's names are any length, letters then letters and digits, and Business BASIC's may also hold dots and
// end in & for a long integer; MBASIC's are letters, digits and dots, 40 of them significant; the other Microsoft
// BASICs' are read by two. Color BASIC, and the Dragon's, finds words only in capitals and never inside a name, which runs from a
// capital through letters and digits. BBC BASIC also finds words only in capitals; its names are whole, with _
// and small letters, and its DATA, like its REM, runs to the end of the line. Its & starts a hexadecimal number,
// whose capital digits are never searched for words, so &DEF is a number. A * where a statement starts is a command
// for the MOS, which the tokeniser leaves as it is to the end of the line. Its [ starts the assembler, up to a ] where
// one of the assembler's statements starts, which may be lines later: a statement there starts with a . label, a
// mnemonic in either case, or a \ comment. An implied instruction reads nothing after it. X and Y after a comma are
// registers, in either case for LDX, LDY, STX and STY, and A is the accumulator for ASL, LSR, ROL and ROR. The
// assembler skips anything after an operand, so a ; after one starts a comment.
function grammar(dialect, name, words, { names = "[A-Za-z][0-9]*[$%!#]?", ignoreCase = true, business = false, separate = business, literal = null, ampersandRemark = false, tiNames = false, tiExtended = false, wholeLineData = false, conditional = new Set(), nameFollows = new Set(), abbreviated = new Map(), hex = null, starCommands = false, mnemonics = null, control = new Set(), ownFunctions = new Set(), ownOperators = new Set(), spectrum = false, commands = false } = {}) {
    const matching = text => ignoreCase ? `(?i:${text})` : `(?:${text})`;
    const scope = `retrocore-${dialect}`;
    // One alternation in token order, as the tokenizer tries the words, with a group per word for its scope.
    const reserved = words.filter(word => word !== "REM" && word !== "'" && (spectrum || word !== "DATA") && !(tiExtended && word === "IMAGE"));
    // A word as written in full, or as one of its abbreviations, a prefix and a full stop.
    const written = (word, full) => abbreviated.has(word)
        ? `(?:${full}|(?:${abbreviated.get(word).map(escape).join("|")})\\.)`
        : full;
    // The boundaries a separated word needs: SmartBASIC's and TI BASIC's (literal) differ from Business BASIC's and MBASIC's.
    const [wordBefore, wordAfter] = literal ?? [before, after];
    // MBASIC sets REM apart from names, as Business BASIC does, so REMAIN is a variable; its remark may also be '.
    // SmartBASIC keeps the text after & as REM's, to the end of the line.
    const remark = words.includes("'") && separate ? `(?i:${wordBefore}(REM)${wordAfter}|(')).*$`
        : words.includes("'") ? `${matching("(REM)|(')")}.*$`
            : business ? `(?i:${before}(REM)${after}|(!)).*$`
                : separate ? `(?i:${wordBefore}(REM)${wordAfter}${ampersandRemark ? "|(&)" : tiExtended ? "|(!)" : ""}).*$`
                    : `${matching(`(${written("REM", "REM")})`)}.*$`;
    // A dialect's own control words come first, over the shared sets: the CoCo 3's ERR is ON ERR's, not MBASIC's ERR.
    // Its own functions are functions too: SmartBASIC's SPC and TAB are names without a ( in them, as ERRNUM is.
    const kind = word => control.has(word) || flow.has(word) ? "keyword.control"
        : operators.has(word) || ownOperators.has(word) ? "keyword.operator"
            : functions.has(word) || ownFunctions.has(word) || /[$(]$/.test(word) ? "support.function"
                : "keyword.other";
    // Where a statement starts, for a * command: after a colon, or after THEN, ELSE, ERROR, REPEAT or LET, in full or
    // abbreviated, as a word of its own, so not at the end of a name such as myTHEN, which the tokeniser reads whole.
    const starters = ["THEN", "ELSE", "ERROR", "REPEAT", "LET"].flatMap(word =>
        [word, ...(abbreviated.get(word) ?? []).map(prefix => `${prefix}.`)]);
    const statementStart = `(?:(?<=:)|${starters.map(form => `(?<=${escape(form)})(?<![A-Za-z0-9_\`]${escape(form)})`).join("|")})`;
    const captures = Object.fromEntries(reserved.map((word, index) => [String(index + 1), { name: `${kind(word)}.${scope}` }]));
    // TI BASIC's names may start with @, so one is a label only where a line's number may be, after a jump's word.
    const tiJump = (control, other, target) => ({
        begin: `(?i:${wordBefore}(?:(${control})${other === null ? "" : `|(${other})`})${wordAfter}(?=\\s*${target}))`,
        beginCaptures: { "1": { name: `keyword.control.${scope}` }, "2": { name: `keyword.other.${scope}` } },
        end: "(?=[^\\s,0-9@])|$",
        patterns: [
            { match: "@[A-Za-z_][A-Za-z0-9_]*", name: `entity.name.label.${scope}` },
            { match: "\\d+", name: `constant.numeric.${scope}` },
            { match: ",", name: `punctuation.separator.${scope}` }
        ]
    });
    // Extended BASIC has more of those words: ON ERROR, PRINT USING, RUN, and the RETURN of an error's routine. A
    // variable can be after them, and a statement after THEN and ELSE, so a label there is all there is up to a
    // separator, a remark or ELSE. SUB after GO names no subprogram.
    const tiJumps = tiExtended ? [
        tiJump("GO\\s+TO|GO\\s+SUB|GOTO|GOSUB", null, "[0-9@]"),
        tiJump("THEN|ELSE|ERROR|RUN|RETURN", "RESTORE|BREAK|UNBREAK|USING",
            `(?:[0-9]|(?>@[A-Za-z_][A-Za-z0-9_]*)\\s*(?:$|[:!,]|ELSE${wordAfter}))`),
        { match: `(?i:${wordBefore}GO\\s+SUB${wordAfter})`, name: `keyword.control.${scope}` }
    ] : [tiJump("GO\\s+TO|GO\\s+SUB|GOTO|GOSUB|THEN|ELSE", "RESTORE|BREAK|UNBREAK", "[0-9@]")];
    const statements = [
        { include: "#remark" },
        // Spectrum BASIC's DATA has expressions after it.
        ...(spectrum ? [] : [{ include: "#data" }]),
        { include: "#string" },
        { include: "#escape" },
        ...(starCommands ? [{ match: `${statementStart}\\s*\\*.*$`, name: `string.unquoted.command.${scope}` }] : []),
        // Locomotive BASIC's commands that other ROMs add, after a bar.
        ...(commands ? [{ match: "\\|[A-Za-z][A-Za-z0-9.]*", name: `entity.name.function.${scope}` }] : []),
        ...(hex ? [{ match: hex, name: `constant.numeric.hex.${scope}` }] : []),
        ...(tiNames ? tiJumps : [{ match: "@[A-Za-z_][A-Za-z0-9_]*", name: `entity.name.label.${scope}` }]),
        // A subprogram of TI BASIC's: the name after CALL. A program can have its own in Extended BASIC, named as a
        // variable is, after SUB.
        ...(tiExtended ? [{
            match: `(?i:${wordBefore}(?:(CALL)|(SUB)))\\s+(${tiName})`,
            captures: {
                "1": { name: `keyword.other.${scope}` },
                "2": { name: `keyword.control.${scope}` },
                "3": { name: `entity.name.function.${scope}` }
            }
        }] : tiNames ? [{
            match: `(?i:${wordBefore}(CALL))\\s+([A-Za-z]+)`,
            captures: { "1": { name: `keyword.other.${scope}` }, "2": { name: `entity.name.function.${scope}` } }
        }] : []),
        ...[...nameFollows].map(word => ({
            match: matching(`(${written(word, pattern(word))})([A-Za-z0-9_\`]*)`),
            captures: { "1": { name: `${kind(word)}.${scope}` }, "2": { name: `entity.name.function.${scope}` } }
        })),
        { match: matching(reserved.map(word => `(${separate ? separated(word, literal) : (conditional.has(word) ? `${written(word, pattern(word))}(?![A-Za-z0-9_\`])` : written(word, pattern(word)))})`).join("|")), captures },
        ...(tiNames || spectrum ? [] : [{ match: "\\?", name: `keyword.other.${scope}` }]),
        // SmartBASIC's and TI BASIC's numbers take only an E exponent; 1D2 is 1 and the name D2. TI
        // BASIC's E is a capital.
        { match: `(?:\\d+\\.?\\d*|\\.\\d+)(?:[${tiNames ? "E" : literal !== null ? "Ee" : "EeDd"}][+-]?\\d+)?`, name: `constant.numeric.${scope}` },
        { match: names, name: `variable.other.${scope}` },
        // TI BASIC has one statement to a line, and its : is PRINT's; Extended BASIC has :: between statements.
        ...(tiExtended ? [{ match: "::", name: `punctuation.separator.statement.${scope}` }] : []),
        ...(tiNames ? [] : [{ match: ":", name: `punctuation.separator.statement.${scope}` }]),
        { match: tiNames ? "[:;,]" : "[;,]", name: `punctuation.separator.${scope}` }
    ];
    // Where one of the assembler's statements starts: after a line number, at the start of a line, or after [ or :.
    const assemblyStart = "(?:^\\s*(\\d+)\\s*|^\\s*|(?<=[\\[:])\\s*)";
    // A statement's start, then a label if it has one: captures 1 to 3 are the line number, the label's . and its name.
    // FIND_VARIABLE_A skips spaces before the name, so . loop is a label too.
    // The name is read whole, as FIND_VARIABLE reads it, so .restart is no label re before STA.
    const labelled = `${assemblyStart}(?:(\\.)\\s*(?>(${names}))\\s*)?`;
    // A keyword that starts with A, such as ABS or its AB., is a token, which the shifts do not take for the accumulator.
    const notKeyword = `(?!${reserved.filter(word => word.startsWith("A"))
        .flatMap(word => [word, ...(abbreviated.get(word) ?? []).map(prefix => `${prefix}.`)]).map(escape).join("|") || "$^"})`;
    // The assembler packs a mnemonic's first three letters by their low five bits, whatever follows them, so
    // LDAdest is LDA dest; the letter after EQU is compared in capitals only.
    const mnemonic = mnemonics === null ? null
        : `(?:(?i:EQU)[BWDS]|(?i:${mnemonics.filter(word => word !== "EQU").join("|")}))`;
    // The implied instructions, which come before BCC in the table.
    const implied = mnemonics === null ? null : `(?i:${mnemonics.slice(0, mnemonics.indexOf("BCC")).join("|")})`;
    const lineNumber = { name: `entity.name.label.line-number.${scope}` };
    const mnemonicName = { name: `keyword.other.mnemonic.${scope}` };
    const register = { name: `variable.language.register.${scope}` };
    const skipped = { name: `comment.line.assembler.${scope}` };
    const label = { "1": lineNumber, "2": { name: `punctuation.definition.label.${scope}` }, "3": { name: `entity.name.label.${scope}` } };
    const operand = [
        { include: "#string" },
        { match: "[\\\\;][^:]*", name: `comment.line.assembler.${scope}` },
        ...statements.filter(pattern => pattern.include !== "#remark" && pattern.include !== "#data" && !(pattern.name ?? "").startsWith("string.unquoted.command"))
    ];
    const assembler = mnemonic === null ? null : {
        begin: "\\[",
        beginCaptures: { "0": { name: `punctuation.section.assembler.begin.${scope}` } },
        end: `${assemblyStart}(\\])`,
        endCaptures: { "1": lineNumber, "2": { name: `punctuation.section.assembler.end.${scope}` } },
        patterns: [
            // LDX, LDY, STX and STY compare their index register by its low five bits, so x and y are registers too;
            // after a register, as after any operand, the assembler skips the rest of the statement.
            {
                begin: `${labelled}((?i:LDX|LDY|STX|STY))`,
                beginCaptures: { ...label, "4": mnemonicName },
                end: "(?=:|$)",
                patterns: [{ match: "(?<=,)\\s*([XYxy])([^:]*)", captures: { "1": register, "2": skipped } }, { include: "#assemblerOperand" }]
            },
            // An implied instruction reads nothing after it.
            { match: `${labelled}(${implied})([^:]*)`, captures: { ...label, "4": mnemonicName, "5": skipped } },
            // The shifts take an operand starting with A as the accumulator: ASL ADDR is ASL A.
            {
                match: `${labelled}(?:(?i:(ASL|LSR|ROL|ROR))\\s*${notKeyword}(A)([^:]*)|(${mnemonic}))`,
                captures: { ...label, "4": mnemonicName, "5": register, "6": skipped, "7": mnemonicName }
            },
            { match: `${assemblyStart}(\\.)\\s*(${names})`, captures: label },
            { match: "^\\s*(\\d+)", captures: { "1": lineNumber } },
            { match: "(?<=,)\\s*([XY])(\\)?)([^:]*)", captures: { "1": register, "3": skipped } },
            { include: "#assemblerOperand" }
        ]
    };
    return {
        $schema: "https://raw.githubusercontent.com/martinring/tmlanguage/master/tmlanguage.json",
        name,
        scopeName: `source.${scope}`,
        patterns: [
            { include: "#pragma" },
            { match: "^\\s*(?:@[A-Za-z_][A-Za-z0-9_]*|[A-Za-z_][A-Za-z0-9_]*:)\\s*$", name: `entity.name.label.${scope}` },
            ...(starCommands ? [{
                match: "^\\s*(\\d+)?\\s*(\\*.*)$",
                captures: { "1": { name: `entity.name.label.line-number.${scope}` }, "2": { name: `string.unquoted.command.${scope}` } }
            }] : []),
            { match: "^\\s*(\\d+)", captures: { "1": { name: `entity.name.label.line-number.${scope}` } } },
            { include: "#statements" }
        ],
        repository: {
            pragma: { match: "^\\s*(?:REM|')\\s*retrocore\\s+\\S+.*$", name: `comment.line.pragma.${scope}` },
            statements: { patterns: assembler === null ? statements : [{ include: "#assembler" }, ...statements] },
            ...(assembler === null ? {} : { assembler, assemblerOperand: { patterns: operand } }),
            remark: {
                match: remark,
                name: `comment.line.${scope}`,
                captures: { "1": { name: `keyword.other.remark.${scope}` }, "2": { name: `keyword.other.remark.${scope}` } }
            },
            ...(spectrum ? {} : { data: {
                // Extended BASIC's IMAGE keeps the rest of the line as typed too.
                begin: separate ? `(?i:${wordBefore}(DATA${tiExtended ? "|IMAGE" : ""})${wordAfter})` : matching(`(${written("DATA", "DATA")})`),
                beginCaptures: { "1": { name: `keyword.other.${scope}` } },
                end: wholeLineData ? "(?=$)" : "(?=:|$)",
                contentName: `string.unquoted.data.${scope}`,
                patterns: [{ include: "#string" }, { include: "#escape" }]
            } }),
            string: {
                begin: "\"",
                end: "\"|$",
                name: `string.quoted.double.${scope}`,
                patterns: [{ include: "#escape" }]
            },
            escape: { match: "\\{(?:\\{|\\$[0-9A-Fa-f]{2}|CTRL-.)\\}", name: `constant.character.escape.${scope}` }
        }
    };
}

// Atari BASIC reserves its words only as its tokenizer finds them, which its syntax tables steer. A statement's name is
// looked for only where a statement starts: at the start of a line or after its number, after a colon, and after
// THEN. There the first name in the table's order that the text starts with is the statement, so PRINTER=1 is PRINT
// ER=1 and NOTE1=5 is NOTE 1=5, and a name cut short by a dot is the first it starts (PR. is PRINT, and . alone is
// REM). Everywhere else only the operator and function names are looked for, and a name runs from its letter through
// the letters and digits after it, so the words inside it (TO in TOTAL, NOT in NOTE1) are not found. A name that
// starts with an operator's or a function's word is that word when no letter or digit follows it, as in NOT A or
// PEEK(; right after a number, a closing parenthesis or a string BASIC wants an operator and takes the word whatever
// follows, as in 1TO10. Two cases are left out: after a name and a space BASIC also wants an operator, so A AND1 is A
// AND 1, which the highlighting shows as A and the name AND1; and BASIC takes the word only when the character after
// it is below '0', so LEN=5 assigns the variable LEN, which the highlighting shows as the function. REM and DATA keep
// the rest of the line as typed.
function atariGrammar(words) {
    const scope = "retrocore-atari";
    const statements = words.slice(0, words.indexOf("TO"));
    // The operator name table also has GOTO and GOSUB, for ON.
    const operators = [...words.slice(words.indexOf("TO")), "GOTO", "GOSUB"];
    const functionStart = operators.indexOf("STR$");
    const control = new Set(["IF", "FOR", "NEXT", "GOTO", "GO TO", "GOSUB", "TRAP", "END", "RUN", "STOP", "RETURN", "POP",
        "ON", "CONT", "TO", "STEP", "THEN"]);
    // A statement's name, or any start of it cut short by a dot; none, when cut short with nothing before the dot,
    // which only REM is.
    const statementName = (word, bare) => {
        let cut = "";
        for (const character of [...word.slice(1, -1)].reverse()) cut = `(?:${escape(character)}${cut})?`;
        const abbreviation = word.length > 1 ? `${escape(word[0])}${cut}\\.` : undefined;
        const forms = [escape(word), ...abbreviation === undefined ? [] : [abbreviation], ...bare ? ["\\."] : []];
        return forms.join("|");
    };
    // Where a statement starts: the line's start and its number, a colon, or THEN; each its own group.
    const start = "(?:^\\s*(?:(\\d+)\\s*)?|(:)\\s*|(THEN)\\s*)";
    const startCaptures = {
        "1": { name: `entity.name.label.line-number.${scope}` },
        "2": { name: `punctuation.separator.statement.${scope}` },
        "3": { name: `keyword.control.${scope}` }
    };
    const named = statements.filter(word => word !== "REM" && word !== "DATA");
    const statementCaptures = { ...startCaptures };
    named.forEach((word, index) => {
        statementCaptures[String(index + 4)] = { name: `${control.has(word) ? "keyword.control" : "keyword.other"}.${scope}` };
    });
    const operatorKind = (word, index) => control.has(word) ? "keyword.control"
        : index >= functionStart ? "support.function" : "keyword.operator";
    const operatorPattern = word => /^[A-Z]/.test(word)
        ? `(?<![A-Za-z0-9])${escape(word)}(?![A-Za-z0-9])|(?<=[0-9)"])${escape(word)}`
        : escape(word);
    return {
        $schema: "https://raw.githubusercontent.com/martinring/tmlanguage/master/tmlanguage.json",
        name: "Atari BASIC",
        scopeName: `source.${scope}`,
        patterns: [
            { include: "#pragma" },
            { match: "^\\s*(?:@[A-Za-z_][A-Za-z0-9_]*|[A-Za-z_][A-Za-z0-9_]*:)\\s*$", name: `entity.name.label.${scope}` },
            { include: "#statements" }
        ],
        repository: {
            pragma: { match: "^\\s*(?:REM|')\\s*retrocore\\s+\\S+.*$", name: `comment.line.pragma.${scope}` },
            statements: {
                patterns: [
                    { include: "#remark" },
                    { include: "#data" },
                    { include: "#statement" },
                    { match: "^\\s*(\\d+)", captures: { "1": { name: `entity.name.label.line-number.${scope}` } } },
                    { include: "#string" },
                    { include: "#escape" },
                    { match: "@[A-Za-z_][A-Za-z0-9_]*", name: `entity.name.label.${scope}` },
                    {
                        match: `(?i:${operators.map(word => `(${operatorPattern(word)})`).join("|")})`,
                        captures: Object.fromEntries(operators.map((word, index) => [String(index + 1), { name: `${operatorKind(word, index)}.${scope}` }]))
                    },
                    { match: "\\?", name: `keyword.other.${scope}` },
                    { match: "(?:\\d+\\.?\\d*|\\.\\d+)(?:[Ee][+-]?\\d+)?", name: `constant.numeric.${scope}` },
                    { match: "[A-Za-z][A-Za-z0-9]*\\$?", name: `variable.other.${scope}` },
                    { match: ":", name: `punctuation.separator.statement.${scope}` },
                    { match: "[;,]", name: `punctuation.separator.${scope}` }
                ]
            },
            statement: {
                match: `(?i:${start}(?:${named.map(word => `(${statementName(word, false)})`).join("|")}))`,
                captures: statementCaptures
            },
            remark: {
                match: `(?i:${start}((${statementName("REM", true)})(.*)$))`,
                captures: { ...startCaptures, "4": { name: `comment.line.${scope}` }, "5": { name: `keyword.other.remark.${scope}` } }
            },
            data: {
                begin: `(?i:${start}(${statementName("DATA", false)}))`,
                beginCaptures: { ...startCaptures, "4": { name: `keyword.other.${scope}` } },
                end: "(?=$)",
                contentName: `string.unquoted.data.${scope}`,
                patterns: [{ include: "#string" }, { include: "#escape" }]
            },
            string: {
                begin: "\"",
                end: "\"|$",
                name: `string.quoted.double.${scope}`,
                patterns: [{ include: "#escape" }]
            },
            escape: { match: "\\{(?:\\{|\\$[0-9A-Fa-f]{2}|CTRL-.)\\}", name: `constant.character.escape.${scope}` }
        }
    };
}

const appleSoft = keywords("AppleSoftDialect.cs");
const level2 = keywords("Level2Dialect.cs");
const integer = keywords("IntegerBasicDialect.cs");
const business = [...keywords("BusinessBasicDialect.cs", "s_statements"), ...keywords("BusinessBasicDialect.cs", "s_functions")];
const mbasic = [...keywords("MbasicDialect.cs"), ...keywords("MbasicDialect.cs", "s_functions")];
const model100 = keywords("Model100Dialect.cs");
// In CRUNCH's order: the commands, the CoCo 3's last, then the functions, so LOCATE is found before LOC.
const colorBasic = [...keywords("ColorBasicDialect.cs", "s_commands"), ...keywords("ColorBasicDialect.cs", "s_superCommands"),
    ...keywords("ColorBasicDialect.cs", "s_functions"), ...keywords("ColorBasicDialect.cs", "s_superFunctions")];
// The Dragon's, in its own order: the commands, DragonDOS's last, then the functions.
const dragonBasic = [...keywords("DragonBasicDialect.cs", "s_dragonCommands"), ...keywords("DragonBasicDialect.cs", "s_dragonFunctions")];
const bbcBasic = bbcKeywords();
const petBasic = keywords("PetBasicDialect.cs");
// BASIC 7.0's words as CRUNCH tries them: the two-byte statements, then the two-byte functions, then BASIC 2's words
// and its own one-byte ones.
const petSource = readFileSync(resolve(library, "PetBasicDialect.cs"), "utf8");
const basic2Words = Number(/Basic2Words = (\d+);/.exec(petSource)[1]);
const basic7 = [...keywords("PetBasicDialect.cs", "s_basic7Statements"), ...keywords("PetBasicDialect.cs", "s_basic7Functions"),
    ...petBasic.slice(0, basic2Words), ...keywords("PetBasicDialect.cs", "s_basic7Words")];
const atari = keywords("AtariBasicDialect.cs");
const smartBasic = keywords("SmartBasicDialect.cs");
// TI BASIC's words but its commands, whose tokens are below $80, and the separators.
const tiBasic = tiWords("TiBasicDialect.cs", 0x80);
// Extended BASIC's words, its commands among them, which no name of a program's can be.
const tiExtendedBasic = tiWords("TiExtendedBasicDialect.cs", 0);
// Level I's words in a program's order: the statements EXEC tries in a program (TABLE1_PROGRAM), then the commands,
// which only a typed line tries, first (TABLE1), then the words inside statements and the functions. An abbreviation,
// as P. for PRINT, is the first word with those letters, as in a program: L. is LET, though typed it is LIST.
const level1 = ["s_statements", "s_commands", "s_ifWords", "s_forWords", "s_printWords", "s_functions"]
    .flatMap(table => keywords("Level1Dialect.cs", table));
const altair4K = keywords("AltairBasicDialect.cs", "s_words4K");
const altair8K = keywords("AltairBasicDialect.cs", "s_words8K");
// Extended BASIC's and Disk BASIC's words as their tables try them, a letter at a time, so STRING$ is found before TO;
// the symbols after them.
const altairWords = keywords("AltairExtendedDialect.cs", "s_diskWords").filter(word => word !== "GO TO");
const altairDiskOnly = new Set([...keywords("AltairExtendedDialect.cs", "s_diskKeywords"), ...keywords("AltairExtendedDialect.cs", "s_diskFunctions")]);
const altairSymbols = keywords("AltairExtendedDialect.cs", "s_extendedKeywords").filter(word => !/^[A-Z]/.test(word));
const altairDisk = [...altairWords, ...altairSymbols];
const altairExtended = altairDisk.filter(word => !altairDiskOnly.has(word));
// MSX BASIC's words as CRUNCH tries them, a letter at a time, so STRING$ is found before TO; the symbols after them.
const msxSource = readFileSync(resolve(library, "MsxBasicDialect.cs"), "utf8");
const msxWords = [.../s_letters =\s*\[([\s\S]*?)\];/.exec(msxSource)[1].matchAll(/\("([^"]+)", 0x/g)].map(match => match[1]);
const msxBasic = [...msxWords.filter(word => word !== "GO TO"), "+", "-", "*", "/", "^", "\\", "'", ">", "=", "<"];
// Spectrum BASIC's words, longest first as its dialect looks for them, and the symbols the ROM has no token for.
const spectrumBasic = [...keywords("SpectrumBasicDialect.cs", "s_words").sort((a, b) => b.length - a.length),
    "+", "-", "*", "/", "^", ">", "=", "<"];
// ZX81 BASIC's words the same way, with the three that have tokens apart, and the symbols.
const zx81Basic = [...["RND", "INKEY$", "PI", ...keywords("Zx81BasicDialect.cs", "s_words")].sort((a, b) => b.length - a.length),
    "+", "-", "*", "/", ">", "=", "<"];
// Locomotive BASIC's words, in the order its ROM looks for a letter's; a token below $80 is a function's.
const locomotiveSource = readFileSync(resolve(library, "LocomotiveBasicDialect.cs"), "utf8");
const locomotiveWords = [.../s_letters =\s*\[([\s\S]*?)\];/.exec(locomotiveSource)[1].matchAll(/\("([^"]+)", 0x([0-9A-F]{2})\)/g)];
const locomotiveBasic = [...locomotiveWords.map(match => match[1]), "+", "-", "*", "/", "^", "\\", "'", ">", "=", "<"];
const locomotiveFunctions = locomotiveWords.filter(match => parseInt(match[2], 16) < 0x80).map(match => match[1]);
const union = [...appleSoft, ...level2.filter(word => !appleSoft.includes(word))];
const outputs = [
    ["applesoft.tmLanguage.json", grammar("applesoft", "Applesoft BASIC", appleSoft)],
    ["level2.tmLanguage.json", grammar("level2", "Level II BASIC", level2)],
    ["level1.tmLanguage.json", grammar("level1", "Level I BASIC", level1, { names: "[A-Za-z]\\$?", wholeLineData: true, abbreviated: abbreviations(level1) })],
    ["integer.tmLanguage.json", grammar("integer", "Integer BASIC", integer, { names: "[A-Za-z][A-Za-z0-9]*\\$?" })],
    ["business.tmLanguage.json", grammar("business", "Business BASIC", business, { names: "[A-Za-z][A-Za-z0-9.]*[$%&]?", business: true })],
    ["colorbasic.tmLanguage.json", grammar("colorbasic", "Color BASIC", colorBasic, { names: "[A-Z][A-Z0-9]*\\$?", ignoreCase: false, control: new Set(["ERR", "BRK"]), ownFunctions: new Set(["TIMER", "PPOINT", "JOYSTK"]) })],
    ["dragonbasic.tmLanguage.json", grammar("dragonbasic", "Dragon BASIC", dragonBasic, { names: "[A-Z][A-Z0-9]*\\$?", ignoreCase: false, ownFunctions: new Set(["TIMER", "PPOINT", "JOYSTK", "FREE", "HIMEM"]) })],
    ["model100.tmLanguage.json", grammar("model100", "Model 100 BASIC", model100)],
    ["mbasic.tmLanguage.json", grammar("mbasic", "MBASIC", mbasic, { names: "[A-Za-z][A-Za-z0-9.]*[$%!#]?", business: true })],
    ["bbcbasic.tmLanguage.json", grammar("bbcbasic", "BBC BASIC", bbcBasic.words, { names: "@%|[A-Za-z_`][A-Za-z0-9_`]*[$%]?", starCommands: true, ignoreCase: false, wholeLineData: true, conditional: bbcBasic.conditional, nameFollows: bbcBasic.nameFollows, abbreviated: bbcBasic.abbreviations, hex: "&[0-9A-F]+", mnemonics: bbcMnemonics() })],
    ["cbmbasic.tmLanguage.json", grammar("cbmbasic", "Commodore BASIC", petBasic)],
    ["basic7.tmLanguage.json", grammar("basic7", "Commodore BASIC 7.0", basic7)],
    ["atari.tmLanguage.json", atariGrammar(atari)],
    ["smartbasic.tmLanguage.json", grammar("smartbasic", "SmartBASIC", smartBasic, { names: "[A-Za-z][A-Za-z0-9]*[$%]?", separate: true, literal: smartWord, ampersandRemark: true, ownFunctions: new Set(["SPC", "TAB", "ERRNUM"]) })],
    ["tibasic.tmLanguage.json", grammar("tibasic", "TI BASIC", tiBasic, { names: `${tiName}\\$?`, separate: true, literal: tiWord, tiNames: true, wholeLineData: true, ownOperators: new Set(["&"]), ownFunctions: new Set(["TAB"]) })],
    ["tiextendedbasic.tmLanguage.json", grammar("tiextendedbasic", "TI Extended BASIC", tiExtendedBasic, { names: `${tiName}\\$?`, separate: true, literal: tiWord, tiNames: true, tiExtended: true, wholeLineData: true, control: new Set(["SUBEND", "SUBEXIT"]), ownOperators: new Set(["&"]), ownFunctions: new Set(["TAB", "PI", "MAX", "MIN", "REC"]) })],
    ["altair4k.tmLanguage.json", grammar("altair4k", "Altair 4K BASIC", altair4K, { names: "[A-Za-z][0-9]?" })],
    ["altair8k.tmLanguage.json", grammar("altair8k", "Altair 8K BASIC", altair8K, { names: "[A-Za-z][0-9]*\\$?" })],
    ["altairextended.tmLanguage.json", grammar("altairextended", "Altair Extended BASIC", altairExtended)],
    ["altairdisk.tmLanguage.json", grammar("altairdisk", "Altair Disk Extended BASIC", altairDisk, { ownFunctions: new Set(["DSKF"]) })],
    ["msx.tmLanguage.json", grammar("msx", "MSX BASIC", msxBasic, { hex: "&(?i:H[0-9A-F]+|O[0-7]+|B[01]+)", ownFunctions: new Set(["CSRLIN", "DSKF", "FPOS", "PAD", "STICK", "STRIG", "TIME", "VDP", "VPEEK", "BASE"]) })],
    ["spectrum.tmLanguage.json", grammar("spectrum", "Spectrum BASIC", spectrumBasic, { names: "[A-Za-z][A-Za-z0-9]*\\$?", separate: true, literal: spectrumWord, spectrum: true, control: new Set(["GO TO", "GO SUB", "CONTINUE"]), ownFunctions: new Set(["PI", "ATTR", "AT", "TAB", "CODE", "ASN", "ACS", "LN", "IN", "BIN"]) })],
    ["zx81.tmLanguage.json", grammar("zx81", "ZX81 BASIC", zx81Basic, { names: "[A-Za-z][A-Za-z0-9]*\\$?", separate: true, literal: spectrumWord, spectrum: true, control: new Set(["CONT"]), ownOperators: new Set(["**"]), ownFunctions: new Set(["PI", "AT", "TAB", "CODE", "ASN", "ACS", "LN"]) })],
    ["locomotive.tmLanguage.json", grammar("locomotive", "Locomotive BASIC", locomotiveBasic, { names: "[A-Za-z][A-Za-z0-9.]*[$%!]?", separate: true, literal: locomotiveWord, commands: true, hex: "&(?i:X[01]+|H?[0-9A-F]+)", control: new Set(["GO TO", "GO SUB", "ON BREAK", "ON SQ", "ON ERROR GO TO 0", "AFTER", "EVERY"]), ownFunctions: new Set([...locomotiveFunctions, "SPC", "TAB", "ERL", "FN"]) })],
    ["basic.tmLanguage.json", grammar("basic", "Retrocore BASIC", union)]
];
for (const [file, content] of outputs) {
    const output = resolve(extension, "syntaxes", file);
    writeGenerated(output, JSON.stringify(content, null, 2) + "\n", `${file} is stale. Run npm run generate:grammar.`);
}
console.log(`BASIC grammars: ${appleSoft.length} Applesoft, ${level2.length} Level II, ${level1.length} Level I, ${integer.length} Integer BASIC, `
    + `${business.length} Business BASIC, ${colorBasic.length} Color BASIC, ${dragonBasic.length} Dragon BASIC, ${mbasic.length} MBASIC, ${model100.length} Model 100 BASIC, ${petBasic.length} PET BASIC, ${basic7.length} BASIC 7.0, ${bbcBasic.words.length} BBC BASIC, ${atari.length} Atari BASIC, ${smartBasic.length} SmartBASIC, ${tiBasic.length} TI BASIC, ${tiExtendedBasic.length} TI Extended BASIC, ${altair4K.length} Altair 4K BASIC, ${altair8K.length} Altair 8K BASIC, ${altairExtended.length} Altair Extended BASIC, ${altairDisk.length} Altair Disk Extended BASIC, ${msxBasic.length} MSX BASIC, ${spectrumBasic.length} Spectrum BASIC, ${zx81Basic.length} ZX81 BASIC and ${locomotiveBasic.length} Locomotive BASIC reserved words.`);
