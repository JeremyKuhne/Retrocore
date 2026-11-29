// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

/** Adds test-only defaults without overriding launch or saved per-kind choices. */
export function withTestMediaDefaults<T extends object>(configuration: T, environment: NodeJS.ProcessEnv = process.env) {
    const saved = "mediaSpeedDefaults" in configuration ? configuration.mediaSpeedDefaults : undefined;
    if (saved !== undefined && (saved === null || typeof saved !== "object" || Array.isArray(saved))) {
        throw new Error("mediaSpeedDefaults must be an object.");
    }

    const mode = (name: string): string => {
        const value = environment[name] ?? "skip";
        if (value !== "normal" && value !== "fast" && value !== "skip") throw new Error(`${name} must be normal, fast or skip.`);
        return value;
    };
    return {
        ...configuration,
        mediaSpeedDefaults: {
            tape: mode("RETROCORE_DAP_TAPE_SPEED"),
            disk: mode("RETROCORE_DAP_DISK_SPEED"),
            ...saved
        }
    };
}
