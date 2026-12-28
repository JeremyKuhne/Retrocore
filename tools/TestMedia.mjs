// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// Where the disks and tapes are that the integration scripts read, which are never in the repository: in the Test Media
// library under the external files, as for the .NET tests (TestMedia.cs).

import { homedir } from "node:os";
import { join } from "node:path";

/**
 * Gets the path of a file in the library, or a folder of them, where nothing need be. The library is in RETROCORE_CACHE,
 * or Retrocore in the profile folder.
 * @param {...string} path Its path in the library, such as "apple3-disks" and a disk's file name.
 */
export function mediaPath(...path) {
    return join(process.env.RETROCORE_CACHE || join(homedir(), "Retrocore"), "Test Media", ...path);
}

/**
 * Gets the path of a file in the folder that a variable names, or without the variable in the library's.
 * @param {string} variable The variable, such as RETROCORE_APPLE3_DISKS. An empty one is not set.
 * @param {string} folder The library's folder, such as "apple3-disks".
 * @param {...string} file The file's path in the folder.
 */
export function mediaPathIn(variable, folder, ...file) {
    return join(process.env[variable] || mediaPath(folder), ...file);
}
