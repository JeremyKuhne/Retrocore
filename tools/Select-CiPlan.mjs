// Copyright (c) 2026 Jeremy W Kuhne
// SPDX-License-Identifier: MIT

// Computes a scoped CI execution plan from changed files so pull requests run only the build targets, .NET test
// classes, debug adapter scripts, samples and editor tests affected by the diff. Full runs (--full, main, merge_group,
// workflow_dispatch, ci:full label, or any core/shared/unrecognized file) run everything.
//
//     node tools/Select-CiPlan.mjs --base <sha> --head <sha> [--github-output <path>] [--plan-file <path>]
//     node tools/Select-CiPlan.mjs --full [--github-output <path>] [--plan-file <path>]
//     node tools/Select-CiPlan.mjs --files-file <path> [--plan-file <path>]

import { execFileSync } from "node:child_process";
import { appendFileSync, existsSync, readdirSync, readFileSync, realpathSync, writeFileSync } from "node:fs";
import { basename, dirname, join } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { collectTestClasses, testClassWeight } from "./Select-TestPart.mjs";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");

// Every DAP script run by the debug-adapter-tests job (order preserved for readable logs).
export const ALL_DAP_SCRIPTS = [
    "tools/Test-Trs80Dap.mjs",
    "tools/Test-Trs80Model3Dap.mjs",
    "tools/Test-Apple1Dap.mjs",
    "tools/Test-Apple1BasicDap.mjs",
    "tools/Test-PetDap.mjs",
    "tools/Test-PetBasicDap.mjs",
    "tools/Test-Vic20Dap.mjs",
    "tools/Test-Vic20BasicDap.mjs",
    "tools/Test-C64Dap.mjs",
    "tools/Test-C64BasicDap.mjs",
    "tools/Test-C128BasicDap.mjs",
    "tools/Test-C128Dap.mjs",
    "tools/Test-IntegerBasicDap.mjs",
    "tools/Test-Breakpoints.mjs",
    "tools/Test-InterruptHitsDap.mjs",
    "tools/Test-Memory.mjs",
    "tools/Test-IIeDap.mjs",
    "tools/Test-IIPlusDap.mjs",
    "tools/Test-Apple3Dap.mjs",
    "tools/Test-BlockMediaDap.mjs",
    "tools/Test-SoftCardDap.mjs",
    "tools/Test-SoftCard3Dap.mjs",
    "tools/Test-BusinessBasicDap.mjs",
    "tools/Test-CocoDap.mjs",
    "tools/Test-BbcDap.mjs",
    "tools/Test-AltairDap.mjs",
    "tools/Test-ImsaiDap.mjs",
    "tools/Test-SolDap.mjs",
    "tools/Test-Osi400Dap.mjs",
    "tools/Test-Trs80Model100Dap.mjs",
    "tools/Test-Trs80Model100BasicDap.mjs",
    "tools/Test-AtariDap.mjs",
    "tools/Test-ColecoDap.mjs",
    "tools/Test-AppleIIgsDap.mjs",
    "tools/Test-AdamDap.mjs",
    "tools/Test-MsxDap.mjs",
    "tools/Test-SpectrumDap.mjs",
    "tools/Test-Zx81Dap.mjs",
    "tools/Test-JupiterAceDap.mjs",
    "tools/Test-CpcDap.mjs",
    "tools/Test-IbmPcDap.mjs",
    "tools/Test-PcjrDap.mjs",
    "tools/Test-Tandy1000Dap.mjs"
];

export const ALL_SAMPLES = [
    "adventure",
    "portable",
    "portable-z80",
    "portable-6809",
    "portable-tms9900",
    "portable-8088",
    "adlib",
    "mt32",
    "vga",
    "basic-menu",
    "basic-menu-commodore",
    "basic-menu-trs80",
    "basic-menu-coco",
    "basic-menu-bbc"
];

export const ALL_PROJECT_DAP_SCRIPTS = [
    "tools/Test-AdventureDap.mjs",
    "tools/Test-ProjectDap.mjs",
    "tools/Test-NewProjectDap.mjs",
    "tools/Test-OffMachine.mjs"
];

// Core / shared .NET projects whose changes affect too much of the codebase to scope safely.
const CORE_DOTNET_PROJECTS = new Set([
    "Retrocore.Core",
    "Retrocore.Assembler",
    "Retrocore.Basic",
    "Retrocore.Media",
    "Retrocore.Pascal",
    "Retrocore.Machines.Chips",
    "Retrocore.Hosting",
    "Retrocore.Debug",
    "Retrocore.Generators",
    "Retrocore.Input"
]);

// Projects whose changes affect the VS Code language server / debug host or machines launched by editor-tests.
const EDITOR_IMPACTING_PROJECTS = new Set([
    "Retrocore.Core",
    "Retrocore.Assembler",
    "Retrocore.Basic",
    "Retrocore.Media",
    "Retrocore.Hosting",
    "Retrocore.Debug",
    "Retrocore.Generators",
    "Retrocore.Machines.Apple2",
    "Retrocore.Machines.Trs80",
    "Retrocore.Machines.Coco",
    "Retrocore.Machines.Acorn",
    "Retrocore.Machines.Commodore"
]);

// Per-leaf-project domain metadata: class-name prefixes (in addition to namespace/using matching),
// DAP scripts, and sample projects exercised by each leaf project.
const DOMAIN_MAP = {
    "Retrocore.Desktop": {
        prefixes: ["Desktop"],
        dap: [],
        samples: []
    },
    "Retrocore.Machines.Acorn": {
        prefixes: ["Acorn", "Bbc"],
        dap: ["tools/Test-BbcDap.mjs"],
        samples: ["adventure", "portable", "basic-menu-bbc"]
    },
    "Retrocore.Machines.Altair": {
        prefixes: ["Altair", "Solos"],
        dap: ["tools/Test-AltairDap.mjs", "tools/Test-InterruptHitsDap.mjs"],
        samples: []
    },
    "Retrocore.Machines.Alto": {
        prefixes: ["Alto", "Mesa", "Bcpl"],
        dap: [],
        samples: []
    },
    "Retrocore.Machines.Apple1": {
        prefixes: ["Apple1"],
        dap: ["tools/Test-Apple1Dap.mjs", "tools/Test-Apple1BasicDap.mjs"],
        samples: ["adventure", "portable"]
    },
    "Retrocore.Machines.Apple2": {
        prefixes: ["Apple2", "AppleSoft", "DiskII", "Disk35", "Dos33", "ProDos", "SoftCard", "SuperSerial", "Grappler", "ScsiLaunch", "Videoterm", "IntegerBasic", "LanguageCard", "Mockingboard", "SuperDrive", "A2r"],
        dap: [
            "tools/Test-IIeDap.mjs",
            "tools/Test-IIPlusDap.mjs",
            "tools/Test-IntegerBasicDap.mjs",
            "tools/Test-SoftCardDap.mjs",
            "tools/Test-Breakpoints.mjs",
            "tools/Test-InterruptHitsDap.mjs",
            "tools/Test-Memory.mjs",
            "tools/Test-BlockMediaDap.mjs"
        ],
        samples: ["adventure", "portable", "portable-z80", "basic-menu"]
    },
    "Retrocore.Machines.Apple2gs": {
        prefixes: ["Apple2gs", "Adb"],
        dap: ["tools/Test-AppleIIgsDap.mjs"],
        samples: []
    },
    "Retrocore.Machines.Apple3": {
        prefixes: ["Apple3", "Sos", "BusinessBasic"],
        dap: ["tools/Test-Apple3Dap.mjs", "tools/Test-SoftCard3Dap.mjs", "tools/Test-BusinessBasicDap.mjs"],
        samples: ["adventure", "portable"]
    },
    "Retrocore.Machines.Atari": {
        prefixes: ["Atari", "Antic", "Gtia", "Pokey", "Sio"],
        dap: ["tools/Test-AtariDap.mjs"],
        samples: ["adventure", "portable"]
    },
    "Retrocore.Machines.AtariST": {
        prefixes: ["St", "Ste", "MegaSte", "Stacy", "Tos", "Stx", "Wd1772"],
        dap: [],
        samples: []
    },
    "Retrocore.Machines.Coco": {
        prefixes: ["Coco", "Dragon", "RsDos"],
        dap: ["tools/Test-CocoDap.mjs", "tools/Test-InterruptHitsDap.mjs"],
        samples: ["portable-6809", "basic-menu-coco"]
    },
    "Retrocore.Machines.Coleco": {
        prefixes: ["Coleco", "Adam"],
        dap: ["tools/Test-ColecoDap.mjs", "tools/Test-AdamDap.mjs"],
        samples: ["portable-z80"]
    },
    "Retrocore.Machines.Commodore": {
        prefixes: ["C64", "C128", "Pet", "Vic20", "Commodore", "Cbm", "Dos1541", "Dos4040", "Sid", "Vic", "Cia"],
        dap: [
            "tools/Test-PetDap.mjs",
            "tools/Test-PetBasicDap.mjs",
            "tools/Test-Vic20Dap.mjs",
            "tools/Test-Vic20BasicDap.mjs",
            "tools/Test-C64Dap.mjs",
            "tools/Test-C64BasicDap.mjs",
            "tools/Test-C128Dap.mjs",
            "tools/Test-C128BasicDap.mjs",
            "tools/Test-InterruptHitsDap.mjs"
        ],
        samples: ["adventure", "portable", "basic-menu-commodore"]
    },
    "Retrocore.Machines.Imsai": {
        prefixes: ["Imsai"],
        dap: ["tools/Test-ImsaiDap.mjs"],
        samples: []
    },
    "Retrocore.Machines.Sol": {
        prefixes: ["Sol", "Solos"],
        dap: ["tools/Test-SolDap.mjs"],
        samples: []
    },
    "Retrocore.Machines.Kaypro": {
        prefixes: ["Kaypro", "Cpm"],
        dap: [],
        samples: ["portable-z80"]
    },
    "Retrocore.Machines.Lisa": {
        prefixes: ["Lisa"],
        dap: [],
        samples: []
    },
    "Retrocore.Machines.Macintosh": {
        prefixes: ["Mac", "Macintosh", "Hfs", "Mfs", "ImageWriter", "LocalTalk"],
        dap: [],
        samples: []
    },
    "Retrocore.Machines.Msx": {
        prefixes: ["Msx"],
        dap: ["tools/Test-MsxDap.mjs"],
        samples: []
    },
    "Retrocore.Machines.Cpc": {
        prefixes: ["Cpc"],
        dap: ["tools/Test-CpcDap.mjs"],
        samples: []
    },
    "Retrocore.Machines.Spectrum": {
        prefixes: ["Spectrum"],
        dap: ["tools/Test-SpectrumDap.mjs"],
        samples: []
    },
    "Retrocore.Machines.Zx81": {
        prefixes: ["Zx81"],
        dap: ["tools/Test-Zx81Dap.mjs"],
        samples: []
    },
    "Retrocore.Machines.JupiterAce": {
        prefixes: ["JupiterAce"],
        dap: ["tools/Test-JupiterAceDap.mjs"],
        samples: []
    },
    "Retrocore.Machines.Tandy1000": {
        prefixes: ["Tandy1000"],
        dap: ["tools/Test-Tandy1000Dap.mjs"],
        samples: ["portable-8088", "adlib", "mt32", "vga"]
    },
    "Retrocore.Machines.Osi": {
        prefixes: ["Osi"],
        dap: ["tools/Test-Osi400Dap.mjs"],
        samples: []
    },
    "Retrocore.Machines.Pc": {
        prefixes: ["Pc", "Cga", "Ega", "Mda", "Vga"],
        dap: ["tools/Test-IbmPcDap.mjs", "tools/Test-PcjrDap.mjs"],
        samples: ["portable-8088", "adlib", "mt32", "vga"]
    },
    "Retrocore.Machines.Roland": {
        prefixes: ["Roland", "Mpu401"],
        dap: ["tools/Test-IbmPcDap.mjs", "tools/Test-Tandy1000Dap.mjs"],
        samples: []
    },
    "Retrocore.Machines.S100": {
        prefixes: ["S100", "Altair", "Imsai", "Solos"],
        dap: ["tools/Test-AltairDap.mjs", "tools/Test-ImsaiDap.mjs", "tools/Test-SolDap.mjs"],
        samples: []
    },
    "Retrocore.Machines.Ti99": {
        prefixes: ["Ti99", "TiBasic", "TiExtendedBasic", "Tms9918"],
        dap: [],
        samples: ["portable-tms9900"]
    },
    "Retrocore.Machines.Trs80": {
        prefixes: ["Trs80", "Trsdos", "Newdos", "Level1", "Level2"],
        dap: [
            "tools/Test-Trs80Dap.mjs",
            "tools/Test-Trs80Model3Dap.mjs",
            "tools/Test-Breakpoints.mjs",
            "tools/Test-InterruptHitsDap.mjs",
            "tools/Test-Memory.mjs"
        ],
        samples: ["adventure", "portable-z80", "basic-menu-trs80"]
    },
    "Retrocore.Machines.Trs80Model100": {
        prefixes: ["Trs80Model100", "Model100", "Tpdd"],
        dap: ["tools/Test-Trs80Model100Dap.mjs", "tools/Test-Trs80Model100BasicDap.mjs"],
        samples: []
    },
    "Retrocore.Cpu.Alto": { prefixes: ["Alto"], dap: [], samples: [] },
    "Retrocore.Cpu.Cop400": { prefixes: ["Cop400"], dap: [], samples: [] },
    "Retrocore.Cpu.I8080": { prefixes: ["I8080", "Cpu8080", "Z80"], dap: [], samples: [] },
    "Retrocore.Cpu.I80186": { prefixes: ["I80186"], dap: [], samples: [] },
    "Retrocore.Cpu.I80286": { prefixes: ["I80286"], dap: [], samples: [] },
    "Retrocore.Cpu.I8086": { prefixes: ["I8086", "Cpu8086"], dap: [], samples: [] },
    "Retrocore.Cpu.Mcs96": { prefixes: ["Intel8098", "Roland"], dap: [], samples: [] },
    "Retrocore.Cpu.M6502": { prefixes: ["M6502", "Cpu6502", "Opcode", "Processor"], dap: [], samples: [] },
    "Retrocore.Cpu.M6800": { prefixes: ["M6800", "Cpu6800", "Hd6301"], dap: [], samples: [] },
    "Retrocore.Cpu.M68000": { prefixes: ["M68000", "Cpu68000"], dap: [], samples: [] },
    "Retrocore.Cpu.M68030": { prefixes: ["M68030"], dap: [], samples: [] },
    "Retrocore.Cpu.M6809": { prefixes: ["M6809", "Hd6309", "Cpu6809"], dap: [], samples: [] },
    "Retrocore.Cpu.M740": { prefixes: ["M740", "Cpu740"], dap: [], samples: [] },
    "Retrocore.Cpu.Pic1650": { prefixes: ["Pic1650", "Pic1654"], dap: [], samples: [] },
    "Retrocore.Cpu.Tms9900": { prefixes: ["Tms9900"], dap: [], samples: [] },
    "Retrocore.Cpu.V30": { prefixes: ["V30"], dap: [], samples: [] },
    "Retrocore.Cpu.W65C816": { prefixes: ["W65C816", "Cpu65816"], dap: [], samples: [] },
    "Retrocore.Cpu.Z80": { prefixes: ["Z80"], dap: [], samples: [] }
};

// Always-run cross-machine sanity tests whenever any machine project changes.
const MACHINE_SMOKE_TESTS = [
    "Retrocore.Tests.MachineCapabilityTests",
    "Retrocore.Tests.ProjectCatalogTests",
    "Retrocore.Tests.RomSourceListTests"
];

// Files that are read directly by .NET tests even though they live under docs/ or .claude/.
const TESTED_DOC_FILES = new Set([
    "docs/Bibliography.md",
    "docs/NativeAssembly.md",
    "docs/AssemblyStyle.md"
]);

// Files that always require a full CI run (build infrastructure, CI scripts, SDK, license notices).
function triggersFullRun(path) {
    if (path === ".github/workflows/ci.yml") return true;
    if (path === "Directory.Build.props" || path === "Directory.Build.targets") return true;
    if (path === "Retrocore.slnx" || path === "global.json" || path === ".editorconfig") return true;
    if (path === "THIRD-PARTY-NOTICES") return true;
    if (path === "tests/Retrocore.Tests/Retrocore.Tests.csproj") return true;
    if (path === "tools/Select-CiPlan.mjs" || path === "tools/Select-TestPart.mjs" || path === "tools/Run-CiTasks.mjs" || path === "tools/DapClient.mjs" || path === "tools/TestMedia.mjs") return true;
    if (path.startsWith("sdk/")) return true;
    return false;
}

// Files that require multi-TFM (net10.0 + net11.0) verification even on PRs.
function requiresMultiTfm(path) {
    return path === "Directory.Build.props"
        || path === "Directory.Build.targets"
        || path === "global.json"
        || path === "Retrocore.slnx"
        || path.endsWith(".csproj");
}

// Pure non-code documentation or metadata files that do not affect any CI test.
function isPureNonCodeFile(path) {
    if (TESTED_DOC_FILES.has(path)) return false;
    if (path.startsWith(".claude/skills/retrocore-native-assembly/")) return false;
    if (path.startsWith("docs/")) return true;
    if (path.startsWith(".claude/")) return true;
    if (path === ".github/workflows/fresh-clone.yml" || path === ".github/workflows/preview.yml"
        || path === ".github/workflows/desktop.yml" || path === ".github/workflows/stores.yml"
        || path === ".github/workflows/printer-fonts.yml") return true;
    return path === "README.md"
        || path === "AGENTS.md"
        || path === "LICENSE"
        || path === ".gitignore"
        || path === ".gitattributes"
        || path === ".git-blame-ignore-revs";
}

// Files outside extension/ that feed extension/scripts/generate-grammar.mjs, generate-basic-grammar.mjs, or copy-schema.mjs,
// and the Desktop's icons, whose drawings the extension's tests compare with its own.
function affectsExtensionGrammar(path) {
    if (path.startsWith("extension/")) return true;
    if (path === "src/Retrocore.Debug/Project/project-1.schema.json") return true;
    if (path === "src/Retrocore.Desktop/Codicon.cs") return true;
    if (path.startsWith("src/Retrocore.Basic/")) return true;
    if (path === "src/Retrocore.Machines.Acorn/Roms/Basic/Assembler.asm") return true;
    if (path === "src/Retrocore.Machines.Apple2/Roms/BlockController.rom.asm") return true;
    if (/^src\/Retrocore\.Cpu\.[^/]+\/.*(Isa\.txt|OpcodeTables\.txt)$/.test(path)) return true;
    return false;
}

// Builds reverse project dependency graph from src/*/*.csproj (excluding hub projects).
export function buildReverseProjectGraph(repoRoot = root) {
    const srcDir = join(repoRoot, "src");
    const reverse = new Map();
    const hubs = new Set(["Retrocore.Hosting", "Retrocore.Debug", "Retrocore.Desktop", "Retrocore.Assembler"]);
    for (const entry of readdirSync(srcDir, { withFileTypes: true })) {
        if (!entry.isDirectory()) continue;
        const projName = entry.name;
        const csproj = join(srcDir, projName, `${projName}.csproj`);
        if (!existsSync(csproj)) continue;
        const xml = readFileSync(csproj, "utf8");
        for (const match of xml.matchAll(/ProjectReference\s+Include="([^"]+)"/g)) {
            const refName = basename(match[1].replace(/\\/g, "/"), ".csproj");
            if (hubs.has(projName)) continue;
            if (!reverse.has(refName)) reverse.set(refName, new Set());
            reverse.get(refName).add(projName);
        }
    }
    return reverse;
}

function expandTransitiveProjects(initialProjects, reverseGraph) {
    const result = new Set(initialProjects);
    const queue = [...initialProjects];
    while (queue.length > 0) {
        const current = queue.shift();
        const dependents = reverseGraph.get(current);
        if (!dependents) continue;
        for (const dep of dependents) {
            if (!result.has(dep)) {
                result.add(dep);
                queue.push(dep);
            }
        }
    }
    return result;
}

// Indexes all .cs files in tests/Retrocore.Tests to map domains, helpers, and direct files to MSTest class names.
function indexTestFiles(repoRoot = root) {
    const testsDir = join(repoRoot, "tests", "Retrocore.Tests");
    const files = readdirSync(testsDir, { recursive: true })
        .map(name => name.replace(/\\/g, "/"))
        .filter(name => /^(?!(obj|bin)\/).*\.cs$/.test(name));

    const testFiles = [];
    const helperFiles = [];
    for (const rel of files) {
        const text = readFileSync(join(testsDir, rel), "utf8");
        const space = /^namespace ([\w.]+)/m.exec(text)?.[1] ?? "Retrocore.Tests";
        const classes = [...text.matchAll(/^\[TestClass\b[^]*?\bclass (\w+)/gm)].map(m => ({
            shortName: m[1],
            fullName: `${space}.${m[1]}`
        }));
        const usings = [...text.matchAll(/^using (Retrocore\.[\w.]+);/gm)].map(m => m[1]);
        const entry = { rel, text, classes, usings };
        if (classes.length > 0) {
            testFiles.push(entry);
        } else {
            const declaredTypes = [
                ...text.matchAll(/^(?:(?:public|internal|file|private|protected)\s+)?(?:(?:static|sealed|abstract|partial|readonly|ref)\s+)*(?:class|struct|record|interface|enum)\s+([A-Z]\w+)/gm)
            ].map(m => m[1]);
            helperFiles.push({ ...entry, declaredTypes });
        }
    }
    return { testFiles, helperFiles };
}

function matchesProjectNamespace(text, usings, projectName) {
    if (usings.some(u => u === projectName || u.startsWith(`${projectName}.`))) return true;
    return text.includes(`${projectName}.`);
}

function matchesDomainPrefix(shortName, prefixes) {
    return prefixes.some(prefix => {
        if (!shortName.startsWith(prefix)) return false;
        if (shortName.length === prefix.length) return true;
        const next = shortName[prefix.length];
        // Require a word boundary (uppercase letter or digit) so "St" doesn't match "StringTests".
        return /[A-Z0-9_]/.test(next);
    });
}

function choosePartCount(classNames) {
    if (classNames.length <= 1) return [1];
    const totalWeight = classNames.reduce((sum, name) => sum + testClassWeight(name), 0);
    let desired = 4;
    if (classNames.length <= 40 && totalWeight <= 140) desired = 1;
    else if (classNames.length <= 160 && totalWeight <= 400) desired = 2;
    const count = Math.min(desired, classNames.length);
    return Array.from({ length: count }, (_, i) => i + 1);
}

export function computeCiPlan({ files = [], full = false, repoRoot = root } = {}) {
    const normalized = files
        .map(f => f.trim().replace(/\\/g, "/"))
        .filter(Boolean);

    const makeFullPlan = (reason, singleTfm = false) => ({
        mode: "full",
        reason,
        singleTfm,
        buildScope: "solution",
        runDotnetBuild: true,
        runDotnetTests: true,
        dotnetTestMode: "full",
        dotnetTestClasses: [],
        dotnetTestParts: [1, 2, 3, 4],
        runDesktopBenchmark: true,
        runDapTests: true,
        dapScripts: [...ALL_DAP_SCRIPTS],
        runSampleTests: true,
        samples: [...ALL_SAMPLES],
        projectDapScripts: [...ALL_PROJECT_DAP_SCRIPTS],
        runToolPack: true,
        runExtensionGrammarTests: true,
        runEditorTests: true
    });

    if (full || normalized.length === 0) {
        return makeFullPlan(full ? "full-requested" : "no-diff-available", false);
    }

    const needMultiTfm = normalized.some(requiresMultiTfm);
    const fullTrigger = normalized.find(triggersFullRun);
    if (fullTrigger) {
        return makeFullPlan(`global-file:${fullTrigger}`, !needMultiTfm);
    }

    if (normalized.every(isPureNonCodeFile)) {
        return {
            mode: "skip",
            reason: "docs-only",
            singleTfm: true,
            buildScope: "none",
            runDotnetBuild: false,
            runDotnetTests: false,
            dotnetTestMode: "none",
            dotnetTestClasses: [],
            dotnetTestParts: [],
            runDesktopBenchmark: false,
            runDapTests: false,
            dapScripts: [],
            runSampleTests: false,
            samples: [],
            projectDapScripts: [],
            runToolPack: false,
            runExtensionGrammarTests: false,
            runEditorTests: false
        };
    }

    const reverseGraph = buildReverseProjectGraph(repoRoot);
    const affectedLeafProjects = new Set();
    const directTestFiles = new Set();
    const dapScripts = new Set();
    const samples = new Set();
    const projectDapScripts = new Set();
    let dotnetFull = false;
    let runDesktopBenchmark = false;
    let runToolPack = false;
    let runExtensionGrammarTests = false;
    let runEditorTests = false;
    let needDebugBuild = false;
    let needSolutionBuild = false;
    let hasTestedDocChange = false;
    let hasAsmDocChange = false;
    let hasSampleDotnetChange = false;
    let hasAssemblerImpact = false;
    let hasMachineImpact = false;

    for (const file of normalized) {
        if (isPureNonCodeFile(file)) continue;

        if (affectsExtensionGrammar(file)) {
            runExtensionGrammarTests = true;
        }

        if (file.startsWith("extension/") || file.startsWith(".vscode/")) {
            runEditorTests = true;
            needDebugBuild = true;

            // A .NET test checks that these settings turn on every style lint rule.
            if (file === ".vscode/settings.json") {
                directTestFiles.add("StyleLintTests.cs");
                needSolutionBuild = true;
            }

            continue;
        }

        if (TESTED_DOC_FILES.has(file) || file.startsWith(".claude/skills/retrocore-native-assembly/")) {
            hasTestedDocChange = true;
            needSolutionBuild = true;
            continue;
        }

        const srcMatch = /^src\/([^/]+)\//.exec(file);
        if (srcMatch) {
            const project = srcMatch[1];
            needSolutionBuild = true;
            runDesktopBenchmark = true;
            if (EDITOR_IMPACTING_PROJECTS.has(project)) {
                runEditorTests = true;
            }
            if (CORE_DOTNET_PROJECTS.has(project)) {
                dotnetFull = true;
                for (const s of ALL_DAP_SCRIPTS) dapScripts.add(s);
                for (const s of ALL_SAMPLES) samples.add(s);
                for (const s of ALL_PROJECT_DAP_SCRIPTS) projectDapScripts.add(s);
                runToolPack = true;
                runExtensionGrammarTests = true;
                runEditorTests = true;
                continue;
            }
            if (project in DOMAIN_MAP) {
                affectedLeafProjects.add(project);
                if (/\.(asm|mac)$/i.test(file)) {
                    hasAsmDocChange = true;
                }
                if (project.startsWith("Retrocore.Cpu.")) {
                    hasAssemblerImpact = true;
                }
                if (project.startsWith("Retrocore.Machines.")) {
                    hasMachineImpact = true;
                }
                continue;
            }
            // Unknown project under src/ -> fail-safe to full run.
            return makeFullPlan(`unknown-src-project:${project}`, !needMultiTfm);
        }

        if (file.startsWith("tools/DosDisk/")) {
            dotnetFull = true;
            needSolutionBuild = true;
            runDesktopBenchmark = true;
            continue;
        }

        // The solution builds it; its archive format is Retrocore.Hosting's, which the .NET tests check.
        if (file.startsWith("tools/SdkArchiver/")) {
            needSolutionBuild = true;
            continue;
        }

        if (file === "tools/Test-DesktopBenchmark.mjs") {
            needSolutionBuild = true;
            runDesktopBenchmark = true;
            continue;
        }

        if (ALL_DAP_SCRIPTS.includes(file)) {
            dapScripts.add(file);
            needDebugBuild = true;
            continue;
        }

        if (ALL_PROJECT_DAP_SCRIPTS.includes(file)) {
            projectDapScripts.add(file);
            if (file === "tools/Test-AdventureDap.mjs") samples.add("adventure");
            if (file === "tools/Test-ProjectDap.mjs" || file === "tools/Test-NewProjectDap.mjs") runToolPack = true;
            needDebugBuild = true;
            continue;
        }

        // The sample job runs it, on the built debug host.
        if (file === "tools/Test-SymbolsOnly.mjs") {
            samples.add("portable");
            needDebugBuild = true;
            continue;
        }

        if (file.startsWith("tools/")) {
            // Other tools (e.g., oracle/PGO/icon scripts) are not run by ci.yml; ignore safely if non-test,
            // or fail-safe if it's a shared .mjs helper imported by DAP tests.
            if (file.endsWith(".mjs") && !file.startsWith("tools/Test-")) {
                return makeFullPlan(`shared-tool-module:${file}`, !needMultiTfm);
            }
            continue;
        }

        const sampleMatch = /^sample\/([^/]+)\//.exec(file);
        if (sampleMatch) {
            const sampleName = sampleMatch[1];
            needDebugBuild = true;
            needSolutionBuild = true;
            hasSampleDotnetChange = true;
            if (/\.(asm|mac)$/i.test(file)) {
                hasAsmDocChange = true;
            }
            if (ALL_SAMPLES.includes(sampleName)) {
                samples.add(sampleName);
                if (sampleName === "adventure") projectDapScripts.add("tools/Test-AdventureDap.mjs");
            } else if (sampleName === "iie") {
                dapScripts.add("tools/Test-IIeDap.mjs");
                dapScripts.add("tools/Test-Memory.mjs");
                runEditorTests = true;
                directTestFiles.add("sample:iie");
            } else if (sampleName === "project") {
                projectDapScripts.add("tools/Test-ProjectDap.mjs");
                runToolPack = true;
                runExtensionGrammarTests = true;
                runEditorTests = true;
            } else {
                // Other samples (coco, softcard, 6809, z80, etc.) have varied DAP/editor consumers -> fail safe.
                return makeFullPlan(`unmapped-sample:${sampleName}`, !needMultiTfm);
            }
            continue;
        }

        if (file.startsWith("tests/Retrocore.Tests/")) {
            needSolutionBuild = true;
            const relTest = file.slice("tests/Retrocore.Tests/".length);
            if (relTest === "TestLocalData.cs" || relTest === "GlobalUsings.cs") {
                dotnetFull = true;
            } else {
                directTestFiles.add(relTest);
            }
            continue;
        }

        if (file.startsWith("tests/Retrocore.Perf/")) {
            // Retrocore.Tests compiles RamBus.cs, CpuWorkload.cs and SystemRomWorkload.cs directly from Retrocore.Perf.
            needSolutionBuild = true;
            runDesktopBenchmark = true;
            dotnetFull = true;
            continue;
        }

        if (file.startsWith("tests/Retrocore.Aot.Tests/")) {
            needSolutionBuild = true;
            runDesktopBenchmark = true;
            continue;
        }

        // Any other unrecognized path -> fail-safe to full run.
        return makeFullPlan(`unclassified-file:${file}`, !needMultiTfm);
    }

    // Expand leaf projects transitively through src/*/*.csproj references.
    const expandedProjects = expandTransitiveProjects(affectedLeafProjects, reverseGraph);
    for (const proj of expandedProjects) {
        if (proj.startsWith("Retrocore.Machines.")) hasMachineImpact = true;
        if (EDITOR_IMPACTING_PROJECTS.has(proj)) runEditorTests = true;
        const meta = DOMAIN_MAP[proj];
        if (!meta) continue;
        for (const d of meta.dap) dapScripts.add(d);
        for (const s of meta.samples) {
            samples.add(s);
            if (s === "adventure") projectDapScripts.add("tools/Test-AdventureDap.mjs");
        }
    }

    // Select scoped .NET test classes when not already running the full .NET suite.
    let dotnetTestClasses = [];
    let dotnetTestMode = "none";
    let dotnetTestParts = [];

    if (dotnetFull) {
        dotnetTestMode = "full";
        dotnetTestParts = [1, 2, 3, 4];
    } else if (expandedProjects.size > 0 || directTestFiles.size > 0 || hasTestedDocChange || hasAsmDocChange || hasSampleDotnetChange) {
        const { testFiles, helperFiles } = indexTestFiles(repoRoot);
        const selected = new Set();

        // 1. Seed helper types from directly edited helpers and helpers referencing affected projects,
        //    then expand transitively to a fixed point so multi-hop helper chains are captured.
        const affectedHelperTypes = new Set();
        const visitedHelpers = new Set();
        for (const helper of helperFiles) {
            const directHit = directTestFiles.has(helper.rel);
            const projHit = [...expandedProjects].some(p => matchesProjectNamespace(helper.text, helper.usings, p));
            if (directHit || projHit) {
                visitedHelpers.add(helper.rel);
                for (const typeName of helper.declaredTypes) affectedHelperTypes.add(typeName);
            }
        }
        let added = true;
        while (added) {
            added = false;
            const patterns = [...affectedHelperTypes].map(t => new RegExp(`\\b${t}\\b`));
            for (const helper of helperFiles) {
                if (visitedHelpers.has(helper.rel)) continue;
                if (patterns.some(re => re.test(helper.text))) {
                    visitedHelpers.add(helper.rel);
                    for (const typeName of helper.declaredTypes) {
                        if (!affectedHelperTypes.has(typeName)) {
                            affectedHelperTypes.add(typeName);
                            added = true;
                        }
                    }
                }
            }
        }

        // If a shared test helper was edited directly and has no declared types (or is a widely used helper), fail-safe.
        for (const rel of directTestFiles) {
            if (rel === "sample:iie") continue;
            const isTest = testFiles.some(f => f.rel === rel);
            const isHelper = helperFiles.some(f => f.rel === rel);
            if (!isTest && !isHelper) {
                dotnetFull = true;
            }
        }

        if (!dotnetFull) {
            for (const tf of testFiles) {
                let matched = directTestFiles.has(tf.rel);

                if (!matched && directTestFiles.has("sample:iie")) {
                    if (tf.text.includes("Inputs\\IIe") || tf.text.includes("Inputs/IIe") || tf.text.includes("sample/iie") || tf.text.includes("\"Inputs\", \"IIe\"")) {
                        matched = true;
                    }
                }

                if (!matched && hasTestedDocChange) {
                    if (tf.text.includes("Bibliography") || tf.text.includes("NativeAssembly") || tf.text.includes("AssemblyStyle") || tf.classes.some(c => c.shortName.includes("Documentation") || c.shortName.includes("HistoricalName"))) {
                        matched = true;
                    }
                }

                if (!matched && hasAssemblerImpact) {
                    if (matchesProjectNamespace(tf.text, tf.usings, "Retrocore.Assembler") || matchesProjectNamespace(tf.text, tf.usings, "Retrocore.Isa")) {
                        matched = true;
                    }
                }

                if (!matched) {
                    for (const proj of expandedProjects) {
                        const meta = DOMAIN_MAP[proj];
                        if (matchesProjectNamespace(tf.text, tf.usings, proj)) {
                            matched = true;
                            break;
                        }
                        if (meta && tf.classes.some(c => matchesDomainPrefix(c.shortName, meta.prefixes))) {
                            matched = true;
                            break;
                        }
                    }
                }

                if (!matched && affectedHelperTypes.size > 0) {
                    for (const helperType of affectedHelperTypes) {
                        if (new RegExp(`\\b${helperType}\\b`).test(tf.text)) {
                            matched = true;
                            break;
                        }
                    }
                }

                if (matched) {
                    for (const c of tf.classes) selected.add(c.fullName);
                }
            }

            if (hasMachineImpact) {
                const allKnown = collectTestClasses(repoRoot);
                for (const smoke of MACHINE_SMOKE_TESTS) {
                    if (allKnown.has(smoke)) selected.add(smoke);
                }
            }

            // One source's new name can be a word in any other source's comments, so the lints of sources against
            // the SDK's modules run: the DocumentationIsClean tests, and those that take the SDK's modules from
            // SdkDocumentationTests.
            if (hasAsmDocChange) {
                for (const tf of testFiles) {
                    if (!/\bpublic [^(\n]*DocumentationIsClean\w*\(|\bSdkDocumentationTests\.Sets\b/.test(tf.text)) continue;
                    for (const c of tf.classes) selected.add(c.fullName);
                }
            }

            if (hasAsmDocChange || hasSampleDotnetChange) {
                const allKnown = collectTestClasses(repoRoot);
                const extra = hasSampleDotnetChange
                    ? ["Retrocore.Tests.SdkDocumentationTests", "Retrocore.Tests.HistoricalNameTests", "Retrocore.Tests.ProjectHeaderTests", "Retrocore.Tests.ProjectLaunchTests", "Retrocore.Tests.ProjectScaffoldTests"]
                    : ["Retrocore.Tests.SdkDocumentationTests", "Retrocore.Tests.HistoricalNameTests", "Retrocore.Tests.ProjectHeaderTests"];
                for (const name of extra) {
                    if (allKnown.has(name)) selected.add(name);
                }
            }

            if (selected.size === 0) {
                // Fail-safe: if we expected .NET tests to run but matched nothing, run full suite.
                dotnetFull = true;
            }
        }

        if (dotnetFull) {
            dotnetTestMode = "full";
            dotnetTestParts = [1, 2, 3, 4];
        } else {
            dotnetTestClasses = [...selected].sort();
            dotnetTestMode = "scoped";
            dotnetTestParts = choosePartCount(dotnetTestClasses);
        }
    }

    const orderedDap = ALL_DAP_SCRIPTS.filter(s => dapScripts.has(s));
    const orderedSamples = ALL_SAMPLES.filter(s => samples.has(s));
    const orderedProjectDap = ALL_PROJECT_DAP_SCRIPTS.filter(s => projectDapScripts.has(s));

    const runDotnetTests = dotnetTestMode !== "none";
    const runDapTests = orderedDap.length > 0;
    const runSampleTests = orderedSamples.length > 0 || orderedProjectDap.length > 0 || runToolPack || runExtensionGrammarTests;
    const needAnyDebugHost = runDapTests || orderedSamples.length > 0 || orderedProjectDap.length > 0 || runToolPack || runEditorTests;
    const buildScope = needSolutionBuild
        ? "solution"
        : (needDebugBuild || needAnyDebugHost ? "debug" : "none");
    const runDotnetBuild = buildScope !== "none";

    return {
        mode: "scoped",
        reason: expandedProjects.size > 0
            ? `projects:${[...expandedProjects].sort().join(",")}`
            : (runEditorTests && !runDotnetTests ? "extension-or-sample" : "scoped-files"),
        singleTfm: !needMultiTfm,
        buildScope,
        runDotnetBuild,
        runDotnetTests,
        dotnetTestMode,
        dotnetTestClasses,
        dotnetTestParts,
        runDesktopBenchmark: buildScope === "solution" && runDesktopBenchmark,
        runDapTests,
        dapScripts: orderedDap,
        runSampleTests,
        samples: orderedSamples,
        projectDapScripts: orderedProjectDap,
        runToolPack,
        runExtensionGrammarTests,
        runEditorTests
    };
}

function getChangedFilesFromGit(base, head) {
    const out = execFileSync("git", ["diff", "--name-only", "--no-renames", `${base}...${head}`], {
        cwd: root,
        encoding: "utf8"
    });
    return out.split(/\r?\n/).filter(Boolean);
}

function writeGithubOutput(path, plan) {
    const lines = [
        `mode=${plan.mode}`,
        `reason=${plan.reason}`,
        `single_tfm=${plan.singleTfm}`,
        `build_scope=${plan.buildScope}`,
        `run_dotnet_build=${plan.runDotnetBuild}`,
        `run_dotnet_tests=${plan.runDotnetTests}`,
        `dotnet_test_mode=${plan.dotnetTestMode}`,
        // GitHub Actions requires non-empty matrix arrays even on skipped jobs.
        `dotnet_test_parts=${JSON.stringify(plan.dotnetTestParts.length > 0 ? plan.dotnetTestParts : [1])}`,
        `dotnet_test_part_count=${plan.dotnetTestParts.length}`,
        `run_desktop_benchmark=${plan.runDesktopBenchmark}`,
        `run_dap_tests=${plan.runDapTests}`,
        `run_sample_tests=${plan.runSampleTests}`,
        `run_tool_pack=${plan.runToolPack}`,
        `run_extension_grammar_tests=${plan.runExtensionGrammarTests}`,
        `run_editor_tests=${plan.runEditorTests}`,
        `pack_debug_host=${plan.runDapTests || plan.samples.length > 0 || plan.projectDapScripts.length > 0 || plan.runToolPack || plan.runEditorTests}`
    ];
    appendFileSync(path, `${lines.join("\n")}\n`, "utf8");
}

function main() {
    const args = process.argv.slice(2);
    let base = null;
    let head = null;
    let filesFile = null;
    let githubOutput = null;
    let planFile = null;
    let full = false;

    for (let i = 0; i < args.length; i++) {
        switch (args[i]) {
            case "--base": base = args[++i]; break;
            case "--head": head = args[++i]; break;
            case "--files-file": filesFile = args[++i]; break;
            case "--github-output": githubOutput = args[++i]; break;
            case "--plan-file": planFile = args[++i]; break;
            case "--full": full = true; break;
            default:
                console.error(`Unknown argument: ${args[i]}`);
                process.exit(1);
        }
    }

    let files = [];
    if (!full) {
        if (filesFile) {
            files = readFileSync(filesFile, "utf8").split(/\r?\n/).filter(Boolean);
        } else if (base && head) {
            try {
                files = getChangedFilesFromGit(base, head);
            } catch (err) {
                console.error(`git diff failed (${err.message}); falling back to full CI run.`);
                full = true;
            }
        } else {
            full = true;
        }
    }

    const plan = computeCiPlan({ files, full });
    if (planFile) {
        writeFileSync(planFile, `${JSON.stringify(plan, null, 2)}\n`, "utf8");
    }
    if (githubOutput) {
        writeGithubOutput(githubOutput, plan);
    }

    console.log(JSON.stringify({
        mode: plan.mode,
        reason: plan.reason,
        singleTfm: plan.singleTfm,
        buildScope: plan.buildScope,
        runDotnetBuild: plan.runDotnetBuild,
        runDotnetTests: plan.runDotnetTests,
        dotnetTestMode: plan.dotnetTestMode,
        dotnetTestClassCount: plan.dotnetTestClasses.length,
        dotnetTestParts: plan.dotnetTestParts,
        runDesktopBenchmark: plan.runDesktopBenchmark,
        dapScriptCount: plan.dapScripts.length,
        sampleCount: plan.samples.length,
        projectDapScriptCount: plan.projectDapScripts.length,
        runToolPack: plan.runToolPack,
        runExtensionGrammarTests: plan.runExtensionGrammarTests,
        runEditorTests: plan.runEditorTests
    }, null, 2));
}

if (process.argv[1] && pathToFileURL(realpathSync(process.argv[1])).href === import.meta.url) {
    main();
}
