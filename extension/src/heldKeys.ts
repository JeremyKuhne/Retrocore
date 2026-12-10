// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

/**
 * The Model II's keys the screen holds down, and the debug session each went to. The screen shows whichever session
 * sent the latest frame, so a key let go after the screen moves to another session would otherwise go to that one,
 * which does not have it down, and stay down on the session it left.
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
 * session whose latest frame shows a Model II, as the page judges by the same frames, gets the screen's keys, and a key
 * let go goes only to the session that has it down.
 */
export function routeMatrixKey<Session>(held: HeldMatrixKeys<Session>, session: Session | undefined, machine: unknown,
    key: { key: string; pressed: boolean }): Session | undefined {
    if (session === undefined || machine !== "trs80-model2") return undefined;
    if (key.pressed) {
        held.press(session, key.key);
        return session;
    }

    return held.release(session, key.key) ? session : undefined;
}
