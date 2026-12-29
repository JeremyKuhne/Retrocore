// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// What the Drives view shows of a drive, without VS Code: its picture and lock badge, the mark at the row's end
// (changed, stale or both), its summary and tooltip, the words its menus pick actions by, and the words of the
// questions a save asks. docs/Devices.md describes them.

import * as path from "node:path";
import type { MediaHistoryState } from "./history";

/** A revision of an image file, as the debug host gives it. */
export interface Revision { length: number; written: string; sha256: string }

/** Where a drive's disk came from: an image file, or built by the launch. */
export interface MediaSource {
    kind: "image" | "built" | "overlay" | "split";
    path?: string;
    sha256?: string;
    /** Whether the image's own format can be written back. */
    saves: boolean;
    /**
     * Why the image cannot be saved over: format, an image that can only be read;
     * library, one in a read-only library; archive, one in an archive, when the machine has no folder for its own copy;
     * file, a read-only file.
     */
    readOnly?: "format" | "file" | "library" | "archive" | null;
    /** The name of the archive the image is in, whose disks a machine saves as its own copies. */
    archive?: string | null;
    /** Whether the file changed or went since the disk matched it. */
    stale?: boolean;
    /** While stale, the revision the disk matches. */
    baseline?: Revision | null;
    /** While stale, the revision there now, or null when the file is gone. */
    current?: Revision | null;
}

/** A drive's media as retro/devices gives it. */
export interface Media {
    label: string;
    format: string;
    writeProtected: boolean;
    changed: boolean;
    generation?: number;
    medium?: string;
    version?: number;
    source?: MediaSource;
    /** Whether the disk is one the recovery journal kept from the machine's last run, still changed. */
    kept?: boolean;
    /** How the running machine's recovery journal keeps the changed disk, when it keeps one. */
    recovery?: MediaRecovery;
    /**
     * Set by the extension for a running session, as markUnkept sets it: whether the disk has changes its recovery
     * journal does not keep, so stopping or a crash loses them unless they are saved first.
     */
    unkept?: boolean;
    /** What the media holds, where the drive can tell, such as Level I tape (250 baud). */
    contents?: string;
    /** Why the machine cannot read the media, such as a tape for the other Level's ROM. */
    warning?: string;
    /** How the disk keeps its history of versions. */
    history?: MediaHistoryState;
}

/** How the recovery journal keeps a changed disk, as retro/devices gives it. */
export interface MediaRecovery {
    /** When the journal last kept the disk, or null when it holds none of it yet. */
    lastCheckpoint: string | null;
    /** Whether the journal does not hold the disk's changes and its checkpoints are failing or late. */
    behind: boolean;
    /** Whether the snapshot kept was caught while the drive was writing. */
    midWrite?: boolean;
    /** Why the journal could not be written, while it is behind for that. */
    problem?: string;
}

/** A kind of blank medium a drive makes, such as a 400K floppy disk or a hard disk of a chosen size. */
export interface Blank {
    id: string;
    label: string;
    description: string;
    /** The extensions its image is written as, the usual one first. */
    formats: string[];
    /** The file system it comes formatted with, or null for the machine's software to format. */
    fileSystem: string | null;
    /** Whether it is inserted, or made by starting the machine's RECORD action to a new file. */
    creation?: "insert" | "record";
    /** The whole units a person chooses for one of a chosen size, or null for one size. */
    size: { unit: string; minimum: number; maximum: number; default: number } | null;
}

/** A device as the debug host's retro/devices describes it. */
export interface Device {
    id: string;
    kind: "floppyDrive" | "tapeDrive" | "blockStorage" | "printer" | "serialPort" | "cartridge";
    name: string;
    description: string;
    controller: string;
    formats: string[];
    saveFormats?: string[];
    recordFormats?: string[] | null;
    /** The blank media the drive makes for New Blank Image, or null for none. */
    blanks?: Blank[] | null;
    /** A writable drive's or cartridge slot's mount generation, including when it is empty. */
    mountGeneration?: number;
    /** What can be done with its media; keys, that a tape deck has PLAY, STOP and REWIND to press on its tape. */
    operations: ("insert" | "eject" | "record" | "writeProtect" | "save" | "keys" | "send" | "folder" | "nextPage")[];
    /** A floppy drive's disks; null for another device, or a drive that doesn't say. */
    floppySize?: "inch35" | "inch525" | "inch8" | "inch3" | null;
    tracks: number;
    sides: number;
    media: Media | null;
    activity: "idle" | "seeking" | "reading" | "writing";
    launchOnly?: boolean;
    resetRequired?: boolean;
    resetOnChange?: boolean;
    resetsMachine?: boolean;
    board?: string | null;
    source?: string | null;
    sourceHash?: string | null;
    head?: { motor: boolean; selected: boolean; track: number; side: number; sector: number | null };
    transport?: { motor: boolean; mode: "stopped" | "playing" | "recording"; position: number; length: number };
    blocks?: { count: number; last: number | null };
    /** A printer's or serial port's bytes: held, sent while there was no file to take them; written, to its file. */
    output?: { held: number; written: number };
    /**
     * A serial port the host sends into: the characters waiting to go, and why it can take none as it is set up, or
     * null when it can.
     */
    input?: { pending: number; refusal: string | null };
    /** The disk the drive's Undo puts back: the last one a revert or discard dropped. */
    undo?: KeptDisk;
    /** The changed disks the machine ejected from the drive, which the host keeps until they are saved or let go. */
    ejected?: KeptDisk[];
}

/** Builds a recording request for the mount shown when the save picker opened. */
export function recordingRequest(id: string, path: string, generation?: number): Record<string, unknown> {
    return { id, action: "record", path, generation };
}

/** A disk the host keeps out of its drive, for Undo or because the machine ejected it with changes. */
export interface KeptDisk {
    id: string;
    label: string;
    format: string;
    /** How it left the drive: discarded, reverted, ejected, or discardedEjected. */
    why: "discarded" | "reverted" | "ejected" | "discardedEjected";
    when: string;
    changed: boolean;
}

/** A kept medium's file name, or its format when it has no file name. */
export function keptLabel(kept: KeptDisk | undefined): string | undefined {
    return kept === undefined ? undefined : path.basename(kept.label) || kept.format;
}

/** Names a mounted or ejected medium without substituting the mounted replacement for an ejected id. */
export function mediaLabel(device: Device | undefined, ejected?: string): string | undefined {
    if (ejected !== undefined) return keptLabel(device?.ejected?.find(kept => kept.id === ejected));
    const media = device?.media;
    return media ? path.basename(media.label) || media.format : undefined;
}

/** Keeps an ejected label captured before a save or discard, ahead of a later drive or save destination. */
export function ejectedMediaLabel(device: Device | undefined, id: string, known?: string, answer?: string): string | undefined {
    return known ?? (answer ? path.basename(answer) || undefined : undefined) ?? mediaLabel(device, id);
}

/** The drives with a disk the machine ejected that is not among those seen, so their rows open to show it. */
export function newlyEjected(devices: readonly Device[], seen: ReadonlySet<string>): Device[] {
    return devices.filter(device => device.ejected?.some(kept => !seen.has(kept.id)));
}

/** A Save As dialog's title, which says that a file the save replaces is kept as a backup, as the host keeps it. */
export function saveAsTitle(title: string): string {
    return `${title} (a file it replaces is kept as a backup)`;
}

/** The Save As title for an ejected medium, not the drive's mounted replacement. */
export function ejectedSaveTitle(drive: string, kept: KeptDisk): string {
    return saveAsTitle(`Save ${keptLabel(kept) ?? kept.format} ejected from ${drive} as`);
}

/** What a disk changed against its image, by the image's unit, as retro/device's differences gives it. */
export interface Differences { unit: "sector" | "block"; count: number; summary: string }

/** What a disk changed, as a person reads it: 14 sectors on tracks 17-18, or 3 blocks: 7-8, 200. */
export function changeWords(differences: Differences | null | undefined): string | undefined {
    if (!differences || differences.count === 0) return undefined;
    const units = `${differences.count} ${differences.unit}${differences.count === 1 ? "" : "s"}`;
    return differences.unit === "sector" ? `${units} on ${differences.summary}` : `${units}: ${differences.summary.replace(/^blocks? /, "")}`;
}

/** A kept disk's row under its drive: its name, when it left and how. */
export function keptSummary(kept: KeptDisk, now: Date = new Date()): string {
    return `${path.basename(kept.label) || kept.format} · ${when(kept.when, now)} · ejected by the machine`;
}

/** The picture a drive is drawn with. */
export type Form = "floppy525" | "floppy35" | "floppy8" | "hardDisk" | "tape" | "printer" | "output" | "serial" | "cartridge";

/** The picture for a kind of drive. A floppy drive that doesn't say its size is a 3.5-inch one if it takes 3.5-inch images. */
export function form(device: Device): Form {
    if (device.kind === "tapeDrive") return "tape";
    if (device.kind === "blockStorage") return "hardDisk";
    if (device.kind === "printer") return device.operations.includes("nextPage") ? "printer" : "output";
    if (device.kind === "serialPort") return "serial";
    if (device.kind === "cartridge") return "cartridge";
    if (device.floppySize === "inch8") return "floppy8";
    if (device.floppySize === "inch35" || device.floppySize === "inch3") return "floppy35";
    if (device.floppySize === "inch525") return "floppy525";
    return device.formats.includes("2mg") || device.formats.includes("hdv") ? "floppy35" : "floppy525";
}

/**
 * The icon's name: its picture, then for a disk its lock, then what it is doing, which colours the badge (a tape, with
 * no badge, takes the colour itself); "empty" for a drive with nothing in it.
 */
export function iconName(device: Device): string {
    const picture = form(device);
    if (device.media === null) return `${picture}-empty`;
    if (!hasLock(picture)) return `${picture}-${device.activity}`;
    return `${picture}-${device.media.writeProtected ? "locked" : "unlocked"}-${device.activity}`;
}

/**
 * The Codicon and theme colour of a device drawn with one: a serial port, or a printer port whose output only goes to
 * a file, as Retrocore Desktop shows them. The others have pictures of their own, from {@link iconSvg}.
 */
export function themeIcon(device: Device): { id: string; color?: string } | undefined {
    const picture = form(device);
    if (picture !== "serial" && picture !== "output") return undefined;
    const colours: Record<string, string> = { reading: "charts.green", writing: "charts.red", seeking: "charts.yellow" };
    return { id: picture === "serial" ? "plug" : "output", color: colours[device.activity] };
}

/** The generation a cartridge action names, including an empty slot's mount. */
export const mountGeneration = (device: Device): number | undefined => device.mountGeneration ?? device.media?.generation;

/** Whether a picture carries a disk's padlock badge: only a disk's does. */
const hasLock = (picture: string): boolean => picture.startsWith("floppy") || picture === "hardDisk";

/** Whether a device sends what the machine sends to a file: a printer or a serial port. */
export const isOutput = (device: Device): boolean => device.kind === "printer" || device.kind === "serialPort";

/** The files a serial port's Send File... offers to send as text first, by their extension. */
const textFiles = new Set([".txt", ".text", ".bas", ".asc", ".asm", ".s", ".lst", ".csv", ".md", ".log"]);

/** Whether Send File... offers a file as text first: line endings as CR, as a terminal sends them. */
export const looksLikeText = (file: string): boolean => textFiles.has(path.extname(file).toLowerCase());

/** A count of bytes, as a person reads it: 1 byte, 4,096 bytes. */
const bytes = (count: number): string => `${count.toLocaleString()} byte${count === 1 ? "" : "s"}`;
/** A count of characters, as a person reads it: 1 character, 20 characters. */
const characters = (count: number): string => `${count.toLocaleString()} character${count === 1 ? "" : "s"}`;

/**
 * Whether a device is a tape deck with keys, as the PET's Datasettes are: PLAY, RECORD, STOP and REWIND pressed on the
 * tape in it, which it records onto in place. Other tape drives record to a file named first. Either way a recording
 * is a changed tape, saved like a disk.
 */
export function hasTapeKeys(device: Device): boolean {
    return device.kind === "tapeDrive" && device.operations.includes("keys");
}

/** Whether a drive's disk can be saved to an image: it saves, and holds a disk. */
export const saves = (device: Device): boolean => device.media !== null && device.operations.includes("save");

/** Whether the disk's own image changed or went since the disk matched it. */
export const isStale = (device: Device): boolean => device.media?.source?.stale === true;

/** Whether Save cannot write the disk's own image, so it saves as another: built, read-only or only readable. */
export function isReadOnlyImage(device: Device): boolean {
    const source = device.media?.source;
    return source !== undefined && (source.kind !== "image" || !source.saves || (source.readOnly ?? null) !== null);
}

/** Whether the drive exposes guest write protection rather than a host file's read-only state. */
export function hasGuestWriteProtection(device: Device): boolean {
    return !isOutput(device) && (device.operations.includes("writeProtect") || device.kind === "floppyDrive" || device.kind === "blockStorage"
        || device.kind === "tapeDrive" && (device.media?.format.toUpperCase() === "UEF" || device.formats.some(format => format.toUpperCase() === "UEF")));
}

/**
 * The mark at the row's end, as Git marks a file: changed, a disk with changes not saved; stale, its image changed on
 * disk; conflict, both; unreadable, media the machine cannot read, such as a tape for the other Level's ROM;
 * unwritable, a printer's or serial port's file that could not take what the machine sent; behind, changes the
 * recovery journal should keep but does not yet, as its checkpoints fail or are late; unkept, changes the running
 * session's journal does not keep at all, as a disk the launch built.
 */
export function mark(device: Device): "changed" | "stale" | "conflict" | "behind" | "unkept" | "unreadable" | "unwritable" | undefined {
    if (device.media?.warning !== undefined) return isOutput(device) ? "unwritable" : "unreadable";
    if (!saves(device)) return undefined;
    const changed = device.media?.changed === true;
    const stale = isStale(device);
    // A changed disk the recovery journal cannot keep warns, as its changes would not survive a crash.
    const behind = changed && device.media?.recovery?.behind === true;
    // So does one it does not keep at all, as a disk the launch built, whose changes stopping loses.
    const unkept = changed && device.media?.unkept === true;
    return changed && stale ? "conflict" : behind ? "behind" : unkept ? "unkept" : changed ? "changed" : stale ? "stale" : undefined;
}

/** What the image's state says in a summary, if anything: read-only, changed on disk or deleted. */
function imageState(device: Device): string | undefined {
    const source = device.media?.source;
    if (source === undefined || !saves(device)) return undefined;
    if (source.stale) return source.current === null ? "image deleted" : "image changed on disk";
    if (source.kind === "image" && isReadOnlyImage(device)) return "read-only image";
    return undefined;
}

/** The one-line summary after a device's name: its media, where it is, the image's state and what it is doing. */
export function summary(device: Device): string {
    if (isOutput(device)) return outputSummary(device);
    if (device.kind === "cartridge") {
        const parts = [device.media ? path.basename(device.media.label) || device.media.format : device.launchOnly ? "launch-only" : "empty"];
        if (device.media && device.launchOnly) parts.push("launch-only");
        if (device.resetRequired) parts.push("reset to start");
        if (device.source === "overlay") parts.push("in-memory overlay");
        return parts.join(" · ");
    }

    const parts: string[] = [device.media ? path.basename(device.media.label) || device.media.format : "empty"];
    if (device.head) {
        const track = Number.isInteger(device.head.track) ? String(device.head.track) : device.head.track.toFixed(2);
        parts.push(`track ${track}` + (device.sides > 1 ? ` side ${device.head.side}` : "")
            + (device.head.sector !== null ? ` sector ${device.head.sector}` : ""));
    }
    if (device.media?.contents !== undefined) parts.push(device.media.warning === undefined ? device.media.contents : `${device.media.contents}, which this ROM can't read`);
    if (device.transport && device.media) parts.push(`${device.transport.position.toLocaleString()} of ${device.transport.length.toLocaleString()} bytes`);
    if (device.blocks?.last !== null && device.blocks?.last !== undefined) parts.push(`block ${device.blocks.last}`);
    if (device.media?.kept) parts.push("kept from the last run");
    if (device.media?.changed && device.media.recovery?.behind) parts.push("recovery behind");
    if (device.media?.changed && device.media.unkept) parts.push("not kept for recovery");
    if (device.media?.writeProtected && hasGuestWriteProtection(device)) parts.push("write-protected");
    const state = imageState(device);
    if (state !== undefined) parts.push(state);
    if (state !== "read-only image" && device.media?.source?.kind === "image" && isReadOnlyImage(device) && saves(device)) {
        parts.push("read-only image");
    }
    if (device.activity !== "idle") parts.push(device.activity);
    else if (device.head?.motor || device.transport?.motor) parts.push("motor on");
    return parts.join(" · ");
}

/** A printer's or serial port's summary: its file, or no file, then what it wrote and what it holds. */
function outputSummary(device: Device): string {
    const parts = [device.media ? path.basename(device.media.label) || device.media.format : "no file"];
    if (device.media && device.output) parts.push(`${bytes(device.output.written)} written`);
    if (device.output && device.output.held > 0) parts.push(`${bytes(device.output.held)} held`);
    if (device.input && device.input.pending > 0) parts.push(`sending ${characters(device.input.pending)}`);
    return parts.join(" · ");
}

/** What the tooltip says of how the recovery journal keeps a changed disk, if it keeps one. */
function recoveryLine(media: Media, now: Date): string | undefined {
    const recovery = media.recovery;
    if (!media.changed || recovery === undefined) return undefined;
    const kept = recovery.lastCheckpoint === null ? undefined : when(recovery.lastCheckpoint, now);
    const midWrite = recovery.midWrite ? ", caught while the drive was writing" : "";
    if (recovery.behind) {
        const why = recovery.problem === undefined ? "checkpoints are late" : `the journal could not be written: ${recovery.problem.replace(/\.$/, "")}`;
        const lost = "would be lost if Retrocore stopped unexpectedly";
        return `Recovery behind: ${why}. ${kept === undefined ? `The changes ${lost}` : `Changes up to ${kept} are kept${midWrite}; later ones ${lost}`}`;
    }
    return kept === undefined ? undefined : `Kept for recovery at ${kept}${midWrite}`;
}

/** A time a file was written, as a person reads it: 10:52 today, or the date and time. */
export function when(written: string, now: Date = new Date()): string {
    const time = new Date(written);
    if (Number.isNaN(time.getTime())) return written;
    const clock = time.toLocaleTimeString(undefined, { hour: "numeric", minute: "2-digit" });
    return time.toDateString() === now.toDateString() ? `${clock} today` : `${time.toLocaleDateString()} ${clock}`;
}

/** The lock, as the tooltip and the details say it. */
export const lockState = (media: Media): string => media.writeProtected
    ? "Locked: the machine cannot write it"
    : "Unlocked: the machine can write it";

/** The guest's lock, separate from the host image's read-only reason. */
export const guestLockState = (media: Media): string => `Guest write protection (${lockState(media)})`;

/** What the drive is doing, as the tooltip's last line says it, such as Track 17, sector 4, writing. */
function position(device: Device): string | undefined {
    const parts: string[] = [];
    if (device.head && device.media) {
        parts.push(`Track ${device.head.track}` + (device.sides > 1 ? `, side ${device.head.side}` : "")
            + (device.head.sector !== null ? `, sector ${device.head.sector}` : ""));
    }
    if (device.blocks?.last !== null && device.blocks?.last !== undefined) parts.push(`Block ${device.blocks.last}`);
    if (device.transport && device.media) {
        parts.push(`${device.transport.position.toLocaleString()} of ${device.transport.length.toLocaleString()} bytes, ${device.transport.mode}`);
    }
    if (device.activity !== "idle") parts.push(device.activity);
    else if (device.head?.motor || device.transport?.motor) parts.push("motor on");
    return parts.length === 0 ? undefined : parts.join(", ");
}

/**
 * The tooltip's lines after the drive's name: the disk and its image, changed (and what, once the host has said),
 * stale, read-only, lock and where.
 */
export function tooltipLines(device: Device, now: Date = new Date(), changes?: string): string[] {
    const media = device.media;
    if (isOutput(device)) return outputTooltipLines(device);
    if (device.kind === "cartridge") {
        const lines = media === null ? [device.launchOnly ? "Launch-only: restart to change this slot" : "Empty; insert a ROM cartridge"]
            : [`${media.label} (${media.format})`];
        if (device.board) lines.push(`Board: ${device.board}`);
        if (device.source === "overlay") lines.push("Source: loaded program, held in memory");
        else if (device.source === "split") lines.push("Source: several launch files");
        else if (device.source) lines.push(`Source: ${device.source}`);
        if (device.launchOnly) lines.push("Launch-only: restart to change it");
        else if (device.resetRequired) lines.push("Reset to start the cartridge");
        else if (device.resetOnChange) lines.push("A change requires reset to start");
        else if (device.resetsMachine) lines.push("A change resets the machine");
        lines.push("ROM-only; not saved back");
        return lines;
    }

    if (media === null) return ["Empty"];
    const source = media.source;
    const lines = [source?.path !== undefined ? `${path.basename(media.label)} (${media.format}), ${source.path}` : `${media.label} (${media.format})`];
    if (media.contents !== undefined) lines.push(media.contents);
    if (media.warning !== undefined) lines.push(`⚠ ${media.warning}`);
    if (saves(device)) {
        lines.push(source?.kind === "built" ? (media.changed ? "Changed: built by the launch, and not saved anywhere" : "Built by the launch")
            : media.changed ? `Changed${media.kept ? " in the last run" : ""}: ${changes === undefined ? "" : `${changes}, `}not saved to the image`
            // A disk the machine did not change is the image as it was read, which is not the file there now.
            : source?.stale ? (source.current === null ? "Not changed by the machine; its image is gone" : "Not changed by the machine, but its image is not the file it was read from")
            : "The same as its image");
        if (source?.stale) {
            const read = source.baseline ? `; it was ${when(source.baseline.written, now)} when read` : "";
            lines.push(source.current === null ? "Image deleted since it was read"
                : `Image changed on disk: ${source.current ? when(source.current.written, now) : "since it was read"}${read}`);
        }
        const medium = form(device) === "tape" ? "tape" : "disk";
        if (source?.readOnly === "file") lines.push(`Host image (Read-only file: Save As saves the ${medium} under another name)`);
        else if (source?.readOnly === "library") lines.push(`Host image (In a read-only library: Save As saves the ${medium} somewhere else)`);
        else if (source?.readOnly === "archive") lines.push(`Host image (In the archive ${source.archive ?? ""}: Save As saves the ${medium} somewhere else)`);
        else if (source?.archive && source.saves) lines.push(`Host image (In the archive ${source.archive}: Save makes this machine's own copy)`);
        else if (source?.readOnly === "format" || (source?.kind === "image" && !source.saves)) lines.push(`Host image (${media.format} can only be read: Save As saves the ${medium} as another image)`);
        const recovery = recoveryLine(media, now);
        if (recovery !== undefined) lines.push(recovery);
        if (media.changed && media.unkept) lines.push("Not kept for recovery: stopping the machine or a crash loses these changes unless they are saved");
    }
    if (hasGuestWriteProtection(device)) lines.push(guestLockState(media));
    const where = position(device);
    if (where !== undefined) lines.push(where[0].toUpperCase() + where.slice(1));
    return lines;
}

/** A printer's or serial port's tooltip lines: its file and what it wrote, or that what it gets is held for one. */
function outputTooltipLines(device: Device): string[] {
    const media = device.media;
    const lines = media === null
        ? ["No file: what the machine sends is held until Record to... names one"]
        : [`${media.label} (${media.format})`];
    if (media?.warning !== undefined) lines.push(`⚠ ${media.warning}`);
    if (media !== null && device.output) lines.push(`Written: ${bytes(device.output.written)}`);
    if (device.output && device.output.held > 0) lines.push(`Held: ${bytes(device.output.held)}`);
    if (device.input?.refusal) lines.push(`Takes nothing from the host: ${device.input.refusal}`);
    else if (device.input && device.input.pending > 0) lines.push(`Sending: ${characters(device.input.pending)} waiting`);
    return lines;
}

/**
 * The words the drive's menus pick their actions by. While the machine is off, a tape that must start recording
 * cannot be made; an inserted blank tape can. Only a disk its last run kept, still changed, has anything to save or
 * revert.
 */
export function contextWords(device: Device, running: boolean): string[] {
    const words = ["device", device.media ? "loaded" : "empty"];
    if (device.kind === "cartridge") {
        words.push("cartridge");
        if (device.launchOnly) words.push("launchOnly");
        if (!device.launchOnly && device.operations.includes("insert")) words.push(device.media ? "replace" : "insert");
        if (!device.launchOnly && device.media && device.operations.includes("eject")) words.push("eject");
        if (running && device.resetRequired) words.push("resetCartridge");
        return words;
    }

    const live = running || device.media?.changed === true;
    if (device.operations.includes("insert")) words.push("insert");
    if (device.media && device.operations.includes("insert")) words.push("replace");
    if (device.blanks?.length && device.mountGeneration !== undefined
        && (running || device.blanks.some(blank => blank.creation !== "record"))) words.push("newBlank");
    // A drive that serves a host folder as its disk.
    if (device.operations.includes("folder")) words.push("folder");
    // A deck with keys records onto its tape, or a blank one, with nothing to name; its other keys move the tape.
    const keys = hasTapeKeys(device);
    if (running && device.operations.includes("record")) words.push(keys ? "recordKey" : "record");
    if (running && keys && device.media) words.push("play", "stop", "rewind");
    if (running && device.operations.includes("nextPage")) words.push("nextPage");
    // A serial port the host sends into, while the machine runs and the port can take characters.
    if (running && device.operations.includes("send") && !device.input?.refusal) words.push("send");
    if (running && device.input && device.input.pending > 0) words.push("stopSending");
    // A serial port's terminal, which shows what it sends and types into it when it can take what is typed.
    if (running && device.kind === "serialPort") words.push("terminal");
    if (device.media && device.operations.includes("eject")) words.push("eject");
    if (device.media?.history) words.push("hasHistory");
    if (device.media && device.operations.includes("writeProtect")) words.push(device.media.writeProtected ? "locked" : "unlocked");
    // Revert reads the image again, through the drive's insert.
    if (live && device.media?.source?.kind === "image" && device.operations.includes("insert")) words.push("revert");
    if (live && saves(device)) {
        words.push("save");
        // Save writes the disk's own image at once; for a read-only image it saves as another, and for an image changed
        // on disk, as a disk the same as its image may have, it says first that it will ask.
        if (device.media?.changed || isStale(device)) {
            words.push(isReadOnlyImage(device) ? "changedReadOnly" : isStale(device) ? "changedStale" : "changed");
        }
    }
    return words;
}

/** The format that holds all of a drive's disk, which a lossy save offers instead: WOZ, MOOF, DMK or 2MG, or for one read from an
 *  STX, IPF or EDSK, the drive's own format for protected disks: STX, or .dsk on a Spectrum +3 or an Amstrad CPC. */
export function lossless(device: Device | undefined): string | undefined {
    const formats = device?.saveFormats ?? [];
    const own = ["STX", "IPF", "EDSK"].includes(device?.media?.format ?? "") ? ["stx", "dsk"] : [];
    return [...own, "woz", "moof", "dmk", "2mg"].find(format => formats.includes(format));
}

/** A question a save asks: its message, the detail under it, and its buttons, the first the one most asked for. */
export interface Question {
    message: string;
    detail: string;
    buttons: string[];
    /** The button that goes ahead over the file, when it is not the first (the default). */
    proceed?: string;
}

/** Asks about a format that cannot hold all of the disk. */
export function lossyQuestion(file: string, drive: string, format: string, losses: string[], keeps: string | undefined): Question {
    const keep = keeps === undefined ? "" : `A .${keeps} keeps all of it. `;
    return {
        message: `${file} can't hold the disk in ${drive} as it is`,
        detail: `${format} would lose:\n${losses.map(loss => `• ${loss}`).join("\n")}\n\n${keep}`
            + `Saving anyway writes what ${format} holds, and the disk stays marked changed.`,
        buttons: [...keeps === undefined ? [] : [`Save as ${keeps.toUpperCase()}...`], "Save Anyway"]
    };
}

/**
 * Asks about an image that changed or went since the disk or tape matched it, or since the person chose it. Save As
 * comes first, the default, where going ahead would replace someone else's change.
 */
export function conflictQuestion(file: string, drive: string, baseline: Revision | null | undefined, current: Revision | null | undefined,
    now: Date = new Date(), medium: "disk" | "tape" = "disk"): Question {
    if (!current) {
        return {
            message: `${file} was deleted after ${drive} read it`,
            detail: `Saving writes the ${medium} there again.`,
            buttons: ["Save There Again", "Save As..."]
        };
    }
    if (!baseline) {
        return {
            message: `${file} changed since you chose it`,
            detail: `The file changed at ${when(current.written, now)}. Replacing it keeps what it held as a backup.`,
            buttons: ["Save As...", "Replace"],
            proceed: "Replace"
        };
    }
    return {
        message: `${file} changed on disk after ${drive} read it`,
        detail: `The file changed at ${when(current.written, now)}; it was ${when(baseline.written, now)} when read. `
            + "Overwriting replaces the file's changes; they are kept as a backup.",
        buttons: ["Save As...", "Overwrite"],
        proceed: "Overwrite"
    };
}

/** Asks whether to start a recording over its selected destination, or there again if the file was deleted. */
export function recordingConflictQuestion(file: string, drive: string, current: Revision | null | undefined): Question {
    if (!current) {
        return {
            message: `${file} was deleted`,
            detail: `Record a new tape in ${drive} there?`,
            buttons: ["Record Here"]
        };
    }

    return {
        message: `${file} already exists`,
        detail: `Starting a new recording in ${drive} writes a blank tape image there. Replace this file to continue?`,
        buttons: ["Replace"]
    };
}

/** Says why a disk or tape cannot be saved where it was asked, and what can be done instead. */
export function readOnlyQuestion(file: string | undefined, drive: string, format: string | undefined,
    reason: "noImage" | "format" | "file" | "library" | "archive" | "access" | undefined, medium: "disk" | "tape" = "disk"): Question {
    switch (reason) {
        case "library":
            return {
                message: `${file ?? "The image"} is in a read-only library`,
                detail: `Nothing is written into a read-only library. Save the ${medium} in ${drive} somewhere else.`,
                buttons: ["Save As..."]
            };
        case "archive":
            return {
                message: `${file ?? "The image"} is in an archive`,
                detail: `Machines don't change an archive. Save the ${medium} in ${drive} somewhere else.`,
                buttons: ["Save As..."]
            };
        case "file":
            return {
                message: `${file ?? "The image"} is a read-only file`,
                detail: `Save the ${medium} in ${drive} under another name, or make the file writable and save over it.`,
                buttons: ["Save As...", "Make Writable and Save"]
            };
        case "format":
            return {
                message: `${file ?? "The image"} is ${format ?? "an image"} Retrocore can only read`,
                detail: `Save the ${medium} in ${drive} as another image.`,
                buttons: ["Save As..."]
            };
        case "noImage":
            return {
                message: `The ${medium} in ${drive} has no image of its own`,
                detail: "Save it as an image to keep it.",
                buttons: ["Save As..."]
            };
        default:
            return {
                message: `${file ?? "The image"} can't be written`,
                detail: `Save the ${medium} in ${drive} somewhere else.`,
                buttons: ["Save As..."]
            };
    }
}

/**
 * Asks about a changed disk, or a tape with a recording not saved, that would leave its drive: save it, save it as
 * another image, or let its changes go.
 */
export function leaveQuestion(file: string, drive: string, what: string, changes: string | undefined, medium: "disk" | "tape" = "disk"): Question {
    const changed = medium === "tape"
        ? `The machine recorded onto the tape in ${drive}, and the recording is not saved.`
        : `The machine changed the disk in ${drive} since it was read.`;
    return {
        message: `Save the changes to ${file} before ${what}?`,
        detail: changes === undefined ? changed : `The machine changed ${changes}.`,
        buttons: ["Save", "Save As...", "Discard"]
    };
}

/** Says a revert dropped a disk's changes, which Undo puts back. */
export function revertedMessage(drive: string, file: string, differences: Differences | null | undefined): string {
    const dropped = differences && differences.count > 0
        ? `${differences.count} changed ${differences.unit}${differences.count === 1 ? " was" : "s were"} dropped`
        : "its changes were dropped";
    return `Reverted ${drive} to ${file}; ${dropped}.`;
}

/** Says a disk's changes were let go, which Undo puts back. */
export const discardedMessage = (drive: string, file: string, ejected = false): string =>
    `Discarded the changes to ${file}${ejected ? " ejected" : ""} from ${drive}.`;

/** Names the restored medium and its destination separately from a changed outgoing medium Undo can put back. */
export function undoMessage(restored: string, destination: string, outgoing?: string): string {
    return `Restored ${restored} to ${destination}.${outgoing === undefined ? "" : ` ${outgoing} was discarded; Undo puts it back.`}`;
}

/** Names an ejected medium put back, and a changed outgoing medium when the host gives it. */
export function insertedMessage(file: string, drive: string, outgoing?: string, action?: string): string | undefined {
    return action === "insertAgain" ? `Put ${file} back in ${drive}.${outgoing === undefined ? "" : ` ${outgoing} was discarded; Undo puts it back.`}` : undefined;
}

/** Says a session ended with disks not saved, which this version cannot keep past it. */
/**
 * The disks a machine's devices hold with changes not saved, in drives or ejected from them, by file name: those its
 * recovery journal keeps for the next launch, which come from images, and those it does not, as a disk a launch built.
 */
export function unsavedDisks(devices: readonly Device[], recovery = false): { kept: string[]; lost: string[] } {
    const kept: string[] = [];
    const lost: string[] = [];
    for (const device of devices) {
        if (device.media?.changed && device.operations.includes("save")) {
            const name = path.basename(device.media.label) || device.media.format;
            (journalKeeps(device, recovery) ? kept : lost).push(name);
        }
        // A disk the machine ejected is one it read from an image.
        for (const ejected of (device.ejected ?? []).filter(disk => disk.changed)) {
            (recovery ? kept : lost).push(path.basename(ejected.label) || ejected.format);
        }
    }
    return { kept, lost };
}

/**
 * Whether a running session's recovery journal keeps the changed disk in a drive: one from an image, in a drive it can
 * go back in (one that takes inserts), when the session keeps a journal at all.
 */
function journalKeeps(device: Device, recovery: boolean): boolean {
    return recovery && device.media?.source?.kind === "image" && device.operations.includes("insert");
}

/**
 * Marks, in a running session's retro/devices body, each changed disk in a drive that its recovery journal does not keep, so the
 * Drives view says before Stop that stopping or a crash loses its changes: Desktop asks about these before it stops,
 * while VS Code's Stop cannot ask first.
 */
export function markUnkept(devices: readonly Device[], recovery = false): void {
    for (const device of devices) {
        if (device.media?.changed && device.operations.includes("save")) device.media.unkept = !journalKeeps(device, recovery);
    }
}

/**
 * How many of a machine's media not saved are tapes, in its decks or ejected from them, as the stop notice counts
 * them; or, given kept, how many of those its recovery journal keeps, as unsavedDisks sorts them.
 */
export function unsavedTapes(devices: readonly Device[], kept = false): number {
    const decks = devices.filter(device => device.kind === "tapeDrive");
    // A tape a deck ejected, or a build's tape took the place of, is kept as unsavedDisks keeps an ejected disk.
    return decks.filter(device => device.media?.changed && device.operations.includes("save")
        && (!kept || journalKeeps(device, true))).length
        + decks.reduce((count, device) => count + (device.ejected ?? []).filter(tape => tape.changed).length, 0);
}

/** What count media, tapes of them tapes, are called: disk, tapes, or disks and tapes. */
export function mediaNoun(count: number, tapes = 0): string {
    const many = count === 1 ? "" : "s";
    return tapes === 0 ? `disk${many}` : tapes === count ? `tape${many}` : "disks and tapes";
}

/** What count media, tapes of them tapes, are called in a sentence about them as a kind: disks, tapes, or disks and tapes. */
export const mediaKind = (count: number, tapes = 0): string => mediaNoun(2, tapes === 0 ? 0 : tapes === count ? 2 : 1);

/**
 * What a notice says when a machine stops with disks or tapes not saved: those kept for its next launch, and those
 * lost; tapes is how many of them are tapes.
 */
export function stoppedMessage(machine: string, kept: string[], lost: string[], tapes = 0): string {
    const count = kept.length + lost.length;
    const disks = `${count} ${mediaNoun(count, tapes)}`;
    const after = lost.length === 0
        ? `${count === 1 ? "It is" : "They are"} kept, still changed, for its next launch.`
        : kept.length === 0
            ? "Their changes were not kept."
            : `${kept.join(", ")} ${kept.length === 1 ? "is" : "are"} kept, still changed, for its next launch; `
                + `the changes to ${lost.join(", ")} were not kept.`;
    return `${machine} stopped with ${disks} not saved: ${[...kept, ...lost].join(", ")}. ${after}`;
}

/**
 * What a notice says of a machine whose session did not stop cleanly, with the disks and tapes its journal kept; tapes
 * is how many of them are tapes.
 */
export function crashedMessage(machine: string, files: string[], kept: string | undefined, now: Date = new Date(), tapes = 0): string {
    const disks = `${files.length} ${mediaNoun(files.length, tapes)}`;
    const last = kept === undefined ? "" : `, the last kept at ${when(kept, now)}`;
    return `${machine} did not stop cleanly. ${disks} had changes not saved: ${files.map(file => path.basename(file) || file).join(", ")}${last}.`;
}

/**
 * What a question asks before the kept disks and tapes of a machine are let go, which nothing can put back; tapes is
 * how many of them are tapes.
 */
export function discardKeptQuestion(machine: string, files: string[], tapes = 0): Question {
    const disks = `${files.length === 1 ? "the" : files.length} ${mediaNoun(files.length, tapes)}`;
    return {
        message: `Discard the changes to ${disks} ${machine} kept?`,
        detail: `${files.map(file => path.basename(file) || file).join(", ")}. Their images stay as they are; the changes cannot be put back.`,
        buttons: ["Discard"]
    };
}

/**
 * The question before a machine that is off lets a changed disk go, which nothing can put back: reverting the disk in
 * a drive to its image, or discarding one the machine ejected.
 */
export function letGoQuestion(drive: string, action: "revert" | "discard", file: string, medium: "disk" | "tape" = "disk"): Question {
    const name = path.basename(file) || file;
    return action === "revert"
        ? { message: `Revert the ${medium} in ${drive} to ${name}?`, detail: "The machine is off, so its changes cannot be put back with Undo.", buttons: ["Revert"] }
        : { message: `Discard ${name} ejected from ${drive}?`, detail: `${name}. The machine is off, so its changes cannot be put back with Undo.`, buttons: ["Discard"] };
}

/**
 * Discard for a machine's kept disks: asks about the disks its journal keeps now, and asks again when the journal
 * changed before the answer came, as when the machine ran again. Gives what came of it: discarded, kept (the person
 * said no), or none (the journal keeps no disks, or a running session has it).
 */
export async function discardKept(
    now: () => Promise<{ disks: string[]; tapes?: number; revision: string } | undefined>,
    confirm: (disks: string[], tapes: number) => Promise<boolean>,
    resolve: (revision: string) => Promise<{ outcome?: string }>): Promise<"discarded" | "kept" | "none"> {
    for (;;) {
        const journal = await now();
        if (journal === undefined) return "none";
        if (!await confirm(journal.disks, journal.tapes ?? 0)) return "kept";
        if ((await resolve(journal.revision)).outcome !== "changed") return "discarded";
    }
}

/**
 * Save All for a machine's kept disks: each kept disk in a drive and each changed one the machine ejected, while the
 * question about the machine stands. Stops at the first not saved, as when the person cancels a question its save
 * asks, leaving the rest kept. Says whether all were saved.
 */
export async function saveAllKept(devices: Device[], still: () => boolean,
    save: (id: string, ejected?: string) => Promise<boolean>): Promise<boolean> {
    for (const device of devices) {
        if (!still()) return false;
        if (device.media?.kept && !await save(device.id)) return false;
        for (const ejected of device.ejected ?? []) {
            if (!ejected.changed) continue;
            if (!still() || !await save(device.id, ejected.id)) return false;
        }
    }
    return true;
}

/** What the status bar says for a moment after a save that asked nothing. */
export function savedMessage(file: string, drive: string, backup: boolean, ejected = false, destination?: string): string {
    const name = ejected ? path.basename(file) || file : file;
    const to = destination === undefined ? undefined : path.basename(destination);
    const where = ejected && to !== undefined && to !== name ? ` to ${to}` : "";
    return `$(check) Saved ${name}${ejected ? " ejected" : ""} from ${drive}${where}${backup ? "; the version it replaced is kept" : ""}`;
}

/**
 * A drive's icon as an SVG, light or dark: its picture, and a disk's padlock badge in its activity's colour. The pictures
 * are the ones Retrocore Desktop draws, in Codicon.cs, so a change to one is made in both.
 */
export function iconSvg(name: string, dark: boolean): string {
    const [picture, ...rest] = name.split("-");
    const empty = rest[0] === "empty";
    const activity = hasLock(picture) ? rest[1] : rest[0];
    // A printer with no file is still ready to print, so it is not dimmed.
    const foreground = empty && picture !== "printer" ? (dark ? "#6F6F6F" : "#A0A0A0") : dark ? "#C5C5C5" : "#424242";
    const colours: Record<string, [string, string]> = {
        reading: ["#388A34", "#89D185"], writing: ["#E51400", "#F48771"], seeking: ["#BF8803", "#CCA700"]
    };
    const lit = colours[activity ?? ""]?.[dark ? 1 : 0];
    const stroke = !hasLock(picture) && lit !== undefined ? lit : foreground;
    const shapes: Record<string, string> = {
        // A 5.25-inch disk: its jacket with the write-enable notch, hub hole and head slot.
        floppy525: `<path d="M2.5,1.5 H13.5 A1,1 0 0 1 14.5,2.5 V4.5 H13.5 V6.5 H14.5 V13.5 A1,1 0 0 1 13.5,14.5 H2.5 A1,1 0 0 1 1.5,13.5 V2.5 A1,1 0 0 1 2.5,1.5 Z M6,7.5 A2,2 0 1 0 10,7.5 A2,2 0 1 0 6,7.5 Z M8,11.3 V12.8"/>`,
        // An 8-inch disk: a bigger jacket, its label across the top, a small hub hole and the head slot.
        floppy8: `<path d="M1.5,0.5 H14.5 A1,1 0 0 1 15.5,1.5 V14.5 A1,1 0 0 1 14.5,15.5 H1.5 A1,1 0 0 1 0.5,14.5 V1.5 A1,1 0 0 1 1.5,0.5 Z M3.5,0.5 V3.5 H12.5 V0.5 M6.5,8 A1.5,1.5 0 1 0 9.5,8 A1.5,1.5 0 1 0 6.5,8 Z M8,11.3 V13.8"/>`,
        // A 3.5-inch disk: its case with a cut corner, label and shutter.
        floppy35: `<path d="M2.5,1.5 H13.5 A1,1 0 0 1 14.5,2.5 V13.5 A1,1 0 0 1 13.5,14.5 H3.5 L1.5,12.5 V2.5 A1,1 0 0 1 2.5,1.5 Z M3.5,1.5 V7.5 H12.5 V1.5 M4.5,14.5 V10.5 H11.5 V14.5 M6.5,12 V13"/>`,
        // A hard disk: the Codicon database's cylinder.
        hardDisk: `<path d="M2.5,3.5 A5.5,2 0 1 0 13.5,3.5 A5.5,2 0 1 0 2.5,3.5 Z M2.5,3.5 V12.5 A5.5,2 0 0 0 13.5,12.5 V3.5"/>`,
        // A cassette: its shell, two reels and the raised part over the heads.
        tape: `<path d="M1.5,3.5 H14.5 A1,1 0 0 1 15.5,4.5 V11.5 A1,1 0 0 1 14.5,12.5 H1.5 A1,1 0 0 1 0.5,11.5 V4.5 A1,1 0 0 1 1.5,3.5 Z M3,7.25 A1.75,1.75 0 1 0 6.5,7.25 A1.75,1.75 0 1 0 3,7.25 Z M9.5,7.25 A1.75,1.75 0 1 0 13,7.25 A1.75,1.75 0 1 0 9.5,7.25 Z M4.75,9 H11.25 M3,12.5 L4,10.75 H12 L13,12.5"/>`,
        // A printer with paper: its case, light and knob, and the paper with its holes and lines.
        printer: `<path d="M1.5,10.5 H13.5 A1,1 0 0 1 14.5,11.5 V13.5 A1,1 0 0 1 13.5,14.5 H1.5 A1,1 0 0 1 0.5,13.5 V11.5 A1,1 0 0 1 1.5,10.5 Z M2.5,10.5 V1.5 H12.5 V10.5 M4.25,3.5 h0.01 M4.25,6 h0.01 M4.25,8.5 h0.01 M10.75,3.5 h0.01 M10.75,6 h0.01 M10.75,8.5 h0.01 M6.25,4 H8.75 M6.25,6 H8.75 M11.5,12.5 H12 M15.5,11.5 V13.5"/>`,
        // A cartridge: its shell, label and edge connector's contacts.
        cartridge: `<path d="M2.5,1.5 H13.5 V11.5 H11.5 V14.5 H4.5 V11.5 H2.5 Z M4.5,4.5 H11.5 V8.5 H4.5 Z M6.5,12.5 V14.5 M9.5,12.5 V14.5"/>`
    };
    const body = `<g fill="none" stroke="${stroke}" stroke-width="1" stroke-linecap="round" stroke-linejoin="round">${shapes[picture] ?? shapes.floppy525}</g>`;
    let badge = "";
    if (!empty && hasLock(picture)) {
        const colour = lit ?? foreground;
        const background = dark ? "#252526" : "#FFFFFF";
        // The padlock in the bottom-right corner, clear of the disk's hub: its body, and its shackle closed or swung open.
        const shackle = rest[0] === "locked" ? "M11.5 11.5v-1.5a1.75 1.75 0 0 1 3.5 0v1.5" : "M11.5 11.5v-1.5a1.75 1.75 0 0 1 3.5 0";
        badge = `<path d="M10.5 7.5h5.5v8.5h-6.5v-5.5h1z" fill="${background}"/>`
            + `<path d="${shackle}" fill="none" stroke="${colour}" stroke-width="1.2"/>`
            + `<rect x="10.5" y="11.5" width="5.5" height="4.5" rx="0.5" fill="${colour}"/>`;
    }
    return `<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16" viewBox="0 0 16 16">${body}${badge}</svg>`;
}

/** Every icon name, so they can be written out ahead of use. */
export function iconNames(): string[] {
    const activities = ["idle", "seeking", "reading", "writing"];
    const names: string[] = [];
    for (const picture of ["floppy525", "floppy35", "floppy8", "hardDisk"]) {
        names.push(`${picture}-empty`);
        for (const lock of ["locked", "unlocked"]) for (const activity of activities) names.push(`${picture}-${lock}-${activity}`);
    }
    for (const picture of ["tape", "printer", "cartridge"]) names.push(`${picture}-empty`, ...activities.map(activity => `${picture}-${activity}`));
    return names;
}
