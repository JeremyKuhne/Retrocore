// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

/** A request that holds a key down on a machine's keyboard or lets it go, and its arguments. */
export interface HeldKeyRequest { command: string; args: Record<string, unknown> }

/**
 * The request a machine whose keys the screen holds takes for one of them, or for every key let go without one, or
 * undefined for a machine whose keys are typed: the Model II's keys go by name, the Apple IIgs's, the Macintosh's,
 * the Atari ST's, the IBM PC's, the PCjr's and the Tandy 1000's by code, and those of the Alto's keyset and
 * the CX5M's music keyboard, whose computers' keys are typed, by place.
 */
export function heldKeyRequest(machine: unknown, key?: { key: string; pressed: boolean }): HeldKeyRequest | undefined {
    if (machine === "trs80-model2") return { command: "trs80m2/key", args: key === undefined ? { releaseAll: true } : { ...key } };
    const command = machine === "apple2gs" ? "apple2gs/key"
        : machine === "mac128k" || machine === "mac512k" || machine === "macplus" || machine === "macse" ? "mac/key"
        : machine === "atarist" ? "atarist/key"
        : machine === "ibmpc" || machine === "pcjr" ? "ibmpc/key"
        : machine === "tandy1000" ? "tandy1000/key"
        : machine === "alto" ? "alto/keyset"
        : machine === "msx" ? "msx/music"
        : undefined;
    if (command === undefined || (key !== undefined && !/^\d+$/.test(key.key))) return undefined;
    return {
        command,
        args: key === undefined ? { releaseAll: true } : { code: Number(key.key), pressed: key.pressed }
    };
}

/**
 * The keys the screen holds down, and the debug session each went to. The screen can move to another
 * session (displayFollow.ts), so a key let go after it moves would otherwise go to that one, which does not have it
 * down, and stay down on the session it left.
 */
export class HeldMatrixKeys<Session> {
    private session: Session | undefined;
    private readonly keys = new Set<string>();

    /** Notes a key held down on the session the screen shows, which is where it is sent. */
    press(session: Session, key: string): void {
        if (this.session !== session) {
            this.session = session;
            this.keys.clear();
        }
        this.keys.add(key);
    }

    /**
     * Notes a key let go, returning whether its release goes to the session: only one that has it down, so a key held
     * before the screen moved, already let go there, sends nothing.
     */
    release(session: Session, key: string): boolean {
        return this.session === session && this.keys.delete(key);
    }

    /**
     * The screen shows a session, or none as it closes: returns the session the keys held must all be let go on, if it
     * was another with keys down, and forgets them.
     */
    show(session: Session | undefined): Session | undefined {
        if (this.session === session) return undefined;
        const left = this.keys.size !== 0 ? this.session : undefined;
        this.session = undefined;
        this.keys.clear();
        return left;
    }

    /** A session ended: its keys went with it. */
    ended(session: Session): void {
        if (this.session !== session) return;
        this.session = undefined;
        this.keys.clear();
    }
}

/**
 * Where a key the screen holds or lets go goes: the session it is sent to, or undefined to send nothing. Only a
 * session showing a machine whose keys are held in the latest frame the screen showed, as the page judges by the same
 * frames, gets the screen's keys, and a key let go goes only to the session that has it down.
 */
export function routeMatrixKey<Session>(held: HeldMatrixKeys<Session>, session: Session | undefined, machine: unknown,
    key: { key: string; pressed: boolean }): Session | undefined {
    if (session === undefined || heldKeyRequest(machine, key) === undefined) return undefined;
    if (key.pressed) {
        held.press(session, key.key);
        return session;
    }

    return held.release(session, key.key) ? session : undefined;
}
