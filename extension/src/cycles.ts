// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

export interface CycleLine { path: string; line: number; cycles: number; }

export function groupCycleLines(lines: CycleLine[]): Map<string, Map<number, CycleLine[]>> {
    const groups = new Map<string, Map<number, CycleLine[]>>();
    for (const line of lines) {
        const path = line.path.toLowerCase();
        let counts = groups.get(path);
        if (counts === undefined) { counts = new Map(); groups.set(path, counts); }
        const count = Math.min(line.cycles, 1000);
        let group = counts.get(count);
        if (group === undefined) { group = []; counts.set(count, group); }
        group.push(line);
    }
    return groups;
}

/** A session's source cycle counts: its lines' and its calls'. */
export interface SessionCycleCounts { lines: CycleLine[]; calls: CycleLine[] }

/**
 * Each session's source cycle counts, the latest its debug host sent, so that the editors show those of the session
 * the screen shows, and its own again when the screen moves back to it.
 */
export class SessionCycles<Session> {
    private readonly counts = new Map<Session, SessionCycleCounts>();

    /** Keeps the counts a session's host sent. */
    set(session: Session, counts: SessionCycleCounts): void { this.counts.set(session, counts); }

    /** Gets a session's counts, or none for no session or one that sent none. */
    get(session: Session | undefined): SessionCycleCounts {
        return (session === undefined ? undefined : this.counts.get(session)) ?? { lines: [], calls: [] };
    }

    /** Forgets a session's counts, as it clears them or ends. */
    clear(session: Session): void { this.counts.delete(session); }
}
