// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// What the Drives view shows of a disk's history, without VS Code: the History row under a drive, each version's row
// and the words its menus pick actions by, and the gear's list. The media persistence plan's "The History row" and
// "Turning history on and off" draw them.

/** How a drive's disk keeps its history, as retro/devices gives it in its media. */
export interface MediaHistoryState {
    /** Whether the disk keeps a history: its own choice, or the setting. */
    enabled: boolean;
    /** The disk's own choice, or null when it follows the setting. */
    own: boolean | null;
    /** The history's id. */
    id?: string;
}

/** What changed since the version before, by track, block or byte. */
export interface VersionDifferences { unit: "track" | "block" | "byte"; count: number; summary: string; lock?: boolean }

/** A version of a disk, as retro/mediaHistory lists it. */
export interface MediaVersion {
    id: string;
    when: string;
    why: string;
    machine?: string | null;
    drive?: string | null;
    disk?: string | null;
    writeProtected: boolean;
    length: number;
    pinned: boolean;
    label?: string | null;
    image?: { path: string; sha256: string } | null;
    differences?: VersionDifferences | null;
    /** How many of its chunks are gone from the history. */
    missing?: number;
}

/** A version whose manifest cannot be read, as retro/mediaHistory lists it: it can only be deleted. */
export interface DamagedVersion {
    id: string;
    /** The time its id was made for, or null when the id says none. */
    when?: string | null;
    /** Why its manifest cannot be read. */
    reason: string;
}

/** The whole history's size against its target, in bytes. */
export interface HistorySize { bytes: number; target: number; over: number }

/** A drive's disk's history, as retro/mediaHistory lists it. */
export interface HistoryList {
    history?: string;
    enabled: boolean;
    own: boolean | null;
    versions: MediaVersion[];
    unreadable?: string[];
    /** The versions whose manifests cannot be read, newest first, each of which can be deleted. */
    damaged?: DamagedVersion[];
    /** The bytes this disk's history takes. */
    size?: number;
    total?: HistorySize;
}

/** What took a version, as its row says it. */
const reasons: Record<string, string> = {
    inserted: "inserted",
    built: "built",
    saved: "saved",
    checkpoint: "checkpoint",
    stopped: "as the session stopped",
    reverted: "before a revert",
    restored: "before a restore",
    discarded: "before a discard",
    ejected: "ejected by the machine",
    recovered: "kept from the last run",
    rebuilt: "the last run's disk"
};

/** A launch's disk built afresh while the last run's had changes, as retro/rebuilt tells it. */
export interface RebuiltDisk {
    /** The drive's id, such as disk1. */
    id: string;
    /** The drive's name, such as Drive 1. */
    drive: string;
    /** The file the disk was built from: a dos launch's source or program, such as hello.s, an Alto bcpl program's first file, or a project target's image. */
    built: string;
    /** That file's full path, or null when the launch gave none. */
    source?: string | null;
    /** The last run's disk, as the history keeps it now. */
    version: string;
}

/** The notice's buttons: the last run's disk saved as an image, or its drive's History row shown. */
export const rebuiltButtons = ["Save Disk As...", "Show"] as const;

/** The notice of a disk built afresh, as the plan's "A built disk the last run changed" draws it. */
export function rebuiltMessage(rebuilt: RebuiltDisk): string {
    return `${rebuilt.drive} has a fresh build of ${rebuilt.built}. The last run's disk had changes; it is in History.`;
}

/**
 * Where Save Disk As... suggests the last run's disk go: beside the file it was built from, named for it as the last
 * run's, in the first format the drive saves, so the build's own image is never the one suggested.
 */
export function rebuiltSavePath(rebuilt: RebuiltDisk, formats: readonly string[] | undefined): string | undefined {
    if (!rebuilt.source) return undefined;
    const slash = Math.max(rebuilt.source.lastIndexOf("/"), rebuilt.source.lastIndexOf("\\"));
    const name = rebuilt.source.slice(slash + 1);
    const dot = name.lastIndexOf(".");
    return `${rebuilt.source.slice(0, slash + 1)}${dot > 0 ? name.slice(0, dot) : name}-last-run.${formats?.[0] ?? "dsk"}`;
}

/** The History row's summary: how many versions, or why there are none kept now. */
export function historyDescription(state: MediaHistoryState | undefined, count?: number): string {
    if (state === undefined) return "";
    if (!state.enabled) return state.own === false ? "off for this disk" : "off for all media";
    return count === undefined ? "" : count === 1 ? "1 version" : `${count} versions`;
}

/** The History row's menu words: whether its clock turns it off or on. */
export function historyContext(state: MediaHistoryState | undefined): string {
    return state?.enabled === false ? "mediaHistoryOff" : "mediaHistoryOn";
}

/** A version's row label: its time, today's as the clock, an older one with its date. */
export function versionLabel(version: { id: string; when?: string | null }, now: Date = new Date()): string {
    if (!version.when) return version.id;
    const time = new Date(version.when);
    if (Number.isNaN(time.getTime())) return version.when;
    const clock = time.toLocaleTimeString(undefined, { hour: "2-digit", minute: "2-digit", second: "2-digit" });
    return time.toDateString() === now.toDateString() ? clock : `${time.toLocaleDateString()} ${clock}`;
}

/** A version's row summary: what took it, its label, and what changed since the one before. */
export function versionDescription(version: MediaVersion): string {
    const parts = [reasons[version.why] ?? version.why];
    if (version.why === "saved" && version.image) parts[0] = `saved to ${baseName(version.image.path)}`;
    if (version.label) parts.push(version.label);
    const changed = differencesWords(version.differences);
    if (changed !== undefined) parts.push(changed);
    if ((version.missing ?? 0) > 0) parts.push("parts gone");
    return parts.join(" · ");
}

/** What changed, as a version's row says it, such as 2 blocks: 7-8; or nothing when nothing is known. */
export function differencesWords(differences: VersionDifferences | null | undefined): string | undefined {
    if (!differences) return undefined;
    if (differences.count === 0) return differences.lock ? "the lock" : undefined;
    const units = differences.unit === "byte"
        ? `${differences.count} byte${differences.count === 1 ? "" : "s"}`
        : `${differences.count} ${differences.unit}${differences.count === 1 ? "" : "s"}`;
    const lock = differences.lock ? " and the lock" : "";
    return differences.unit === "byte" ? `${units}${lock}` : `${units}: ${differences.summary.replace(/^(tracks?|blocks?) /, "")}${lock}`;
}

/** A version's tooltip lines. */
export function versionTooltip(version: MediaVersion, now: Date = new Date()): string[] {
    const lines = [`${versionLabel(version, now)}: ${reasons[version.why] ?? version.why}`];
    if (version.label) lines.push(`Label: ${version.label}`);
    if (version.pinned) lines.push("Pinned: thinning keeps it");
    if (version.disk) lines.push(`${version.disk}${version.drive ? ` in ${version.drive}` : ""}${version.machine ? ` on ${version.machine}` : ""}`);
    if (version.image) lines.push(`The same as ${version.image.path} as it was then`);
    const changed = differencesWords(version.differences);
    if (changed !== undefined) lines.push(`Changed since the version before: ${changed}`);
    lines.push(version.writeProtected ? "Locked" : "Unlocked");
    if ((version.missing ?? 0) > 0) lines.push(`${version.missing} of its parts are gone from the history, so it cannot be restored`);
    return lines;
}

/** A damaged version's row summary. */
export const damagedDescription = "damaged";

/** A damaged version's tooltip lines: why it cannot be read, and that it can only be deleted. */
export function damagedTooltip(damaged: DamagedVersion, now: Date = new Date()): string[] {
    return [
        `${versionLabel(damaged, now)}: damaged, so it cannot be restored or compared`,
        `Why: ${damaged.reason}`,
        "Delete removes it from the history; the other versions are kept."
    ];
}

/** A damaged version's menu words: it offers Delete alone. */
export const damagedContext = "damagedVersion";

/**
 * A drive's History rows, newest first: its versions, each knowing whether one is before it to compare with, and
 * its damaged versions among them by time.
 */
export function historyRows(list: HistoryList): ({ version: MediaVersion; previous: boolean } | { damaged: DamagedVersion })[] {
    const rows: ({ version: MediaVersion; previous: boolean } | { damaged: DamagedVersion })[] = list.versions.map((version, index) => ({ version, previous: index + 1 < list.versions.length }));
    for (const damaged of list.damaged ?? []) {
        const at = rows.findIndex(row => ("version" in row ? row.version.id : row.damaged.id) < damaged.id);
        rows.splice(at < 0 ? rows.length : at, 0, { damaged });
    }
    return rows;
}

/** A version's menu words: pinned or not, whether there is one before it, and whether its disk has an image. */
export function versionContext(version: MediaVersion, hasPrevious: boolean, hasImage: boolean): string {
    const words = ["mediaVersion", version.pinned ? "versionPinned" : "versionUnpinned"];
    if (hasPrevious) words.push("versionPrevious");
    if (hasImage) words.push("versionToImage");
    return words.join(" ");
}

/** A size in bytes as people read it: 3.1 MB, 312 MB, 1 GB. */
export function sizeWords(bytes: number): string {
    const units = ["bytes", "KB", "MB", "GB", "TB"];
    let value = bytes;
    let unit = 0;
    while (value >= 1024 && unit < units.length - 1) {
        value /= 1024;
        unit++;
    }
    if (unit === 0) return `${bytes} bytes`;
    const shown = value >= 100 ? Math.round(value).toString() : Number(value.toFixed(1)).toString();
    return `${shown} ${units[unit]}`;
}

/** The whole history's size against its target, such as 312 MB of 1 GB, or over it by 40 MB. */
export function totalWords(total: HistorySize | undefined): string | undefined {
    if (total === undefined) return undefined;
    const of = `${sizeWords(total.bytes)} of ${sizeWords(total.target)}`;
    return total.over > 0 ? `${of}, over its target by ${sizeWords(total.over)}` : of;
}

/** An entry of a disk's gear list: its label and description, and what choosing it does. */
export interface HistoryChoice { label: string; description?: string; action: "off" | "on" | "follow" | "clear" | "settings" }

/** The gear's list for one disk, as the plan draws it. */
export function historyChoices(list: HistoryList, settingOn: boolean): HistoryChoice[] {
    const choices: HistoryChoice[] = [];
    if (list.enabled) choices.push({ label: "$(history) Turn Off History for This Disk", action: "off" });
    else choices.push({ label: "$(history) Turn On History for This Disk", action: "on" });
    if (list.own !== null) choices.push({ label: `$(history) Follow the Media Setting (${settingOn ? "on" : "off"})`, action: "follow" });
    const count = list.versions.length;
    choices.push({
        label: "$(trash) Clear This Disk's History...",
        description: `${count === 1 ? "1 version" : `${count} versions`}${list.size === undefined ? "" : ` · ${sizeWords(list.size)}`}`,
        action: "clear"
    });
    choices.push({ label: "$(gear) Media Settings...", description: totalWords(list.total) === undefined ? undefined : `${totalWords(list.total)} in all`, action: "settings" });
    return choices;
}

function baseName(file: string): string {
    const parts = file.split(/[\\/]/);
    return parts[parts.length - 1] || file;
}
