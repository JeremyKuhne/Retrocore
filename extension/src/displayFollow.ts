// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

/**
 * Whether the screen shows a session's frame: the session it shows, any while it shows none, or the session VS Code
 * makes active, unless the one shown is ending. With two machines running at once, the screen so stays on one,
 * rather than moving with every frame each sends, until VS Code makes the other active (as choosing it in the Call
 * Stack view does; a pause beside a machine running does not) or the one shown ends.
 */
export function showsFrame<Session>(shown: Session | undefined, from: Session, active: Session | undefined,
    shownEnding = false): boolean {
    return shown === undefined || from === shown || (from === active && !shownEnding);
}

/**
 * Whether the screen moves to the session VS Code makes active, showing its last frame: not while it shows none, as
 * after its session ended (it keeps Machine off until a frame comes), nor while the session it shows is ending, so
 * that its end still shows Machine off.
 */
export function movesToActive<Session>(shown: Session | undefined, active: Session | undefined,
    shownEnding: boolean): boolean {
    return shown !== undefined && active !== undefined && active !== shown && !shownEnding;
}
