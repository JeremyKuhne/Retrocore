// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import { readFileSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { writeGenerated } from "./generated-file.mjs";

const extension = resolve(dirname(fileURLToPath(import.meta.url)), "..");
const definitions = readFileSync(resolve(extension, "..", "src", "Retrocore.Cpu.M6502", "OpcodeTables.txt"), "utf8");
const variants = new Map();
const flowInstructions = new Set();
let current;
let overridden;
let description = false;
for (const original of definitions.split(/\r\n|\r|\n/)) {
    // [isa] and [forms] describe the family; only their flow classes matter here. Their patterns quote "#",
    // so their lines are not stripped of comments like opcode lines.
    if (description && /^flow\s/.test(original.trim())) {
        for (const name of original.replace(/#.*/, "").trim().split(/\s+/).slice(2)) flowInstructions.add(name.split(":")[0]);
        continue;
    }
    const line = original.replace(/#.*/, "").trim();
    if (line.length === 0) continue;
    const section = /^\[\s*(\w+)\s*(?::\s*(\w+)\s*)?\]$/.exec(line);
    if (section !== null) description = section[1] === "isa" || section[1] === "forms";
    if (description) continue;
    if (section !== null) {
        if (variants.has(section[1])) throw new Error(`Duplicate CPU section: ${line}`);
        const inherited = section[2] === undefined ? undefined : variants.get(section[2]);
        if (section[2] !== undefined && inherited?.size !== 256) throw new Error(`Incomplete base CPU: ${line}`);
        current = new Map(inherited);
        overridden = new Set();
        variants.set(section[1], current);
        continue;
    }
    const entry = /^([0-9A-Fa-f]{2})\s+(\w+)\s+(\w+)(?:\s+undocumented)?$/.exec(line);
    if (entry === null || current === undefined || overridden === undefined) throw new Error(`Invalid opcode entry: ${line}`);
    const code = Number.parseInt(entry[1], 16);
    if (overridden.has(code)) throw new Error(`Duplicate opcode entry: ${line}`);
    overridden.add(code);
    const mnemonic = /^(BBR|BBS|RMB|SMB)$/.test(entry[2]) ? entry[2] + ((code >> 4) & 7) : entry[2];
    current.set(code, { mnemonic, instruction: entry[2], mode: entry[3] });
}
for (const [variant, entries] of variants) {
    if (entries.size !== 256) throw new Error(`CPU ${variant} does not define all 256 opcodes.`);
}
if (variants.size === 0) throw new Error("No CPU definitions were found.");

const instructions = new Set();
const accumulator = new Set();
const flowMnemonics = new Set();
for (const entries of variants.values()) {
    for (const { mnemonic, instruction, mode } of entries.values()) {
        instructions.add(mnemonic);
        if (mode === "Accumulator") accumulator.add(mnemonic);
        if (flowInstructions.has(instruction)) flowMnemonics.add(mnemonic);
    }
}
// The instructions the description gives a flow class: branches, jumps, calls, returns, breaks and halts.
const flow = [...instructions].filter(name => flowMnemonics.has(name));
const ordinary = [...instructions].filter(name => !flow.includes(name) && !accumulator.has(name));

// The Z80's description lists opcodes with prefixes, split operands, literal forms and cycles; only its
// mnemonics and flow classes matter here.
const z80Definitions = readFileSync(resolve(extension, "..", "src", "Retrocore.Cpu.Z80", "Z80Isa.txt"), "utf8");
const z80Instructions = new Set();
const z80FlowInstructions = new Set();
let z80Section = "";
for (const original of z80Definitions.split(/\r\n|\r|\n/)) {
    const line = original.replace(/#.*/, "").trim();
    if (/^\[[^\]"]*\]$/.test(line)) {
        z80Section = line.slice(1, -1).split(":")[0].trim();
        continue;
    }
    if (z80Section === "isa" && /^flow\s/.test(line)) {
        for (const name of line.split(/\s+/).slice(2)) z80FlowInstructions.add(name.split(":")[0]);
        continue;
    }
    if (z80Section === "isa" || z80Section === "forms" || line.length === 0) continue;
    const entry = /^(?:(?:[0-9A-F]{2}|\*)\s+)+([A-Z]+)\s+\S+(?:\s+(?:undocumented|t=[0-9/]+))*$/.exec(line);
    if (entry === null) throw new Error(`Invalid Z80 opcode entry: ${line}`);
    z80Instructions.add(entry[1]);
}
if (z80Instructions.size < 60) throw new Error("The Z80 description lists too few instructions.");
const z80Flow = [...z80Instructions].filter(name => z80FlowInstructions.has(name));
const z80Ordinary = [...z80Instructions].filter(name => !z80FlowInstructions.has(name));
const z80Registers = ["AF'", "AF", "BC", "DE", "HL", "IX", "IY", "IXH", "IXL", "IYH", "IYL", "SP", "A", "B", "C", "D", "E", "H", "L", "I", "R"];
const z80Conditions = ["NZ", "Z", "NC", "C", "PO", "PE", "P", "M"];

// The 6809, the 6309 and the MELPS 740, whose descriptions are written alike, each highlight their own mnemonics and registers.
const readDescription = (project, file, registers) => {
    const definitions = readFileSync(resolve(extension, "..", "src", project, file), "utf8");
    const mnemonics = new Set();
    const flowNames = new Set();
    const aliases = [];
    let section = "";
    for (const original of definitions.split(/\r\n|\r|\n/)) {
        const line = original.replace(/#.*/, "").trim();
        if (/^\[[^\]"]*\]$/.test(line)) {
            section = line.slice(1, -1).trim();
            continue;
        }
        if (section === "isa" && /^flow\s/.test(line)) {
            for (const name of line.split(/\s+/).slice(2)) flowNames.add(name.split(":")[0]);
            continue;
        }
        if (section === "isa" && /^alias\s/.test(line)) {
            for (const pair of line.split(/\s+/).slice(1)) aliases.push(pair.split("="));
            continue;
        }
        if (section === "isa" || section === "forms" || line.length === 0) continue;
        const entry = /^(?:(?:[0-9A-F]{2}|\*)\s+)+([A-Z0-9]+)\s+\S+(?:\s+(?:undocumented|t=[0-9/]+))*$/.exec(line);
        if (entry === null) throw new Error(`Invalid ${file} opcode entry: ${line}`);
        mnemonics.add(entry[1]);
    }
    for (const [alias, canonical] of aliases) {
        mnemonics.add(alias);
        if (flowNames.has(canonical)) flowNames.add(alias);
    }
    if (mnemonics.size < 55) throw new Error(`${file} lists too few instructions.`);
    return {
        flow: [...mnemonics].filter(name => flowNames.has(name)),
        ordinary: [...mnemonics].filter(name => !flowNames.has(name)),
        registers
    };
};
const m6809Registers = ["PCR", "PC", "DP", "CC", "A", "B", "D", "X", "Y", "U", "S"];
const m6809 = readDescription("Retrocore.Cpu.M6809", "M6809Isa.txt", m6809Registers);
const hd6309 = readDescription("Retrocore.Cpu.M6809", "HD6309Isa.txt", [...m6809Registers, "E", "F", "W", "V"]);
const m740 = readDescription("Retrocore.Cpu.M740", "M740Isa.txt", ["A", "X", "Y"]);

// The 6800 and 6801 share one description; both sets' mnemonics highlight after either .cpu.
const m6800Definitions = readFileSync(resolve(extension, "..", "src", "Retrocore.Cpu.M6800", "M6800Isa.txt"), "utf8");
const m6800Instructions = new Set();
const m6800FlowInstructions = new Set();
const m6800Aliases = [];
let m6800Section = "";
for (const original of m6800Definitions.split(/\r\n|\r|\n/)) {
    const line = original.replace(/#.*/, "").trim();
    if (/^\[[^\]"]*\]$/.test(line)) {
        m6800Section = line.slice(1, -1).trim();
        continue;
    }
    if (m6800Section === "isa" && /^flow\s/.test(line)) {
        for (const name of line.split(/\s+/).slice(2)) m6800FlowInstructions.add(name.split(":")[0]);
        continue;
    }
    if (m6800Section === "isa" && /^alias\s/.test(line)) {
        for (const pair of line.split(/\s+/).slice(1)) m6800Aliases.push(pair.split("="));
        continue;
    }
    if (m6800Section === "isa" || m6800Section === "forms" || line.length === 0) continue;
    const entry = /^[0-9A-F]{2}\s+([A-Z0-9]+)\s+\S+(?:\s+t=[0-9/]+)*$/.exec(line);
    if (entry === null) throw new Error(`Invalid M6800 opcode entry: ${line}`);
    m6800Instructions.add(entry[1]);
}
for (const [alias, canonical] of m6800Aliases) {
    m6800Instructions.add(alias);
    if (m6800FlowInstructions.has(canonical)) m6800FlowInstructions.add(alias);
}
if (m6800Instructions.size < 50) throw new Error("The M6800 description lists too few instructions.");
const m6800Flow = [...m6800Instructions].filter(name => m6800FlowInstructions.has(name));
const m6800Ordinary = [...m6800Instructions].filter(name => !m6800FlowInstructions.has(name));
const m6800Registers = ["PC", "CC", "A", "B", "X", "S"];
const m6800Cpus = "(?i:M6800|M6801|HD6301)";

// The 8080 and 8085 share one description; both sets' mnemonics highlight after either .cpu.
const i8080Definitions = readFileSync(resolve(extension, "..", "src", "Retrocore.Cpu.I8080", "I8080Isa.txt"), "utf8");
const i8080Instructions = new Set();
const i8080FlowInstructions = new Set();
let i8080Section = "";
for (const original of i8080Definitions.split(/\r\n|\r|\n/)) {
    const line = original.replace(/#.*/, "").trim();
    if (/^\[[^\]"]*\]$/.test(line)) {
        i8080Section = line.slice(1, -1).trim();
        continue;
    }
    if (i8080Section === "isa" && /^flow\s/.test(line)) {
        for (const name of line.split(/\s+/).slice(2)) i8080FlowInstructions.add(name.split(":")[0]);
        continue;
    }
    if (i8080Section === "isa" || i8080Section === "forms" || line.length === 0) continue;
    const entry = /^[0-9A-F]{2}\s+([A-Z0-9]+)\s+\S+(?:\s+(?:undocumented|t=[0-9/]+))*$/.exec(line);
    if (entry === null) throw new Error(`Invalid I8080 opcode entry: ${line}`);
    i8080Instructions.add(entry[1]);
}
if (i8080Instructions.size < 80) throw new Error("The I8080 description lists too few instructions.");
const i8080Flow = [...i8080Instructions].filter(name => i8080FlowInstructions.has(name));
const i8080Ordinary = [...i8080Instructions].filter(name => !i8080FlowInstructions.has(name));
const i8080Registers = ["PSW", "SP", "A", "B", "C", "D", "E", "H", "L", "M"];
const i8080Cpus = "(?i:I8080|I8085)";

// The 8086's, 80186's, 80286's and V30's opcodes are bit patterns; a mnemonic follows each, and [isa] has the flow and the other names.
const intelInstructions = (cpu, fewest) => {
    const names = new Set();
    const flow = new Set();
    const aliases = [];
    let section = "";
    for (const original of readFileSync(resolve(extension, "..", "src", `Retrocore.Cpu.${cpu}`, `${cpu}Isa.txt`), "utf8").split(/\r\n|\r|\n/)) {
        const line = original.replace(/#.*/, "").trim();
        if (/^\[[^\]"]*\]$/.test(line)) {
            section = line.slice(1, -1).trim();
            continue;
        }
        const words = line.split(/\s+/);
        if (section === "isa" && words[0] === "flow") for (const name of words.slice(2)) flow.add(name);
        if (section === "isa" && words[0] === "alias") aliases.push(...words.slice(1).map(alias => alias.split("=")));
        if (section === "isa" || section === "forms" || line.length === 0) continue;
        if (!/^[01A-Zm_]+$/.test(words[0]) || !/^[A-Z][A-Z0-9]*$/.test(words[1] ?? "")) throw new Error(`Invalid ${cpu} opcode entry: ${line}`);
        names.add(words[1]);
    }
    for (const [name, canonical] of aliases) {
        names.add(name);
        if (flow.has(canonical)) flow.add(name);
    }
    if (names.size < fewest) throw new Error(`The ${cpu} description lists too few instructions.`);
    return {
        flow: [...names].filter(name => flow.has(name)),
        ordinary: [...names].filter(name => !flow.has(name)),
        registers: ["AX", "BX", "CX", "DX", "AL", "AH", "BL", "BH", "CL", "CH", "DL", "DH", "SI", "DI", "BP", "SP", "CS", "DS", "ES", "SS", "BYTE", "WORD"]
    };
};
const i8086 = intelInstructions("I8086", 100);
const i80186 = intelInstructions("I80186", 110);
const i80286 = intelInstructions("I80286", 130);
const v30 = intelInstructions("V30", 130);
const alternatives = values => `(?i:${[...values].sort().join("|")})`;
const identifier = "[A-Za-z_][\\p{L}\\p{Mn}\\p{Nd}\\p{Pc}]*";
const cheapLocal = "@[\\p{L}\\p{Mn}\\p{Nd}\\p{Pc}]+";
const definition = `(?:${identifier}|${cheapLocal})`;
// Cheap locals cannot be qualified, so only ordinary identifiers follow ::.
const reference = `(?:(?:::)?${identifier}(?:::${identifier})*|${cheapLocal})`;
const boundary = "(?=[\\s;]|$)";
const operands = [{ include: "#comments" }, { include: "#literals" }, { include: "#anonymous-labels" }, { include: "#operators" }, { include: "#symbols" }];
const instructionRule = (names, scope, extra = [], registers = true) => ({
    begin: `\\G[ \\t]*(${alternatives(names)}(?:\\.[wW])?)${boundary}`,
    beginCaptures: { "1": { name: scope } },
    end: "$",
    patterns: [...extra, ...(registers ? [{ include: "#registers" }] : []), ...operands]
});
const z80InstructionRule = (names, scope, conditions) => ({
    begin: `\\G[ \\t]*(${alternatives(names)})${boundary}`,
    beginCaptures: { "1": { name: scope } },
    end: "$",
    patterns: [
        ...(conditions ? [{
            match: `\\G[ \\t]+(${alternatives(z80Conditions)})(?=[ \\t]*(?:,|;|$))`,
            captures: { "1": { name: "constant.language.condition.retrocore" } }
        }] : []),
        { include: "#z80-registers" },
        ...operands
    ]
});
const m6800InstructionRule = (names, scope) => ({
    begin: `\\G[ \\t]*(${alternatives(names)}(?:\\.[wW])?)${boundary}`,
    beginCaptures: { "1": { name: scope } },
    end: "$",
    patterns: [{ include: "#m6800-registers" }, ...operands]
});
const i8080InstructionRule = (names, scope) => ({
    begin: `\\G[ \\t]*(${alternatives(names)})${boundary}`,
    beginCaptures: { "1": { name: scope } },
    end: "$",
    patterns: [{ include: "#i8080-registers" }, ...operands]
});
// The rules of one CPU of the 6809's family, or of the M50740 or 8086, from its .cpu line to the next .cpu of another CPU.
const descriptionRules = (key, cpu, { flow: flowNames, ordinary: ordinaryNames, registers }) => {
    const instructionRule = (names, scope) => ({
        begin: `\\G[ \\t]*(${alternatives(names)}(?:\\.[wW])?)${boundary}`,
        beginCaptures: { "1": { name: scope } },
        end: "$",
        patterns: [{ include: `#${key}-registers` }, ...operands]
    });
    return {
        [key]: {
            begin: `^(?=[ \\t]*(?i:\\.cpu)[ \\t]+(?i:${cpu})${boundary})`,
            end: `^(?=[ \\t]*(?i:\\.cpu)[ \\t]+(?!(?i:${cpu})${boundary}))`,
            patterns: [{ include: "#constant-definition" }, { include: `#${key}-statement` }]
        },
        [`${key}-statement`]: {
            begin: `^(?=[ \\t]*\\S)[ \\t]*(?:(?:(${definition})(:)(?!:)|(:)(?![:+-]))[ \\t]*)?`,
            beginCaptures: {
                "1": { name: "entity.name.label.retrocore" },
                "2": { name: "punctuation.separator.label.retrocore" },
                "3": { name: "entity.name.label.retrocore" }
            },
            end: "$",
            patterns: [
                { include: "#directives" },
                instructionRule(flowNames, "keyword.control.flow.retrocore"),
                instructionRule(ordinaryNames, "keyword.other.opcode.retrocore"),
                ...operands
            ]
        },
        [`${key}-registers`]: {
            patterns: [
                {
                    match: `(?<![\\w$.@])(${alternatives(registers)})(?![\\w])`,
                    captures: { "1": { name: "variable.language.register.retrocore" } }
                },
                { match: "[\\[\\]]", name: "punctuation.section.brackets.retrocore" }
            ]
        }
    };
};
const grammar = {
    $schema: "https://raw.githubusercontent.com/martinring/tmlanguage/master/tmlanguage.json",
    $comment: "Generated by scripts/generate-grammar.mjs from the 6502, Z80, 6800, 6809, 6309, MELPS 740, 8080, 8086, 80186, 80286 and V30 instruction-set descriptions. Do not edit this file directly.",
    name: "Retrocore Assembly",
    scopeName: "source.retrocore",
    patterns: [{ include: "#merlin" }, { include: "#z80" }, { include: "#m6800" }, { include: "#m6809" }, { include: "#hd6309" }, { include: "#m740" }, { include: "#i8080" }, { include: "#i8086" }, { include: "#i80186" }, { include: "#i80286" }, { include: "#v30" }, { include: "#constant-definition" }, { include: "#statement" }],
    repository: {
        m6800: {
            begin: `^(?=[ \\t]*(?i:\\.cpu)[ \\t]+${m6800Cpus}${boundary})`,
            end: `^(?=[ \\t]*(?i:\\.cpu)[ \\t]+(?!${m6800Cpus}${boundary}))`,
            patterns: [{ include: "#constant-definition" }, { include: "#m6800-statement" }]
        },
        "m6800-statement": {
            begin: `^(?=[ \\t]*\\S)[ \\t]*(?:(?:(${definition})(:)(?!:)|(:)(?![:+-]))[ \\t]*)?`,
            beginCaptures: {
                "1": { name: "entity.name.label.retrocore" },
                "2": { name: "punctuation.separator.label.retrocore" },
                "3": { name: "entity.name.label.retrocore" }
            },
            end: "$",
            patterns: [
                { include: "#directives" },
                m6800InstructionRule(m6800Flow, "keyword.control.flow.retrocore"),
                m6800InstructionRule(m6800Ordinary, "keyword.other.opcode.retrocore"),
                ...operands
            ]
        },
        "m6800-registers": {
            patterns: [{
                match: `(?<![\\w$.@])(${alternatives(m6800Registers)})(?![\\w])`,
                captures: { "1": { name: "variable.language.register.retrocore" } }
            }]
        },
        ...descriptionRules("m6809", "M6809", m6809),
        ...descriptionRules("hd6309", "HD6309", hd6309),
        ...descriptionRules("m740", "M50740", m740),
        ...descriptionRules("i8086", "I8086", i8086),
        ...descriptionRules("i80186", "I80186", i80186),
        ...descriptionRules("i80286", "I80286", i80286),
        ...descriptionRules("v30", "V30", v30),
        // From a .cpu I8080 or I8085 line to the next .cpu of another CPU, statements use Intel's mnemonics and registers.
        i8080: {
            begin: `^(?=[ \\t]*(?i:\\.cpu)[ \\t]+${i8080Cpus}${boundary})`,
            end: `^(?=[ \\t]*(?i:\\.cpu)[ \\t]+(?!${i8080Cpus}${boundary}))`,
            patterns: [{ include: "#constant-definition" }, { include: "#i8080-statement" }]
        },
        "i8080-statement": {
            begin: `^(?=[ \\t]*\\S)[ \\t]*(?:(?:(${definition})(:)(?!:)|(:)(?![:+-]))[ \\t]*)?`,
            beginCaptures: {
                "1": { name: "entity.name.label.retrocore" },
                "2": { name: "punctuation.separator.label.retrocore" },
                "3": { name: "entity.name.label.retrocore" }
            },
            end: "$",
            patterns: [
                { include: "#directives" },
                i8080InstructionRule(i8080Flow, "keyword.control.flow.retrocore"),
                i8080InstructionRule(i8080Ordinary, "keyword.other.opcode.retrocore"),
                ...operands
            ]
        },
        "i8080-registers": {
            patterns: [
                {
                    match: `(?<![\\w$.@])(${alternatives(i8080Registers)})(?![\\w])`,
                    captures: { "1": { name: "variable.language.register.retrocore" } }
                }
            ]
        },
        // From a .cpu Z80 or R800 line to the next .cpu of another CPU, statements use the Z80's mnemonics and registers.
        z80: {
            begin: `^(?=[ \\t]*(?i:\\.cpu)[ \\t]+(?i:Z80|R800)${boundary})`,
            end: `^(?=[ \\t]*(?i:\\.cpu)[ \\t]+(?!(?i:Z80|R800)${boundary}))`,
            patterns: [{ include: "#constant-definition" }, { include: "#z80-statement" }]
        },
        "z80-statement": {
            begin: `^(?=[ \\t]*\\S)[ \\t]*(?:(?:(${definition})(:)(?!:)|(:)(?![:+-]))[ \\t]*)?`,
            beginCaptures: {
                "1": { name: "entity.name.label.retrocore" },
                "2": { name: "punctuation.separator.label.retrocore" },
                "3": { name: "entity.name.label.retrocore" }
            },
            end: "$",
            patterns: [
                { include: "#directives" },
                z80InstructionRule(z80Flow, "keyword.control.flow.retrocore", true),
                z80InstructionRule(z80Ordinary, "keyword.other.opcode.retrocore", false),
                ...operands
            ]
        },
        "z80-registers": {
            patterns: [
                {
                    match: `(?<![\\w$.@'])(${alternatives(z80Registers)})(?![\\w'])`,
                    captures: { "1": { name: "variable.language.register.retrocore" } }
                },
                { match: "[\\[\\]]", name: "punctuation.section.brackets.retrocore" }
            ]
        },
        merlin: {
            // Spaced as the tools read it, the pragma may carry the documentation lint's words too, before or after the dialect:
            // whole words separated by whitespace, up to a " -- " reason.
            begin: "\\A[ \\t]*; (?i:retrocore:)(?![ \\t]* -- )[ \\t]*(?:[^\\s]+(?![ \\t]* -- )[ \\t]+)*?(?i:dialect=merlin)(?=[ \\t]|$).*$",
            beginCaptures: { "0": { patterns: [{ include: "#comments" }] } },
            end: "(?!)",
            patterns: [
                { match: "^[*;].*$", name: "comment.line.semicolon.retrocore" },
                {
                    begin: "^(?=[ \\t]*\\S)(?:([^\\s;*]+)[ \\t]+|([^\\s;*]+)$)?[ \\t]*",
                    beginCaptures: {
                        "1": { name: "entity.name.label.retrocore" },
                        "2": { name: "entity.name.label.retrocore" }
                    },
                    end: "$",
                    patterns: [
                        {
                            begin: "\\G((?i:ASC|DCI|INV|FLS|REV|STR|HEX|DFB|DB|DA|DW|DDB|ADR|ADRL|DS|ORG|EQU|DUM|DEND|CHK|ERR|XC|MX|MAC|EOM|PMC|DO|ELSE|FIN|IF|LUP|PUT|USE|SAV|DSK|TYP|ENT|EXT)|<<<|>>>|--\\^|=)(?=[\\s;]|$)",
                            beginCaptures: { "1": { name: "keyword.control.directive.retrocore" } },
                            end: "$",
                            patterns: [{ include: "#literals" }, { include: "#operators" }, { include: "#symbols" }]
                        },
                        instructionRule(flow, "keyword.control.flow.retrocore"),
                        instructionRule(accumulator, "keyword.other.opcode.retrocore"),
                        instructionRule(ordinary, "keyword.other.opcode.retrocore"),
                        ...operands
                    ]
                }
            ]
        },
        "constant-definition": {
            // Name = expr, Name := expr, Name .set expr, and Name: .equ expr or Name: .set expr.
            begin: `^[ \\t]*(${definition})(?:[ \\t]*(:?=|(?i:\\.set)${boundary})|(:)[ \\t]*((?i:\\.(?:equ|set))${boundary}))`,
            beginCaptures: {
                "1": { name: "variable.other.constant.definition.retrocore" },
                "2": { name: "keyword.operator.assignment.retrocore" },
                "3": { name: "punctuation.separator.label.retrocore" },
                "4": { name: "keyword.control.directive.retrocore" }
            },
            end: "$",
            patterns: operands
        },
        statement: {
            begin: `^(?=[ \\t]*\\S)[ \\t]*(?:(?:(${definition})(:)(?!:)|(:)(?![:+-]))[ \\t]*)?`,
            beginCaptures: {
                "1": { name: "entity.name.label.retrocore" },
                "2": { name: "punctuation.separator.label.retrocore" },
                "3": { name: "entity.name.label.retrocore" }
            },
            end: "$",
            patterns: [
                { include: "#directives" },
                instructionRule(flow.filter(name => !/^BB[RS]/.test(name)), "keyword.control.flow.retrocore"),
                instructionRule(flow.filter(name => /^BB[RS]/.test(name)), "keyword.control.flow.retrocore", [], false),
                instructionRule(accumulator, "keyword.other.opcode.retrocore", [{
                    match: "\\G[ \\t]+([aA])(?=[ \\t]*(?:;|$))",
                    captures: { "1": { name: "variable.language.register.retrocore" } }
                }]),
                instructionRule(ordinary, "keyword.other.opcode.retrocore"),
                ...operands
            ]
        },
        directives: {
            patterns: [
                {
                    begin: `\\G[ \\t]*((?i:\\.cpu))${boundary}`,
                    beginCaptures: { "1": { name: "keyword.control.directive.retrocore" } },
                    end: "$",
                    patterns: [
                        { include: "#comments" },
                        { match: `\\b${alternatives([...variants.keys(), "65SC02", "Z80", "R800", "M6800", "M6801", "HD6301", "M6809", "HD6309", "M50740", "M68000", "M68030", "TMS9900", "GPL", "I8080", "I8085", "I8086", "I80186", "I80286", "V30"])}\\b`, name: "constant.language.processor.retrocore" },
                        ...operands
                    ]
                },
                {
                    begin: `\\G[ \\t]*((?i:\\.rom))${boundary}`,
                    beginCaptures: { "1": { name: "keyword.control.directive.retrocore" } },
                    end: "$",
                    patterns: [
                        { match: `\\G[ \\t]+(${identifier}(?:\\.${identifier})+)`, captures: { "1": { name: "entity.name.type.retrocore" } } },
                        ...operands
                    ]
                },
                {
                    begin: `\\G[ \\t]*((?i:\\.set))${boundary}[ \\t]+(${definition})(?=[ \\t]*,)`,
                    beginCaptures: {
                        "1": { name: "keyword.control.directive.retrocore" },
                        "2": { name: "variable.other.constant.definition.retrocore" }
                    },
                    end: "$",
                    patterns: operands
                },
                ...["proc", "scope"].map(directive => ({
                    begin: `\\G[ \\t]*((?i:\\.${directive}))${boundary}[ \\t]+(${identifier})${boundary}`,
                    beginCaptures: {
                        "1": { name: "keyword.control.directive.retrocore" },
                        "2": { name: directive === "proc" ? "entity.name.label.retrocore" : "entity.name.namespace.retrocore" }
                    },
                    end: "$",
                    patterns: operands
                })),
                {
                    begin: `\\G[ \\t]*((?i:\\.(?:[ai](?:8|16)|equ|set|byte|word|dword|res|org|logicalorg|align|dum|dend|checksum|assert|export|hiascii|section|include|incbin|macro|endmacro|local|exitmacro|if|elseif|else|endif|ifdef|ifndef|ifblank|repeat|endrepeat|proc|endproc|scope|endscope|using|setcpu|p02|pc02|psc02|p816|segment|code|rodata|data|bss|zeropage|addr|endmac|endrep|define|undefine|struct|endstruct|union|endunion|enum|endenum|tag|charmap|ascii|asciiz|byt|dbyt|faraddr|lobytes|hibytes|ifconst|ifnconst|ifnblank|ifp02|ifp02x|ifpsc02|ifpc02|ifpwc02|ifpce02|ifp816|ifp4510|ifp45gs02|ifp6280|ifpdtv|ifpm740|ifpsweet16|ifref|ifnref|feature|debuginfo|list|smart|out|warning|error|fatal|global|globalzp|import|importzp|exportzp|macpack|reloc|mac)))${boundary}`,
                    beginCaptures: { "1": { name: "keyword.control.directive.retrocore" } },
                    end: "$",
                    patterns: operands
                }
            ]
        },
        comments: {
            patterns: [
                {
                    // ;; documentation comments (docs/DocComments.md): sections, links, references and code.
                    begin: "(;;)",
                    beginCaptures: { "1": { name: "punctuation.definition.comment.retrocore" } },
                    end: "$",
                    name: "comment.line.documentation.retrocore",
                    patterns: [
                        {
                            match: "\\G[ \\t]*((?i:In|Out|Flags|Errors|Uses|Keeps|Entry|Calls|Cycles|Stack|Model|Parameters|Members|Example|See(?: also)?|Deprecated|Inherit|Include|Also)):",
                            captures: { "1": { name: "keyword.other.documentation.retrocore" } }
                        },
                        { match: "<(?![\\s=\\d])[^<>]+>", name: "markup.underline.link.retrocore" },
                        { match: "\\{[\\w@.:]+\\}", name: "variable.parameter.documentation.retrocore" },
                        { match: "`[^`]*`", name: "markup.inline.raw.retrocore" }
                    ]
                },
                {
                    // A "; retrocore:" pragma (docs/NativeAssembly.md), spaced as the tools read it: its words, and an exclusion's rule IDs. The
                    // reason after " -- " stays a plain comment.
                    begin: "(;) ((?i:retrocore:))",
                    beginCaptures: {
                        "1": { name: "punctuation.definition.comment.retrocore" },
                        "2": { name: "keyword.other.pragma.retrocore" }
                    },
                    end: "$",
                    name: "comment.line.pragma.retrocore",
                    patterns: [
                        { match: " -- .*$", name: "comment.line.semicolon.retrocore" },
                        {
                            match: "(?<![\\w-])((?i:dialect|style|overlay|ignore))(=)",
                            captures: {
                                "1": { name: "keyword.other.pragma.retrocore" },
                                "2": { name: "keyword.operator.assignment.retrocore" }
                            }
                        },
                        { match: "(?<=[=,])[a-z]+(?:-[a-z]+)*", name: "constant.other.pragma.retrocore" },
                        { match: "[:|,]", name: "punctuation.separator.pragma.retrocore" }
                    ]
                },
                {
                    match: "(;).*$",
                    name: "comment.line.semicolon.retrocore",
                    captures: { "1": { name: "punctuation.definition.comment.retrocore" } }
                }
            ]
        },
        literals: {
            patterns: [
                {
                    begin: "'",
                    end: "'|(?=$)",
                    name: "string.quoted.single.retrocore",
                    beginCaptures: { "0": { name: "punctuation.definition.string.begin.retrocore" } },
                    endCaptures: { "0": { name: "punctuation.definition.string.end.retrocore" } }
                },
                {
                    begin: "\"",
                    end: "\"|(?=$)",
                    name: "string.quoted.double.retrocore",
                    beginCaptures: { "0": { name: "punctuation.definition.string.begin.retrocore" } },
                    endCaptures: { "0": { name: "punctuation.definition.string.end.retrocore" } }
                },
                { match: "(?<![\\w$])(?:\\$[0-9A-Fa-f]+|0[xX][0-9A-Fa-f]+)\\b", name: "constant.numeric.hex.retrocore" },
                { match: "(?<!\\w)%[01]+\\b", name: "constant.numeric.binary.retrocore" },
                { match: "(?<!\\w)[0-9]+\\b", name: "constant.numeric.decimal.retrocore" }
            ]
        },
        operators: {
            patterns: [
                { match: "#", name: "keyword.operator.immediate.retrocore" },
                { match: "(?<![\\w$.])(?:[aAzZ]:(?!:)|!(?!=))", name: "keyword.operator.width.retrocore" },
                { match: "(?i:\\.(?:not|and|or|xor|mod|lobyte|hibyte|bankbyte|paramcount|sizeof|time|version|defined|def|definedmacro|strlen|strat|ident|concat|string|sprintf|min|max|loword|hiword|match|xmatch|tcount|blank|left|right|mid|const|cpu))\\b", name: "keyword.operator.retrocore" },
                { match: "==|!=|<=|>=|<<|>>|&&|\\|\\||[=+*/&|^~<>-]", name: "keyword.operator.retrocore" },
                { match: "[()]", name: "punctuation.section.parens.retrocore" },
                { match: ",", name: "punctuation.separator.operand.retrocore" }
            ]
        },
        registers: {
            match: "(?<=,)[ \\t]*([XxYy])(?=[ \\t]*(?:\\)|;|$))",
            captures: { "1": { name: "variable.language.register.retrocore" } }
        },
        "anonymous-labels": {
            match: ":(?:\\++|-+)",
            name: "variable.other.symbol.retrocore"
        },
        symbols: {
            match: reference,
            name: "variable.other.symbol.retrocore"
        }
    }
};

const output = resolve(extension, "syntaxes", "retrocore.tmLanguage.json");
writeGenerated(output, JSON.stringify(grammar, null, 2) + "\n", "Assembly grammar is stale. Run npm run generate:grammar.");
console.log(`Retrocore grammar: ${instructions.size} 6502 family mnemonics from ${variants.size} complete CPU maps, ${z80Instructions.size} Z80 mnemonics, ${m6800Instructions.size} 6800, 6801 and 6301 mnemonics, ${m6809.flow.length + m6809.ordinary.length} M6809 mnemonics, ${hd6309.flow.length + hd6309.ordinary.length} HD6309 mnemonics, ${m740.flow.length + m740.ordinary.length} M50740 mnemonics, ${i8080Instructions.size} 8080 and 8085 mnemonics, ${i8086.flow.length + i8086.ordinary.length} 8086 mnemonics, ${i80186.flow.length + i80186.ordinary.length} 80186 mnemonics, ${i80286.flow.length + i80286.ordinary.length} 80286 mnemonics and ${v30.flow.length + v30.ordinary.length} V30 mnemonics.`);
