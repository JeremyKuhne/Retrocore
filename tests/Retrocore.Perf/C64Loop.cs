// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Commodore.C64;

namespace Retrocore.Perf;

/// <summary>
///  A 64, which has no debug target: its machine itself, on the dumps the tests use.
/// </summary>
/// <param name="roms">The ROMs.</param>
internal sealed class C64Loop(C64Roms roms) : MachineLoop
{
    private readonly C64Machine _machine = new(roms);

    /// <inheritdoc/>
    internal override ulong CycleCount => _machine.Processor.CycleCount;

    /// <inheritdoc/>
    internal override int ClockHertz => (int)_machine.CpuHertz;

    /// <inheritdoc/>
    internal override void Run(int cycles) => _machine.Run((ulong)cycles);

    /// <inheritdoc/>
    internal override void Step() => _machine.StepCycle();

    /// <inheritdoc/>
    internal override void Key(char key) => ((IMachine)_machine).QueueKey((byte)key);

    /// <inheritdoc/>
    internal override string[] Rows() => _machine.ReadTextScreen();

    /// <inheritdoc/>
    internal override byte Peek(ushort address) => ((IMachine)_machine).Peek(address);

    /// <inheritdoc/>
    internal override byte[] Picture()
    {
        VicII video = _machine.Vic;
        byte[] pixels = new byte[video.Width * video.Height * 4];
        video.Render(pixels, scanned: true);
        return pixels;
    }
}
