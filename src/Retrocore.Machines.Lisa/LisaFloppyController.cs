// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6502;
using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Lisa;

/// <summary>
///  The I/O board's floppy disk controller: a 6504 running its program ROM, with 1K of RAM it shares with the 68000
///  and two LS259 latches that drive the drives and signal the 68000.
/// </summary>
/// <remarks>
///  <para>
///   The 6504 runs at 2 MHz, from the controller's own 16 MHz oscillator, as in MAME. The 68000 sees the RAM on the
///   low byte of the bus at <c>$FCC000</c>-<c>$FCC7FF</c>, a byte every two addresses; while the 6504 holds DIS, the
///   controller doesn't answer, and the 68000's bus timer ends the cycle with a bus error (the manual, 6.2.2).
///  </para>
///  <para>
///   The latches (MAME's <c>lisafdc.cpp</c>, and the manual, 6.2.5-6.2.6): 0-3 the stepper phases PH0-PH3, 4 HDS,
///   5 the state machine's clock enable, 6-7 its PROM's A2 and A3 (and WRQ), 8-9 the drive selects, 10-11 the
///   motors, 12 DIS, 14 DSKDIAG, which the parallel port VIA reads on PB6, and 15 FDIR, which the keyboard VIA reads
///   on PB4 and which requests an interrupt at level 1. The disk state machine isn't emulated yet; its data latch
///   reads 0, as MAME's, which has none.
///  </para>
/// </remarks>
public sealed class LisaFloppyController
{
    /// <summary>
    ///  The program ROM's size.
    /// </summary>
    public const int RomSize = 0x1000;

    /// <summary>
    ///  The shared RAM's size.
    /// </summary>
    public const int RamSize = 0x400;

    /// <summary>
    ///  The latch that holds DIS, which shuts the 68000 out of the shared RAM.
    /// </summary>
    public const int DisableLatch = 12;

    /// <summary>
    ///  The latch that holds DSKDIAG.
    /// </summary>
    public const int DiagnosticLatch = 14;

    /// <summary>
    ///  The latch that holds FDIR, the interrupt request.
    /// </summary>
    public const int InterruptLatch = 15;

    // A 6504 cycle is 8 periods of 16 MHz and a 68000 clock 4 of 20.37504 MHz: 39,795/15,625 clocks.
    private const ulong ClocksPerCycleNumerator = 39_795;
    private const ulong ClocksPerCycleDenominator = 15_625;

    private readonly byte[] _rom;
    private readonly byte[] _ram = new byte[RamSize];
    private readonly Via6522 _keyboardVia;
    private readonly Via6522 _parallelVia;

    /// <summary>
    ///  Creates the controller at power-up, its 6504 starting its reset sequence and its RAM holding <c>$FF</c>, as
    ///  MAME's does (the program reads a byte of it before writing it).
    /// </summary>
    /// <param name="rom">The 4K program ROM, copied.</param>
    /// <param name="keyboardVia">The keyboard VIA, which reads FDIR on PB4.</param>
    /// <param name="parallelVia">The parallel port VIA, which reads DSKDIAG on PB6.</param>
    /// <exception cref="ArgumentException"><paramref name="rom"/> is not 4K.</exception>
    public LisaFloppyController(ReadOnlySpan<byte> rom, Via6522 keyboardVia, Via6522 parallelVia)
    {
        if (rom.Length != RomSize)
        {
            throw new ArgumentException("The floppy disk controller's ROM is 4K.", nameof(rom));
        }

        ArgumentNullException.ThrowIfNull(keyboardVia);
        ArgumentNullException.ThrowIfNull(parallelVia);
        _rom = rom.ToArray();
        _keyboardVia = keyboardVia;
        _parallelVia = parallelVia;
        _ram.AsSpan().Fill(0xFF);
        Processor = new Processor<LisaFloppyBus>(new LisaFloppyBus(this));
        UpdateOutputs();
        Processor.Reset();
    }

    /// <summary>
    ///  Gets the 6504.
    /// </summary>
    public Processor<LisaFloppyBus> Processor { get; }

    /// <summary>
    ///  Gets the shared RAM.
    /// </summary>
    public Span<byte> Ram => _ram;

    /// <summary>
    ///  Gets the program ROM.
    /// </summary>
    public ReadOnlySpan<byte> Rom => _rom;

    /// <summary>
    ///  Gets the latches, latch n in bit n.
    /// </summary>
    public ushort Latches { get; private set; }

    /// <summary>
    ///  Gets whether DIS shuts the 68000 out of the shared RAM.
    /// </summary>
    public bool IsDisabled => (Latches & (1 << DisableLatch)) != 0;

    /// <summary>
    ///  Gets whether FDIR requests an interrupt.
    /// </summary>
    public bool InterruptRequest => (Latches & (1 << InterruptLatch)) != 0;

    /// <summary>
    ///  Gets the disk state machine's data latch, which a read of the latches returns; 0 until the state machine is
    ///  emulated.
    /// </summary>
    public byte DataLatch { get; }

    /// <summary>
    ///  Gets the 6504 cycles run since power-up.
    /// </summary>
    public ulong Cycles => Processor.CycleCount;

    /// <summary>
    ///  Gets the 68000 clock the next 6504 cycle ends at.
    /// </summary>
    public ulong NextCycleClock =>
        (((Cycles + 1) * ClocksPerCycleNumerator) + ClocksPerCycleDenominator - 1) / ClocksPerCycleDenominator;

    /// <summary>
    ///  Runs the 6504 one cycle, the one ending at <see cref="NextCycleClock"/>.
    /// </summary>
    public void Step() => Processor.StepCycle();

    /// <summary>
    ///  Reads the shared RAM for the 68000.
    /// </summary>
    /// <param name="index">The byte, 0-1023.</param>
    /// <param name="value">The byte read.</param>
    /// <returns>Whether the controller answered: not while DIS is set.</returns>
    public bool TryRead(int index, out byte value)
    {
        value = IsDisabled ? (byte)0 : _ram[index & (RamSize - 1)];
        return !IsDisabled;
    }

    /// <summary>
    ///  Writes the shared RAM for the 68000.
    /// </summary>
    /// <param name="index">The byte, 0-1023.</param>
    /// <param name="value">The byte to write.</param>
    /// <returns>Whether the controller answered: not while DIS is set.</returns>
    public bool TryWrite(int index, byte value)
    {
        if (IsDisabled)
        {
            return false;
        }

        _ram[index & (RamSize - 1)] = value;
        return true;
    }

    /// <summary>
    ///  Sets or clears a latch.
    /// </summary>
    /// <param name="latch">The latch, 0-15.</param>
    /// <param name="value">Its new level.</param>
    internal void SetLatch(int latch, bool value)
    {
        ushort latches = value ? (ushort)(Latches | (1 << latch)) : (ushort)(Latches & ~(1 << latch));
        if (latches != Latches)
        {
            Latches = latches;
            UpdateOutputs();
        }
    }

    private void UpdateOutputs()
    {
        SetPortBInput(_keyboardVia, 0x10, InterruptRequest);
        SetPortBInput(_parallelVia, 0x40, (Latches & (1 << DiagnosticLatch)) != 0);
    }

    private static void SetPortBInput(Via6522 via, byte bit, bool level)
    {
        byte value = level ? (byte)(via.PortBInput | bit) : (byte)(via.PortBInput & ~bit);
        if (via.PortBInput != value)
        {
            via.PortBInput = value;
        }
    }
}
