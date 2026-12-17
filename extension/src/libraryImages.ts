// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// What a drive's Insert offers from the libraries, without VS Code: the language server's images
// (retrocore/libraries/images) as the picks beside the open dialog, found by title, tag or folder.

/** A library's image, as the language server gives it; a library's own items can give any of its keys any value. */
export interface LibraryImage {
    /** The library's name. */
    library: string;
    /** Its path inside the library, with / between folders. */
    path: string;
    /** Its full path, which Insert sends. */
    file: string;
    /** Its title, the file's name without its extension when nothing gives one. */
    title: string;
    subtitle?: unknown;
    publisher?: unknown;
    developer?: unknown;
    year?: unknown;
    side?: unknown;
    sideName?: unknown;
    tags?: unknown;
    /** Whether its bytes are in the cloud only, so inserting it downloads it. */
    inCloud?: boolean;
}

/** A pick: an image, or the open dialog's entry. */
export interface LibraryPick {
    label: string;
    description?: string;
    detail?: string;
    /** The image's full path; none for the open dialog's entry. */
    file?: string;
}

/** The open dialog's entry, first among the picks. */
export const openFilePick: LibraryPick = { label: "$(folder-opened) Open File...", description: "Browse for an image file" };

/**
 * An image's pick: its title (and side) as the label; its library and folder as the description, which the filter
 * matches, so typing a folder finds its images; and its publisher (or developer, without one), year and tags as the
 * detail, which it matches too.
 */
export function libraryPick(image: LibraryImage): LibraryPick {
    const sideName = text(image.sideName);
    const side = sideName ?? (text(image.side) !== undefined ? `Side ${text(image.side)}` : undefined);
    const title = [text(image.title) ?? path(image.path), text(image.subtitle)].filter(Boolean).join(": ");
    const where = String(image.path);
    const folder = where.includes("/") ? where.slice(0, where.lastIndexOf("/")) : "";
    const tags = Array.isArray(image.tags) ? image.tags.map(text) : [];
    const detail = [text(image.publisher) ?? text(image.developer), text(image.year), ...tags].filter(Boolean).join(" · ");
    return {
        label: `${image.inCloud === true ? "$(cloud) " : ""}${title}${side !== undefined ? ` (${side})` : ""}`,
        description: folder.length === 0 ? String(image.library) : `${String(image.library)} · ${folder}`,
        detail: detail.length === 0 ? where : `${detail} · ${where}`,
        file: image.file
    };
}

/** A value as text: a string or number as it is, anything else as none. */
function text(value: unknown): string | undefined {
    return typeof value === "string" && value.length > 0 ? value : typeof value === "number" ? String(value) : undefined;
}

/** A library path's file name, for an image with no title. */
function path(inside: unknown): string {
    const where = String(inside);
    return where.slice(where.lastIndexOf("/") + 1);
}

/** The picks for a drive's Insert: the open dialog's entry, then the images; none when no library has one. */
export function libraryPicks(images: readonly LibraryImage[]): LibraryPick[] {
    const picks = images.filter(image => typeof image.file === "string" && image.file.length > 0).map(libraryPick);
    return picks.length === 0 ? [] : [openFilePick, ...picks];
}
