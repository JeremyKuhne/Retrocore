// Copyright (c) 2026 Jeremy W Kuhne
// SPDX-License-Identifier: MIT

// Verifies tools/Select-CiPlan.mjs and tools/Select-TestPart.mjs across docs-only, extension-only, leaf-machine,
// transitive CPU/machine, core-project, tested-doc, and full-run scenarios.
//
//     node --test tools/Test-CiSelection.mjs

import test from "node:test";
import assert from "node:assert/strict";
import { computeCiPlan, ALL_DAP_SCRIPTS, ALL_SAMPLES, ALL_PROJECT_DAP_SCRIPTS } from "./Select-CiPlan.mjs";
import { buildRunSettings } from "./Select-TestPart.mjs";

test("docs-only change skips all builds and tests", () => {
    const plan = computeCiPlan({ files: ["docs/AtariST.md", "README.md"] });
    assert.equal(plan.mode, "skip");
    assert.equal(plan.buildScope, "none");
    assert.equal(plan.runDotnetBuild, false);
    assert.equal(plan.runDotnetTests, false);
    assert.equal(plan.runDapTests, false);
    assert.equal(plan.runSampleTests, false);
    assert.equal(plan.runEditorTests, false);
});

test("tested doc files (Bibliography.md / NativeAssembly.md) trigger scoped .NET tests", () => {
    const plan = computeCiPlan({ files: ["docs/Bibliography.md"] });
    assert.equal(plan.mode, "scoped");
    assert.equal(plan.buildScope, "solution");
    assert.equal(plan.runDotnetTests, true);
    assert.equal(plan.dotnetTestMode, "scoped");
    assert.ok(plan.dotnetTestClasses.includes("Retrocore.Tests.HistoricalNameTests"));
    assert.equal(plan.runDapTests, false);
    assert.equal(plan.runEditorTests, false);
});

test("extension-only change builds debug host only and runs grammar + editor tests", () => {
    const plan = computeCiPlan({ files: ["extension/src/extension.ts"] });
    assert.equal(plan.mode, "scoped");
    assert.equal(plan.buildScope, "debug");
    assert.equal(plan.runDotnetBuild, true);
    assert.equal(plan.runDotnetTests, false);
    assert.equal(plan.runDapTests, false);
    assert.equal(plan.runSampleTests, true);
    assert.equal(plan.runExtensionGrammarTests, true);
    assert.equal(plan.runEditorTests, true);
    assert.deepEqual(plan.samples, []);
});

test("Desktop-only change runs Desktop .NET tests + benchmark and skips DAP/samples/editor", () => {
    const plan = computeCiPlan({ files: ["src/Retrocore.Desktop/Program.cs"] });
    assert.equal(plan.mode, "scoped");
    assert.equal(plan.buildScope, "solution");
    assert.equal(plan.singleTfm, true);
    assert.equal(plan.runDesktopBenchmark, true);
    assert.equal(plan.runDotnetTests, true);
    assert.equal(plan.dotnetTestMode, "scoped");
    assert.ok(plan.dotnetTestClasses.length > 0 && plan.dotnetTestClasses.length < 100);
    assert.ok(plan.dotnetTestClasses.some(c => c.includes("Desktop")));
    assert.equal(plan.runDapTests, false);
    assert.equal(plan.runSampleTests, false);
    assert.equal(plan.runEditorTests, false);
});

test("leaf machine change (Ti99) scopes .NET tests, skips unrelated DAP/editor, runs portable-tms9900", () => {
    const plan = computeCiPlan({ files: ["src/Retrocore.Machines.Ti99/Ti99Machine.cs"] });
    assert.equal(plan.mode, "scoped");
    assert.equal(plan.dotnetTestMode, "scoped");
    assert.ok(plan.dotnetTestClasses.some(c => c.includes("Ti99")));
    assert.ok(plan.dotnetTestClasses.includes("Retrocore.Tests.MachineCapabilityTests"));
    assert.ok(plan.dotnetTestClasses.length < 100, `expected <100 Ti99 classes, got ${plan.dotnetTestClasses.length}`);
    assert.deepEqual(plan.dapScripts, []);
    assert.deepEqual(plan.samples, ["portable-tms9900"]);
    assert.equal(plan.runEditorTests, false);
});

test("transitive machine dependency (S100 -> Altair + Imsai) includes dependent DAP scripts and tests", () => {
    const plan = computeCiPlan({ files: ["src/Retrocore.Machines.S100/S100Bus.cs"] });
    assert.equal(plan.mode, "scoped");
    assert.equal(plan.dotnetTestMode, "scoped");
    assert.ok(plan.dapScripts.includes("tools/Test-AltairDap.mjs"));
    assert.ok(plan.dapScripts.includes("tools/Test-ImsaiDap.mjs"));
    assert.ok(plan.dapScripts.includes("tools/Test-SolDap.mjs"));
    assert.ok(plan.dapScripts.includes("tools/Test-InterruptHitsDap.mjs"));
    assert.equal(plan.dapScripts.length, 4);
});

test("CPU ISA txt change triggers extension grammar tests and dependent machines", () => {
    const plan = computeCiPlan({ files: ["src/Retrocore.Cpu.M6809/M6809Isa.txt"] });
    assert.equal(plan.mode, "scoped");
    assert.equal(plan.runExtensionGrammarTests, true);
    assert.ok(plan.dapScripts.includes("tools/Test-CocoDap.mjs"));
    assert.ok(plan.samples.includes("portable-6809"));
    assert.ok(plan.samples.includes("basic-menu-coco"));
});

test("the Desktop's icon drawings trigger the extension tests that compare them", () => {
    const plan = computeCiPlan({ files: ["src/Retrocore.Desktop/Codicon.cs"] });
    assert.equal(plan.runExtensionGrammarTests, true);
});

test("core project change (Retrocore.Core) runs full .NET, DAP, samples, and editor tests with single-TFM on PR", () => {
    const plan = computeCiPlan({ files: ["src/Retrocore.Core/Bus.cs"] });
    assert.equal(plan.mode, "scoped");
    assert.equal(plan.singleTfm, true);
    assert.equal(plan.dotnetTestMode, "full");
    assert.deepEqual(plan.dotnetTestParts, [1, 2, 3, 4]);
    assert.deepEqual(plan.dapScripts, ALL_DAP_SCRIPTS);
    assert.deepEqual(plan.samples, ALL_SAMPLES);
    assert.deepEqual(plan.projectDapScripts, ALL_PROJECT_DAP_SCRIPTS);
    assert.equal(plan.runToolPack, true);
    assert.equal(plan.runEditorTests, true);
});

test("Directory.Build.props forces full multi-TFM run", () => {
    const plan = computeCiPlan({ files: ["Directory.Build.props"] });
    assert.equal(plan.mode, "full");
    assert.equal(plan.singleTfm, false);
    assert.deepEqual(plan.dotnetTestParts, [1, 2, 3, 4]);
});

test("explicit --full runs everything with multi-TFM", () => {
    const plan = computeCiPlan({ full: true });
    assert.equal(plan.mode, "full");
    assert.equal(plan.singleTfm, false);
    assert.equal(plan.runEditorTests, true);
    assert.deepEqual(plan.dapScripts, ALL_DAP_SCRIPTS);
});

test("unrecognized root file fails safe to full run", () => {
    const plan = computeCiPlan({ files: ["some-new-root-config.json"] });
    assert.equal(plan.mode, "full");
});

test("Select-TestPart produces positive filters in scoped mode and complement on last part in full mode", () => {
    const scopedXml = buildRunSettings({
        part: 1,
        parts: 1,
        selectedClasses: ["Retrocore.Tests.Ti99BusTests", "Retrocore.Tests.Ti99RomTests"]
    });
    assert.match(scopedXml, /ClassName=Retrocore\.Tests\.Ti99RomTests\|ClassName=Retrocore\.Tests\.Ti99BusTests/);

    const emptyScopedPartXml = buildRunSettings({
        part: 2,
        parts: 2,
        selectedClasses: ["Retrocore.Tests.ProjectLaunchTests"]
    });
    assert.match(emptyScopedPartXml, /<TestCaseFilter>ClassName=__EmptyPart__<\/TestCaseFilter>/);

    const fullLastXml = buildRunSettings({ part: 4, parts: 4, selectedClasses: null });
    assert.match(fullLastXml, /ClassName!=/);
});

test("single heavy test file (ProjectLaunchTests) caps part count to 1", () => {
    const plan = computeCiPlan({ files: ["tests/Retrocore.Tests/ProjectLaunchTests.cs"] });
    assert.equal(plan.mode, "scoped");
    assert.equal(plan.dotnetTestMode, "scoped");
    assert.deepEqual(plan.dotnetTestClasses, ["Retrocore.Tests.ProjectLaunchTests"]);
    assert.deepEqual(plan.dotnetTestParts, [1]);
});

test("leaf machine .asm ROM edit includes SdkDocumentationTests, HistoricalNameTests and ProjectHeaderTests", () => {
    const plan = computeCiPlan({ files: ["src/Retrocore.Machines.Ti99/Roms/Console.asm"] });
    assert.equal(plan.mode, "scoped");
    assert.ok(plan.dotnetTestClasses.includes("Retrocore.Tests.SdkDocumentationTests"));
    assert.ok(plan.dotnetTestClasses.includes("Retrocore.Tests.HistoricalNameTests"));
    assert.ok(plan.dotnetTestClasses.includes("Retrocore.Tests.ProjectHeaderTests"));
});

test("leaf machine .asm edit includes other machines' documentation lints", () => {
    const plan = computeCiPlan({ files: ["src/Retrocore.Machines.Macintosh/Roms/ScsiDriver.Definitions.asm"] });
    assert.equal(plan.dotnetTestMode, "scoped");
    assert.ok(plan.dotnetTestClasses.includes("Retrocore.Tests.PascalInterpreterSourceTests"));
    assert.ok(plan.dotnetTestClasses.includes("Retrocore.Tests.BbcMosSourceTests"));
    assert.ok(plan.dotnetTestClasses.includes("Retrocore.Tests.Boot13SourceTests"));
});

test("M6502 Processor.cs edit includes globally-imported ProcessorTests", () => {
    const plan = computeCiPlan({ files: ["src/Retrocore.Cpu.M6502/Processor.cs"] });
    assert.equal(plan.mode, "scoped");
    assert.ok(plan.dotnetTestClasses.includes("Retrocore.Tests.ProcessorTests"));
    assert.ok(plan.dotnetTestClasses.includes("Retrocore.Tests.ProcessorFunctionalTests"));
});

test("csproj edit forces multi-TFM build", () => {
    const plan = computeCiPlan({ files: ["src/Retrocore.Machines.Ti99/Retrocore.Machines.Ti99.csproj"] });
    assert.equal(plan.singleTfm, false);
});

test(".vscode/launch.json triggers editor-tests", () => {
    const plan = computeCiPlan({ files: [".vscode/launch.json"] });
    assert.equal(plan.runEditorTests, true);
    assert.equal(plan.buildScope, "debug");
});

test(".vscode/settings.json triggers editor-tests and the test of its lint rules", () => {
    const plan = computeCiPlan({ files: [".vscode/settings.json"] });
    assert.equal(plan.runEditorTests, true);
    assert.equal(plan.buildScope, "solution");
    assert.deepEqual(plan.dotnetTestClasses, ["Retrocore.Tests.StyleLintTests"]);
});

test("TestLocalData.cs triggers full .NET test suite", () => {
    const plan = computeCiPlan({ files: ["tests/Retrocore.Tests/TestLocalData.cs"] });
    assert.equal(plan.dotnetTestMode, "full");
});

test("sample edit triggers sample-reading .NET tests", () => {
    const plan = computeCiPlan({ files: ["sample/portable-6809/src/main.asm"] });
    assert.equal(plan.mode, "scoped");
    assert.equal(plan.runDotnetTests, true);
    assert.ok(plan.dotnetTestClasses.includes("Retrocore.Tests.ProjectLaunchTests"));
    assert.ok(plan.dotnetTestClasses.includes("Retrocore.Tests.ProjectScaffoldTests"));
    assert.ok(plan.dotnetTestClasses.includes("Retrocore.Tests.SdkDocumentationTests"));
    assert.deepEqual(plan.samples, ["portable-6809"]);
});

test("Retrocore.Perf edit runs .NET tests because Retrocore.Tests compiles Perf sources directly", () => {
    const plan = computeCiPlan({ files: ["tests/Retrocore.Perf/RamBus.cs"] });
    assert.equal(plan.runDotnetTests, true);
    assert.equal(plan.dotnetTestMode, "full");
});
