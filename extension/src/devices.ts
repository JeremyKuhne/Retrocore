// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// The Retrocore activity bar's views. Machine: the launched machine, whether it runs, its installed hardware slot by
// slot, its memory and banks, and its BASIC program. Drives: its floppy drives, tape drives and block storage under the controllers they sit
// on, with their media and state. Both from the debug host's retro/devices request and event, with actions through
// retro/device and retro/hardware.

import * as vscode from "vscode";
import * as path from "node:path";
import { createHash } from "node:crypto";
import { readFile, stat } from "node:fs/promises";
import { mkdirSync, writeFileSync } from "node:fs";
import { cardsFor, firstCards, group, printersByCard, type HardwareRow, type HardwareSetting } from "./hardware";
import type { BasicPrograms, BasicSummary } from "./basic";
import { catalogMachine, defaultValue, isLevel1, settingValue, shownChoices, withSetting, type MachineChoice } from "./machines";
import { listMachines, samePath, sessionConfiguration, type MachineFiles } from "./machineFiles";
import { folder as firstWorkspaceFolder, folderOf, type OffMachine, type OffTarget } from "./offMachine";
import type { SavedMachines } from "./savedMachine";
import { bankDetail, type MemoryBank } from "./memory";
import { sizeText } from "./memoryModel";
import { hasEnded } from "./endedSessions";
import { languageRequest } from "./languageClient";
import { MediaHistorySettings, minimumHistorySize, type HistorySettings } from "./historySettings";
import { packedExtensions, plain } from "./mediaImages";
import { libraryPicks, openFilePick, type LibraryImage, type LibraryPick } from "./libraryImages";
import { fallbackMediaFolder, inMediaFolder, machineFileOf, mediaFolder, saveTarget } from "./machineMedia";
import {
    historyChoices, historyContext, historyDescription, rebuiltButtons, rebuiltMessage, rebuiltSavePath, totalWords, versionContext,
    versionDescription, versionLabel, versionTooltip, damagedContext, damagedDescription, damagedTooltip, historyRows,
    type DamagedVersion, type HistoryList, type MediaVersion, type RebuiltDisk
} from "./history";
import {
    changeWords, conflictQuestion, contextWords, discardedMessage, ejectedMediaLabel, ejectedSaveTitle, hasGuestWriteProtection, iconName, iconSvg, insertedMessage, isOutput, keptLabel, keptSummary, leaveQuestion, mediumPicture, themeIcon,
    lockState, looksLikeText, lossless, lossyQuestion, mark, mediaLabel, mountGeneration, newlyEjected, readOnlyQuestion, recordingConflictQuestion, revertedMessage, saveAsTitle, savedMessage, stoppedMessage, summary,
    tooltipLines, undoMessage, unsavedDisks, unsavedTapes, markUnkept, mediaKind, crashedMessage, discardKept, discardKeptQuestion, letGoQuestion, saveAllKept, recordingRequest, type Device, type Differences, type KeptDisk, type Question
} from "./drives";

/** What retro/device and retro/hardware say back about media, beside the devices, to a client that speaks it. */
interface MediaAnswer {
    outcome?: "saved" | "changed" | "conflict" | "losses" | "readOnly" | "reverted" | "discarded" | "undone" | "inserted" | "differences"
        | "restored" | "pinned" | "deleted" | "history" | "cleared" | "ejected" | "cartridgeOverlay";
    undo?: string | null;
    ejected?: string;
    differences?: Differences | null;
    device?: string;
    label?: string;
    medium?: string;
    generation?: number;
    mountGeneration?: number;
    resetRequired?: boolean;
    resetOnChange?: boolean;
    resetsMachine?: boolean;
    launchOnly?: boolean;
    format?: string;
    losses?: string[];
    notes?: string[];
    backup?: string;
    reason?: "noImage" | "format" | "file" | "library" | "archive" | "access";
    path?: string;
    baseline?: { length: number; written: string; sha256: string } | null;
    current?: { length: number; written: string; sha256: string } | null;
}

/** Where a change goes: a running session's machine, or the off machine the language server builds. */
interface Target {
    /** Sends retro/hardware or retro/device, or its off machine's change, and gives the devices with media's answer. */
    request(request: "hardware" | "device", args: Record<string, unknown>): Promise<Devices & MediaAnswer>;
    /** Whether a question about it still stands: it is still the machine the views show. */
    still(): boolean;
    /** Shows its devices, as an answer brings them. */
    show(body: Devices): void;
    /** Its devices as last read, which may not be the ones the views show. */
    devices(): Device[];
    /** Whether a disk it lets go can be put back with Undo: a running machine's can, an off one's cannot. */
    undoes: boolean;
    /** Asks retro/mediaHistory: a drive's disk's versions or a comparison, or clearing it all. */
    history(args: Record<string, unknown>): Promise<Record<string, unknown>>;
    /** The machine file it runs or describes, if any. */
    machineFile?: string;
}

/** The retro/devices body. */
interface Devices {
    devices: Device[];
    hardware?: HardwareRow[];
    /** Whether the session keeps its changed disks in its recovery journal, for the next launch. */
    recovery?: boolean;
}

/**
 * A row of the Machine or Drives view: the machine itself, its settings and each setting, a piece of its installed
 * hardware and the switches on it, a controller its drives are listed under, a device, one line of a device's details,
 * or the BASIC program in memory.
 */
type DriveOwner = vscode.DebugSession | OffTarget;
type Node = { machine: HardwareRow | undefined } | { switcher: true } | { settings: MachineChoice[] } | { setting: MachineChoice }
    | { hardware: HardwareRow; devices: Device[] } | { switch: HardwareSetting; row: HardwareRow }
    | { controller: HardwareRow; devices: Device[]; owner?: DriveOwner; session?: string }
    | { device: Device; owner?: DriveOwner; session?: string } | { detail: string; value: string; parent: string }
    | { kept: KeptDisk; device: Device }
    | { history: Device } | { version: MediaVersion; device: Device; previous: boolean } | { damaged: DamagedVersion; drive: Device }
    | { basic: BasicSummary } | { memory: MemoryBank[] } | { bank: MemoryBank };

const driveSession = (owner: DriveOwner | undefined): string | undefined => owner !== undefined && "id" in owner ? owner.id : undefined;

/** The machines whose screens the media folder draws, by the launch's machine option. */
// As Retrocore Desktop picks them: the Model III, 4 and the Altair's, IMSAI's and Model 400's terminals glow white like
// the Model I, the Lisa's, the Macintosh's and the ZX81's black on white borrows the Model I's, and the Model II
// and the Kaypro II glow green like the IIe.
const screens: Record<string, string> = {
    apple2: "apple2", apple3: "apple2", apple1: "trs80-model1", coco: "coco", "trs80-model1": "trs80-model1",
    "trs80-model3": "trs80-model1", "trs80-model4": "trs80-model1", altair: "trs80-model1", zx81: "trs80-model1", "trs80-model2": "apple2",
    "trs80-model100": "trs80-model100",
    imsai: "trs80-model1", sol: "trs80-model1", osi400: "trs80-model1", jupiterace: "trs80-model1",
    pet: "trs80-model1",
    dragon: "coco",
    vic20: "coco",
    c64: "coco",
    c128: "coco",
    kaypro2: "apple2",
    lisa: "trs80-model1",
    mac128k: "trs80-model1",
    mac512k: "trs80-model1",
    macplus: "trs80-model1",
    macse: "trs80-model1",
    colecovision: "coco",
    adam: "coco",
    apple2gs: "coco",
    alto: "trs80-model1",
    "ti99-4a": "coco",
    msx: "coco",
    spectrum: "coco",
    cpc: "cpc",
    ibmpc: "coco",
    pcjr: "coco",
    tandy1000: "coco",
    bbc: "coco",
    atari800: "coco",
    atarist: "coco"
};

/** The screen a machine's icon shows while it runs, by the launch's machine option: the name of its media files. */
export const screenOf = (machine: unknown): string => screens[String(machine ?? "apple2")] ?? "apple2";

/** What a device holds, as its questions name it: a tape or a disk (block storage's volumes are disks too). */
export function mediumOf(device: Device): "tape" | "disk" | "cartridge" {
    return device.kind === "tapeDrive" ? "tape" : device.kind === "cartridge" ? "cartridge" : "disk";
}

/**
 * The files a device's Insert offers: its formats, and on a PET, VIC-20, 64 or 128 a .prg too, which goes in as the tape
 * SAVE writes.
 */
export function insertFormats(device: Device, machine: unknown): string[] {
    return ["pet", "vic20", "c64", "c128"].includes(String(machine)) && device.kind === "tapeDrive" && !device.formats.includes("prg") ? [...device.formats, "prg"] : device.formats;
}

/**
 * The picks a drive's Insert offers from the libraries: their images in its formats that the machine runs, from the
 * language server, with the open dialog's entry first; none when there are none, or no language server to ask.
 */
async function libraryPicksFor(formats: string[], machine: string | undefined): Promise<LibraryPick[]> {
    try {
        const answer = await languageRequest<{ images?: LibraryImage[] }>("retrocore/libraries/images", { formats, machine });
        return libraryPicks(answer.images ?? []);
    } catch {
        return [];
    }
}

/**
 * Shows a drive's Insert pick at once, busy with Open File... in it until the libraries' picks come; with none, it
 * gives Open File... as though it were chosen.
 */
function pickFromLibraries(title: string, coming: Promise<LibraryPick[]>): Promise<LibraryPick | undefined> {
    const pick = vscode.window.createQuickPick<LibraryPick>();
    pick.title = title;
    pick.placeholder = "Loading libraries...";
    pick.matchOnDescription = true;
    pick.matchOnDetail = true;
    pick.items = [openFilePick];
    pick.busy = true;
    // Set once the pick is accepted or hidden, which disposes it, so a late answer leaves it alone.
    let done = false;
    return new Promise<LibraryPick | undefined>(resolve => {
        pick.onDidAccept(() => {
            // Enter with nothing matching the filter leaves the pick open for another try.
            if (pick.selectedItems.length === 0) return;
            done = true;
            resolve(pick.selectedItems[0]);
            pick.hide();
        });
        pick.onDidHide(() => {
            done = true;
            resolve(undefined);
            pick.dispose();
        });
        pick.show();
        void coming.then(picks => {
            if (done) return;
            if (picks.length === 0) {
                resolve(openFilePick);
                pick.hide();
                return;
            }
            pick.items = picks;
            pick.busy = false;
            pick.placeholder = "Filter by title, tag, or folder, or select Open File...";
        });
    });
}

/** The icons of the Machine view's rows, by hardware id, when the row is not a slot. */
const hardwareIcons: Record<string, string> = {
    cpu: "chip", rom: "file-binary", memory: "server", video: "device-desktop", builtIn: "plug", gamePort: "game",
    joysticks: "game", koalaPad: "game", mouse1351: "game", auxiliary: "extensions",
    ramExpansion: "server", userPort: "plug"
};

/** A piece of hardware's icon: a cassette port has the tape drives' picture, and the others Codicons. */
const hardwareIcon = (row: HardwareRow, icons: DrawnIcons): vscode.TreeItem["iconPath"] =>
    row.id === "cassette" ? icons("tape-idle") : new vscode.ThemeIcon(hardwareIcons[row.id] ?? "circuit-board");

/** Escapes Markdown in a value shown in a tooltip. */
const escape = (text: string): string => text.replace(/[\\`*_]/g, "\\$&");

/** The BASIC program row's summary, such as AppleSoft · 12 lines. */
export function basicDescription(summary: BasicSummary): string {
    return `${summary.displayName} · ${summary.lines === 0 ? "no program" : summary.lines === 1 ? "1 line" : `${summary.lines} lines`}`;
}

/** The detail rows under a device. */
export function details(device: Device): [string, string][] {
    const rows: [string, string][] = [
        ["Media", device.media ? `${device.media.label} (${device.media.format})` : "none"],
        ["Activity", device.activity]
    ];
    if (device.kind === "cartridge") {
        if (device.board) rows.push(["Board", device.board]);
        if (device.source) rows.push(["Source", device.source === "overlay" ? "loaded program (in memory)" : device.source]);
        rows.push(["Reset", device.resetRequired ? "reset to start" : device.launchOnly ? "launch-only; restart to change it"
            : device.resetOnChange ? "required after a change" : device.resetsMachine ? "a change resets the machine" : "not required"]);
        rows.push(["Save", "ROM-only; not saved back"]);
    } else if (device.media) {
        if (hasGuestWriteProtection(device)) rows.push(["Guest write protection", lockState(device.media).toLowerCase()]);
        if (device.operations.includes("save")) rows.push(["Changed", device.media.changed ? "yes (unsaved)" : "no"]);
        const source = device.media.source;
        const image: string[] = [];
        if (source?.stale) image.push(source.current === null ? "deleted on disk" : "modified on disk");
        if (source?.readOnly === "file") image.push("read-only file");
        else if (source?.readOnly === "format" || (source?.kind === "image" && !source.saves)) image.push(`${device.media.format} (read-only format)`);
        else if (source?.readOnly === "library") image.push("read-only library (use Save As)");
        else if (source?.readOnly === "archive") image.push(`archive ${source.archive ?? ""} (use Save As)`);
        else if (source?.archive) image.push(`archive ${source.archive} (Save makes this machine's own copy)`);
        if (image.length !== 0) rows.push(["Host image", image.join("; ")]);
    }
    if (device.head) {
        rows.push(["Motor", device.head.motor ? "on" : "off"]);
        rows.push(["Selected", device.head.selected ? "yes" : "no"]);
        rows.push(["Track", String(device.head.track)]);
        if (device.sides > 1) rows.push(["Side", String(device.head.side)]);
        if (device.head.sector !== null) rows.push(["Sector", String(device.head.sector)]);
    }
    if (device.transport) {
        rows.push(["Motor", device.transport.motor ? "on" : "off"]);
        rows.push(["Mode", device.transport.mode]);
        rows.push(["Position", `${device.transport.position.toLocaleString()} of ${device.transport.length.toLocaleString()} bytes`]);
    }
    if (device.blocks) {
        rows.push(["Blocks", device.blocks.count.toLocaleString()]);
        rows.push(["Last block", device.blocks.last === null ? "none yet" : String(device.blocks.last)]);
    }
    rows.push(["Device", device.description]);
    rows.push(["Controller", device.controller]);
    if (device.tracks > 0) rows.push(["Geometry", `${device.tracks} tracks, ${device.sides} side${device.sides === 1 ? "" : "s"}`]);
    if (device.formats.length > 0) rows.push(["Formats", device.formats.map(format => `.${format}`).join(", ")]);
    return rows;
}

/**
 * What the Machine and Drives views show: the active Retrocore session's machine, hardware, devices and BASIC program,
 * or with no session the off machine's.
 */
class MachineState {
    private readonly changed = new vscode.EventEmitter<void>();
    readonly onDidChange = this.changed.event;
    devices: Device[] = [];
    hardware: HardwareRow[] = [];
    basic: BasicSummary | undefined;
    /** The running machine's memory as the CPU maps it and its banks, from retro/memoryBanks; empty while off. */
    banks: MemoryBank[] = [];
    /** The active session, when it is a Retrocore one. */
    session: vscode.DebugSession | undefined;
    /** With no session, the off machine's launch configuration, while it has a description to show. */
    off: Record<string, unknown> | undefined;
    offOwner: OffTarget | undefined;
    /** The ids of the sessions stopped in the debugger. */
    readonly paused = new Set<string>();

    show(body: Devices): void {
        this.devices = body.devices;
        this.hardware = body.hardware ?? [];
        this.changed.fire();
    }

    redraw(): void {
        this.changed.fire();
    }
}

/** The tooltip of a hardware row: what is there, and what it does. */
function hardwareTooltip(row: HardwareRow): vscode.MarkdownString {
    return new vscode.MarkdownString(`**${escape(row.name)}**: ${escape(row.value)}\n\n${escape(row.description)}`);
}

/** Whether a hardware row has nothing in it, such as an empty slot. */
const isEmpty = (row: HardwareRow): boolean => row.value === "empty" || row.value === "none";

/** The Machine view: the machine, with its installed hardware under it, then the BASIC program in its memory. */
class MachineTree implements vscode.TreeDataProvider<Node> {
    private readonly changed = new vscode.EventEmitter<Node | undefined>();
    readonly onDidChangeTreeData = this.changed.event;

    constructor(private readonly state: MachineState, private readonly extension: vscode.Uri, private readonly files: MachineFiles,
        private readonly icons: DrawnIcons) {
        state.onDidChange(() => this.changed.fire(undefined));
    }

    getChildren(node?: Node): Node[] {
        if (node === undefined) {
            if (this.state.session === undefined && this.state.off === undefined) return [];
            return [
                { machine: this.state.hardware.find(row => row.id === "model") },
                // While it runs, its memory opens in Retrocore Memory from here.
                ...this.state.session === undefined || this.state.banks.length === 0 ? [] : [{ memory: this.state.banks }],
                ...this.state.basic === undefined ? [] : [{ basic: this.state.basic }],
                // While off, another machine is a click away rather than a title-bar icon shown only on hover.
                ...this.state.session === undefined ? [{ switcher: true as const }] : []
            ];
        }
        if ("machine" in node) {
            const choices = this.choices();
            return [
                ...choices.length === 0 ? [] : [{ settings: choices }],
                ...group(this.state.hardware, this.state.devices).rows
                    .filter(({ row }) => row.id !== "model")
                    .map(({ row, devices }) => ({ hardware: row, devices }))
            ];
        }
        if ("settings" in node) return node.settings.map(setting => ({ setting }));
        if ("hardware" in node) return (node.hardware.settings ?? []).map(setting => ({ switch: setting, row: node.hardware }));
        if ("memory" in node && node.memory.length > 1) return node.memory.map(bank => ({ bank }));
        return [];
    }

    // The configuration the machine shown was launched with, or will be.
    private configuration(): Record<string, unknown> {
        return (this.state.session === undefined ? undefined : sessionConfiguration(this.state.session)) ?? this.state.off ?? {};
    }

    // The settings shown for the machine: those that its configuration gives something to do.
    private choices(): MachineChoice[] {
        const configuration = this.configuration();
        return shownChoices(catalogMachine(configuration)?.choices ?? [], configuration);
    }

    // Revealing a row, as bringing the views back does, needs its parent: the machine for a piece of hardware.
    getParent(node: Node): Node | undefined {
        if ("setting" in node) return { settings: this.choices() };
        if ("switch" in node) return { hardware: node.row, devices: [] };
        if ("bank" in node) return { memory: this.state.banks };
        return "hardware" in node || "settings" in node ? { machine: this.state.hardware.find(row => row.id === "model") } : undefined;
    }

    getTreeItem(node: Node): vscode.TreeItem {
        if ("machine" in node) return this.machineItem(node.machine);
        if ("basic" in node) return basicItem(node.basic);
        if ("memory" in node) return memoryItem(node.memory);
        if ("bank" in node) return bankItem(node.bank);
        if ("settings" in node) return this.settingsItem();
        if ("setting" in node) return this.settingItem(node.setting);
        if ("switcher" in node) {
            const item = new vscode.TreeItem("Switch to Another Machine…", vscode.TreeItemCollapsibleState.None);
            item.id = "switch";
            item.iconPath = new vscode.ThemeIcon("arrow-swap");
            item.tooltip = "Choose a different machine or launch configuration";
            item.command = { command: "retrocore.machine.switch", title: "Switch Machine" };
            return item;
        }
        if ("switch" in node) return switchItem(node.switch, node.row);
        if (!("hardware" in node)) return new vscode.TreeItem("");

        // A row with switches opens to them.
        const row = node.hardware;
        const item = new vscode.TreeItem(row.name,
            (row.settings?.length ?? 0) > 0 ? vscode.TreeItemCollapsibleState.Collapsed : vscode.TreeItemCollapsibleState.None);
        item.id = `hardware/${row.id}`;
        // A row with drives says how many; the Drives view lists them.
        const drives = node.devices.length;
        item.description = drives === 0 || isEmpty(row) ? row.value : `${row.value} · ${drives} drive${drives === 1 ? "" : "s"}`;
        item.tooltip = hardwareTooltip(row);
        item.iconPath = isEmpty(row)
            ? new vscode.ThemeIcon("circle-outline", new vscode.ThemeColor("disabledForeground"))
            : hardwareIcon(row, this.icons);
        // The ROM row of a machine whose ROM is a setting changes it, off or running.
        const rom = row.id === "rom" && catalogMachine(this.configuration())?.choices.some(choice => choice.option === "rom") === true;
        item.contextValue = ["hardware", ...row.actions ?? [], ...rom ? ["changeRom"] : []].join(" ");
        return item;
    }

    // The settings: the launch options the catalog offers for the machine, changed while it is off.
    private settingsItem(): vscode.TreeItem {
        const off = this.state.session === undefined;
        const item = new vscode.TreeItem("Settings",
            off ? vscode.TreeItemCollapsibleState.Expanded : vscode.TreeItemCollapsibleState.Collapsed);
        item.id = "settings";
        item.iconPath = new vscode.ThemeIcon("settings-gear");
        item.description = off ? "" : "read-only while running";
        item.tooltip = off
            ? "Hardware settings. Compatible added cards and media are preserved."
            : catalogMachine(this.configuration())?.choices.some(choice => choice.option === "rom") === true
                ? "Hardware settings. Stop the machine to change them, or click ROM to restart with another ROM."
                : "Hardware settings. Stop the machine to change them.";
        return item;
    }

    // One setting: its value, and while off a click to pick another.
    private settingItem(choice: MachineChoice): vscode.TreeItem {
        const value = settingValue(choice, this.configuration());
        const chosen = choice.values.find(candidate => candidate.value === value);
        const item = new vscode.TreeItem(choice.label, vscode.TreeItemCollapsibleState.None);
        item.id = `setting/${choice.option}`;
        item.description = chosen?.label ?? String(value);
        const implied = defaultValue(choice, this.configuration());
        const standard = choice.values.find(candidate => candidate.value === implied)?.label ?? String(implied);
        const tooltip = new vscode.MarkdownString(`**${escape(choice.label)}**: ${escape(chosen?.label ?? String(value))}`);
        if (chosen?.detail !== undefined) tooltip.appendMarkdown(`\n\n${escape(chosen.detail)}`);
        tooltip.appendMarkdown(`\n\nLaunch option: \`${choice.option}\` (default: ${escape(standard)}).`);
        // The ROM changes while it runs by starting it again.
        const restarts = this.state.session !== undefined && choice.option === "rom";
        if (restarts) tooltip.appendMarkdown(" Click to restart with another ROM.");
        else if (this.state.session !== undefined) tooltip.appendMarkdown(" Stop the machine to change this setting.");
        item.tooltip = tooltip;
        if (restarts) {
            item.contextValue = "setting";
            item.command = { command: "retrocore.machine.setting", title: "Change ROM", arguments: [choice.option] };
        } else if (this.state.session === undefined) {
            item.contextValue = "setting off";
            item.command = { command: "retrocore.machine.setting", title: "Change Setting", arguments: [choice.option] };
        } else {
            item.contextValue = "setting";
        }
        return item;
    }

    // The machine heads the view, its screen lit while it runs and dark while it is stopped in the debugger or off.
    private machineItem(model: HardwareRow | undefined): vscode.TreeItem {
        const session = this.state.session;
        const off = session === undefined ? this.state.off : undefined;
        const configuration = (session === undefined ? undefined : sessionConfiguration(session)) ?? off ?? {};
        const name = String(configuration.name ?? "Machine");
        const paused = session !== undefined && this.state.paused.has(session.id);
        const status = off !== undefined ? "off" : paused ? "paused" : "running";
        const item = new vscode.TreeItem(model?.name ?? name, vscode.TreeItemCollapsibleState.Expanded);
        item.id = "machine";
        item.description = [model?.value, status].filter(part => part !== undefined).join(" · ");
        const screen = status !== "running" ? "crt-off" : screenOf(configuration.machine);
        item.iconPath = {
            light: vscode.Uri.joinPath(this.extension, "media", `${screen}-light.svg`),
            dark: vscode.Uri.joinPath(this.extension, "media", `${screen}-dark.svg`)
        };
        const tooltip = new vscode.MarkdownString(model === undefined ? "" : `**${escape(model.name)}**: ${escape(model.value)}\n\n${escape(model.description)}\n\n`);
        tooltip.appendMarkdown(off !== undefined
            ? `*${escape(name)}* · Off`
            : `*${escape(name)}* · ${paused ? "Paused in debugger" : "Running"}`);

        // The star beside it: filled when its machine file is starred, empty when not, or when it is no machine file
        // yet, which starring saves as one.
        const mark = this.files.mark();
        tooltip.appendMarkdown(mark.file === undefined
            ? "\n\nClick the star to save as a machine file and star it."
            : mark.starred
                ? `\n\nStarred (${escape(mark.file.path)})`
                : `\n\nMachine file: ${escape(mark.file.path)}`);
        item.tooltip = tooltip;
        item.contextValue = [off !== undefined ? "machine off" : "machine", mark.starred ? "star-on" : "star-off"].join(" ");
        return item;
    }
}

/** A switch on a card, as a checkbox: ticking it sets it at once, running or off. */
function switchItem(setting: HardwareSetting, row: HardwareRow): vscode.TreeItem {
    const item = new vscode.TreeItem(setting.label, vscode.TreeItemCollapsibleState.None);
    item.id = `hardware/${row.id}/${setting.id}`;
    item.description = setting.value ? "on" : "off";
    item.tooltip = new vscode.MarkdownString(`**${escape(setting.label)}**: ${escape(setting.description)}`);
    item.checkboxState = setting.value ? vscode.TreeItemCheckboxState.Checked : vscode.TreeItemCheckboxState.Unchecked;
    item.contextValue = "hardwareSetting";
    return item;
}

/**
 * The Memory row: with banks, they are listed under it, each opened with a click; without, a click on it opens the
 * CPU's memory, 64K or, for a CPU with wider addresses, more, such as the Lisa's 68000's 16M.
 */
function memoryItem(banks: MemoryBank[]): vscode.TreeItem {
    const single = banks.length === 1;
    const cpu = banks.find(bank => bank.name === null) ?? banks[0];
    const space = `CPU ${sizeText(cpu.size)}`;
    const item = new vscode.TreeItem("Memory", single ? vscode.TreeItemCollapsibleState.None : vscode.TreeItemCollapsibleState.Collapsed);
    item.id = "memory";
    item.iconPath = new vscode.ThemeIcon("file-binary");
    item.description = single ? cpu.reads : `${space} + ${banks.length - 1} bank${banks.length === 2 ? "" : "s"}`;
    item.tooltip = new vscode.MarkdownString(single
        ? `**Memory** (${space}). Open in Retrocore Memory to inspect, edit, search, or freeze bytes.`
        : `**Memory** (${space} and ${banks.length - 1} bank${banks.length === 2 ? "" : "s"}). Open a space in Retrocore Memory to inspect, edit, search, or freeze bytes.`);
    item.contextValue = "memory";
    if (single) item.command = { command: "retrocore.memory.openReference", title: "Open in Retrocore Memory", arguments: [banks[0].memoryReference] };
    return item;
}

/** A bank under the Memory row, or the CPU's memory: where the memory map reads and writes it now. */
function bankItem(bank: MemoryBank): vscode.TreeItem {
    const item = new vscode.TreeItem(bank.name === null ? "CPU" : bank.label, vscode.TreeItemCollapsibleState.None);
    item.id = `memory/${bank.name ?? "cpu"}`;
    item.iconPath = new vscode.ThemeIcon(bank.name === null ? "chip" : bank.readOnly ? "lock" : "server");
    item.description = bankDetail(bank);
    const prefix = bank.name === null ? "" : `\n\nAddress prefix: \`${bank.name}:\` (for example, \`${bank.name}:$0400\`).`;
    item.tooltip = new vscode.MarkdownString(`**${escape(bank.label)}**: ${escape(bankDetail(bank))}${prefix}`);
    item.contextValue = "memoryBank";
    item.command = { command: "retrocore.memory.openReference", title: "Open in Retrocore Memory", arguments: [bank.memoryReference] };
    return item;
}

/** The BASIC program row: the program in memory, opened in an editor where saving puts it back. */
function basicItem(summary: BasicSummary): vscode.TreeItem {
    const item = new vscode.TreeItem("BASIC program", vscode.TreeItemCollapsibleState.None);
    item.id = "basic";
    item.description = basicDescription(summary);
    item.tooltip = new vscode.MarkdownString(`**BASIC program**: ${summary.displayName} program in memory. Open to view or edit; saving writes back to memory.`);
    item.iconPath = new vscode.ThemeIcon("file-code");
    item.contextValue = "basicProgram";
    item.command = { command: "retrocore.basic.open", title: "Open BASIC Program" };
    return item;
}

/** The Drives view: each controller with drives on it, its drives under it, and each drive's details under that. */
class DriveTree implements vscode.TreeDataProvider<Node> {
    private readonly changed = new vscode.EventEmitter<Node | undefined>();
    readonly onDidChangeTreeData = this.changed.event;

    /** Each drive's disk's history as last listed, by the drive's id, for its row's count and its gear. */
    readonly histories = new Map<string, HistoryList>();

    constructor(private readonly state: MachineState, private readonly icons: DrawnIcons,
        private readonly changes: (device: Device) => Promise<string | undefined>,
        private readonly listHistory: (device: Device) => Promise<HistoryList | undefined>) {
        state.onDidChange(() => this.changed.fire(undefined));
    }

    // A row's parent, so Show History can reveal a drive's History row.
    getParent(node: Node): Node | undefined {
        if ("history" in node) return { device: node.history };
        if ("version" in node) return { history: node.device };
        if ("damaged" in node) return { history: node.drive };
        if ("kept" in node) return { device: node.device };
        if (!("device" in node)) return undefined;
        const id = node.device.id;
        const row = group(this.state.hardware, this.state.devices).rows.find(({ devices }) => devices.some(device => device.id === id));
        return row === undefined ? undefined : {
            controller: row.row, devices: row.devices, owner: this.state.session ?? this.state.offOwner, session: this.state.session?.id
        };
    }

    /** Lists the histories again, as a version was added, restored, pinned or deleted. */
    refresh(): void {
        this.changed.fire(undefined);
    }

    getChildren(node?: Node): Node[] | Promise<Node[]> {
        if (node === undefined) {
            const owner = this.state.session ?? this.state.offOwner;
            if (owner === undefined) return [];
            const grouped = group(this.state.hardware, this.state.devices);
            return [
                ...grouped.rows.filter(({ devices }) => devices.length > 0).map(({ row, devices }) =>
                    ({ controller: row, devices, owner, session: driveSession(owner) })),
                ...grouped.loose.map(device => ({ device, owner, session: driveSession(owner) }))
            ];
        }
        if ("controller" in node) return node.devices.map(device =>
            ({ device, owner: node.owner, session: driveSession(node.owner) ?? node.session }));
        // The disks the machine ejected come first under their drive, then its details.
        if ("history" in node) return this.versions(node.history);
        if ("device" in node && !("version" in node)) {
            return [
                ...(node.device.ejected ?? []).map(kept => ({ kept, device: node.device })),
                ...(node.device.media?.history ? [{ history: node.device }] : []),
                ...details(node.device).map(([detail, value]) => ({ detail, value, parent: node.device.id }))
            ];
        }
        return [];
    }

    // A changed disk's tooltip says what changed, which the host works out only when the pointer is on the row; VS Code
    // asks for it here only for a row whose tooltip was left undefined.
    async resolveTreeItem(item: vscode.TreeItem, node: Node): Promise<vscode.TreeItem> {
        if (!("device" in node) || "version" in node || item.tooltip !== undefined) return item;
        item.tooltip = driveTooltip(node.device, await this.changes(node.device));
        return item;
    }

    getTreeItem(node: Node): vscode.TreeItem {
        if ("detail" in node) {
            const item = new vscode.TreeItem(node.detail, vscode.TreeItemCollapsibleState.None);
            item.description = node.value;
            item.tooltip = node.value;
            item.id = `${node.parent}/${node.detail}`;
            return item;
        }
        if ("controller" in node) {
            const row = node.controller;
            const item = new vscode.TreeItem(row.name, vscode.TreeItemCollapsibleState.Expanded);
            item.id = `controller/${row.id}`;
            item.description = row.value;
            item.tooltip = hardwareTooltip(row);
            item.iconPath = hardwareIcon(row, this.icons);
            item.contextValue = "controller";
            return item;
        }
        if ("kept" in node) return keptItem(node.kept, node.device);
        if ("history" in node) return this.historyItem(node.history);
        if ("version" in node) return versionItem(node.version, node.device, node.previous);
        if ("damaged" in node) return damagedItem(node.damaged, node.drive);
        if (!("device" in node)) return new vscode.TreeItem("");

        // The drive's own picture in the colour of what it is doing; the mark at the row's
        // end, from the drive decorations, says whether the disk changed and whether its image did.
        const device = node.device;
        const item = new vscode.TreeItem(device.name, (device.ejected?.length ?? 0) > 0
            ? vscode.TreeItemCollapsibleState.Expanded
            : vscode.TreeItemCollapsibleState.Collapsed);
        item.id = device.id;
        item.description = summary(device);
        const glyph = themeIcon(device);
        item.iconPath = glyph === undefined
            ? this.icons(iconName(device))
            : new vscode.ThemeIcon(glyph.id, glyph.color === undefined ? undefined : new vscode.ThemeColor(glyph.color));
        item.resourceUri = driveUri(device);
        if (!device.media?.changed || this.state.session === undefined) item.tooltip = driveTooltip(device);
        item.contextValue = contextWords(device, this.state.session !== undefined).join(" ");
        return item;
    }

    // A drive's History row: the clock, lit while its disk keeps a history, how many versions it has, and its clock and
    // gear inline.
    private historyItem(device: Device): vscode.TreeItem {
        const state = device.media?.history;
        const item = new vscode.TreeItem("History", vscode.TreeItemCollapsibleState.Collapsed);
        item.id = `${device.id}/history`;
        const known = this.listed(device);
        item.description = historyDescription(state, known?.versions.length);
        item.iconPath = new vscode.ThemeIcon(state?.enabled === false ? "circle-slash" : "history");
        const total = totalWords(known?.total);
        item.tooltip = `${state?.enabled === false ? historyDescription(state) : "Saved versions of this media"}`
            + (total === undefined ? "" : `\n\nTotal history size: ${total}.`);
        item.contextValue = historyContext(state);
        return item;
    }

    /** The versions last listed for a drive's disk, or none when they were listed for another disk in that drive. */
    listed(device: Device): HistoryList | undefined {
        const list = this.histories.get(device.id);
        return list !== undefined && list.history === device.media?.history?.id ? list : undefined;
    }

    // A drive's disk's versions, newest first, as the host lists them.
    private async versions(device: Device): Promise<Node[]> {
        const list = await this.listHistory(device);
        if (list === undefined) return [];
        const had = this.histories.get(device.id);
        this.histories.set(device.id, list);
        // The row's count comes from the list, so the view is drawn again once it is known or has changed, and only
        // then, so a redraw that lists the same versions again draws nothing more.
        if (had === undefined || had.history !== list.history || had.versions.length !== list.versions.length) setTimeout(() => this.changed.fire(undefined), 0);
        return historyRows(list).map(row => "version" in row ? { ...row, device } : { damaged: row.damaged, drive: device });
    }
}

/** A version of a drive's disk whose manifest cannot be read: its time and why, with Delete alone in its menu. */
function damagedItem(damaged: DamagedVersion, device: Device): vscode.TreeItem {
    const item = new vscode.TreeItem(versionLabel(damaged), vscode.TreeItemCollapsibleState.None);
    item.id = `${device.id}/history/${damaged.id}`;
    item.description = damagedDescription;
    item.iconPath = new vscode.ThemeIcon("error");
    item.tooltip = damagedTooltip(damaged).join("\n");
    item.contextValue = damagedContext;
    return item;
}

/** A version of a drive's disk: its time, what took it and what changed, with Restore and Compare inline. */
function versionItem(version: MediaVersion, device: Device, previous: boolean): vscode.TreeItem {
    const item = new vscode.TreeItem(versionLabel(version), vscode.TreeItemCollapsibleState.None);
    item.id = `${device.id}/history/${version.id}`;
    item.description = versionDescription(version);
    item.iconPath = new vscode.ThemeIcon(version.pinned ? "pinned" : (version.missing ?? 0) > 0 ? "warning" : "circle-small");
    item.tooltip = versionTooltip(version).join("\n");
    item.contextValue = versionContext(version, previous, device.media?.source?.kind === "image");
    return item;
}

/**
 * Asks how Send File... sends a file: as text, its line endings as CR as a terminal's RETURN sends, or as its bytes,
 * with what the file's name suggests first. Undefined when the person cancels.
 */
async function sendAsText(file: string): Promise<boolean | undefined> {
    const text = { label: "Send as text", description: "Convert line endings to CR", text: true };
    const raw = { label: "Send raw bytes", description: "Send file bytes unchanged", text: false };
    const pick = await vscode.window.showQuickPick(looksLikeText(file) ? [text, raw] : [raw, text], {
        title: `Send ${path.basename(file)}`
    });
    return pick?.text;
}

/** A drive's tooltip: its name and kind, then the disk, its image, the lock and the head; with what changed, once known. */
function driveTooltip(device: Device, changes?: string): vscode.MarkdownString {
    const tooltip = new vscode.MarkdownString(`**${escape(device.name)}**: ${escape(device.description)}\n\n`);
    tooltip.appendMarkdown(tooltipLines(device, new Date(), changes).map(line => escape(line)).join("  \n"));
    return tooltip;
}

/** A disk the machine ejected, under its drive: what it is and when it left, with its save, put back and let go. */
function keptItem(kept: KeptDisk, device: Device): vscode.TreeItem {
    const item = new vscode.TreeItem("Ejected", vscode.TreeItemCollapsibleState.None);
    item.id = `${device.id}/ejected/${kept.id}`;
    item.description = keptSummary(kept);
    item.iconPath = new vscode.ThemeIcon("warning", new vscode.ThemeColor("charts.yellow"));
    item.resourceUri = vscode.Uri.from({ scheme: driveScheme, path: `/${device.id}/${kept.id}`, query: kept.changed ? "changed" : "" });
    item.tooltip = new vscode.MarkdownString(`**${escape(keptLabel(kept) ?? kept.format)}** (${escape(kept.format)}) — ejected from `
        + `${escape(device.name)} with unsaved changes.`);
    item.contextValue = "ejectedDisk";
    return item;
}

/** The scheme of the drives' rows, which the drive decorations mark. */
const driveScheme = "retrocore-drive";

/** A drive row's resource, whose query is the mark it gets: changed, stale, conflict, behind, unkept, unreadable, unwritable or none. */
const driveUri = (device: Device): vscode.Uri => vscode.Uri.from({ scheme: driveScheme, path: `/${device.id}`, query: mark(device) ?? "" });

/** The marks at the end of the drive rows, as Git marks a changed file: ● changed, ⚠ an image changed on disk. */
class DriveDecorations implements vscode.FileDecorationProvider {
    provideFileDecoration(uri: vscode.Uri): vscode.FileDecoration | undefined {
        if (uri.scheme !== driveScheme) return undefined;
        switch (uri.query) {
            case "changed":
                return { badge: "●", tooltip: "Unsaved changes", color: new vscode.ThemeColor("gitDecoration.modifiedResourceForeground") };
            case "stale":
                return { badge: "⚠", tooltip: "Modified on disk", color: new vscode.ThemeColor("list.warningForeground") };
            case "conflict":
                return { badge: "⚠", tooltip: "Unsaved changes, and image modified on disk", color: new vscode.ThemeColor("list.warningForeground") };
            case "behind":
                return { badge: "⚠", tooltip: "Unsaved changes (recovery behind)", color: new vscode.ThemeColor("list.warningForeground") };
            case "unkept":
                return { badge: "⚠", tooltip: "Unsaved changes (not kept for recovery)", color: new vscode.ThemeColor("list.warningForeground") };
            case "unreadable":
                return { badge: "⚠", tooltip: "Unreadable media", color: new vscode.ThemeColor("list.warningForeground") };
            case "unwritable":
                return { badge: "⚠", tooltip: "Output file cannot be written", color: new vscode.ThemeColor("list.warningForeground") };
            default:
                return undefined;
        }
    }
}

/** Gives the files of an icon that {@link iconSvg} draws, by its name. */
export type DrawnIcons = (name: string) => { light: vscode.Uri; dark: vscode.Uri };

/**
 * The drives' icons, written once to the extension's storage, as a tree row's icon must be a file: each name's light
 * and dark SVGs, under a name that changes with the drawing so a new one is not taken from the cache.
 */
export function driveIcons(storage: vscode.Uri): DrawnIcons {
    const folder = vscode.Uri.joinPath(storage, "drive-icons");
    const written = new Map<string, { light: vscode.Uri; dark: vscode.Uri }>();
    return name => {
        const known = written.get(name);
        if (known !== undefined) return known;
        const uris = { light: icon(folder, name, false), dark: icon(folder, name, true) };
        written.set(name, uris);
        return uris;
    };
}

/** The icon of an image that no drive holds, by what it is an image of. */
export function mediumIcon(medium: string | null | undefined, icons: DrawnIcons): vscode.TreeItem["iconPath"] {
    const picture = mediumPicture(medium);
    return "drawn" in picture ? icons(picture.drawn) : new vscode.ThemeIcon(picture.codicon);
}

/** Writes one icon, if it is not there already, and gives its file. */
function icon(folder: vscode.Uri, name: string, dark: boolean): vscode.Uri {
    const svg = iconSvg(name, dark);
    const file = vscode.Uri.joinPath(folder, `${name}-${dark ? "dark" : "light"}-${createHash("sha256").update(svg).digest("hex").slice(0, 8)}.svg`);
    try {
        mkdirSync(folder.fsPath, { recursive: true });
        writeFileSync(file.fsPath, svg, { flag: "wx" });
    } catch { /* Written already, or by another window. */ }
    return file;
}

/** The requests that set a stopped machine running again. */
const resumes = new Set(["continue", "next", "stepIn", "stepOut", "stepBack", "reverseContinue", "goto"]);

/** Registers the Retrocore activity bar's Machine and Drives views and their actions. */
export function registerDevices(context: vscode.ExtensionContext, basic: BasicPrograms, saved: SavedMachines, off: OffMachine, files: MachineFiles, icons: DrawnIcons): void {
    const tree = new MachineState();
    // The media history's settings, which settings.json owns and every host reads for itself.
    const historySettings = new MediaHistorySettings(context.globalState);
    context.subscriptions.push(historySettings);
    const showBasic = (): void => {
        tree.basic = basic.summary(vscode.debug.activeDebugSession);
        tree.show({ devices: tree.devices, hardware: tree.hardware });
    };
    context.subscriptions.push(basic.onDidChange(session => {
        if (session.id === vscode.debug.activeDebugSession?.id || tree.basic !== undefined) showBasic();
    }));
    let pending: Devices | undefined;
    let timer: NodeJS.Timeout | undefined;
    // Each session's devices as it last sent them, shown or not, so one that stops in the background can say what it
    // took with it.
    const sessionDevices = new Map<string, Devices>();

    // Running sends retro/devices as often as a head moves; the views redraw at most ten times a second.
    const show = (body: Devices): void => {
        // Only a running session's body says whether it keeps a journal; the off machine's has no recovery, and its
        // kept disks stay in the journal until they are resolved, so it marks none.
        if (body.recovery !== undefined) markUnkept(body.devices, body.recovery);
        pending = body;
        timer ??= setTimeout(() => {
            timer = undefined;
            if (pending) tree.show(pending);
        }, 100);
    };
    // With no Retrocore session the views show the off machine, which the language server describes when they come
    // into sight, so a closed sidebar builds nothing.
    let stale = true;
    const refresh = async (session: vscode.DebugSession | undefined): Promise<void> => {
        tree.basic = basic.summary(session);
        if (session?.type === "retrocore") {
            // Another session's banks are not this one's.
            if (tree.session?.id !== session.id) tree.banks = [];
            tree.session = session;
            tree.off = undefined;
            tree.offOwner = undefined;
            void vscode.commands.executeCommand("setContext", "retrocore.machineOff", false);
            machineView.message = undefined;
            try {
                const body = await session.customRequest("retro/devices") as Devices;
                sessionDevices.set(session.id, body);
                show(body);
            } catch { /* Not launched yet. */ }
            await readBanks(session);
            return;
        }
        tree.session = undefined;
        tree.banks = [];
        stale = true;
        showOff();
        if (showing()) await describeOff();
    };
    // The Memory rows say where the memory map has each bank, which the soft switches change as the machine runs:
    // they are read again at each stop.
    // A reply for a session no longer shown, as when another becomes active while it is read, is dropped.
    const readBanks = async (session: vscode.DebugSession): Promise<void> => {
        let banks: MemoryBank[];
        try {
            banks = (await session.customRequest("retro/memoryBanks") as { banks: MemoryBank[] }).banks;
        } catch {
            // Not launched yet; the first stop reads them.
            banks = [];
        }
        if (session.id !== tree.session?.id) return;
        tree.banks = banks;
        tree.redraw();
    };
    const showOff = (): void => {
        if (tree.session !== undefined) return;
        tree.off = off.body === undefined ? undefined : off.shownConfiguration;
        tree.offOwner = tree.off === undefined ? undefined : off.target;
        void vscode.commands.executeCommand("setContext", "retrocore.machineOff", tree.off !== undefined);
        machineView.message = off.error === undefined ? undefined : `${off.name ?? "The machine"} could not be set up: ${off.error}`;
        show((off.body as Devices | undefined) ?? { devices: [] });
    };
    const describeOff = async (): Promise<void> => {
        stale = false;
        await off.describe();
    };
    context.subscriptions.push(off.onDidChange(showOff));
    // A machine starred, unstarred or saved changes the star.
    context.subscriptions.push(files.onDidChange(() => tree.redraw()));

    const machineView = vscode.window.createTreeView("retrocore.machine", { treeDataProvider: new MachineTree(tree, context.extensionUri, files, icons) });
    const drives = new DriveTree(tree, icons, device => changesOf(device), device => historyOf(device));
    const drivesView = vscode.window.createTreeView("retrocore.drives", { treeDataProvider: drives });
    context.subscriptions.push(machineView, drivesView, vscode.window.registerFileDecorationProvider(new DriveDecorations()));

    // VS Code keeps a drive's row closed as it was when the machine ejects a changed disk, so the row is opened for it
    // once, the first time the disk is shown; closed again, it is not opened for that disk again. (A drive that left
    // the list and comes back is a new row to VS Code, which starts open while the drive has ejected disks.) Revealing
    // a row would bring a view out of sight up, so a disk ejected while the view is hidden waits until it shows.
    const ejectedSeen = new Set<string>();
    const showEjected = (): void => {
        if (!drivesView.visible) return;
        const appeared = newlyEjected(tree.devices, ejectedSeen);
        for (const kept of tree.devices.flatMap(device => device.ejected ?? [])) ejectedSeen.add(kept.id);
        for (const device of appeared) {
            drivesView.reveal({ device }, { select: false, focus: false, expand: true }).then(undefined, () => undefined);
        }
    };
    context.subscriptions.push(tree.onDidChange(showEjected), drivesView.onDidChangeVisibility(showEjected));

    // VS Code opens Run and Debug as a session starts and when it breaks (its debug.openDebug setting). When that
    // takes the sidebar from the Retrocore views, they come back, without taking the keyboard from the display panel
    // or the editor. A session start or break and the views going out of sight within a moment of each other, in
    // either order, is VS Code's doing rather than a click on another view.
    const moment = 1500;
    let hiddenAt = Number.NEGATIVE_INFINITY;
    let debugAt = Number.NEGATIVE_INFINITY;
    const showing = (): boolean => machineView.visible || drivesView.visible;
    const bringBack = (): void => {
        hiddenAt = debugAt = Number.NEGATIVE_INFINITY;
        const model = tree.hardware.find(row => row.id === "model");
        machineView.reveal({ machine: model }, { select: false, focus: false }).then(undefined,
            () => vscode.commands.executeCommand("workbench.view.extension.retrocore"));
    };
    const debugMoved = (): void => {
        debugAt = Date.now();
        if (!showing() && debugAt - hiddenAt < moment) bringBack();
    };
    const hidden = (): void => {
        if (showing()) return;
        hiddenAt = Date.now();
        if (hiddenAt - debugAt < moment) bringBack();
    };
    context.subscriptions.push(machineView.onDidChangeVisibility(hidden), drivesView.onDidChangeVisibility(hidden));
    const seen = (): void => {
        if (showing() && stale && tree.session === undefined) void describeOff();
    };
    context.subscriptions.push(machineView.onDidChangeVisibility(seen), drivesView.onDidChangeVisibility(seen));
    context.subscriptions.push(vscode.debug.onDidStartDebugSession(session => {
        if (session.type !== "retrocore") return;
        debugMoved();
        // Once this session ends, the views show its machine, off.
        void off.started(session);
    }));
    // An edit to launch.json may be the off machine's own entry, which it reads again when next described.
    context.subscriptions.push(vscode.workspace.onDidChangeConfiguration(event => {
        if (tree.session !== undefined || off.target?.source.kind !== "launch" || !event.affectsConfiguration("launch")) return;
        stale = true;
        seen();
    }));
    context.subscriptions.push(saved.onDidReset(() => {
        if (tree.session !== undefined) return;
        stale = true;
        seen();
    }));
    // The Drives view's badge counts the disks and tapes changed in the machine and not yet saved to their images.
    context.subscriptions.push(tree.onDidChange(() => {
        const changed = tree.devices.filter(device => device.media?.changed && device.operations.includes("save")).length
            + tree.devices.reduce((count, device) => count + (device.ejected ?? []).filter(kept => kept.changed).length, 0);
        drivesView.badge = changed === 0 ? undefined
            : { value: changed, tooltip: `${changed} ${changed === 1 ? "disk or tape" : "disks or tapes"} with unsaved changes` };
    }));
    // The machine row shows whether the machine runs or is stopped in the debugger.
    context.subscriptions.push(vscode.debug.registerDebugAdapterTrackerFactory("retrocore", {
        createDebugAdapterTracker(session) {
            // One restarted in place can be made active before it counts as started again (endedSessions.ts).
            if (session.id === vscode.debug.activeDebugSession?.id && session.id !== tree.session?.id) void refresh(session);
            const set = (paused: boolean): void => {
                if (paused) debugMoved();
                if (paused === tree.paused.has(session.id)) return;
                if (paused) tree.paused.add(session.id); else tree.paused.delete(session.id);
                if (session.id === tree.session?.id) tree.redraw();
            };
            return {
                onWillReceiveMessage(message: { command?: string }) { if (message.command !== undefined && resumes.has(message.command)) set(false); },
                onDidSendMessage(message: { event?: string; body?: { areas?: string[] } }) {
                    if (message.event === "stopped") {
                        set(true);
                        if (session.id === tree.session?.id) void readBanks(session);
                    }
                    // A card put in or taken out while stopped, such as a SoftCard, adds or removes a bank.
                    else if (message.event === "invalidated" && message.body?.areas?.includes("all")) {
                        if (session.id === tree.session?.id) void readBanks(session);
                    }
                    else if (message.event === "continued") set(false);
                },
                onExit() { tree.paused.delete(session.id); }
            };
        }
    }));
    context.subscriptions.push(vscode.debug.onDidReceiveDebugSessionCustomEvent(event => {
        if (event.event !== "retro/devices") return;
        sessionDevices.set(event.session.id, event.body as Devices);
        if (event.session.id === vscode.debug.activeDebugSession?.id) show(event.body);
    }));
    context.subscriptions.push(vscode.debug.onDidChangeActiveDebugSession(session => {
        // One that ended is let go again (endedSessions.ts), and the views keep the machine they show until then.
        if (!hasEnded(session)) void refresh(session);
    }));
    // As a session ends VS Code can still give it as the active one; it is not, so the views show its machine off.
    context.subscriptions.push(vscode.debug.onDidTerminateDebugSession(ended => {
        // A session that ends with disks not saved says so, shown or in the background: kept in its recovery journal
        // for its next launch, or, for a session that keeps none, gone.
        const last = sessionDevices.get(ended.id);
        sessionDevices.delete(ended.id);
        const devices = last?.devices ?? (ended.id === tree.session?.id ? tree.devices : []);
        const { kept, lost } = unsavedDisks(devices, last?.recovery === true);
        const machine = String(ended.configuration.name ?? "The machine");
        const recoveryId = typeof ended.configuration.recoveryId === "string" ? ended.configuration.recoveryId : undefined;
        const machineFile = machineFileOf(ended.configuration, ended.workspaceFolder?.uri.fsPath);
        const saveAs = "Save as Machine…";
        if (kept.length + lost.length > 0) {
            const message = stoppedMessage(machine, kept, lost, unsavedTapes(devices));
            // The kept disks are the off machine's now: saved there, shown in its Drives view, or let go. A recent quick
            // start can be kept from here too, as Save as Machine... keeps it.
            const showNotice = (quickStart: boolean): void => {
                const buttons = [...kept.length !== 0 && recoveryId !== undefined ? ["Save All", "Review", "Discard"] : [], ...quickStart ? [saveAs] : []];
                void (lost.length === 0 ? vscode.window.showInformationMessage(message, ...buttons) : vscode.window.showWarningMessage(message, ...buttons))
                    .then(choice => choice === saveAs ? vscode.commands.executeCommand("retrocore.machines.saveAs", machineFile)
                        : recoveryId === undefined ? undefined
                            : onKeptDisks(choice, recoveryId, machine, mediaKind(kept.length, unsavedTapes(devices, true)), ended.id, machineFile));
            };
            if (machineFile === undefined) showNotice(false);
            else void listMachines().then(list => list.recent.some(entry => samePath(entry.path, machineFile)),
                () => false).then(showNotice);
        }
        const active = vscode.debug.activeDebugSession;
        void refresh(active?.id === ended.id ? undefined : active);
    }));

    // The folder a machine's own media of a kind go in by default: its Disks or Tapes, for a machine file that is not
    // a recent quick start, whose folder is in local data, out of the person's sight.
    // A disk from an archive goes there from a quick start too, as its image's own folder takes nothing from a machine.
    const ownFolder = async (machineFile: string | undefined, medium: "disk" | "tape" | "cartridge", archive = false): Promise<string | undefined> => {
        // A relative one, a launch's with no folder to be of, has no folder of its own to start in.
        if (medium === "cartridge" || machineFile === undefined || !path.isAbsolute(machineFile)) return undefined;
        const quick = !archive && await listMachines().then(list => list.recent.some(entry => samePath(entry.path, machineFile)), () => true);
        return quick ? undefined : mediaFolder(machineFile, medium);
    };
    const workspaceFor = (): string | undefined => {
        const session = vscode.debug.activeDebugSession;
        if (session?.type === "retrocore") {
            const configured = (session.configuration as Record<string, unknown>).workspaceFolder;
            return typeof configured === "string" ? configured : session.workspaceFolder?.uri.fsPath ?? firstWorkspaceFolder()?.uri.fsPath;
        }
        const source = off.target?.source;
        if (source !== undefined && "folder" in source) return folderOf(source.folder)?.uri.fsPath;
        return firstWorkspaceFolder()?.uri.fsPath;
    };
    const blankFolder = async (target: Target, medium: "disk" | "tape"): Promise<string | undefined> => {
        const machineFile = target.machineFile;
        if (machineFile !== undefined && path.isAbsolute(machineFile)) {
            const machines = await listMachines().catch(error => {
                void vscode.window.showWarningMessage(
                    `Retrocore: couldn't find the default image folder: ${error instanceof Error ? error.message : String(error)}.`
                );
                return undefined;
            });
            if (machines === undefined) return await fallbackMediaFolder(workspaceFor(), undefined, false, medium);
            if (!machines.recent.some(entry => samePath(entry.path, machineFile))) return mediaFolder(machineFile, medium);
            return await fallbackMediaFolder(
                workspaceFor(),
                machines.dataFolders.find(data => data.default)?.path,
                true,
                medium
            );
        }
        return await fallbackMediaFolder(workspaceFor(), undefined, false, medium);
    };

    // What a person chose for a machine's kept disks, from its stop notice or its crash notice. Save All saves each
    // through the off machine, asking only as Save does; Review shows them in the Drives view; Discard asks once, as
    // nothing can put them back. It asks about the disks the journal keeps now, as the machine may have run again
    // since the notice, and asks again if it keeps others by the time the answer comes. What they are is what the
    // notice called them: disks, tapes, or disks and tapes.
    const onKeptDisks = async (choice: string | undefined, recoveryId: string, machine: string, what: string, ended?: string, machineFile?: string): Promise<void> => {
        if (choice === undefined) return;
        if (choice === "Discard") {
            try {
                const outcome = await discardKept(
                    async () => (await languageRequest<{ journals: { disks: string[]; tapes?: number; revision: string }[] }>(
                        "retrocore/recovery/list", { id: recoveryId })).journals[0],
                    async (disks, tapes) => await ask(discardKeptQuestion(machine, disks, tapes)) === "Discard",
                    async revision => await languageRequest<{ outcome?: string }>("retrocore/recovery/resolve",
                        { id: recoveryId, action: "discard", revision }));
                if (outcome === "kept") return;
                if (outcome === "none") void vscode.window.showInformationMessage(`Retrocore: No unsaved ${what} to discard for ${machine}, or it is currently running.`);
            } catch (error) {
                void vscode.window.showErrorMessage(`Retrocore: ${error instanceof Error ? error.message : String(error)}`);
            }
            if (off.recoveryId === recoveryId) await off.describe();
            return;
        }
        if (!await off.showRecovery(recoveryId, machineFile)) {
            void vscode.window.showInformationMessage(`Retrocore: Start ${machine} to view its unsaved ${what}.`);
            return;
        }
        // The views show a running session's machine; the stopped one's disks are shown once none runs, and Save All
        // saves them meanwhile. The session that just ended can still be given as the active one; it is not running.
        const active = vscode.debug.activeDebugSession;
        const running = active?.type === "retrocore" && active.id !== ended ? active : undefined;
        if (choice !== "Save All") {
            if (running === undefined) {
                await vscode.commands.executeCommand("retrocore.drives.focus");
                return;
            }
            const now = await vscode.window.showInformationMessage(
                `Retrocore: Drives shows ${running.name} while running; ${machine}'s unsaved ${what} will appear once it stops.`, "Save All");
            if (now !== "Save All") return;
        } else if (running === undefined) {
            await vscode.commands.executeCommand("retrocore.drives.focus");
        }
        // Only the machine whose disks these are: another chosen meanwhile has its own.
        const on = offTarget(true, recoveryId);
        await saveAllKept(off.devices, on.still,
            async (id, ejected) => await sendTo(on, "device", ejected === undefined ? { id, action: "save" } : { id, action: "save", ejected }));
    };

    // A session that did not stop cleanly, found as the extension starts, offers the disks its journal kept: Recover
    // keeps them for the machine's next launch, Review shows them too, and Discard lets them go. A journal of another
    // workspace's machine is that workspace's to offer.
    const offerRecovery = async (): Promise<void> => {
        let journals: { id: string; name?: string | null; machineFile?: string | null; kept?: string | null; disks: string[]; tapes?: number }[] | undefined;
        // The language server may still be starting, so a failed look is tried again a few times before giving up
        // until the next start; nothing is marked, so the journals are offered then.
        for (let tries = 0; journals === undefined; tries++) {
            try {
                journals = (await languageRequest<{ journals: NonNullable<typeof journals> }>("retrocore/recovery/list", {})).journals;
            } catch {
                if (tries === 4) return;
                await new Promise(resolve => setTimeout(resolve, 3000));
            }
        }
        for (const journal of journals) {
            // A machine file's journal is offered by its file, whichever workspace launched it; another by the launch
            // configuration or setup of this workspace it was made for.
            const machineFile = journal.machineFile ?? undefined;
            const owner = saved.recoveryOf(journal.id);
            if (owner === undefined && (machineFile === undefined || !off.launchesWith(journal.id, machineFile))) continue;
            const machine = journal.name ?? (owner === undefined ? path.basename(machineFile ?? "").replace(/\.machine\.retrocore$/i, "")
                : owner.target === undefined ? owner.name : `${owner.name} · ${owner.target}`);
            const what = mediaKind(journal.disks.length, journal.tapes ?? 0);
            void vscode.window.showWarningMessage(crashedMessage(machine, journal.disks, journal.kept ?? undefined, undefined, journal.tapes ?? 0),
                "Recover", "Review", "Discard")
                .then(async choice => {
                    if (choice === undefined) return;
                    // A machine that launches with another recovery id now would never put these disks back, so they
                    // stay offered rather than being marked recovered; Discard still lets them go.
                    if (choice !== "Discard" && !off.launchesWith(journal.id, machineFile)) {
                        void vscode.window.showWarningMessage(`Retrocore: ${machine} now uses a different recovery ID and cannot restore these ${what}. Use Discard to clear them.`);
                        return;
                    }
                    // Review marks the disks recovered only once they can be shown, so they are offered again if not.
                    if (choice === "Review" && !await off.showRecovery(journal.id, machineFile)) {
                        void vscode.window.showInformationMessage(`Retrocore: Start ${machine} to view its unsaved ${what}.`);
                        return;
                    }
                    if (choice !== "Discard") {
                        try {
                            await languageRequest("retrocore/recovery/resolve", { id: journal.id, action: "recover" });
                        } catch (error) {
                            void vscode.window.showErrorMessage(`Retrocore: ${error instanceof Error ? error.message : String(error)}`);
                            return;
                        }
                    }
                    if (choice === "Recover") {
                        void vscode.window.showInformationMessage(`Retrocore: Recovered unsaved ${what} for ${machine}.`);
                        return;
                    }
                    await onKeptDisks(choice, journal.id, machine, what, undefined, machineFile);
                });
        }
    };
    // The language server starts with the extension; its answer comes once it is up.
    setTimeout(() => void offerRecovery(), 2000);

    // A change goes to the running machine as retro/hardware or retro/device, or to the off machine, whose saved
    // machine its next launch restores.
    const send = async (request: "hardware" | "device", args: Record<string, unknown>): Promise<boolean> => {
        const on = targetNow();
        return on !== undefined && await sendTo(on, request, args);
    };
    // A running session's machine as a target for changes.
    const onSession = (session: vscode.DebugSession): Target => ({
        request: async (request, args) => await session.customRequest(`retro/${request}`, args) as Devices & MediaAnswer,
        still: () => still(session),
        show,
        devices: () => sessionDevices.get(session.id)?.devices ?? (tree.session?.id === session.id ? tree.devices : []),
        undoes: true,
        history: async args => await session.customRequest("retro/mediaHistory", args) as Record<string, unknown>,
        machineFile: machineFileOf(session.configuration, session.workspaceFolder?.uri.fsPath)
    });
    // The off machine as a target: a question about it stands while no session runs and it is still the one shown,
    // or, for a stopped machine's kept disks saved from its notice, while it is still the one shown. Its views follow
    // its own changes, so an answer's devices need no showing.
    const offTarget = (alongside = false, machine?: string, exact = false): Target => {
        const shown = machine ?? off.recoveryId ?? off.name;
        const selected = off.target;
        const still = (): boolean => (alongside || vscode.debug.activeDebugSession?.type !== "retrocore")
            && (off.recoveryId ?? off.name) === shown && (!exact || off.target === selected);
        return {
            request: async (request, args) => await off.request(request, args, shown, exact ? still : undefined) as unknown as Devices & MediaAnswer,
            still,
            show: () => undefined,
            devices: () => off.devices,
            undoes: false,
            history: async args => await off.history(args),
            // Its own, or its launch configuration's or project target's, resolved against the launch's folder.
            machineFile: off.filePath()
        };
    };
    // The machine the views show: the active session's, or the off one.
    const targetNow = (exactOff = false): Target | undefined => {
        const session = vscode.debug.activeDebugSession;
        if (session?.type === "retrocore") return onSession(session);
        return tree.off !== undefined ? offTarget(false, undefined, exactOff) : undefined;
    };
    // A change to one machine, with its answers; an error is shown. Says whether it went through.
    const sendTo = async (on: Target, request: "hardware" | "device", args: Record<string, unknown>): Promise<boolean> => {
        try {
            return await answer(on, request, args);
        } catch (error) {
            void vscode.window.showErrorMessage(`Retrocore: ${error instanceof Error ? error.message : String(error)}`);
            return false;
        }
    };
    // Whether a question about a session's machine still stands: the views follow the active session, so one that
    // stopped being active while a question was open has its answer dropped rather than sent to another machine.
    const still = (session: vscode.DebugSession): boolean => vscode.debug.activeDebugSession?.id === session.id;
    // Asks a question a save raises, modally, and gives the button chosen.
    const ask = (question: Question): Thenable<string | undefined> =>
        vscode.window.showWarningMessage(question.message, { modal: true, detail: question.detail }, ...question.buttons);
    // Sends a change to the running machine and answers what media says back: a save that asks nothing says so in the
    // status bar; a lossy format offers the format that holds it all or saves anyway; a changed image is overwritten or
    // the disk saved as a new one; a read-only file is made writable or the disk saved as a new one; a changed disk
    // that would leave its drive is saved or let go. Says whether the change went through. Each answer goes back for
    // the disk it was about (its mount's generation, or the mount in discards), so a disk that went in while a question
    // was open is never saved or let go by it.
    const answer = async (on: Target, request: "hardware" | "device", args: Record<string, unknown>): Promise<boolean> => {
        let current: Record<string, unknown> = { ...args };
        // The image each changed disk asked about came from, to name it when it is let go.
        const labels = new Map<string, string>();
        const ejectedLabels = new Map<string, string>();
        const before = typeof args.id === "string" ? on.devices().find(device => device.id === args.id) : undefined;
        const undo = args.action === "undo" && typeof args.medium === "string" && before?.undo?.id === args.medium ? before.undo : undefined;
        const initial = typeof args.ejected === "string" ? mediaLabel(before, args.ejected) : args.action === "undo" ? keptLabel(undo) : mediaLabel(before);
        if (typeof args.ejected === "string" && initial !== undefined) ejectedLabels.set(args.ejected, initial);
        for (;;) {
            if (!on.still()) return false;
            const body = await on.request(request, current);
            if (!on.still()) return body.outcome === undefined || body.outcome === "saved";
            on.show(body);
            const id = body.device ?? "";
            const generation = body.generation;
            const device = body.devices?.find(candidate => candidate.id === id) ?? on.devices().find(candidate => candidate.id === id);
            const name = device?.name ?? id;
            const medium = device === undefined ? "disk" : mediumOf(device);
            const writable = medium === "cartridge" ? "disk" : medium;
            const ejectedId = typeof current.ejected === "string" ? current.ejected : body.ejected;
            if (body.ejected !== undefined) {
                const label = ejectedMediaLabel(device, body.ejected, ejectedLabels.get(body.ejected), body.label);
                if (label !== undefined) ejectedLabels.set(body.ejected, label);
            }
            const ejectedLabel = ejectedId === undefined ? undefined : ejectedMediaLabel(device, ejectedId, ejectedLabels.get(ejectedId));
            // The file the save was for: the one chosen in Save As, or the disk's own image.
            const target = typeof current.path === "string" ? current.path : ejectedId !== undefined ? ejectedLabel : device?.media?.source?.path ?? device?.media?.label;
            const file = target ? path.basename(target) : ejectedId !== undefined ? "the disk" : "its image";
            const outgoing = ejectedId !== undefined ? ejectedLabel : labels.get(id) ?? (body.label ? path.basename(body.label) : undefined) ?? initial;
            switch (body.outcome) {
                case undefined:
                    return true;
                case "cartridgeOverlay": {
                    const choice = await ask({
                        message: `Discard the loaded program in ${name}?`,
                        detail: "It is an in-memory overlay. The cartridge image is not saved back.",
                        buttons: ["Discard"]
                    });
                    if (choice !== "Discard") return false;
                    current = { ...current, discard: true, generation: body.generation ?? body.mountGeneration };
                    continue;
                }
                case "saved": {
                    const said = [...body.notes ?? [], ...body.losses ?? []];
                    const destination = typeof current.path === "string" ? current.path : undefined;
                    const message = savedMessage(ejectedId === undefined ? file : ejectedLabel ?? "the disk", name, body.backup !== undefined, ejectedId !== undefined, destination);
                    if (said.length !== 0) {
                        const text = ejectedId === undefined ? `saved the ${medium} in ${name} to ${file}` : message.replace("$(check) ", "");
                        void vscode.window.showInformationMessage(`Retrocore: ${text}. ${said.join(" ")}`);
                    } else vscode.window.setStatusBarMessage(message, 5000);
                    return true;
                }
                case "changed": {
                    // Save goes through the same checks as the Save button; Discard lets the disk go with Undo.
                    const label = body.label ? path.basename(body.label) : ejectedLabel ?? "its image";
                    if (body.ejected === undefined && body.label) labels.set(id, label);
                    // What changed is the mounted disk's, so an ejected one's question says none.
                    const changes = body.ejected === undefined ? changeWords(await differencesOf(on, id)) : undefined;
                    const choice = await ask(leaveQuestion(label, name, leaving(current, name, medium), changes, writable));
                    // A disk the machine ejected, which a card's removal would take, is named by its ejected id.
                    const ejected = body.ejected === undefined ? {} : { ejected: body.ejected };
                    if (choice === "Discard") {
                        const discards = Array.isArray(current.discards) ? current.discards : [];
                        current = { ...current, discards: [...discards, { device: id, generation, ...ejected }] };
                    } else if (choice === "Save As...") {
                        if (!await saveAsNew(on, id, generation, ejected)) return false;
                    } else if (choice !== "Save" || !await answer(on, "device", { id, action: "save", generation, ...ejected })) return false;
                    continue;
                }
                case "conflict": {
                    if (current.action === "record") {
                        const destination = body.path ? path.basename(body.path) : file;
                        const question = recordingConflictQuestion(destination, name, body.current);
                        const choice = await ask(question);
                        if (choice !== question.buttons[0]) return false;
                        current = { ...current, overwrite: { sha256: body.current?.sha256 ?? null }, generation };
                        continue;
                    }

                    // An image changed on disk since the disk was read can also be read again in its place.
                    const own = body.baseline && body.current && current.ejected === undefined && typeof current.path !== "string"
                        && current.action !== "saveVersion"
                        && device?.operations.includes("insert") === true;
                    const question = conflictQuestion(body.path ? path.basename(body.path) : file, name, body.baseline, body.current, undefined, writable);
                    const choice = await ask(own ? { ...question, buttons: [...question.buttons, "Revert to Image"] } : question);
                    if (choice !== undefined && choice === (question.proceed ?? question.buttons[0])) {
                        current = { ...current, overwrite: { sha256: body.current?.sha256 ?? null }, generation };
                        continue;
                    }
                    if (choice === "Revert to Image") return revert(on, id, generation);
                    if (current.action === "saveVersion") return choice === "Save As..." && await saveVersionAs(on, id, String(current.version));
                    return choice === "Save As..." && await saveAsNew(on, id, generation, current);
                }
                case "losses": {
                    // The format that holds it all, unless that is the one that cannot.
                    const keeps = lossless(device);
                    const offered = keeps === undefined || keeps === body.format?.toLowerCase() ? undefined : keeps;
                    const choice = await ask(lossyQuestion(file, name, body.format ?? "The format", body.losses ?? [], offered));
                    if (choice === "Save Anyway") {
                        current = { ...current, acceptLosses: true, generation };
                        continue;
                    }
                    if (current.action === "saveVersion") {
                        return offered !== undefined && choice === `Save as ${offered.toUpperCase()}...` && await saveVersionAs(on, id, String(current.version), offered);
                    }
                    return offered !== undefined && choice === `Save as ${offered.toUpperCase()}...` && await saveAsNew(on, id, generation, current, offered);
                }
                case "readOnly": {
                    const choice = await ask(readOnlyQuestion(target ? path.basename(target) : undefined, name, device?.media?.format, body.reason, writable));
                    // The host makes the file writable as it saves, for this mount and only over the revision the
                    // save may replace, so an answer left open while the disk or file changed alters nothing.
                    if (choice === "Make Writable and Save") {
                        current = { ...current, makeWritable: true, generation };
                        continue;
                    }
                    if (current.action === "saveVersion") return choice === "Save As..." && await saveVersionAs(on, id, String(current.version));
                    return choice === "Save As..." && await saveAsNew(on, id, generation, current);
                }
                // A disk let go of, or replaced by Undo or Insert Again while changed, can be put back.
                case "discarded":
                case "undone":
                case "inserted": {
                    if (device?.kind === "cartridge") {
                        if (body.resetRequired) vscode.window.setStatusBarMessage(`$(debug-restart) Reset to start the cartridge in ${name}`, 5000);
                        return true;
                    }
                    const next = body.undo && device?.undo?.id === body.undo ? keptLabel(device.undo) : undefined;
                    const message = body.outcome === "undone"
                        ? undoMessage(keptLabel(undo) ?? ejectedLabel ?? (body.label ? path.basename(body.label) : undefined) ?? initial ?? "the disk",
                            undo?.why === "discardedEjected" ? `the ejected disks in ${name}` : name, next)
                        : body.outcome === "inserted" ? insertedMessage(ejectedLabel ?? initial ?? "the ejected disk", name, next, typeof current.action === "string" ? current.action : undefined)
                        : discardedMessage(name, outgoing ?? (ejectedId === undefined ? "its image" : "the disk"), ejectedId !== undefined);
                    if (message === undefined) return true;
                    if (body.undo) offerUndo(on, id, body.undo, message);
                    else vscode.window.setStatusBarMessage(`$(${body.outcome === "discarded" ? "discard" : "check"}) ${message}`, 5000);
                    return true;
                }
                case "ejected":
                    if (body.resetRequired) vscode.window.setStatusBarMessage(`$(debug-restart) Reset to start the cartridge in ${name}`, 5000);
                    return true;
                // A restore keeps the disk it replaced in the history, and for Undo.
                case "restored":
                    drives.refresh();
                    if (body.undo) offerUndo(on, id, body.undo, `Restored the ${medium} in ${name} to an earlier version.`);
                    else vscode.window.setStatusBarMessage(`$(history) Restored the ${medium} in ${name} to an earlier version`, 5000);
                    return true;
                case "pinned":
                case "deleted":
                case "history":
                case "cleared":
                    drives.refresh();
                    return true;
                default:
                    return true;
            }
        }
    };
    // What would take a changed disk or tape out, as its question says it.
    const leaving = (args: Record<string, unknown>, name: string, medium: "disk" | "tape" | "cartridge"): string =>
        args.action === "insert" ? `inserting another ${medium} in ${name}`
            : args.action === "createBlank" ? `creating a blank image for ${name}`
            : args.action === "record" ? `recording a new tape in ${name}`
            : args.action === "undo" ? `putting back the ${medium} ${name} had`
            : args.action === "insertAgain" ? `putting the ejected disk back in ${name}`
            : args.action === "restoreVersion" ? `restoring an earlier version in ${name}`
            : args.action === "removeCard" ? `removing the card ${name} is on`
            : `ejecting it from ${name}`;
    // What a drive's disk changed against its image, which the host works out on request; undefined when it cannot.
    const differencesOf = async (on: Target, id: string): Promise<Differences | undefined> => {
        try {
            const body = await on.request("device", { id, action: "differences" });
            return body.differences ?? undefined;
        } catch {
            return undefined;
        }
    };
    const changesOf = async (device: Device): Promise<string | undefined> => {
        const on = targetNow();
        return on === undefined ? undefined : changeWords(await differencesOf(on, device.id));
    };
    // A notification with Undo, which puts back the disk it is about, by the id the host kept it under: a later revert
    // or discard keeps another, and the host refuses this one rather than put back a different disk.
    const offerUndo = (on: Target, id: string, medium: string, message: string): void => {
        void vscode.window.showInformationMessage(message, "Undo").then(async choice => {
            if (choice !== "Undo" || !on.still()) return;
            await sendTo(on, "device", { id, action: "undo", medium });
        });
    };
    // Revert to Image reads the image as it is now in place of the disk, without asking: Undo puts the disk back.
    const revert = async (on: Target, id: string, generation?: number): Promise<boolean> => {
        const device = on.devices().find(candidate => candidate.id === id);
        const file = path.basename(device?.media?.source?.path ?? device?.media?.label ?? "its image");
        const differences = device?.media?.changed ? await differencesOf(on, id) : undefined;
        // Off, nothing puts the changes back, so they are let go only when the person says so.
        const medium = device === undefined ? "disk" : mediumOf(device);
        if (!on.undoes && device?.media?.changed && await ask(letGoQuestion(device.name, "revert", file, medium === "cartridge" ? "disk" : medium)) !== "Revert") return false;
        try {
            if (!on.still()) return false;
            const body = await on.request("device", { id, action: "revert", generation });
            // Another session that became active meanwhile keeps its own rows.
            if (!on.still()) return true;
            on.show(body);
            const name = device?.name ?? id;
            if (body.undo) offerUndo(on, id, body.undo, revertedMessage(name, file, differences));
            else vscode.window.setStatusBarMessage(`$(discard) Reverted ${name} to ${file}`, 5000);
            return true;
        } catch (error) {
            void vscode.window.showErrorMessage(`Retrocore: ${error instanceof Error ? error.message : String(error)}`);
            return false;
        }
    };
    const act = async (node: Node | undefined, action: string, args: Record<string, unknown> = {}): Promise<void> => {
        if (node === undefined || !("device" in node)) return;
        const device = node.device;
        const generation = device.kind === "cartridge" ? mountGeneration(device) : undefined;
        await send("device", { id: device.id, action, ...(generation === undefined ? {} : { generation }), ...args });
    };
    const cartridgeHash = async (file: string): Promise<string | undefined> => {
        try {
            return createHash("sha256").update(await readFile(file)).digest("hex");
        } catch (error) {
            void vscode.window.showErrorMessage(`Retrocore: ${error instanceof Error ? error.message : String(error)}`);
            return undefined;
        }
    };
    // Record offers the formats the deck saves its tapes as, or, on a deck that writes the recording itself, the ones
    // it takes. An Atari's .xex goes in but is not written.
    const recordFilters = (device: Device): Record<string, string[]> =>
        ({ [`${device.name} images`]: device.recordFormats?.length ? device.recordFormats : device.saveFormats?.length ? device.saveFormats : device.formats });

    // Insert offers the libraries' images the drive takes and a catalog machine runs, found by title, tag or folder,
    // beside the open dialog. The pick shows at once, with Open File... in it, while the libraries are read; the open
    // dialog opens instead when no library has an image, or there is no language server to ask.
    const insert = async (node?: Node, given?: string): Promise<boolean> => {
        if (node === undefined || !("device" in node)) return false;
        const on = targetNow();
        if (on === undefined) return false;
        const device = node.device;
        // The drive's row belongs to the machine the views show now, which the insert goes to.
        const session = vscode.debug.activeDebugSession;
        const owner = session?.type === "retrocore" ? session : off.target;
        if (owner === undefined || !("owner" in node) || node.owner !== owner) {
            void vscode.window.showWarningMessage(`Retrocore: ${device.name} changed. Try Insert again.`);
            return false;
        }

        const generation = mountGeneration(device);
        const configuration = tree.session === undefined ? tree.off : sessionConfiguration(tree.session);
        const formats = insertFormats(device, configuration?.machine);
        const machine = configuration === undefined ? undefined : catalogMachine(configuration)?.id;
        const title = device.media ? `Replace media in ${device.name}` : `Insert in ${device.name}`;
        const picked = given === undefined ? await pickFromLibraries(title, libraryPicksFor(formats, machine)) : undefined;
        if (picked === undefined && given === undefined) return false;
        const file = given ?? picked?.file ?? (await vscode.window.showOpenDialog({
            title, canSelectMany: false, filters: { [`${device.name} images`]: [...formats, ...packedExtensions] }
        }))?.[0]?.fsPath;
        if (file === undefined) return false;
        // The machine the pick began on gets it, or nothing does once that machine is no longer shown; the host
        // refuses a cartridge whose mount changed since the pick began, by its generation.
        if (!on.still()) {
            void vscode.window.showWarningMessage(`Retrocore: The machine changed while you chose an image, so nothing was inserted in ${device.name}.`);
            return false;
        }

        if (device.kind === "cartridge") {
            const sha256 = await cartridgeHash(file);
            return sha256 !== undefined && await sendTo(on, "device", { id: device.id, action: "insert", path: file, generation, sha256 });
        }
        if (!await sendTo(on, "device", { id: device.id, action: "insert", path: file })) return false;
        void saidCopy(on, device.id, file);
        return true;
    };
    // Says when the drive took the machine's own copy of an archive's image in place of it, and offers the original.
    const saidCopy = async (on: Target, id: string, file: string): Promise<void> => {
        const device = on.devices().find(candidate => candidate.id === id);
        const copy = device?.media?.source?.path;
        if (device === undefined || copy === undefined || samePath(copy, file) || on.machineFile === undefined) return;

        // A file on another Windows drive has no relative path to it, and stays absolute.
        const inFolder = path.relative(path.dirname(on.machineFile), copy);
        if (inFolder.startsWith("..") || path.isAbsolute(inFolder)) return;
        const generation = mountGeneration(device);
        const choice = await vscode.window.showInformationMessage(
            plain(`Retrocore: ${device.name} has this machine's own copy of ${path.basename(file)}, with what you saved on it.`), "Use Original");
        if (choice !== undefined && on.still()) {
            await sendTo(on, "device", { id, action: "insert", path: file, original: true, mountGeneration: generation });
        }
    };
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.device.insert", (node?: Node) => insert(node)));
    // An image from the Libraries view, in the drive of the machine shown that takes it; of several, the one chosen.
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.device.insertImage", async (file: string): Promise<boolean> => {
        const on = targetNow();
        const session = vscode.debug.activeDebugSession;
        const owner = session?.type === "retrocore" ? session : off.target;
        if (on === undefined || owner === undefined) {
            void vscode.window.showInformationMessage("Retrocore: Start or select a machine first, then insert the image.");
            return false;
        }
        const machine = (tree.session === undefined ? tree.off : sessionConfiguration(tree.session))?.machine;
        const extension = path.extname(file.replace(/\.gz$/i, "")).slice(1).toLowerCase();
        const drives = on.devices().filter(device => device.launchOnly !== true && device.operations.includes("insert")
            && insertFormats(device, machine).some(format => format.toLowerCase() === extension));
        if (drives.length === 0) {
            void vscode.window.showInformationMessage(plain(`Retrocore: No drive of this machine takes ${path.basename(file)}.`));
            return false;
        }
        const device = drives.length === 1 ? drives[0] : (await vscode.window.showQuickPick(
            drives.map(drive => ({ label: drive.name, description: drive.media?.label, drive })),
            { title: `Insert ${path.basename(file)}`, placeHolder: "Select a drive" }))?.drive;
        if (device === undefined || !on.still()) return false;
        return await insert({ device, owner }, file);
    }));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.device.replace", (node?: Node) => insert(node)));
    // A blank medium of a kind the drive makes (its blanks), written to a new image and inserted.
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.device.newBlank", async (node?: Node) => {
        if (node === undefined || !("device" in node) || !node.device.blanks?.length) return;
        const on = targetNow(true);
        if (on === undefined || node.device.mountGeneration === undefined) return;
        let mount = node.device;
        const name = mount.name;
        const still = (): boolean => {
            const current = on.devices().find(device => device.id === mount.id);
            if (on.still()
                && current !== undefined
                && current.mountGeneration === mount.mountGeneration
                && current.media?.generation === mount.media?.generation
                && current.media?.medium === mount.media?.medium)
            {
                return true;
            }

            void vscode.window.showWarningMessage(`Retrocore: Machine or ${name} state changed; canceled creating blank image.`);
            return false;
        };

        const session = vscode.debug.activeDebugSession;
        const owner = session?.type === "retrocore" ? session : off.target;
        if (owner === undefined || !("owner" in node) || node.owner !== owner) {
            void vscode.window.showWarningMessage(`Retrocore: ${name} changed. Try New Blank Image again.`);
            return;
        }

        const blanks = node.device.blanks.filter(blank => on.undoes || blank.creation !== "record");
        if (blanks.length === 0) return;
        const kind = blanks.length === 1 ? blanks[0] : (await vscode.window.showQuickPick(
            blanks.map(blank => ({
                label: blank.label,
                description: blank.fileSystem ?? undefined,
                detail: blank.description || undefined,
                blank
            })),
            { title: `New Blank ${name} Image`, placeHolder: "Select image type" }))?.blank;
        if (kind === undefined) return;

        let size: number | undefined;
        if (kind.size !== null) {
            const range = kind.size;
            const entered = await vscode.window.showInputBox({
                title: `${name} Size`,
                prompt: `Size in ${range.unit} (${range.minimum}–${range.maximum})`,
                value: String(range.default),
                validateInput: value => /^[0-9]+$/.test(value) && Number(value) >= range.minimum && Number(value) <= range.maximum
                    ? undefined
                    : `Enter a whole number from ${range.minimum} to ${range.maximum}.`
            });
            if (entered === undefined) return;
            size = Number(entered);
        }

        const suggested = size === undefined || kind.size === null ? kind.id : `${size}${kind.size.unit}`;
        const medium = mediumOf(mount);
        if (medium === "cartridge") return;
        const folder = await blankFolder(on, medium);
        const file = await inMediaFolder(folder,
            async () => await vscode.window.showSaveDialog({
                title: `New Blank ${name} Image`,
                defaultUri: folder === undefined ? undefined : vscode.Uri.file(path.join(folder, `${name} ${suggested}.${kind.formats[0]}`)),
                filters: { [`${name} images`]: kind.formats }
            }),
            answer => answer?.fsPath);
        if (file === undefined) return;
        try {
            await stat(file.fsPath);
            void vscode.window.showErrorMessage(`Retrocore: ${path.basename(file.fsPath)} already exists; choose a new file name.`);
            return;
        } catch (error) {
            if (!(error instanceof Error && "code" in error && error.code === "ENOENT")) throw error;
        }
        // Checked once, as the image is about to be made: the machine and the mount the dialogs began with.
        if (!still()) return;

        // Off, a save removes the recovery snapshot or changes the image path. Continue only with the token
        // returned by that very save, not with whatever disk a later read of the drive happens to find.
        const target: Target = on.undoes ? on : {
            ...on,
            request: async (request, args) => {
                const body = await on.request(request, args.action === "createBlank"
                    ? { ...args, generation: mount.media?.generation, mountGeneration: mount.mountGeneration }
                    : args);
                if (args.action === "save" && body.outcome === "saved") {
                    const saved = body.devices.find(device => device.id === mount.id);
                    if (saved?.mountGeneration === undefined) throw new Error(`The saved ${name}'s mount is missing; no blank image was created.`);
                    mount = saved;
                }
                return body;
            }
        };
        await sendTo(target, "device", {
            id: mount.id,
            action: "createBlank",
            path: file.fsPath,
            blank: kind.id,
            size,
            generation: mount.media?.generation,
            mountGeneration: mount.mountGeneration
        });
    }));
    // A drive that serves a folder on the host as its disk, such as the Model 100's Portable Disk Drive.
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.device.insertFolder", async (node?: Node) => {
        if (node === undefined || !("device" in node)) return;
        const folder = (await vscode.window.showOpenDialog({
            title: `Insert Folder — ${node.device.name}`, canSelectMany: false, canSelectFiles: false, canSelectFolders: true
        }))?.[0];
        if (folder) await act(node, "insert", { path: folder.fsPath });
    }));
    // A Datasette's keys, pressed on the tape in it. RECORD with none in it puts in a blank tape, which is saved later
    // with Save As, as a changed disk is.
    for (const key of ["play", "stop", "rewind"]) {
        context.subscriptions.push(vscode.commands.registerCommand(`retrocore.device.${key}`, (node?: Node) => act(node, key)));
    }
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.device.recordKey", (node?: Node) => act(node, "record")));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.device.record", async (node?: Node) => {
        if (node === undefined || !("device" in node)) return;
        const generation = node.device.mountGeneration ?? node.device.media?.generation;
        const owner = "owner" in node ? node.owner : undefined;
        const on = owner !== undefined && "customRequest" in owner
            ? still(owner) ? onSession(owner) : undefined
            : targetNow();
        if (on === undefined) return;
        const output = isOutput(node.device);
        const title = output ? `Save ${node.device.name} Output` : `Record ${node.device.name} To`;
        const filters = output ? { [`${node.device.name} output`]: node.device.saveFormats ?? [] } : recordFilters(node.device);
        // A recording starts in the machine's Tapes folder.
        const folder = output || mediumOf(node.device) !== "tape" ? undefined : await ownFolder(on.machineFile, "tape");
        const file = await inMediaFolder(folder,
            async () => await vscode.window.showSaveDialog({ title, filters, defaultUri: folder === undefined ? undefined : vscode.Uri.file(folder) }),
            answer => answer?.fsPath);
        if (file) await sendTo(on, "device", recordingRequest(node.device.id, file.fsPath, generation));
    }));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.device.nextPage", (node?: Node) => act(node, "nextPage")));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.device.eject", (node?: Node) => act(node, "eject")));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.device.reset", async (node?: Node): Promise<boolean> => {
        const session = tree.session;
        if (node === undefined || !("device" in node) || session === undefined || node.device.kind !== "cartridge") return false;
        const stale = (): false => {
            void vscode.window.showWarningMessage(`Retrocore: ${node.device.name} changed since Reset to Start was offered, so nothing was reset.`);
            return false;
        };
        const origin = "owner" in node && node.owner !== undefined ? driveSession(node.owner) : "session" in node ? node.session : undefined;
        const generation = mountGeneration(node.device);
        if (origin !== session.id || vscode.debug.activeDebugSession?.id !== session.id || generation === undefined) return stale();
        try {
            const body = await session.customRequest("retro/reset", { id: node.device.id, generation }) as { outcome?: string; stale?: boolean };
            if (body.outcome === "stale" || body.stale === true) return stale();
            return true;
        } catch (error) {
            void vscode.window.showErrorMessage(`Retrocore: ${error instanceof Error ? error.message : String(error)}`);
            return false;
        }
    }));
    // Send File... sends a file into a serial port, as the line's far end would, at the port's rate: a text file with
    // its line endings as CR, or any other as its bytes, as the person picks. Stop Sending forgets what waits.
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.device.sendFile", async (node?: Node) => {
        if (node === undefined || !("device" in node)) return;
        const name = node.device.name;
        const file = (await vscode.window.showOpenDialog({ title: `Send to ${name}`, canSelectMany: false }))?.[0];
        if (file === undefined) return;
        const asText = await sendAsText(file.fsPath);
        if (asText !== undefined) await act(node, "send", { path: file.fsPath, asText });
    }));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.device.stopSending", (node?: Node) => act(node, "stopSending")));
    // The lock: Lock and Unlock in the menu, and the row's toggle, which shows the lock as it is.
    const lock = (node?: Node): Promise<void> => act(node, "writeProtect", { writeProtected: true });
    const unlock = (node?: Node): Promise<void> => act(node, "writeProtect", { writeProtected: false });
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.device.protect", lock));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.device.unprotect", unlock));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.device.locked", unlock));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.device.unlocked", lock));
    // Save writes the disk's own image at once, and asks only when something is off: a lossy format, an image changed
    // on disk, or a read-only file. The row's button for a changed image says it will ask.
    const save = (node?: Node): Promise<void> => act(node, "save");
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.device.save", save));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.device.saveStale", save));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.device.revert", async (node?: Node) => {
        const on = targetNow();
        if (node !== undefined && "device" in node && on !== undefined) await revert(on, node.device.id, node.device.media?.generation);
    }));
    // A disk the machine ejected: saved, put back in its drive, or let go with Undo.
    const onKept = async (node: Node | undefined, action: string): Promise<void> => {
        const on = targetNow();
        if (node === undefined || !("kept" in node) || on === undefined) return;
        if (action === "discard" && !on.undoes && node.kept.changed
            && await ask(letGoQuestion(node.device.name, "discard", node.kept.label)) !== "Discard") return;
        if (!on.still()) return;
        await sendTo(on, "device", { id: node.device.id, action, ejected: node.kept.id });
    };
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.device.ejectedSave", (node?: Node) => onKept(node, "save")));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.device.ejectedInsert", (node?: Node) => onKept(node, "insertAgain")));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.device.ejectedDiscard", (node?: Node) => onKept(node, "discard")));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.device.ejectedSaveAs", async (node?: Node) => {
        const on = targetNow();
        if (node !== undefined && "kept" in node && on !== undefined) await saveAs(on, node.device, undefined, undefined, node.kept);
    }));
    // Save As asks where, and saves the disk there, in the machine of the session it was asked for; says whether it
    // was saved. The person chose the file as it was then, so the save may replace that revision and no later one.
    // An answer's Save As carries the mount it was about, so a disk that went in since is not the one saved.
    // A format given, as a lossy save's offer of the format that holds it all, names the file with its extension.
    // A disk the machine ejected is saved as itself, named by its id among the drive's ejected disks.
    const saveAs = async (on: Target | undefined, device: Device, generation?: number, format?: string,
        kept?: KeptDisk): Promise<boolean> => {
        if (!device.media && kept === undefined) return false;
        const own = kept?.label ?? device.media?.source?.path ?? device.media?.label ?? "";
        // A machine file's Save As starts in its Disks or Tapes folder.
        const folder = await ownFolder((on ?? targetNow())?.machineFile, mediumOf(device), !!device.media?.source?.archive);
        const file = await inMediaFolder(folder, async () => await vscode.window.showSaveDialog({
            title: kept === undefined ? saveAsTitle(`Save ${device.name} Image As`) : ejectedSaveTitle(device.name, kept),
            defaultUri: vscode.Uri.file(saveTarget(own, format, folder)),
            filters: { [mediumOf(device) === "tape" ? "Tape images" : "Disk images"]: device.saveFormats ?? [] }
        }), answer => answer?.fsPath);
        if (file === undefined || (on !== undefined && !on.still())) return false;
        const chosen = await readFile(file.fsPath).then(bytes => createHash("sha256").update(bytes).digest("hex"), () => undefined);
        const args: Record<string, unknown> = kept !== undefined
            ? { id: device.id, action: "save", path: file.fsPath, ejected: kept.id }
            : { id: device.id, action: "save", path: file.fsPath, generation: generation ?? device.media?.generation };
        const saving = chosen === undefined ? args : { ...args, overwrite: { sha256: chosen } };
        return on === undefined ? send("device", saving) : sendTo(on, "device", saving);
    };
    // An answer's Save As: for the disk the question was about, in its drive or ejected from it.
    const saveAsNew = async (on: Target, id: string, generation: number | undefined, args: Record<string, unknown>,
        format?: string): Promise<boolean> => {
        const device = on.still() ? on.devices().find(candidate => candidate.id === id) : undefined;
        const kept = typeof args.ejected === "string" ? device?.ejected?.find(candidate => candidate.id === args.ejected) : undefined;
        // An ejected disk no longer kept, put back or let go meanwhile, is not saved as the disk in the drive instead.
        if (typeof args.ejected === "string" && kept === undefined) {
            void vscode.window.showWarningMessage("Retrocore: that ejected disk was put back or let go, so it was not saved.");
            return false;
        }
        return device !== undefined && await saveAs(on, device, generation, format, kept);
    };
    // A drive's disk's versions, from the machine the views show.
    const historyOf = async (device: Device): Promise<HistoryList | undefined> => {
        const on = targetNow();
        if (on === undefined) return undefined;
        try {
            return await on.history({ id: device.id }) as unknown as HistoryList;
        } catch (error) {
            void vscode.window.showErrorMessage(`Retrocore: ${error instanceof Error ? error.message : String(error)}`);
            return undefined;
        }
    };
    // The whole history's own requests, with no drive: its size, and clearing all of it.
    const historyAll = async (args: Record<string, unknown>): Promise<Record<string, unknown>> => {
        const on = targetNow();
        return on !== undefined
            ? await on.history(args)
            : await languageRequest<Record<string, unknown>>("retrocore/machine/history", { arguments: args });
    };
    // A version written to another image: Save As... from its menu, or from a question about writing it over the image.
    const saveVersionAs = async (on: Target | undefined, id: string, version: string, format?: string, suggested?: string): Promise<boolean> => {
        const device = on?.devices().find(candidate => candidate.id === id) ?? tree.devices.find(candidate => candidate.id === id);
        if (device === undefined) return false;
        const own = suggested ?? device.media?.source?.path ?? device.media?.label ?? "";
        const folder = await ownFolder((on ?? targetNow())?.machineFile, mediumOf(device), !!device.media?.source?.archive);
        const file = await inMediaFolder(folder, async () => await vscode.window.showSaveDialog({
            title: saveAsTitle(`Save this version of the ${mediumOf(device)} in ${device.name} as`),
            defaultUri: vscode.Uri.file(saveTarget(own, format, folder)),
            filters: { [mediumOf(device) === "tape" ? "Tape images" : "Disk images"]: device.saveFormats ?? [] }
        }), answer => answer?.fsPath);
        if (file === undefined || (on !== undefined && !on.still())) return false;
        const chosen = await readFile(file.fsPath).then(bytes => createHash("sha256").update(bytes).digest("hex"), () => undefined);
        const args: Record<string, unknown> = { id, action: "saveVersion", version, path: file.fsPath };
        const saving = chosen === undefined ? args : { ...args, overwrite: { sha256: chosen } };
        return on === undefined ? send("device", saving) : sendTo(on, "device", saving);
    };
    // A version's own action, through media's answers.
    const onVersion = async (node: Node | undefined, args: Record<string, unknown>): Promise<void> => {
        if (node === undefined || !("version" in node)) return;
        await send("device", { id: node.device.id, version: node.version.id, ...args });
    };
    // Compare opens a read-only document listing what differs, by track, block or byte.
    const compare = async (node: Node | undefined, other: "disk" | "previous"): Promise<void> => {
        const on = targetNow();
        if (node === undefined || !("version" in node) || on === undefined) return;
        try {
            const body = await on.history({ id: node.device.id, compare: { version: node.version.id, with: other } });
            const document = await vscode.workspace.openTextDocument({ content: String(body.text ?? ""), language: "plaintext" });
            await vscode.window.showTextDocument(document, { preview: true });
        } catch (error) {
            void vscode.window.showErrorMessage(`Retrocore: ${error instanceof Error ? error.message : String(error)}`);
        }
    };
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.version.restore", (node?: Node) => onVersion(node, { action: "restoreVersion" })));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.version.restoreImage", async (node?: Node) => {
        if (node === undefined || !("version" in node)) return;
        const file = path.basename(node.device.media?.source?.path ?? node.device.media?.label ?? "its image");
        const write = "Restore to Image";
        const choice = await vscode.window.showWarningMessage(`Overwrite ${file} with version ${versionLabel(node.version)}?`,
            { modal: true, detail: "A backup of the current image is kept. Mounted media in the drive is unchanged." }, write);
        if (choice === write) await onVersion(node, { action: "saveVersion" });
    }));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.version.saveAs", async (node?: Node) => {
        if (node !== undefined && "version" in node) await saveVersionAs(targetNow(), node.device.id, node.version.id);
    }));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.version.compareDisk", (node?: Node) => compare(node, "disk")));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.version.comparePrevious", (node?: Node) => compare(node, "previous")));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.version.pin", (node?: Node) => onVersion(node, { action: "pinVersion", pinned: true })));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.version.unpin", (node?: Node) => onVersion(node, { action: "pinVersion", pinned: false })));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.version.label", async (node?: Node) => {
        if (node === undefined || !("version" in node)) return;
        const label = await vscode.window.showInputBox({
            title: "Label Version", value: node.version.label ?? "", prompt: "Version label (leave empty to clear)"
        });
        if (label !== undefined) await onVersion(node, { action: "pinVersion", label: label.trim() });
    }));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.version.delete", async (node?: Node) => {
        if (node === undefined) return;
        const remove = "Delete";
        if ("damaged" in node) {
            const choice = await vscode.window.showWarningMessage(`Delete the damaged ${versionLabel(node.damaged)} version from the history?`, { modal: true }, remove);
            if (choice === remove) await send("device", { id: node.drive.id, version: node.damaged.id, action: "deleteVersion" });
            return;
        }
        if (!("version" in node)) return;
        const choice = await vscode.window.showWarningMessage(`Delete the ${versionLabel(node.version)} version from the history?`, { modal: true }, remove);
        if (choice === remove) await onVersion(node, { action: "deleteVersion" });
    }));
    // A disk's own history: off (asking whether to keep or clear what it has), on, or following the setting.
    const diskHistory = async (device: Device, enabled: boolean | null): Promise<void> => {
        let clear = false;
        if (enabled === false) {
            const keep = "Keep Versions";
            const drop = "Clear Versions";
            const choice = await vscode.window.showWarningMessage(`Turn off the history of ${path.basename(device.media?.label ?? device.name)}?`,
                { modal: true, detail: "Its versions already there can be kept or cleared. The recovery journal still keeps the disk." }, keep, drop);
            if (choice === undefined) return;
            clear = choice === drop;
        }
        await send("device", { id: device.id, action: "history", enabled, clear });
    };
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.device.historyOff", async (node?: Node) => {
        if (node !== undefined && "history" in node) await diskHistory(node.history, false);
    }));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.device.historyOn", async (node?: Node) => {
        if (node !== undefined && "history" in node) await diskHistory(node.history, true);
    }));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.device.historySettings", async (node?: Node) => {
        if (node === undefined || !("history" in node)) return;
        const device = node.history;
        const list = drives.listed(device) ?? await historyOf(device);
        if (list === undefined) return;
        const disk = path.basename(device.media?.label ?? device.name);
        const choice = await vscode.window.showQuickPick(historyChoices(list, historySettings.settings.enabled), { title: `History of ${disk}` });
        switch (choice?.action) {
            case "off": await diskHistory(device, false); break;
            case "on": await diskHistory(device, true); break;
            case "follow": await diskHistory(device, null); break;
            case "clear": {
                const remove = "Clear";
                const answer = await vscode.window.showWarningMessage(`Clear all ${list.versions.length} versions of ${disk} from the history?`, { modal: true }, remove);
                if (answer === remove) await send("device", { id: device.id, action: "clearHistory" });
                break;
            }
            case "settings": await vscode.commands.executeCommand("retrocore.media.history.settings"); break;
        }
    }));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.device.history", async (node?: Node) => {
        if (node === undefined || !("device" in node)) return;
        await drivesView.reveal({ history: node.device }, { expand: true, focus: true }).then(undefined, () => undefined);
    }));
    // A launch that built its disk afresh while the last run's had changes, which the history keeps as rebuilt: Save
    // Disk As... writes that version to an image, beside the source it was built from; Show reveals its drive's History.
    context.subscriptions.push(vscode.debug.onDidReceiveDebugSessionCustomEvent(event => {
        if (event.event !== "retro/rebuilt" || event.session.type !== "retrocore") return;
        const rebuilt = event.body as RebuiltDisk;
        const session = event.session;
        void vscode.window.showInformationMessage(rebuiltMessage(rebuilt), ...rebuiltButtons).then(async choice => {
            if (choice === undefined || !still(session)) return;
            const on = onSession(session);
            const device = on.devices().find(candidate => candidate.id === rebuilt.id);
            if (device === undefined) return;
            if (choice === "Save Disk As...") await saveVersionAs(on, rebuilt.id, rebuilt.version, undefined, rebuiltSavePath(rebuilt, device.saveFormats));
            else await vscode.commands.executeCommand("retrocore.device.history", { device });
        });
    }));
    // Changed settings reach the running machine at once, by a history request, as it reads settings.json again with
    // each one.
    const historyChanged = (): void => {
        const session = vscode.debug.activeDebugSession;
        if (session?.type === "retrocore") void Promise.resolve(session.customRequest("retro/mediaHistory", {})).catch(() => undefined);
        void refresh(session);
    };
    context.subscriptions.push(historySettings.onDidChange(historyChanged));
    const writeHistory = async (change: Partial<HistorySettings>): Promise<boolean> => {
        try {
            await historySettings.update(change);
            return true;
        } catch (error) {
            void vscode.window.showErrorMessage(`Retrocore: ${error instanceof Error ? error.message : String(error)}`);
            return false;
        }
    };
    // The media history for all media: the clock in the Drives view's title; turning it off asks once whether to keep
    // or clear the versions already there.
    const mediaHistory = async (enabled: boolean): Promise<void> => {
        if (!enabled) {
            const keep = "Keep Versions";
            const drop = "Clear Versions";
            const choice = await vscode.window.showWarningMessage("Turn off media history?",
                { modal: true, detail: "Choose whether to keep or clear existing saved versions. Crash recovery and save backups remain active." },
                keep, drop);
            if (choice === undefined) return;
            if (!await writeHistory({ enabled: false })) return;
            if (choice === drop) await historyAll({ clearAll: true });
            return;
        }
        await writeHistory({ enabled: true });
    };
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.media.history.toggle", () => mediaHistory(false)));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.media.history.toggleOn", () => mediaHistory(true)));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.media.history.turnOff", () => mediaHistory(false)));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.media.history.turnOn", () => mediaHistory(true)));
    // The history's size, in settings.json with whether it is on.
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.media.history.settings", async () => {
        const answer = await vscode.window.showInputBox({
            title: "Media History Size",
            prompt: "Target size in MB (pinned, latest, and baseline versions can exceed it)",
            value: String(historySettings.settings.size),
            validateInput: text => /^\d+$/.test(text.trim()) && Number(text) >= minimumHistorySize && Number(text) <= 2147483647
                ? undefined : `Enter an integer of at least ${minimumHistorySize} MB.`
        });
        if (answer !== undefined) await writeHistory({ size: Number(answer.trim()) });
    }));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.media.history.clear", async () => {
        let size = "";
        try {
            const body = await historyAll({});
            const total = totalWords(body.total as HistoryList["total"]);
            if (total !== undefined) size = ` (${total})`;
        } catch {
            // Its size is only said when known.
        }
        const remove = "Clear";
        const choice = await vscode.window.showWarningMessage(`Clear version history for all disks and tapes${size}?`, { modal: true }, remove);
        if (choice !== remove) return;
        try {
            await historyAll({ clearAll: true });
            drives.refresh();
        } catch (error) {
            void vscode.window.showErrorMessage(`Retrocore: ${error instanceof Error ? error.message : String(error)}`);
        }
    }));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.device.saveAs", async (node?: Node) => {
        if (node !== undefined && "device" in node) await saveAs(targetNow(), node.device);
    }));
    // Cards go in and come out while the machine runs, as nothing on the bus minds here, and while it is off.
    const change = async (node: Node | undefined, args: Record<string, unknown>): Promise<void> => {
        if (node !== undefined && "hardware" in node) await send("hardware", { id: node.hardware.id, ...args });
    };
    // A switch on a card, such as the SoftCard's address translation, is a checkbox: ticking it sets it at once.
    context.subscriptions.push(machineView.onDidChangeCheckboxState(async event => {
        for (const [node, state] of event.items) {
            if (!("switch" in node)) continue;
            await change({ hardware: node.row, devices: [] }, {
                action: "setSetting", setting: node.switch.id, value: state === vscode.TreeItemCheckboxState.Checked
            });
        }
    }));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.hardware.addCard", async (node?: Node) => {
        if (node === undefined || !("hardware" in node)) return;
        const machine = (tree.session === undefined ? tree.off : sessionConfiguration(tree.session))?.machine as string | undefined;
        const title = `Add Card — ${node.hardware.name}`;
        const card = await vscode.window.showQuickPick(firstCards(cardsFor(node.hardware.id, machine)),
            { title, placeHolder: "Select a card" });
        if (card === undefined) return;
        if ("args" in card) {
            await change(node, card.args);
            return;
        }
        // The printers, under the card that comes with each.
        const printers = printersByCard(card.printers).flatMap(({ on, cards }) => [
            { label: `On a ${on}`, kind: vscode.QuickPickItemKind.Separator, args: undefined },
            ...cards.map(({ printer, label, detail, args }) => ({ label: printer?.name ?? label, detail, args }))
        ]);
        const picked = await vscode.window.showQuickPick(printers, { title, placeHolder: "Select a printer; its card comes with it" });
        if (picked?.args !== undefined) await change(node, picked.args);
    }));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.hardware.removeCard", async (node?: Node) => {
        if (node === undefined || !("hardware" in node)) return;
        // Taking out a card with disks in it ejects them, so it asks first.
        if (node.devices.some(device => device.media !== null)) {
            const remove = "Remove Card";
            const answer = await vscode.window.showWarningMessage(
                `Remove ${node.hardware.value} from ${node.hardware.name}? Mounted media will be ejected.`, { modal: true }, remove);
            if (answer !== remove) return;
        }
        await change(node, { action: "removeCard" });
    }));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.device.refresh", () => refresh(vscode.debug.activeDebugSession)));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.machine.boot", () => off.boot()));
    // Switch Machine… picks the off machine, or takes it given, as the tests do.
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.machine.switch", async (given?: unknown) => {
        // The machine row's button passes its row; only the tests give a machine.
        const target = typeof given === "object" && given !== null && "configuration" in given && "source" in given ? given as OffTarget : undefined;
        let picked: { target: OffTarget } | undefined = target === undefined ? undefined : { target };
        if (picked === undefined) {
            // The machine files are offered when they can be listed; the catalog always is.
            const list = await listMachines().catch(() => undefined);
            const every = list === undefined ? [] : [...list.dataFolders.flatMap(data => data.machines), ...list.files, ...list.recent];
            picked = await off.pick(every.filter(entry => entry.starred === true && entry.problem === undefined),
                (list?.opened ?? []).filter(entry => entry.starred !== true && entry.problem === undefined).slice(0, 5));
        }
        if (picked === undefined) return;
        stale = false;
        // A machine file picked is opened as the Machines view opens it, which puts it first in Recent. An entry of
        // launch.json stays itself, though it can name one.
        const source = target === undefined ? picked.target.source : undefined;
        if (source?.kind === "file" && await vscode.commands.executeCommand("retrocore.machines.load", source.path) === true) return;
        await off.select(picked.target);
    }));
    // A value for one of the machine's settings, from a quick pick.
    const pickSetting = async (choice: MachineChoice, configuration: Record<string, unknown>, title: string, placeHolder: string):
        Promise<string | number | boolean | undefined> => {
        const current = settingValue(choice, configuration);
        const standard = defaultValue(choice, configuration);
        return (await vscode.window.showQuickPick(
            choice.values.map(candidate => ({
                label: candidate.label,
                detail: candidate.detail,
                description: candidate.value === standard ? "default" : undefined,
                picked: candidate.value === current,
                value: candidate.value
            })),
            { title, placeHolder }))?.value;
    };
    // The ROM of a running Model I or Model III: the machine starts again with the other, once its user agrees, as
    // what is only in its memory is lost. The session stops, the ROM is set as it would be while off, keeping its
    // tape (and disks, where the new ROM has drives), and it starts again as it was started.
    const changeRunningRom = async (session: vscode.DebugSession, choice: MachineChoice, value: string | number | boolean, confirmed: boolean): Promise<void> => {
        const configuration = sessionConfiguration(session);
        // The machine its start noted, which becomes the off one once it stops; with another started since, the
        // setting would go to that one, so nothing is stopped. What the new ROM cannot run is refused first too.
        const matches = (): boolean => off.name === configuration.name && off.recoveryId === configuration.recoveryId;
        if (!matches()) throw new Error(`${session.name} is not the machine started last, so its ROM can be changed only once it stops.`);
        const refused = off.refusal(choice.option, value);
        if (refused !== undefined) throw new Error(refused);

        const label = choice.values.find(candidate => candidate.value === value)?.label ?? String(value);
        const level1 = isLevel1(withSetting(configuration, choice, value));
        const restart = `Restart with ${label}`;
        const detail = `Unsaved memory will be lost. Mounted tapes${level1 ? " are kept; disks are ejected because Level I has no disk support" : " and disks are kept"}. Future starts will also use this ROM.`;
        // Its end is watched from before the question, so a session that ends while it is asked is seen to.
        let listener: vscode.Disposable | undefined;
        let over = false;
        const ended = new Promise<void>(resolve => {
            listener = vscode.debug.onDidTerminateDebugSession(stopped => {
                if (stopped.id !== session.id) return;
                over = true;
                resolve();
            });
        });
        try {
            if (!confirmed && await vscode.window.showWarningMessage(`Restart ${session.name} with ${label}?`, { modal: true, detail }, restart) !== restart) return;
            if (!over) await vscode.debug.stopDebugging(session);
            await ended;
        } finally {
            listener?.dispose();
        }
        if (!matches()) throw new Error(`${session.name} stopped, but another machine is active now; ROM was not changed.`);
        await off.setSetting(choice.option, value);
        if (!await off.boot()) throw new Error(`Updated ROM for ${session.name}, but could not restart the session.`);
    };
    // A setting's row: pick its value while the machine is off, or take it given, as the tests do. While it runs, only
    // the ROM changes, by starting it again; confirmed skips asking, for the tests.
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.machine.setting",
        async (option: string, given?: string | number | boolean, confirmed = false) => {
            try {
                const session = tree.session;
                if (session !== undefined && option === "rom") {
                    const configuration = sessionConfiguration(session);
                    const choice = catalogMachine(configuration)?.choices.find(candidate => candidate.option === option);
                    if (choice === undefined) return;
                    const value = given ?? await pickSetting(choice, configuration, `${session.name}: ${choice.label}`,
                        "Select a ROM (restarts the machine)");
                    if (value === undefined || value === settingValue(choice, configuration)) return;
                    await changeRunningRom(session, choice, value, confirmed);
                    return;
                }
                // The note is not awaited: it settles only when dismissed.
                if (session !== undefined || tree.off === undefined) {
                    void vscode.window.showInformationMessage("Retrocore: Stop the machine before changing hardware settings.");
                    return;
                }
                const choice = off.machine?.choices.find(candidate => candidate.option === option);
                if (choice === undefined) return;
                const value = given ?? await pickSetting(choice, tree.off, `${off.name ?? "Machine"}: ${choice.label}`,
                    "Select a value");
                if (value === undefined || value === settingValue(choice, tree.off)) return;
                await off.setSetting(option, value);
            } catch (error) {
                void vscode.window.showErrorMessage(`Retrocore: ${error instanceof Error ? error.message : String(error)}`);
            }
        }));
    // The ROM row's button, and its setting's: the setting's quick pick, off or running.
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.machine.changeRom",
        () => vscode.commands.executeCommand("retrocore.machine.setting", "rom")));
    // A change without a view's row, for the tests: as retro/hardware or retro/device takes it.
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.machine.change",
        (request: "hardware" | "device", args: Record<string, unknown>) => send(request, args)));
    // The off machine's configuration name, for the tests; undefined while a session runs or before it is described.
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.machine.off", () => tree.off?.name));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.device.list", () => tree.devices));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.device.hardware", () => tree.hardware));
    // The drive rows as the Drives view draws them, for the tests: each drive's name, summary, menu words, icon file or Codicon,
    // the mark at its end and its tooltip.
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.device.driveRows", () => Promise.all(
        (drives.getChildren() as Node[]).flatMap(node => "controller" in node ? drives.getChildren(node) as Node[] : [node])
            .filter(node => "device" in node)
            .map(async node => {
                // As hovering would, a tooltip left for hover is worked out.
                const item = await drives.resolveTreeItem(drives.getTreeItem(node), node);
                const icon = item.iconPath as { light: vscode.Uri } | vscode.ThemeIcon | undefined;
                return {
                    id: item.id, label: item.label, description: item.description, contextValue: item.contextValue,
                    icon: icon instanceof vscode.ThemeIcon ? icon.id : icon?.light.fsPath, mark: item.resourceUri?.query ?? "",
                    tooltip: item.tooltip instanceof vscode.MarkdownString ? item.tooltip.value : item.tooltip,
                    session: "session" in node ? node.session : undefined
                };
            }))));
    // A drive's History rows as the view draws them, listed afresh, with the history's id, for the tests.
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.device.historyRows", async (id: string) => {
        const device = tree.devices.find(candidate => candidate.id === id);
        if (device === undefined) return undefined;
        const rows = await drives.getChildren({ history: device });
        return {
            history: device.media?.history?.id,
            rows: rows.map(node => {
                const item = drives.getTreeItem(node);
                return { id: item.id, label: item.label, description: item.description, contextValue: item.contextValue, tooltip: item.tooltip };
            })
        };
    }));
    // The Memory rows' labels, descriptions and the references they open, for the tests.
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.machine.memoryRows", () => {
        const provider = new MachineTree(tree, context.extensionUri, files, icons);
        const memory = provider.getChildren().find(node => "memory" in node);
        if (memory === undefined) return [];
        return [memory, ...provider.getChildren(memory)].map(node => {
            const item = provider.getTreeItem(node);
            return { label: item.label, description: item.description, opens: item.command?.arguments?.[0] };
        });
    }));
    context.subscriptions.push(vscode.commands.registerCommand("retrocore.device.basic", () =>
        tree.basic === undefined ? undefined : basicDescription(tree.basic)));
    void refresh(vscode.debug.activeDebugSession);
}
