// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.W65C816;

/// <summary>
///  The W65C816's stack addressing exceptions in emulation mode.
/// </summary>
internal static class W65C816Stack
{
    /// <summary>
    ///  Gets whether the instruction uses full-width S to access bytes before normalizing S at retirement.
    /// </summary>
    /// <param name="opcode">The executed instruction.</param>
    /// <returns>Whether the stack accesses are linear even in emulation mode.</returns>
    internal static bool UsesLinearAddressing(byte opcode) =>
        // WDC §7.1 lists the multibyte exceptions; the pinned AB trace also shows a full-width PLB pull.
        opcode is 0x0B or 0x22 or 0x2B or 0x62 or 0x6B or 0xAB or 0xD4 or 0xF4 or 0xFC;
}
