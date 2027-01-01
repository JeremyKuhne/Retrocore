// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// The .NET runtime the host needs. No VS Code here, so node's tests run it.

/** The major.minor version of .NET that Retrocore.Debug is built for. */
export const runtimeVersion = "11.0";

/**
 * Whether what `dotnet --list-runtimes` printed has a runtime the host runs on: its own major version, any minor, but
 * not a preview of the first, which is older than the one the host is built for.
 */
export function runsHost(runtimes: string): boolean {
    const major = runtimeVersion.split(".")[0];
    return runtimes.split(/\r?\n/).some(line => line.startsWith(`Microsoft.NETCore.App ${major}.`)
        && !line.startsWith(`Microsoft.NETCore.App ${runtimeVersion}.0-`));
}
