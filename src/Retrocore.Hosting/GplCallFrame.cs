// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A call <see cref="GplCallStack"/> follows.
/// </summary>
/// <param name="Identity">The frame's identity for the session's life.</param>
/// <param name="Caller">The caller's registers at the call.</param>
/// <param name="Slot">Where on the subroutine stack its return address is.</param>
/// <param name="Parse">
///  Whether <c>PARSE</c> made it, whose address on the stack is its operand's, with the first bit set.
/// </param>
/// <param name="Suspended">
///  The word there when the stack pointer was put below it, while it stays below; null while the frame is active.
/// </param>
internal readonly record struct GplCallFrame(
    ulong Identity,
    DebugFrame Caller,
    int Slot,
    bool Parse,
    ushort? Suspended = null);
