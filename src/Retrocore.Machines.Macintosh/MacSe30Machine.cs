// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M68030;

namespace Retrocore.Machines.Macintosh;

/// <summary>
///  The Macintosh SE/30 of 1989: the 68030 and the 68882 at 15.6672 MHz on the <see cref="MacSe30Bus"/>, with its
///  memory, video, sound, clock, keyboard, mouse, disk drives, serial ports and SCSI port.
/// </summary>
/// <remarks>
///  <para>
///   Designed from the documents of <c>docs/MacintoshHardware.md</c>. A step (<see cref="Step"/>) is an instruction or
///   the start of an exception, and time is counted in the 68030's clocks. The devices run to the clock a step starts
///   at, and during it to that of each access to one.
///  </para>
/// </remarks>
public sealed class MacSe30Machine
{
    /// <summary>
    ///  The 68030's clocks a second.
    /// </summary>
    public const ulong ClocksPerSecond = ClocksPerClassicClock * MacintoshMachine.ClocksPerSecond;

    /// <summary>
    ///  The 68030's clocks in one of a classic Macintosh's 68000, which the parts they share are timed by.
    /// </summary>
    internal const ulong ClocksPerClassicClock = 2;

    /// <summary>
    ///  Creates the machine at power-up, its 68030 about to take its reset.
    /// </summary>
    /// <param name="rom">The ROM, 256K, copied.</param>
    /// <param name="videoRom">The video's declaration ROM, 8K, copied.</param>
    /// <param name="transceiver">The firmware of the Apple Desktop Bus transceiver, 1K, copied.</param>
    /// <param name="ramSize">The size of main memory, in bytes: one of <see cref="MacSe30Bus.RamSizes"/>.</param>
    /// <exception cref="ArgumentException">A ROM isn't its size.</exception>
    /// <exception cref="ArgumentOutOfRangeException"><paramref name="ramSize"/> is another size.</exception>
    public MacSe30Machine(
        ReadOnlySpan<byte> rom,
        ReadOnlySpan<byte> videoRom,
        ReadOnlySpan<byte> transceiver,
        int ramSize = 4 << 20)
    {
        Bus = new(rom, videoRom, transceiver, ramSize);
        Processor = new(Bus, Coprocessor) { DevicesReset = Bus.Reset };
        Bus.Processor = Processor;
        Processor.Reset();
    }

    /// <summary>
    ///  Gets the logic board.
    /// </summary>
    public MacSe30Bus Bus { get; }

    /// <summary>
    ///  Gets the 68030.
    /// </summary>
    public M68030Processor<MacSe30Bus> Processor { get; }

    /// <summary>
    ///  Gets the 68882.
    /// </summary>
    public M68882 Coprocessor { get; } = new();

    /// <summary>
    ///  Gets the 68030's clocks since power-up.
    /// </summary>
    public ulong Clock => Processor.Clocks;

    /// <summary>
    ///  Runs the board to <see cref="Clock"/>, then one step of the 68030.
    /// </summary>
    public void Step()
    {
        Bus.RunTo(Processor.Clocks);
        int level = Bus.InterruptLevel;
        if (level != Processor.InterruptLevel) { Processor.InterruptLevel = level; }
        Processor.Step();
    }

    /// <summary>
    ///  Runs the machine until its clock reaches <paramref name="clocks"/>, and the board to its clock.
    /// </summary>
    /// <param name="clocks">The 68030's clocks since power-up to run to.</param>
    public void RunTo(ulong clocks)
    {
        while (Processor.Clocks < clocks) { Step(); }
        Bus.RunTo(Processor.Clocks);
    }

    /// <summary>
    ///  Runs a number of the 68030's clocks: steps until the clock has moved on by at least that many.
    /// </summary>
    /// <param name="cycles">The clocks.</param>
    public void Run(ulong cycles)
    {
        ulong end = Processor.Clocks + cycles;
        while (Processor.Clocks < end) { Step(); }
    }

    /// <summary>
    ///  Presses the reset switch: the devices and the coprocessor reset, and the 68030 takes its reset exception.
    /// </summary>
    public void PressReset()
    {
        Bus.Reset();
        Processor.Reset();
    }
}
