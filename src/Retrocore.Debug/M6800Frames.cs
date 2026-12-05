// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6800;

namespace Retrocore.Debug;

/// <summary>
///  Copies MC6800 registers into debug frames.
/// </summary>
internal static class M6800Frames
{
    /// <summary>
    ///  Copies the MC6800's registers into a frame.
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

        frame[0] = registers.A;
        frame[1] = registers.B;
        frame[2] = registers.X;
        frame[3] = registers.S;
        frame[4] = registers.CC;
        frame[5] = registers.PC;
        return frame;
    }
}
