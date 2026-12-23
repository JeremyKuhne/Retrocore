// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A call or interrupt <see cref="AltoCallStack"/> follows.
/// </summary>
/// <param name="Identity">The frame's identity for the session's life.</param>
/// <param name="Caller">The caller's registers at the call, or the interrupted program's.</param>
/// <param name="Return">The word address the call puts in AC3, or the one interrupted.</param>
/// <param name="Base">AC2 at the call, which in BCPL is the caller's stack frame.</param>
/// <param name="Interrupt">Whether an interrupt made it.</param>
/// <param name="Vectored">The routine's word address, for a call through a vector in page 0; null for others.</param>
internal readonly record struct AltoCallFrame(
    ulong Identity,
    DebugFrame Caller,
    ushort Return,
    ushort Base,
    bool Interrupt,
    ushort? Vectored);
