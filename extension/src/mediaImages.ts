// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// What the Disk Images view shows, without VS Code: the language server's images (retrocore/media/*), their rows' texts,
// and the addresses of the files in them.

/**
 * The extensions of the images the view opens, which Retrocore Desktop's media window opens too. package.json has them
 * in the Explorer's menu, and a test compares the two.
 */
export const imageExtensions = [
    "2mg", "a2r", "adf", "adl", "atr", "atx", "cas", "chd", "d13", "d64", "d67", "d71", "d80", "d81", "d82", "dc42", "ddp", "dmk", "do", "dsd", "dsk",
    "dsk300", "dsk44", "dsk80", "g64", "g71", "hda", "hdv", "hfe", "ima", "image", "imd", "img", "ipf", "jv1", "jv3", "jvc", "moof", "msa", "nbz", "nib",
    "os9", "pdd1", "pdd2", "po", "raw", "scp", "ssd", "st", "stx", "t64", "tap", "td0", "uef", "vdk", "wav", "woz", "xfd"
];

/** The files with one for each disk: a KryoFlux capture is a folder of files, a track each, and any of them opens it all. */
export function onePerDisk(files: string[]): string[] {
    const seen = new Set<string>();
    return files.filter(file => {
        const disk = /^(.*)\d\d\.[01]\.raw$/i.exec(file)?.[1].toLowerCase();
        if (disk === undefined) return true;
        const taken = seen.has(disk);
        seen.add(disk);
        return !taken;
    });
}

/** A volume, as `retrocore/media/open` gives it. */
export interface MediaVolume {
    /** Its number in the image, from 1. */
    number: number;
    fileSystem: string;
    name: string;
    problems: string[];
    /** Whether its files can be changed, and directories made in it. */
    editable: boolean;
    makesDirectories: boolean;
    /** Whether there is a map of it, deleted files can be found on it, and it is a tape. */
    mapped: boolean;
    recoverable: boolean;
    tape: boolean;
    free?: number;
    total?: number;
    unit?: string;
}

/** An image, as `retrocore/media/open` gives it. */
export interface MediaImage {
    path: string;
    name: string;
    /** Whether it has changes that are not saved. */
    changed?: boolean;
    /** The changes that Undo and Redo would step. */
    undo?: string;
    redo?: string;
    /** The other images whose changes go together with this one's, as files moved between them. */
    together?: string[];
    /** Why it cannot be saved. */
    readOnly?: string;
    readings: { format: string; notes: string[]; volumes: MediaVolume[] }[];
}

/** A file or directory in a volume, as `retrocore/media/list` gives it. */
export interface MediaFile {
    name: string;
    path: string;
    type: string;
    directory: boolean;
    locked: boolean;
    hidden: boolean;
    length?: number;
    sectors?: number;
    address?: number;
    modified?: string;
    problem?: string;
}

/**
 * What a file is shown as: what its type and contents say, its bytes in hex, its processor's instructions, or
 * its own bytes to edit. A sector's bytes to edit are not a file's: its address is in the file's place,
 * and the format of its disk in the directory's.
 */
export type Shown = "file" | "bytes" | "code" | "raw" | "sector";

/** Whether a document is bytes to edit, rather than text. */
export function isBytes(show: Shown | undefined): boolean {
    return show === "raw" || show === "sector";
}

/** Something wrong with a volume, as `retrocore/media/faults` gives it, and what would mend it. */
export interface MediaFault {
    text: string;
    repair?: string;
}

/** A deleted file, as `retrocore/media/deleted` gives it. */
export interface DeletedFile {
    path: string;
    name: string;
    type: string;
    length?: number;
    sectors: number;
    /** Its place in the directory, which recovering it takes. */
    place: number;
    doubt?: string;
}

/** A format that an image can be converted to, as `retrocore/media/formats` gives it. */
export interface ImageFormat {
    name: string;
    extension: string;
    losses: string[];
    notes: string[];
}

/** What `retrocore/media/report` is asked for. */
export interface ReportQuery {
    report: "map" | "sectors" | "compare";
    path: string;
    volume: number;
    file?: string;
    other?: { path: string; volume: number };
}

/** Where a file is: its image, its volume's number, the directory that lists it, and its own path. */
export interface FileAddress {
    image: string;
    volume: number;
    directory: string;
    file: string;
}

/** What `retrocore/media/copy` did: the names that stopped it, or its copies and what was wrong. */
export interface CopyResult {
    taken?: string[];
    copies?: string[];
    skipped?: number;
    problems?: { path: string; problem: string; copied: boolean }[];
}

/** What a change did, as `retrocore/media/add` and the others give it, or what it asks first. */
export interface ChangeResult {
    /** The images changed. */
    changed?: string[];
    /** Something to tell. */
    note?: string;
    /** The names that are taken there, when an answer is needed. */
    taken?: string[];
    /** A file that the volume's system does not read as it is stored, when an answer is needed, which comes first. */
    converts?: string;
    copied?: number;
    converted?: number;
    untyped?: number;
    stayed?: number;
    renamed?: { from: string; to: string }[];
    problems?: { path: string; problem: string; copied: boolean }[];
    /** Why one image of several could not be saved, when others were. */
    failed?: string;
    /** A file that is another than was read, and the hash to give to replace it, empty when it is gone. */
    conflict?: { path: string; hash: string };
}

/** A kind of new image, as `retrocore/media/kinds` gives it. */
export interface ImageKind {
    id: string;
    system: string;
    extensions: string[];
    longestName: number;
    /** Whether one that starts its machine can be made, with the system of a disk that does. */
    boots: boolean;
    /** What one of any size can hold, in K. */
    kilobytes?: { least: number; most: number; usual: number };
}

/** The whole number of K that a text says, or none when a new image cannot hold that. */
export function kilobytesOf(text: string, sizes: { least: number; most: number }): number | undefined {
    const size = /^\d{1,7}$/.test(text.trim()) ? Number(text.trim()) : NaN;
    return size >= sizes.least && size <= sizes.most ? size : undefined;
}

/** An image's volumes, in order. */
export function volumesOf(image: MediaImage): MediaVolume[] {
    return image.readings.flatMap(reading => reading.volumes);
}

/** A count with its unit, whose name is a plural, such as 1 sector and 560 sectors. */
function count(value: number, unit: string): string {
    return `${value.toLocaleString("en-US")} ${value === 1 ? unit.replace(/s$/, "") : unit}`;
}

/** A volume in a line, such as DOS 3.3 "254" · 489 of 560 sectors free. */
export function describeVolume(volume: MediaVolume): string {
    const name = volume.name.length === 0 ? "" : ` "${volume.name}"`;
    const room = volume.free === undefined || volume.total === undefined ? ""
        : ` · ${volume.free.toLocaleString("en-US")} of ${count(volume.total, volume.unit ?? "bytes")} free`;
    return `${volume.fileSystem}${name}${room}`;
}

/** What an image's row says beside its name. */
export function describeImage(image: MediaImage): string {
    const volumes = volumesOf(image);
    const holds = volumes.length === 0 ? "no file system that Retrocore reads"
        : volumes.length === 1 ? describeVolume(volumes[0])
            : `${volumes.length} volumes`;
    return image.changed === true ? `not saved · ${holds}` : holds;
}

/** What is wrong with an image, a line each: its volumes' problems and its readings' notes. */
export function imageProblems(image: MediaImage): string[] {
    const several = volumesOf(image).length > 1;
    return image.readings.flatMap(reading => [
        ...reading.volumes.flatMap(volume => volume.problems.map(problem => several ? `Volume ${volume.number}: ${problem}` : problem)),
        ...reading.notes
    ]);
}

/** What a file's row says beside its name: its type and its length, in bytes where its file system keeps that. */
export function describeFile(file: MediaFile): string {
    const size = file.length !== undefined ? count(file.length, "bytes") : file.sectors !== undefined ? count(file.sectors, "sectors") : undefined;
    return [file.directory ? undefined : file.type.trim(), file.directory ? undefined : size, file.locked ? "locked" : undefined]
        .filter(part => part !== undefined && part.length !== 0).join(" · ");
}

/** The details of a file for its tooltip, a line each. */
export function fileDetails(file: MediaFile): string[] {
    return [
        describeFile(file),
        file.address === undefined ? undefined : `Address $${file.address.toString(16).toUpperCase().padStart(4, "0")}`,
        file.modified === undefined ? undefined : `Modified ${file.modified.replace("T", " ")}`,
        file.hidden ? "Hidden" : undefined,
        file.problem
    ].filter((line): line is string => line !== undefined && line.length !== 0);
}

/**
 * The parts of a file's document address: a path to read, whose last part is the tab's name, and a query that finds the
 * file. A / in a file's own name, which DOS 3.3 allows, is a division slash in the path, as no path could keep it. The
 * editor of a file's own bytes is only for a path with raw in it.
 */
export function fileUri(address: FileAddress, name: string, show: Shown): { path: string; query: string } {
    const image = lastOf(address.image);
    const label = `${name.replace(/[/\\]/g, "\u2215")}${show === "bytes" ? " (bytes)" : show === "code" ? " (code)" : ""}`;
    return {
        path: `/${image}/${address.volume}/${isBytes(show) ? "raw/" : ""}${label}`,
        query: JSON.stringify([address.image, address.volume, address.directory, address.file, show])
    };
}

/** What a document address's query names, or none when it is no file's. */
export function fromQuery(query: string): { address: FileAddress; show: Shown } | undefined {
    let parts: unknown;
    try {
        parts = JSON.parse(query);
    } catch {
        return undefined;
    }
    if (!Array.isArray(parts) || parts.length !== 5) return undefined;
    const [image, volume, directory, file, show] = parts as unknown[];
    if (typeof image !== "string" || typeof volume !== "number" || typeof directory !== "string" || typeof file !== "string") return undefined;
    return { address: { image, volume, directory, file }, show: show === "bytes" || show === "code" || show === "raw" || show === "sector" ? show : "file" };
}

/** The last part of a path, whichever system it is of. */
function lastOf(file: string): string {
    return file.slice(Math.max(file.lastIndexOf("/"), file.lastIndexOf("\\")) + 1);
}

/** The name of a report's tab. */
export function reportTitle(query: ReportQuery): string {
    const [image, slash] = [lastOf(query.path), "\u2215"];
    if (query.report === "compare") return `${image} and ${lastOf(query.other?.path ?? "")}`;
    if (query.report !== "map") return `${image} ${query.report}`;
    return `${image} map${query.file === undefined ? "" : ` of ${query.file.replace(/[/\\]/g, slash)}`}`;
}

/** A deleted file's type and size. */
export function describeDeleted(file: DeletedFile): string {
    return [file.type.trim(), file.length !== undefined ? count(file.length, "bytes") : count(file.sectors, "sectors")]
        .filter(part => part.length !== 0).join(" · ");
}

/** What another format does not hold of a disk, or what there is to know of it, if anything. */
export function changeOfFormat(format: ImageFormat): string | undefined {
    const said = [...format.losses.map(loss => `Lost: ${loss}`), ...format.notes];
    return said.length === 0 ? undefined : said.join(" ");
}

/**
 * A text that has names from a disk in it, for a notification, which would make a link of [name](command:...): a space
 * parts the two.
 */
export function plain(text: string): string {
    return text.replace(/\]\(/g, "] (");
}

/** What files copied or moved into an image came to, in a sentence, and whether anything was wrong. */
export function addedMessage(result: ChangeResult, image: string, moved: boolean): { text: string; failed: boolean } {
    const problems = result.problems ?? [];
    const lost = problems.filter(problem => !problem.copied).length;
    const parts = [`${moved ? "Moved" : "Copied"} ${count(result.copied ?? 0, "files")} to ${image}`];
    if (lost !== 0) parts.push(`${lost} not copied`);
    const said = [`${parts.join(", ")}.`];
    const [renamed] = result.renamed ?? [];
    if (renamed !== undefined) {
        const more = (result.renamed?.length ?? 0) - 1;
        said.push(`${renamed.from} is ${renamed.to} there${more === 0 ? "" : `, and ${more} more have other names`}.`);
    }
    if ((result.converted ?? 0) !== 0) said.push(`${count(result.converted ?? 0, "files")} converted.`);
    if ((result.untyped ?? 0) !== 0) said.push(`${count(result.untyped ?? 0, "files")} lost a type or address, which it does not keep.`);
    if ((result.stayed ?? 0) !== 0) said.push(`${count(result.stayed ?? 0, "files")} stayed, skipped or not copied whole.`);
    if (problems.length !== 0) said.push(`${problems[0].path}: ${problems[0].problem}${problems.length > 1 ? ` (and ${problems.length - 1} more)` : ""}`);
    return { text: said.join(" "), failed: problems.length !== 0 };
}

/** What a copy did, in a sentence, and whether anything was wrong. */
export function copiedMessage(result: CopyResult, folder: string): { text: string; failed: boolean } {
    const problems = result.problems ?? [];
    const lost = problems.filter(problem => !problem.copied).length;
    const parts = [`Copied ${count(result.copies?.length ?? 0, "files")} to ${folder}`];
    if ((result.skipped ?? 0) !== 0) parts.push(`${result.skipped} skipped`);
    if (lost !== 0) parts.push(`${lost} not copied`);
    const first = problems[0];
    const more = problems.length > 1 ? ` (and ${problems.length - 1} more)` : "";
    return { text: `${parts.join(", ")}.${first === undefined ? "" : ` ${first.path}: ${first.problem}${more}`}`, failed: problems.length !== 0 };
}
