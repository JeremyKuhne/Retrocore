// Copyright (c) 2026 Jeremy W Kuhne
// SPDX-License-Identifier: MIT

// Writes the run settings with which `dotnet test --settings` runs one part of the .NET suite, so that CI can run the
// parts in parallel jobs:
//
//     node tools/Select-TestPart.mjs <part> <parts> > part.runsettings
//
// Each part is a list of test classes. The last part is every class the others don't list, so a test this script
// doesn't know of still runs, and runs once.

import { readdirSync, readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const tests = join(dirname(fileURLToPath(import.meta.url)), "..", "tests", "Retrocore.Tests");

// The slowest classes, in seconds of test time added up over their tests, which only balance the parts: a wrong or
// missing one costs time, never a test. When the parts' times drift apart, take them again from the .trx of
// `dotnet test --logger trx`.
// These are from December 24, 2026; the other classes come to about 2 seconds each.
const otherSeconds = 2;
const seconds = {
    ProjectLaunchTests: 222,
    SdkDocumentationTests: 198,
    AtariSerialPortTests: 138,
    Cbm1571Tests: 121,
    MacSeRomSourceTests: 121,
    StepOutTests: 118,
    Trs80TapeSkipTests: 98,
    BusinessBasicModuleDebugTests: 89,
    SoftCardStepTests: 85,
    Apple2gsSourceTests: 81,
    Atari1050Tests: 78,
    MacDebugTargetTests: 78,
    BbcBasicDialectTests: 77,
    StMachineTests: 75,
    Dos1541SourceTests: 71,
    MacLocalTalkTests: 64,
    AtariBasicDialectTests: 62,
    Apple2gsAppleTalkTests: 60,
    C64DiskTests: 57,
    PetSysProgramTests: 53,
    Apple2MachineStateTests: 52,
    AtariTracksTests: 50,
    C128DiskTests: 49,
    AtariDriveDebugTests: 49,
    DesktopMachineFileTests: 47,
    SosDriverModulesTests: 45,
    Apple2gsBasicTests: 42,
    Trs80MachineStateMediaSpeedTests: 42,
    MachineCapabilityTests: 36,
    BbcTapeTests: 35,
    Vic20DiskTests: 35,
    DesktopRecoveryTests: 35,
    Apple2SuperDriveTests: 33,
    C128DebugTargetTests: 33,
    Ti99RomTests: 32,
    CommodoreChangeTests: 32,
    LanguageAnalysisTests: 32,
    AtariMachineTests: 32,
    SoftCardHandbackStopTests: 32,
    Adam6801StopTests: 31,
    Apple2gsToolboxTests: 31,
    BasicRenameGateTests: 30,
    AtariTapeTests: 30,
    LisaMachineTests: 29,
    Apple2gsControlPanelTests: 28,
    BasicSharedSourceTests: 28,
    StProgramTests: 27,
    DesktopExpansionTests: 24,
    PetDiskTests: 24,
    C64TapeTests: 24,
    Trs80Model100CassetteTests: 24,
    Apple2gsMemoryToolTests: 23,
    DeletedFileTests: 23,
    DesktopStartMediaTests: 23,
    SuperDriveLaunchTests: 23,
    DesktopDriveBarTests: 22,
    AtariDriveIdleTests: 22,
    Apple2gsToolSetTests: 22,
    AnalysisLintEditorTests: 22,
    Apple2gsFunctionTests: 22,
    StTosSourceTests: 22,
    ProjectScaffoldTests: 21,
    Dos4040SourceTests: 21,
    BbcMachineTests: 20,
    DebugRelaunchTests: 20
};

const [part, parts] = process.argv.slice(2).map(Number);
if (!Number.isInteger(part) || !Number.isInteger(parts) || part < 1 || part > parts || parts < 2) {
    console.error("Usage: node tools/Select-TestPart.mjs <part> <parts>, a part from 1 to the number of parts (2 or more)");
    process.exit(1);
}

const classes = new Set();
for (const file of readdirSync(tests, { recursive: true }).filter(name => /^(?!(obj|bin)[\\/]).*\.cs$/.test(name))) {
    const text = readFileSync(join(tests, file), "utf8");
    const space = /^namespace ([\w.]+)/m.exec(text)?.[1];
    for (const match of text.matchAll(/^\[TestClass\b[^]*?\bclass (\w+)/gm)) {
        classes.add(`${space}.${match[1]}`);
    }
}

// The slowest first, each to the part with the least time so far. The order is by name where times are equal, so every
// job of a run makes the same parts.
const weight = name => seconds[name.split(".").at(-1)] ?? otherSeconds;
const ordered = [...classes].sort((a, b) => weight(b) - weight(a) || (a < b ? -1 : 1));
const lists = Array.from({ length: parts }, () => ({ total: 0, names: [] }));
for (const name of ordered) {
    const least = lists.reduce((best, list) => list.total < best.total ? list : best);
    least.total += weight(name);
    least.names.push(name);
}

const filter = part < parts
    ? lists[part - 1].names.map(name => `ClassName=${name}`).join("|")
    : lists.slice(0, -1).flatMap(list => list.names).map(name => `ClassName!=${name}`).join("&amp;");

console.log(`<?xml version="1.0" encoding="utf-8"?>
<RunSettings>
  <RunConfiguration>
    <TestCaseFilter>${filter}</TestCaseFilter>
  </RunConfiguration>
</RunSettings>`);
