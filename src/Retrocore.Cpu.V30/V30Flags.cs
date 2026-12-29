// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.V30;

/// <summary>
///  The flag the V30 adds to the 8086's.
/// </summary>
public static class V30Flags
{
    /// <summary>
    ///  MD, the mode flag, in the bit the 8086 always reads as one: set while the processor runs its own instructions,
    ///  and clear while it runs the 8080's.
    /// </summary>
    public const I8086Flags Native = (I8086Flags)0x8000;
}
