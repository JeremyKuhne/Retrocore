// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.W65C816;

namespace Retrocore.Machines.Apple2gs;

/// <summary>
///  The Apple IIgs: a 65C816 on the <see cref="Apple2gsBus"/>, so far with its memory and time but not its devices.
/// </summary>
/// <remarks>
///  <para>
///   Built in the phases of <c>docs/backlog/AppleIIgs.md</c>. A step is one processor clock, whose length in
///   <see cref="Apple2gsClock"/> periods the bus gives.
///  </para>
/// </remarks>
public sealed class Apple2gsMachine
{
    // RESB is held for at least two clocks.
    private const int ResetClocks = 2;

    /// <summary>
    ///  Creates the machine at power-up, its processor about to take its reset.
    /// </summary>
    /// <param name="version">The ROM, which chooses the logic board.</param>
    /// <param name="rom">The ROM's image (see <see cref="Apple2gsBus"/>).</param>
    /// <param name="expansion">The memory expansion card's RAM in bytes.</param>
    public Apple2gsMachine(Apple2gsRomVersion version, ReadOnlySpan<byte> rom, int expansion = 0)
    {
        Bus = new(version, rom, expansion);
        Processor = new(Bus);
        Reset();
    }

    /// <summary>
    ///  Gets the memory, the registers and the time.
    /// </summary>
    public Apple2gsBus Bus { get; }

    /// <summary>
    ///  Gets the 65C816 as a debugger sees it.
    /// </summary>
    public ICpuDebugView Cpu => Processor;

    /// <summary>
    ///  Gets the 65C816.
    /// </summary>
    internal W65C816Processor<Apple2gsBus> Processor { get; }

    /// <summary>
    ///  Resets the processor and the registers, as Control-Reset does, keeping the RAM.
    /// </summary>
    public void Reset()
    {
        Bus.Reset();
        Processor.ResetAsserted = true;
        for (int clock = 0; clock < ResetClocks; clock++) { StepCycle(); }
        Processor.ResetAsserted = false;
    }

    /// <summary>
    ///  Runs one processor clock.
    /// </summary>
    public void StepCycle()
    {
        Bus.BeginClock();
        Processor.StepCycle();
        Bus.EndClock();
    }
}