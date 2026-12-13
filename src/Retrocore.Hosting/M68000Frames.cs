// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M68000;

namespace Retrocore.Hosting;

/// <summary>
///  Copies 68000 registers into debug frames.
/// </summary>
internal static class M68000Frames
{
    /// <summary>
    ///  The mask of the 68000's 24 address lines, which a stack pointer's address keeps.
    /// </summary>
    internal const int AddressMask = 0xFF_FFFF;

    /// <summary>
    ///  Copies a 68000's registers into a frame, in the order the instruction-set description lists them: D0-D7,
    ///  A0-A7 (A7 the active stack pointer), USP, SSP, PC, SR and CCR. The frame's stack pointer is A7's address.
    /// </summary>
    /// <param name="registers">The registers.</param>
    /// <returns>The frame.</returns>
    internal static DebugFrame Of(in M68000Registers registers)
    {
        DebugFrame frame = new()
        {
            ProgramCounter = registers.ProgramCounter & AddressMask,
            StackPointer = (int)(registers.A7 & AddressMask)
        };

        ReadOnlySpan<uint> values =
        [
            registers.D0, registers.D1, registers.D2, registers.D3,
            registers.D4, registers.D5, registers.D6, registers.D7,
            registers.A0, registers.A1, registers.A2, registers.A3,
            registers.A4, registers.A5, registers.A6, registers.A7,
            registers.UserStackPointer, registers.SupervisorStackPointer, registers.ProgramCounter,
            registers.StatusRegister, (uint)(registers.StatusRegister & 0xFF)
        ];

        for (int index = 0; index < values.Length; index++) { frame[index] = values[index]; }
        return frame;
    }
}
