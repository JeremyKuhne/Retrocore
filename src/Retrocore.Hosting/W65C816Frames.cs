// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.W65C816;

namespace Retrocore.Hosting;

/// <summary>
///  Copies W65C816 registers into debug frames.
/// </summary>
internal static class W65C816Frames
{
    // The W65C816Isa register order. PC here is the offset; the frame's program counter also includes PBR.
    private const int RegisterA = 0;
    private const int RegisterX = 1;
    private const int RegisterY = 2;
    private const int RegisterS = 3;
    private const int RegisterD = 4;
    private const int RegisterDBR = 5;
    private const int RegisterPBR = 6;
    private const int RegisterP = 7;
    private const int RegisterPC = 8;
    private const int RegisterE = 9;

    /// <summary>
    ///  Copies a W65C816's registers into a frame.
    /// </summary>
    /// <param name="registers">The registers.</param>
    /// <returns>The frame.</returns>
    internal static DebugFrame Of(in W65C816Registers registers)
    {
        DebugFrame frame = new()
        {
            ProgramCounter = ((uint)registers.ProgramBank << 16) | registers.ProgramCounter,
            StackPointer = registers.StackPointer
        };

        frame[RegisterA] = registers.Accumulator;
        frame[RegisterX] = registers.X;
        frame[RegisterY] = registers.Y;
        frame[RegisterS] = registers.StackPointer;
        frame[RegisterD] = registers.DirectPage;
        frame[RegisterDBR] = registers.DataBank;
        frame[RegisterPBR] = registers.ProgramBank;
        frame[RegisterP] = registers.Status;
        frame[RegisterPC] = registers.ProgramCounter;
        frame[RegisterE] = registers.Emulation ? 1u : 0u;
        return frame;
    }
}
