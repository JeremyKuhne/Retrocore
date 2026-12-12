// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M68000;

namespace Retrocore.Machines.Lisa;

/// <summary>
///  The Lisa: the 68000 on the <see cref="LisaBus"/>, held in reset until the I/O board's COP turns the power on.
/// </summary>
/// <remarks>
///  <para>
///   As in MAME (<c>lisa.cpp</c>), the 68000 waits in reset from power-up until the COP switches the power on, takes
///   its reset exception then, and waits in reset again while the power is off. The boards run from power-up, in
///   step with the 68000: before each of its bus cycles or internal slots, they run to the clock it starts at.
///  </para>
/// </remarks>
public sealed class LisaMachine
{
    /// <summary>
    ///  The 68000's clocks a second: the 20.37504 MHz crystal over 4.
    /// </summary>
    public const ulong ClocksPerSecond = 5_093_760;

    private ulong _clock;
    private ulong _start;
    private bool _running;

    /// <summary>
    ///  Creates the machine, at power-up.
    /// </summary>
    /// <param name="bootRom">The 16K boot ROM, high byte first, copied.</param>
    /// <param name="videoProm">The 256-byte video state PROM (see <see cref="LisaVideo"/>).</param>
    /// <param name="copRom">The COPs' 1K firmware, 341-0064A (see <see cref="LisaCops"/>).</param>
    /// <param name="floppyRom">
    ///  The floppy disk controller's 4K program ROM (see <see cref="LisaFloppyController"/>).
    /// </param>
    /// <param name="floppyStateProm">The floppy disk controller's 256-byte disk state machine PROM, 341-0172-A.</param>
    /// <param name="ramSize">The size of main memory, a multiple of 512 bytes up to 2 MB; 1 MB by default.</param>
    /// <exception cref="ArgumentException">A ROM or PROM is the wrong size (see <see cref="LisaBus"/>).</exception>
    /// <exception cref="ArgumentOutOfRangeException"><paramref name="ramSize"/> is out of range.</exception>
    public LisaMachine(
        ReadOnlySpan<byte> bootRom,
        ReadOnlySpan<byte> videoProm,
        ReadOnlySpan<byte> copRom,
        ReadOnlySpan<byte> floppyRom,
        ReadOnlySpan<byte> floppyStateProm,
        int ramSize = 0x10_0000)
    {
        Bus = new LisaBus(bootRom, videoProm, copRom, floppyRom, floppyStateProm, ramSize);
        Processor = new M68000Processor<LisaBus>(Bus);
    }

    /// <summary>
    ///  Gets the boards.
    /// </summary>
    public LisaBus Bus { get; }

    /// <summary>
    ///  Gets the 68000.
    /// </summary>
    public M68000Processor<LisaBus> Processor { get; }

    /// <summary>
    ///  Gets the clock, in 68000 clocks since power-up, the next step starts at. The boards run to it at the start of
    ///  that step, or at the end of <see cref="RunTo"/>.
    /// </summary>
    public ulong Clock => _clock;

    /// <summary>
    ///  Gets whether the 68000 is running: the power is on, and it has left reset.
    /// </summary>
    public bool IsRunning => _running;

    /// <summary>
    ///  Runs the boards to <see cref="Clock"/>, then the 68000 one bus cycle or internal slot, or, while the power is
    ///  off, moves the clock on to the end of the COPs' next cycle.
    /// </summary>
    public void Step()
    {
        Bus.RunTo(_clock);
        if (!Bus.Cops.PowerOn)
        {
            // The boards have run to the clock, so the COP's next cycle ends after it.
            _running = false;
            _clock = Bus.Cops.NextCycleClock;
            return;
        }

        if (!_running)
        {
            // The 68000 leaves reset in step with the memory cycles (see LisaBus).
            _clock += (LisaBus.MemoryCycleClocks - (_clock % LisaBus.MemoryCycleClocks)) % LisaBus.MemoryCycleClocks;
            Bus.RunTo(_clock);
            Bus.Reset();
            Processor.Reset();
            _start = _clock - Processor.Clocks;
            _running = true;
        }

        Processor.InterruptLevel = Bus.InterruptLevel;
        Processor.Step();
        _clock = _start + Processor.Clocks;
    }

    /// <summary>
    ///  Runs the machine until its clock reaches <paramref name="clocks"/>, and the boards to its clock.
    /// </summary>
    /// <param name="clocks">The 68000 clocks since power-up to run to.</param>
    public void RunTo(ulong clocks)
    {
        while (_clock < clocks)
        {
            Step();
        }

        Bus.RunTo(_clock);
    }
}
