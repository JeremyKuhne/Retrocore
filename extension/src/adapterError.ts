// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

/**
 * Whether a debug adapter tracker's error is the one VS Code raises whenever the debug host's output closes, as it
 * does each time a session ends.
 */
export function isAdapterClosedError(error: unknown): boolean {
    return error instanceof Error && error.message === "read error";
}
