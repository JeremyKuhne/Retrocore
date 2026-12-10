// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

/**
 * Whether the screen shows a session's frame: the session it shows, any while it shows none, or the session VS Code
 * makes active. With two machines running at once, the screen so stays on one, rather than moving with every frame
 * each sends, until VS Code makes the other active (choosing it in the Call Stack view, or stopping in it) or the one
 * shown ends.
 */
export function showsFrame<Session>(shown: Session | undefined, from: Session, active: Session | undefined): boolean {
    return shown === undefined || from === shown || from === active;
}
