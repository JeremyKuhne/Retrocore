// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Debug;

/// <summary>
///  A call or interrupt in progress.
/// </summary>
/// <param name="Identity">Its identity, unique for the session's life.</param>
/// <param name="Caller">The caller's registers at the call.</param>
/// <param name="Return">Where it returns.</param>
/// <param name="Base">The stack pointer just after its push.</param>
/// <param name="Stack">The stack it is on.</param>
/// <param name="Slot">Where its return address is.</param>
/// <param name="Interrupt">
///  Whether an interrupt pushed it, or the 6502's <c>BRK</c>, which stacks as one; other software interrupts count as
///  calls.
/// </param>
internal readonly record struct CallFrame(
    ulong Identity,
    DebugFrame Caller,
    ushort Return,
    int Base,
    int Stack,
    int Slot,
    bool Interrupt);
