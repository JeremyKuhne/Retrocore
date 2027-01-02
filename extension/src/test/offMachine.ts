// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import * as assert from "node:assert/strict";
import { unlinkSync, writeFileSync } from "node:fs";
import * as os from "node:os";
import * as path from "node:path";
import * as vscode from "vscode";

interface Row { id: string; value: string; actions?: string[] }

async function until<T>(what: string, probe: () => Promise<T | undefined> | T | undefined, timeout = 20000): Promise<T> {
    for (const end = Date.now() + timeout; ;) {
        const value = await probe();
        if (value !== undefined) return value;
        if (Date.now() > end) throw new Error(`Timed out waiting for ${what}.`);
        await new Promise(resolve => setTimeout(resolve, 100));
    }
}

const rows = (): Thenable<Row[]> => vscode.commands.executeCommand<Row[]>("retrocore.device.hardware");
const offName = (): Thenable<string | undefined> => vscode.commands.executeCommand<string | undefined>("retrocore.machine.off");

// Waits for the views to show this off machine with a row that is wanted.
async function offRow(name: string, id: string, wanted: (row: Row) => boolean, what: string): Promise<Row> {
    return await until(what, async () => {
        if (await offName() !== name) return undefined;
        const row = (await rows()).find(candidate => candidate.id === id);
        return row !== undefined && wanted(row) ? row : undefined;
    });
}

interface DriveRow { label: string; description: string; tooltip: string; mark: string }
const cassetteRow = async (): Promise<DriveRow | undefined> =>
    (await vscode.commands.executeCommand<DriveRow[]>("retrocore.device.driveRows")).find(row => row.label === "Cassette");

/**
 * A Model I's ROM and memory set while it is off, and its ROM while it runs: a Level I tape in Level II is flagged in
 * the Drives view, Level I keeps the tape and gets its own 4 KB, taking out the Expansion Interface brings memory down
 * to 16 KB, and changing the ROM of the running machine starts it again with the tape still in.
 */
async function testRomAndMemory(): Promise<void> {
    const tape = path.join(os.tmpdir(), `retrocore-editor-${process.pid}-level1.cas`);
    writeFileSync(tape, Buffer.from([...new Array<number>(128).fill(0), 0xA5, 0x42, 0x00, 0x42, 0x02, 0x0D, 0x0D, 0xE6]));
    const name = "Retrocore test: Model I ROM";
    const model1 = { type: "retrocore", request: "launch", name, machine: "trs80-model1", cassette: tape };
    try {
        await vscode.commands.executeCommand("retrocore.machine.switch", { configuration: model1, source: { kind: "configuration" } });
        await offRow(name, "rom", row => row.value?.startsWith("Level II, revision 1.3") === true, "the Model I, off, with Level II");
        const flagged = await until("the Level I tape flagged", async () => {
            const row = await cassetteRow();
            return row?.mark === "unreadable" ? row : undefined;
        });
        assert.match(flagged.description, /Level I tape \(250 baud\), which this ROM can't read/);
        assert.match(flagged.tooltip, /Level II can't read it\. Switch the ROM to Level I\./);

        await vscode.commands.executeCommand("retrocore.machine.setting", "rom", "level1");
        await offRow(name, "rom", row => row.value?.startsWith("Level I BASIC") === true, "Level I, off");
        assert.equal((await rows()).find(row => row.id === "memory")?.value, "4 KB", "Level I's own memory");
        const level1 = await until("the tape read by Level I", async () => {
            const row = await cassetteRow();
            return row?.mark === "" && /level1\.cas/.test(row.description) ? row : undefined;
        });
        assert.match(level1.description, /Level I tape \(250 baud\)/, "the tape stays in, and Level I reads it");

        await vscode.commands.executeCommand("retrocore.machine.setting", "ramKilobytes", 16);
        await offRow(name, "memory", row => row.value === "16 KB", "Level I with 16 KB");
        await vscode.commands.executeCommand("retrocore.machine.setting", "rom", "level2");
        await offRow(name, "rom", row => row.value?.startsWith("Level II, revision 1.3") === true, "Level II again");
        assert.equal((await rows()).find(row => row.id === "memory")?.value, "16 KB", "the size chosen stays");
        await vscode.commands.executeCommand("retrocore.machine.setting", "ramKilobytes", 48);
        await offRow(name, "memory", row => row.value === "48 KB", "48 KB");
        await vscode.commands.executeCommand("retrocore.machine.setting", "expansionInterface", false);
        await offRow(name, "expansion", row => row.value === "none", "no Expansion Interface");
        assert.equal((await rows()).find(row => row.id === "memory")?.value, "16 KB", "16 KB without the interface");
        await vscode.commands.executeCommand("retrocore.machine.setting", "expansionInterface", true);
        await offRow(name, "memory", row => row.value === "48 KB", "the interface back, with 48 KB");

        // Running, the ROM row changes the ROM by starting the machine again, the tape still in.
        assert.ok(await vscode.commands.executeCommand<boolean>("retrocore.machine.boot"), "the Model I starts");
        const running = vscode.debug.activeDebugSession;
        if (running?.type !== "retrocore") throw new Error("Start This Machine did not start a Retrocore session.");
        await until("the running machine in the views", async () => {
            if (vscode.debug.activeDebugSession?.id !== running.id || await offName() !== undefined) return undefined;
            return (await rows()).find(row => row.id === "rom")?.value?.startsWith("Level II, revision 1.3") ? true : undefined;
        });
        await vscode.commands.executeCommand("retrocore.machine.setting", "rom", "level1", true);
        const restarted = await until("the machine started again with Level I", () => {
            const session = vscode.debug.activeDebugSession;
            return session?.type === "retrocore" && session.id !== running.id && session.configuration.rom === "level1" ? session : undefined;
        }, 60000);
        try {
            const body = await restarted.customRequest("retro/devices") as { hardware: Row[]; devices: { id: string; media: { label: string } | null }[] };
            assert.match(body.hardware.find(row => row.id === "rom")?.value ?? "", /^Level I BASIC/);
            assert.equal(body.devices.find(device => device.id === "cassette")?.media?.label, tape, "the tape stays in");
        } finally {
            await vscode.debug.stopDebugging(restarted);
        }
        await offRow(name, "rom", row => row.value?.startsWith("Level I BASIC") === true, "Level I, off, after the restart");
    } finally {
        unlinkSync(tape);
    }
}

/**
 * A 128 off, with a .d71 put in its drive (as one put in while it ran is kept): its drive stays a 1571, since a 1541
 * reads one side, where the setting would otherwise go through and put back the disk the 128 started with.
 */
async function testDoubleSidedDisk(): Promise<void> {
    const single = path.join(os.tmpdir(), `retrocore-editor-${process.pid}-single.d64`);
    const double = path.join(os.tmpdir(), `retrocore-editor-${process.pid}-double.d71`);
    writeFileSync(single, Buffer.alloc(174848));
    writeFileSync(double, Buffer.alloc(349696));
    const name = "Retrocore test: 128 drives";
    const c128 = { type: "retrocore", request: "launch", name, machine: "c128", roms: "sdk", disks: [single] };
    try {
        await vscode.commands.executeCommand("retrocore.machine.switch", { configuration: c128, source: { kind: "configuration" } });
        await offRow(name, "serial8", row => /1571/.test(row.value), "the 128, off, with its 1571");
        await vscode.commands.executeCommand("retrocore.machine.change", "device", { id: "disk8", action: "insert", path: double });
        await until("the .d71 in the 128's drive", async () =>
            (await vscode.commands.executeCommand<DriveRow[]>("retrocore.device.driveRows")).some(row => /double\.d71/.test(row.description)) ? true : undefined);

        await vscode.commands.executeCommand("retrocore.machine.setting", "diskModel", "1541");
        // Locking the disk goes after the setting, so once the drive shows it locked the setting has been dealt with.
        await vscode.commands.executeCommand("retrocore.machine.change", "device", { id: "disk8", action: "writeProtect", writeProtected: true });
        const drive = await until("the 128's disk locked", async () =>
            (await vscode.commands.executeCommand<(DriveRow & { contextValue: string })[]>("retrocore.device.driveRows"))
                .find(row => row.label === "Drive 8" && /(^| )locked( |$)/.test(row.contextValue)));
        assert.match(drive.description, /double\.d71/, "the .d71 stays in the drive");
        assert.match(drive.tooltip, /1571/, "the drive is still a 1571");
    } finally {
        unlinkSync(single);
        unlinkSync(double);
    }
}

/**
 * A machine stopped just as it breaks. VS Code opens the source of the break and then makes the session active, though
 * it ended while the source opened; the views still show the machine off, and VS Code lets the session go. The source
 * is one that opens only once the session has ended.
 */
async function testEndedWhileBreaking(name: string): Promise<void> {
    const scheme = "retrocore-test-slow";
    let opening = false;
    let open: () => void = () => undefined;
    const held = new Promise<void>(resolve => { open = resolve; });
    // The sessions made active, each with the off machine the views show just then.
    const active: { id: string | undefined; off: Thenable<string | undefined> }[] = [];
    const listeners = [
        vscode.workspace.registerTextDocumentContentProvider(scheme, {
            async provideTextDocumentContent() {
                opening = true;
                await held;
                return "; A source that is slow to open.\n".repeat(20000);
            }
        }),
        vscode.debug.registerDebugAdapterTrackerFactory("retrocore", {
            createDebugAdapterTracker: () => ({
                onDidSendMessage(message: { command?: string; body?: { stackFrames?: { source?: { path?: string } }[] } }) {
                    if (message.command !== "stackTrace") return;
                    for (const frame of message.body?.stackFrames ?? []) {
                        if (frame.source?.path !== undefined) frame.source = { path: `${scheme}:/slow.asm` };
                    }
                }
            })
        }),
        vscode.debug.onDidChangeActiveDebugSession(session => active.push({ id: session?.id, off: offName() }))
    ];
    try {
        // It stops at the reset as it powers on: Machine reset is on by default.
        assert.ok(await vscode.commands.executeCommand<boolean>("retrocore.machine.boot"), "the machine to stop starts");
        const session = vscode.debug.activeDebugSession;
        if (session?.type !== "retrocore") throw new Error("Start This Machine did not start a Retrocore session.");
        await until("VS Code to open the source of the break", () => opening ? true : undefined);
        await vscode.debug.stopDebugging(session);
        await offRow(name, "model", () => true, "the machine off as its source opens");
        active.length = 0;
        open();
        const late = await until("VS Code to make the ended session active", () => active.find(change => change.id === session.id));
        assert.equal(await late.off, name, "the views show the machine off, though its session is active");
        await until("VS Code to let the ended session go", () => vscode.debug.activeDebugSession === undefined ? true : undefined);
        assert.equal(await offName(), name, "and still do once it is let go");
    } finally {
        open();
        for (const listener of listeners) listener.dispose();
        await vscode.commands.executeCommand("workbench.action.closeAllEditors");
    }
}

/**
 * The Machine and Drives views with no session: the last machine started, off, with a card added while off that its
 * next launch has; another machine picked with Switch Machine.
 */
export async function testOffMachine(workspace: vscode.WorkspaceFolder): Promise<void> {
    // The views describe the off machine only while they are in sight.
    await vscode.commands.executeCommand("workbench.view.extension.retrocore");

    // The machine menu's test ended with Start Last Machine's II Plus with 32 KB, a recent quick start: its machine
    // file keeps what is changed off.
    const plus = "Apple II Plus (Retrocore)";
    await offRow(plus, "memory", row => row.value === "32 KB", "the II Plus, off, with its 32 KB");
    const slot5 = (await rows()).find(row => row.id === "slot5");
    assert.equal(slot5?.value, "empty");
    assert.ok(slot5?.actions?.includes("addCard"), "a free slot takes a card while off");

    // A Disk II added while off is in the next launch, and still there, off, once it ends.
    await vscode.commands.executeCommand("retrocore.machine.change", "hardware", { id: "slot5", action: "addDiskII", sectors: 16 });
    await offRow(plus, "slot5", row => /Disk II/.test(row.value), "the Disk II in slot 5, off");
    assert.ok(await vscode.commands.executeCommand<boolean>("retrocore.machine.boot"), "the off machine starts");
    const session = vscode.debug.activeDebugSession;
    if (session?.type !== "retrocore") throw new Error("Start This Machine did not start a Retrocore session.");
    try {
        assert.equal(session.name, plus);
        assert.equal(await offName(), undefined, "a running machine is not off");
        const hardware = (await session.customRequest("retro/devices") as { hardware: Row[] }).hardware;
        assert.match(hardware.find(row => row.id === "slot5")?.value ?? "", /Disk II/, "the launch has the card added off");
        assert.equal(hardware.find(row => row.id === "memory")?.value, "32 KB", "and its setup's memory");
    } finally {
        await vscode.debug.stopDebugging(session);
    }
    await offRow(plus, "slot5", row => /Disk II/.test(row.value), "the Disk II in slot 5, off again");

    // A setting changed while off: slot 0's firmware card in place of the language card the launch gives. The Disk II
    // added in slot 5 stays, while the saved slot 0 does not put the language card back.
    await vscode.commands.executeCommand("retrocore.machine.setting", "slot0", "firmwareCard");
    await offRow(plus, "slot0", row => /Firmware/i.test(row.value), "the firmware card in slot 0, off");
    assert.match((await rows()).find(row => row.id === "slot5")?.value ?? "", /Disk II/, "the card added off stays");
    assert.equal((await rows()).find(row => row.id === "memory")?.value, "32 KB", "and the other settings");
    assert.ok(await vscode.commands.executeCommand<boolean>("retrocore.machine.boot"), "the changed machine starts");
    const changed = vscode.debug.activeDebugSession;
    if (changed?.type !== "retrocore") throw new Error("Start This Machine did not start a Retrocore session.");
    try {
        const hardware = (await changed.customRequest("retro/devices") as { hardware: Row[] }).hardware;
        assert.match(hardware.find(row => row.id === "slot0")?.value ?? "", /Firmware/i, "the launch has the setting");
        assert.match(hardware.find(row => row.id === "slot5")?.value ?? "", /Disk II/, "and the card added off");
        await vscode.commands.executeCommand("retrocore.machine.setting", "slot0", "languageCard");
        const after = (await changed.customRequest("retro/devices") as { hardware: Row[] }).hardware;
        assert.match(after.find(row => row.id === "slot0")?.value ?? "", /Firmware/i, "a running machine's settings do not change");
    } finally {
        await vscode.debug.stopDebugging(changed);
    }

    await offRow(plus, "slot0", row => /Firmware/i.test(row.value), "the II Plus off before the stop at a break");
    await testEndedWhileBreaking(plus);

    // Setting slot 0 back and taking the card out leaves the II Plus as the menu's test found it.
    await offRow(plus, "slot0", row => /Firmware/i.test(row.value), "the II Plus off again");
    await vscode.commands.executeCommand("retrocore.machine.setting", "slot0", "languageCard");
    await offRow(plus, "slot0", row => /Language/i.test(row.value), "the language card back in slot 0");
    await vscode.commands.executeCommand("retrocore.machine.change", "hardware", { id: "slot5", action: "removeCard" });
    await offRow(plus, "slot5", row => row.value === "empty", "slot 5 empty again");

    // Two changes sent together both land: each starts from the saved machine the one before left.
    await Promise.all([
        vscode.commands.executeCommand("retrocore.machine.change", "hardware", { id: "slot4", action: "addDiskII", sectors: 16 }),
        vscode.commands.executeCommand("retrocore.machine.change", "hardware", { id: "slot6", action: "addDiskII", sectors: 16 })
    ]);
    // The views refresh after each change, so the first card can show before the second does.
    await offRow(plus, "slot4", row => /Disk II/.test(row.value), "the first of two cards sent together");
    await offRow(plus, "slot6", row => /Disk II/.test(row.value), "and the second");
    await Promise.all([
        vscode.commands.executeCommand("retrocore.machine.change", "hardware", { id: "slot4", action: "removeCard" }),
        vscode.commands.executeCommand("retrocore.machine.change", "hardware", { id: "slot6", action: "removeCard" })
    ]);
    await offRow(plus, "slot4", row => row.value === "empty", "both taken out together");
    await offRow(plus, "slot6", row => row.value === "empty", "and the second taken out");

    // Switch Machine shows another machine off: the Model I with its cassette.
    const model1 = { type: "retrocore", request: "launch", name: "Retrocore test: Model I off", machine: "trs80-model1" };
    await vscode.commands.executeCommand("retrocore.machine.switch", { configuration: model1, source: { kind: "configuration" } });
    await offRow(model1.name, "cassette", () => true, "the Model I, off, with its cassette");
    const drives = await vscode.commands.executeCommand<{ id: string }[]>("retrocore.device.list");
    assert.ok(drives.some(device => device.id === "cassette"), "the Drives view has its cassette");
    await testRomAndMemory();
    await testDoubleSidedDisk();

    // Back to the II Plus, so later tests find what they expect.
    await vscode.commands.executeCommand("retrocore.machine.switch", {
        configuration: { type: "retrocore", request: "launch", name: plus, machine: "apple2", model: "iiplus", ramKilobytes: 32 },
        source: { kind: "setup", setup: { machineId: "apple2-iiplus", kind: "machine", options: { ramKilobytes: 32 } } }
    });
    await offRow(plus, "memory", row => row.value === "32 KB", "the II Plus again");
    void workspace;

    console.log("Off machine passed: the last machine shows off, a card added off is in its next launch, a setting changed off takes effect under that card, one stopped as it breaks shows off, and Switch Machine shows another.");
}
