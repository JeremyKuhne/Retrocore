// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6800;

namespace Retrocore.Hosting;

/// <summary>
///  Copies 6800 registers into debug frames.
/// </summary>
internal static class M6800Frames
{
    /// <summary>
    ///  Copies a 6800's registers into a frame, in the order the instruction-set description lists them: A, B, X, S,
    ///  CC, PC.
    /// </summary>
    /// <param name="registers">The registers.</param>
    /// <returns>The frame.</returns>
    internal static DebugFrame Of(M6800Registers registers)
    {
        DebugFrame frame = new()
        {
            ProgramCounter = registers.PC,
            StackPointer = registers.S
        };

        ReadOnlySpan<ushort> values = [registers.A, registers.B, registers.X, registers.S, registers.CC, registers.PC];
        for (int index = 0; index < values.Length; index++) { frame[index] = values[index]; }
        return frame;
    }
}
