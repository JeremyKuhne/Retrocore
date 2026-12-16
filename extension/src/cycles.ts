// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

export interface CycleLine { path: string; line: number; cycles: number; }

/** Whether a value is a source line's cycle count, as the debug host sends it. */
export function isCycleLine(value: unknown): value is CycleLine {
    return typeof value === "object" && value !== null
        && "path" in value && typeof value.path === "string"
        && "line" in value && typeof value.line === "number" && Number.isInteger(value.line) && value.line > 0
        && "cycles" in value && typeof value.cycles === "number" && Number.isSafeInteger(value.cycles) && value.cycles >= 0;
}

/**
 * The counts in a retro/cycles event's body or its request's reply: its lines, its calls and the machine's cycle count
 * then, leaving out what is not counts.
 */
export function cycleCounts(body: unknown): SessionCycleCounts {
    const field = (name: string): unknown => typeof body === "object" && body !== null && name in body
        ? (body as Record<string, unknown>)[name] : undefined;
    const lines = field("lines");
    const calls = field("calls");
    const at = field("cycles");
    return {
        lines: Array.isArray(lines) && lines.every(isCycleLine) ? lines : [],
        calls: Array.isArray(calls) && calls.every(isCycleLine) ? calls : [],
        ...(typeof at === "number" && Number.isSafeInteger(at) ? { at } : {})
    };
}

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

/** A session's source cycle counts: its lines' and its calls', and the machine's cycle count when they were taken. */
export interface SessionCycleCounts { lines: CycleLine[]; calls: CycleLine[]; at?: number }

/**
 * Each session's source cycle counts, the latest its debug host sent, so that the editors show those of the session
 * the screen shows, and its own again when the screen moves back to it.
 */
export class SessionCycles<Session> {
    private readonly counts = new Map<Session, SessionCycleCounts>();

    // For each session asked to clear, how many of its clears have no reply yet, and whether it has sent counts since
    // the last reply or, with none before, the first ask.
    private readonly clearing = new Map<Session, { asked: number; sentSince: boolean }>();

    /** Keeps the counts a session's host sent. */
    set(session: Session, counts: SessionCycleCounts): void {
        this.counts.set(session, counts);
        const clearing = this.clearing.get(session);
        if (clearing !== undefined) clearing.sentSince = true;
    }

    /** Notes that a session is asked to clear its counts. */
    clearAsked(session: Session): void {
        const clearing = this.clearing.get(session);
        if (clearing === undefined) this.clearing.set(session, { asked: 1, sentSince: false });
        else clearing.asked++;
    }

    /** Gets a session's counts, or none for no session or one that sent none. */
    get(session: Session | undefined): SessionCycleCounts {
        return (session === undefined ? undefined : this.counts.get(session)) ?? { lines: [], calls: [] };
    }

    /** Notes that a clear asked failed, with no reply. */
    clearFailed(session: Session): void { this.replied(session); }

    /**
     * Takes the counts a clear's reply gives, as the host had them when it cleared, unless the session sent newer
     * since the last reply: a count sent after the clear can come before the reply, and the host sends counts only as
     * they change. Counts sent since are newer if the machine's cycle count is past the reply's; earlier counts always
     * give way, as a machine's cycle count can go back when a saved state is restored. A reply with no clear asked,
     * as for a session that has ended, changes nothing.
     */
    cleared(session: Session, counts: SessionCycleCounts): void {
        const clearing = this.replied(session);
        if (clearing === undefined) return;
        const kept = this.counts.get(session)?.at;
        if (clearing.sentSince && kept !== undefined && counts.at !== undefined && kept > counts.at) return;
        this.counts.set(session, counts);
    }

    // Counts a clear's reply, or its failure: what the session had sent since the last, and from here, none.
    private replied(session: Session): { asked: number; sentSince: boolean } | undefined {
        const clearing = this.clearing.get(session);
        if (clearing === undefined) return undefined;
        const before = { ...clearing };
        if (--clearing.asked === 0) this.clearing.delete(session);
        else clearing.sentSince = false;
        return before;
    }

    /** Forgets a session's counts, as it ends. */
    clear(session: Session): void {
        this.counts.delete(session);
        this.clearing.delete(session);
    }
}
