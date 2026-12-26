// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import { extname } from "node:path";

// The choices Import and Export offer for a BASIC program that is a file on a disk image.

/** The extensions of the disk images that hold BASIC programs, and dsk44, an Alto Model 44 pack's. */
export const diskExtensions = ["dsk", "dsk44", "do", "po", "d13", "2mg", "woz", "nib", "hdv", "image", "img", "dc42", "dmk", "jvc", "vdk", "jv1", "jv3", "imd", "td0", "hfe", "a2r", "scp", "ssd", "dsd", "d64", "g64", "d67", "d71", "g71", "d81", "pdd1", "pdd2"];

/**
 * Whether a file's extension is only a disk image's, so that the import dialog never takes the file for a program. It
 * is not for .do, as a Model 100's text files end in it too.
 */
export function isDiskImage(path: string): boolean {
    const extension = extname(path).slice(1).toLowerCase();
    return extension !== "do" && diskExtensions.includes(extension);
}

/** The dialects whose programs Export writes to disk images. */
export const savesToDisk: ReadonlySet<string> = new Set(["applesoft", "integer", "business"]);

/** A volume of an image, with its programs in the machine's BASIC, as `retro/basic/disk` gives it. */
export interface BasicVolume {
    number: number;
    fileSystem: string;
    name: string;
    writable: boolean;
    files: { path: string; locked: boolean }[];
}

/** An image's volumes; none when it is not a disk. */
export interface BasicDisk { volumes: BasicVolume[]; }

/** Where a program is on an image, or, with no file, the volume a new one goes on. */
export interface DiskPlace { volume?: number; file?: string; overwrite?: boolean; }

export interface DiskChoice { label: string; description: string; place: DiskPlace; }

/** The programs to import, from every volume. */
export function diskPrograms(volumes: readonly BasicVolume[]): DiskChoice[] {
    return volumes.flatMap(volume => volume.files.map(file => ({
        label: file.path,
        description: describe(volume),
        place: { volume: volume.number, file: file.path }
    })));
}

/** What an export can become: a new file on each volume it can go on, or one of the unlocked programs there. */
export function diskTargets(volumes: readonly BasicVolume[]): DiskChoice[] {
    return volumes.filter(volume => volume.writable).flatMap(volume => [
        { label: "New file…", description: describe(volume), place: { volume: volume.number } },
        ...volume.files.filter(file => !file.locked).map(file => ({
            label: `Replace ${file.path}`,
            description: describe(volume),
            place: { volume: volume.number, file: file.path }
        }))
    ]);
}

function describe(volume: BasicVolume): string {
    return volume.name === "" ? volume.fileSystem : `${volume.fileSystem} ${volume.name}`;
}
