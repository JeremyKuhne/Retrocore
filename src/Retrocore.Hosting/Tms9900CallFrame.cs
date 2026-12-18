// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A call or interrupt <see cref="Tms9900CallStack"/> follows.
/// </summary>
/// <param name="Identity">The frame's identity for the session's life.</param>
/// <param name="Caller">The caller's registers at the call.</param>
/// <param name="Return">Where the call returns, as the register that keeps it said at the call.</param>
/// <param name="Workspace">The workspace the called routine runs in.</param>
/// <param name="Linked">Whether <c>BL</c> made it, which returns by <c>B</c>, rather than by <c>RTWP</c>.</param>
/// <param name="Interrupt">Whether an interrupt or LOAD made it.</param>
internal readonly record struct Tms9900CallFrame(
    ulong Identity,
    DebugFrame Caller,
    uint Return,
    ushort Workspace,
    bool Linked,
    bool Interrupt);
