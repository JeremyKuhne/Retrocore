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
/// <param name="Top">
///  The stack pointer once its return address is popped, as its return leaves it: what an interrupt stacked under the
///  return address, as the 6502's P, is below it.
/// </param>
/// <param name="Stack">The stack it is on.</param>
/// <param name="Slot">Where its return address is.</param>
/// <param name="Interrupt">
///  Whether an interrupt pushed it, or the 6502's <c>BRK</c>, which stacks as one; other software interrupts count as
///  calls.
/// </param>
/// <param name="Pulled">
///  Whether pulls have taken the stack pointer from its base to below its top, short of popping the whole return
///  address: P that an interrupt stacked under it, or part of the address. A push back to its base, or a load of the
///  stack pointer on its stack that moves it, clears it.
/// </param>
internal readonly record struct CallFrame(
    ulong Identity,
    DebugFrame Caller,
    ushort Return,
    int Base,
    int Top,
    int Stack,
    int Slot,
    bool Interrupt,
    bool Pulled = false);
