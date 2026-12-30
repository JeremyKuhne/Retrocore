// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6502;
using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Lisa;

/// <summary>
///  The I/O board's floppy disk controller: a 6504 running its program ROM, with 1K of RAM it shares with the 68000,
///  two LS259 latches that drive the drive and signal the 68000, and the disk state machine that turns the drive's
///  bits into bytes.
/// </summary>
/// <remarks>
///  <para>
///   The 6504 runs at 2 MHz, from the controller's own 16 MHz oscillator, as in MAME. The 68000 sees the RAM on the low
///   byte of the bus at <c>$FCC000</c>-<c>$FCC7FF</c>, a byte every two addresses; while the 6504 holds DIS, the
///   controller doesn't answer, so a 68000 cycle waits for it, and the 68000's bus timer ends the cycle with a bus
///   error if DIS is still set after <see cref="LisaBus.BusTimeoutClocks"/> (the manual, 6.2.2).
///  </para>
///  <para>
///   The latches (MAME's <c>lisafdc.cpp</c>, and the manual, 6.2.5-6.2.6): 0-3 the stepper phases PH0-PH3, 4 HDS, 5
///   WRQ/, the drive's write request, asserted while the latch is set (MAME's notes call it the state machine's clock
///   enable), 6-7 its PROM's A2 and A3, 8-9 the drive selects, 10-11 the motors, 12 DIS, 14 DSKDIAG, which the parallel
///   port VIA reads on PB6, and 15 FDIR, which the keyboard VIA reads on PB4 and which requests an interrupt at level
///   1.
///  </para>
///  <para>
///   The Lisa 2's program (341-0290-B) drives a Sony 400K drive (<see cref="LisaSonyDrive"/>) through these: PH0-PH2
///   are its CA0-CA2 and PH3 its LSTRB, SEL is HDS inverted, latch 9 enables it, and a speed byte is shifted to the
///   board most significant bit first, on PH0, by pulses of latch 11. The program reads the register numbers MAME gives
///   the Macintosh's drive this way: it probes register 7 (drive there) and 6 (two sides) at start-up, starts the motor
///   with 2, steps with 1 after setting the direction with 0 or 4, and ejects with 7.
///  </para>
///  <para>
///   The disk state machine is a 256-byte PROM (341-0172-A), a latch of its state and an LS323 shift register, clocked
///   at 4 MHz, two clocks a 6504 cycle. It runs whatever latch 5 holds: the program sets latch 5 (WRQ/) only to write
///   (at <c>$1538</c>, clearing it at <c>$1BD9</c>) and reads with it clear. Its PROM is the Disk II's 341-0028 but for
///   the write columns (A3 set), where it shifts (A2 clear) and loads (A2 set) at other states, so it is wired as
///   Retrocore's Disk II wires that one (see the Apple II's <c>DiskIIFirmware</c>): the state's high 4 bits, A3 and A2
///   (latches 7 and 6), the register's top bit and the read pulse address it, and its high 4 bits are the next state.
///   With A3 and A2 clear it reads, a read pulse shifting a 1 in and a 2-microsecond bit cell without one a 0 (the
///   manual, 6.3.5); with A2 set it senses, shifting the drive's sense line into the top bit. A read of an even latch
///   address (<c>$0400</c>-<c>$040E</c>; MAME's notes) returns the register.
///  </para>
///  <para>
///   To write, the program sets WRQ/ and A3 and loads each byte with A2 (<c>$1A0E</c>); the state machine then shifts
///   it out a bit each 2-microsecond cell, most significant first, changing its state's top bit, the write data line as
///   on the Disk II, for each 1. The drive records what the line does while WRQ/ is set.
///  </para>
/// </remarks>
public sealed partial class LisaFloppyController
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

    /// <summary>
    ///  The disk state machine PROM's size.
    /// </summary>
    public const int StatePromSize = 0x100;

    /// <summary>
    ///  The latch that enables the drive.
    /// </summary>
    public const int DriveEnableLatch = 9;

    private const int SelectLatch = 4;
    private const int WriteRequestLatch = 5;
    private const int SenseLatch = 6;
    private const int SpeedClockLatch = 11;
    private const byte SenseAtStateZero = 0x0A;

    // A 6504 cycle is 8 periods of 16 MHz and a 68000 clock 4 of 20.37504 MHz: 39,795/15,625 clocks.
    private const ulong ClocksPerCycleNumerator = 39_795;
    private const ulong ClocksPerCycleDenominator = 15_625;

    private readonly byte[] _rom;
    private readonly byte[] _ram = new byte[RamSize];
    private readonly byte[] _sequencer = new byte[StatePromSize];
    private readonly Via6522 _keyboardVia;
    private readonly Via6522 _parallelVia;
    private readonly bool _hasSenseFixedPoint;
    private byte _state;
    private int _pulse;

    /// <summary>
    ///  Creates the controller at power-up, its 6504 starting its reset sequence and its RAM holding <c>$FF</c>, as
    ///  MAME's does (the program reads a byte of it before writing it).
    /// </summary>
    /// <param name="rom">The 4K program ROM, copied.</param>
    /// <param name="stateProm">The 256-byte disk state machine PROM, as read from the chip, copied.</param>
    /// <param name="keyboardVia">The keyboard VIA, which reads FDIR on PB4.</param>
    /// <param name="parallelVia">The parallel port VIA, which reads DSKDIAG on PB6.</param>
    /// <exception cref="ArgumentException">
    ///  <paramref name="rom"/> is not 4K, or <paramref name="stateProm"/> is not 256 bytes.
    /// </exception>
    public LisaFloppyController(
        ReadOnlySpan<byte> rom,
        ReadOnlySpan<byte> stateProm,
        Via6522 keyboardVia,
        Via6522 parallelVia)
    {
        if (rom.Length != RomSize)
        {
            throw new ArgumentException("The floppy disk controller's ROM is 4K.", nameof(rom));
        }

        if (stateProm.Length != StatePromSize)
        {
            throw new ArgumentException("The disk state machine's PROM is 256 bytes.", nameof(stateProm));
        }

        // The chip's address pins A7-A0 carry state bits 7 and 6, state bit 4, the read pulse, A3, A2, the register's
        // top bit and state bit 5; put each byte where the state, A3, A2, the top bit and the pulse address it.
        for (int source = 0; source < StatePromSize; source++)
        {
            int stateBits = (source & 0xC0) | ((source & 0x20) >> 1) | ((source & 1) << 5);
            int pulse = (source >> 4) & 1;
            int address = stateBits | (source & 0x0E) | pulse;
            _sequencer[address] = stateProm[source];
        }

        // State zero, sense mode, no read pulse, with either value of the data latch's top bit.
        _hasSenseFixedPoint = _sequencer[0x05] == SenseAtStateZero && _sequencer[0x07] == SenseAtStateZero;
        ArgumentNullException.ThrowIfNull(keyboardVia);
        ArgumentNullException.ThrowIfNull(parallelVia);
        _rom = rom.ToArray();
        int loop = FindLoop(rom);
        _loopStart = loop < 0 ? -1 : RomSize + loop;
        if (loop >= 0)
        {
            _loopUp = rom[loop + 1];
            _loopDown = rom[loop + 3];
            _loopCommand = rom[loop + 7 + rom[loop + 5]];
        }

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
    ///  Gets the drive.
    /// </summary>
    public LisaSonyDrive Drive { get; } = new();

    /// <summary>
    ///  Gets the disk state machine's shift register, which a read of an even latch address returns.
    /// </summary>
    public byte DataLatch { get; private set; }

    /// <summary>
    ///  Gets the disk state machine's state.
    /// </summary>
    public byte State => _state;

    /// <summary>
    ///  Gets the last 8 bits shifted to the board's speed register, which sets the drive's speed
    ///  (<see cref="LisaSonyDrive.Speed"/>).
    /// </summary>
    public byte SpeedCode { get; private set; }

    /// <summary>
    ///  Gets or sets the byte last written to a latch address, which the state machine loads when writing.
    /// </summary>
    internal byte BusValue { get; set; }

    /// <summary>
    ///  Gets the 6504 cycles run since power-up.
    /// </summary>
    public ulong Cycles => Processor.CycleCount;

    // ClocksPerCycleNumerator = 2 * ClocksPerCycleDenominator + 8_545.
    private const uint ClocksPerCycleWhole = (uint)(ClocksPerCycleNumerator / ClocksPerCycleDenominator);
    private const uint ClocksPerCycleRemainderStep = (uint)(ClocksPerCycleNumerator % ClocksPerCycleDenominator);
    private const ulong InitialClockNumerator = ClocksPerCycleNumerator + ClocksPerCycleDenominator - 1;

    private ulong _cachedCycles;
    private ulong _nextCycleClock = InitialClockNumerator / ClocksPerCycleDenominator;
    private uint _clockRemainder = (uint)(InitialClockNumerator % ClocksPerCycleDenominator);

    /// <summary>
    ///  Gets the 68000 clock the next 6504 cycle ends at, or while the controller sleeps, the cycle that wakes it.
    /// </summary>
    public ulong NextCycleClock
    {
        get
        {
            if (IsAsleep) { return _wakeClock; }
            ulong cycles = Processor.CycleCount;
            return cycles == _cachedCycles ? _nextCycleClock : SyncNextCycleClock(cycles);
        }
    }

    private ulong SyncNextCycleClock(ulong cycles)
    {
        _cachedCycles = cycles;
        ulong numerator = ((cycles + 1) * ClocksPerCycleNumerator) + ClocksPerCycleDenominator - 1;
        _nextCycleClock = numerator / ClocksPerCycleDenominator;
        _clockRemainder = (uint)(numerator % ClocksPerCycleDenominator);
        return _nextCycleClock;
    }

    /// <summary>
    ///  Runs the 6504 one cycle, the one ending at <see cref="NextCycleClock"/>, and the disk and its state machine
    ///  two clocks.
    /// </summary>
    public void Step()
    {
        if (IsAsleep) { Wake(_turns * LoopCycles); }
        _isStateSettled = false;
        Processor.StepCycle();
        ulong cycles = Processor.CycleCount;
        if (cycles == _cachedCycles + 1)
        {
            _cachedCycles = cycles;
            uint remainder = _clockRemainder + ClocksPerCycleRemainderStep;
            if (remainder >= (uint)ClocksPerCycleDenominator)
            {
                remainder -= (uint)ClocksPerCycleDenominator;
                _nextCycleClock += ClocksPerCycleWhole + 1;
            }
            else
            {
                _nextCycleClock += ClocksPerCycleWhole;
            }

            _clockRemainder = remainder;
        }
        else
        {
            SyncNextCycleClock(cycles);
        }

        // A drive that is empty or stopped can't produce flux, and shifting an already-filled sense bit won't change the
        // latch.
        if (_state == SenseAtStateZero
            && _hasSenseFixedPoint
            && _pulse == 0
            && (Latches & (3 << SenseLatch)) == (1 << SenseLatch)
            && (Drive.Disk is null || (!Drive.IsMotorOn && !IsLatchSet(WriteRequestLatch)))
            && DataLatch == (!IsLatchSet(DriveEnableLatch) || Drive.Sense ? 0xFF : 0))
        {
            _isStateSettled = true;
            Drive.StopRecording();
            return;
        }

        if ((Latches & ((1 << DriveEnableLatch) | (3 << SenseLatch))) == 0
            && (!Drive.IsMotorOn || Drive.Disk is null)
            && _state == 0
            && DataLatch == 0
            && _pulse == 0
            && _sequencer[1] == 0)
        {
            _isStateSettled = true;
            Drive.StopRecording();
            return;
        }

        ClockStateMachine();
        ClockStateMachine();
    }

    /// <summary>
    ///  Starts the 6504's reset sequence, as a reset of the Lisa does: the manual's GO AWAY command, which leaves the
    ///  6504 looping until then, "cannot be stopped without resetting the Lisa" (section 6.3.2). The shared RAM, which
    ///  holds parameter memory, the latches and the drive keep their state.
    /// </summary>
    public void Reset() => Processor.Reset();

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
        if (latches == Latches)
        {
            return;
        }

        Latches = latches;
        if (latch == SpeedClockLatch && value)
        {
            SpeedCode = (byte)((SpeedCode << 1) | (latches & 1));
            Drive.Speed = SpeedCode;
        }

        if (latch <= SelectLatch || latch == DriveEnableLatch)
        {
            // A disabled drive sees no strobe.
            Drive.SetLines(IsLatchSet(DriveEnableLatch) ? latches & 0xF : latches & 7, select: !IsLatchSet(SelectLatch));
        }

        UpdateOutputs();
    }

    private bool IsLatchSet(int latch) => (Latches & (1 << latch)) != 0;

    private void ClockStateMachine()
    {
        bool enabled = IsLatchSet(DriveEnableLatch);
        int mode = (Latches >> (SenseLatch - 2)) & 0x0C;
        int address = (_state & 0xF0) | mode | ((DataLatch & 0x80) >> 6) | (_pulse == 0 ? 1 : 0);
        byte next = _sequencer[address];

        // The state's top bit is the write data line (WRD).
        bool flux = ((next ^ _state) & 0x80) != 0;
        bool transition = Drive.Tick(enabled && IsLatchSet(WriteRequestLatch), flux) && enabled;
        _state = next;
        DataLatch = (next & 0xF) switch
        {
            8 or 12 => DataLatch,
            9 => (byte)(DataLatch << 1),
            13 => (byte)((DataLatch << 1) | 1),
            10 or 14 => (byte)((DataLatch >> 1) | (!enabled || Drive.Sense ? 0x80 : 0)),
            11 or 15 => BusValue,
            _ => 0
        };

        // The edge detector's two flops hold a transition for one clock.
        if (_pulse != 0)
        {
            _pulse--;
        }

        if (transition)
        {
            _pulse = 1;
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
