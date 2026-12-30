// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Cpu;
using Retrocore.Cpu.M68000;
using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Lisa;

/// <summary>
///  The Lisa's processor board as the 68000 sees it: the MMU, main memory, the boot ROM and the MMU's registers in
///  special I/O, the video, and the board's latches, video address latch, memory error latch and status register in
///  I/O space; and of the I/O board, so far, its two VIAs, the serial controller, the COPs and the floppy disk
///  controller.
/// </summary>
/// <remarks>
///  <para>
///   The I/O board's VIAs answer at <c>$DD81</c> (the keyboard VIA, registers two bytes apart) and <c>$D901</c> (the
///   parallel port VIA, eight apart), on the low byte of the bus, as the manual's figures 2-12 and 2-13 give them,
///   ending their cycles with VPA; the floppy disk controller's shared RAM answers at <c>$C001</c>-<c>$C7FF</c>, on the
///   low byte too (see <see cref="LisaFloppyController"/>), and the serial controller's ports at <c>$D241</c>-<c>$D247</c>
///   (manual section 2.5.2). Each device answers through its whole block of the manual's figure 2-5, the serial
///   controller <c>$D000</c>-<c>$D3FF</c>, the parallel port VIA <c>$D800</c>-<c>$DBFF</c> and the keyboard VIA
///   <c>$DC00</c>-<c>$DFFF</c>, seeing only its register-select lines. MAME maps only the addresses above; LisaEm
///   decodes the VIAs' blocks so, but the serial controller only in <c>$D200</c>-<c>$D3FF</c>, where this follows
///   the figure and answers <c>$D000</c>-<c>$D1FF</c> too. The Office System programs the serial controller at
///   <c>$D201</c> and <c>$D203</c>, and its long write to <c>$D01C</c> reaches the data ports. An access to an
///   address in <c>$C000</c>-<c>$DFFF</c> nothing answers ends in a bus error, as a cycle nothing answers does on the
///   Lisa, whose bus timer ends it after 30-300 µs. The expansion slots,
///   <c>$0000</c>-<c>$BFFF</c>, are empty and read <c>$FFFF</c>, as MAME's do.
///  </para>
///  <para>
///   Main memory starts at physical address 0 and is <see cref="RamSize"/> bytes. Above it, up to 2 MB, a read gives
///   0 and a write is lost, with no bus error: the boot ROM sizes memory by writing and reading back patterns in each
///   128K, before it has set up the bus error vector, so it expects the cycle to end. (MAME's Lisa always has 2 MB.)
///  </para>
///  <para>
///   Memory cycles keep step with the video's: a bus cycle (but an interrupt acknowledge) starts only on a 68000 clock
///   that is a multiple of 4, as in MAME's <c>lisammu.cpp</c>, waiting for it otherwise. The clock is the one the
///   board last ran to (<see cref="RunTo"/>), which the 68000's owner sets to the start of each of its cycles.
///  </para>
///  <para>
///   The 68000 ends a VPA cycle, a VIA's or an interrupt acknowledge's, in time with its E clock, which the VIAs count
///   (sections 3 and 6.5.1): with the first of E's falls at least ten clocks after the cycle starts, so in 10 to 19 clocks
///   (<em>M68000 Microprocessors User's Manual</em>, revision 8, appendix B). Where E's falls are from power-up isn't
///   documented; here one is at clock 0. MAME's take 4 clocks.
///  </para>
///  <para>
///   Sources: the Lisa Hardware Reference Manual (May 1983) sections 2.3-2.8 and 4.7, and MAME's <c>lisa.cpp</c> and
///   <c>lisammu.cpp</c>.
///  </para>
/// </remarks>
public sealed class LisaBus : ISignaledBus<uint, ushort, M68000BusAccess>
{
    /// <summary>
    ///  The boot ROM's size: 16K, two 8K byte-wide chips.
    /// </summary>
    public const int BootRomSize = 0x4000;

    /// <summary>
    ///  The largest main memory: the 2 MB the physical address reaches.
    /// </summary>
    public const int MaximumRamSize = 0x20_0000;

    /// <summary>
    ///  The status register's bits neither the video nor a memory error drives: bit 0, the soft memory error (active
    ///  low; there are no ECC boards), and bit 7 read 1, and bit 3, the bus timeout, 0, as MAME's do. Bit 1, the hard
    ///  memory error, is active low too (see <see cref="HardError"/>).
    /// </summary>
    public const ushort StatusFixed = 0x0081;

    /// <summary>
    ///  The status register's hard memory error bit, which reads 1 with no error.
    /// </summary>
    public const ushort StatusNoHardError = 0x0002;

    /// <summary>
    ///  The 68000 clocks in a cycle of the VIAs' clock, the 68000's E clock, on the Lisa and Lisa 2/5 (MAME gives the
    ///  Lisa 2/10's and the Macintosh XL's VIAs a cycle of four 68000 clocks).
    /// </summary>
    public const int ClocksPerViaCycle = 10;

    // The clocks of a bus cycle without waits.
    private const int ShortestCycle = 4;

    /// <summary>
    ///  The 68000 clocks a memory cycle is aligned to.
    /// </summary>
    public const int MemoryCycleClocks = 4;

    /// <summary>
    ///  The 68000 clocks the bus timer waits for a device to answer before it ends the cycle with a bus error: 30
    ///  microseconds, the shortest of the 30 to 300 the Hardware Reference Manual gives in sections 2.7 and 4.7, and
    ///  about what its glossary gives. Only the floppy disk controller, while DIS is set, keeps a cycle waiting.
    /// </summary>
    public const int BusTimeoutClocks = 153;

    // Special I/O decodes the logical address. The manual's section 2.4 gives the fields: bits 14-16 clear for the
    // boot ROM and 010 for the MMU's registers, bits 17-23 a register's segment, and bit 3 the origin (1) or the
    // limit (0). Its section 4 is not consistent about the levels; MAME selects with the same bits.
    private const uint SpecialSelectMask = 0x1_C000;
    private const uint SpecialRegisters = 0x8000;
    private const uint OriginSelect = 0x0008;

    // I/O space.
    private const uint SlotsEnd = 0xC000;
    private const uint BoardStart = 0xE000;
    private const ulong SccPclk = 4_000_000;
    private const ulong SccCrystal = 3_686_400;
    private const uint FloppyRamStart = 0xC000;
    private const uint FloppyRamEnd = 0xC800;
    private const uint KeyboardViaStart = 0xDC00;
    private const uint KeyboardViaEnd = 0xE000;
    private const uint ParallelViaStart = 0xD800;
    private const uint ParallelViaEnd = 0xDC00;

    // The parallel port VIA's port B bit that clocks the contrast latch, PB7.
    private const byte ContrastClock = 0x80;
    private const uint SccStart = 0xD000;
    private const uint SccEnd = 0xD400;
    private const byte ParallelControlRegister = 12;
    private const long ProFileActivityClocks = 5_093_760 / 4;

    private readonly byte[] _rom;
    private readonly byte[] _ram;
    private readonly LisaFloppyController _floppy;
    private readonly ulong[] _badParity;
    private int _badBytes;
    private ulong _clock;

    // PB7's level as the contrast latch last saw it; as an input at power-up it reads high.
    private bool _contrastClock = true;
    private ushort _errorLatch = 0xFFFF;

    /// <summary>
    ///  Creates the board, reset.
    /// </summary>
    /// <param name="bootRom">The 16K boot ROM, high byte first, copied.</param>
    /// <param name="videoProm">The 256-byte video state PROM (see <see cref="LisaVideo"/>).</param>
    /// <param name="copRom">The COPs' 1K firmware, 341-0064A (see <see cref="LisaCops"/>).</param>
    /// <param name="floppyRom">
    ///  The floppy disk controller's 4K program ROM (see <see cref="LisaFloppyController"/>).
    /// </param>
    /// <param name="floppyStateProm">The floppy disk controller's 256-byte disk state machine PROM, 341-0172-A.</param>
    /// <param name="ramSize">The size of main memory, a multiple of 512 bytes up to 2 MB; 1 MB by default.</param>
    /// <exception cref="ArgumentException">
    ///  <paramref name="bootRom"/> is not 16K, <paramref name="videoProm"/> is not a video state PROM, or
    ///  <paramref name="copRom"/> is not 1K, <paramref name="floppyRom"/> is not 4K, or
    ///  <paramref name="floppyStateProm"/> is not 256 bytes.
    /// </exception>
    /// <exception cref="ArgumentOutOfRangeException"><paramref name="ramSize"/> is out of range.</exception>
    public LisaBus(
        ReadOnlySpan<byte> bootRom,
        ReadOnlySpan<byte> videoProm,
        ReadOnlySpan<byte> copRom,
        ReadOnlySpan<byte> floppyRom,
        ReadOnlySpan<byte> floppyStateProm,
        int ramSize = 0x10_0000)
    {
        if (bootRom.Length != BootRomSize)
        {
            throw new ArgumentException("The boot ROM is 16K.", nameof(bootRom));
        }

        if (ramSize is <= 0 or > MaximumRamSize || ramSize % 512 != 0)
        {
            throw new ArgumentOutOfRangeException(nameof(ramSize), ramSize, "Memory is whole 512-byte pages, up to 2 MB.");
        }

        if (copRom.Length != LisaCops.RomSize)
        {
            throw new ArgumentException("The COPs' firmware is 1K.", nameof(copRom));
        }

        if (floppyRom.Length != LisaFloppyController.RomSize)
        {
            throw new ArgumentException("The floppy disk controller's ROM is 4K.", nameof(floppyRom));
        }

        if (floppyStateProm.Length != LisaFloppyController.StatePromSize)
        {
            throw new ArgumentException("The disk state machine's PROM is 256 bytes.", nameof(floppyStateProm));
        }

        _rom = bootRom.ToArray();
        _ram = new byte[ramSize];
        _badParity = new ulong[ramSize / 64];
        Video = new LisaVideo(videoProm, _ram);
        KeyboardVia = new Via6522(ViaClock);
        ParallelVia = new Via6522(ViaClock);
        Cops = new LisaCops(copRom, KeyboardVia);
        _floppy = new LisaFloppyController(floppyRom, floppyStateProm, KeyboardVia, ParallelVia);
        long second = (long)LisaMachine.ClocksPerSecond;
        ProFile = new LisaProFilePort(ParallelVia, KeyboardVia, () => (long)_clock, ProFileActivityClocks, second);
        SerialA = new(Scc, channelB: false, "serialA", "Serial port A", "RS-232 serial port");
        SerialB = new(Scc, channelB: true, "serialB", "Serial port B", "RS-232 serial port");
        Scc.Transmitted = (channelB, value) => (channelB ? SerialB : SerialA).Send(value);
        Reset();
    }

    /// <summary>
    ///  Gets the built-in parallel port, with its ProFile.
    /// </summary>
    public LisaProFilePort ProFile { get; }

    /// <summary>
    ///  Gets the MMU.
    /// </summary>
    public LisaMmu Mmu { get; } = new();

    /// <summary>
    ///  Gets the 16K boot ROM, high byte first, as the bus was given it.
    /// </summary>
    public ReadOnlySpan<byte> BootRom => _rom;

    /// <summary>
    ///  Gets the size of main memory.
    /// </summary>
    public int RamSize => _ram.Length;

    /// <summary>
    ///  Gets main memory.
    /// </summary>
    public Span<byte> Ram => _ram;

    /// <summary>
    ///  Gets the video, which holds the video address latch and the vertical retrace interrupt's enable latch.
    /// </summary>
    public LisaVideo Video { get; }

    /// <summary>
    ///  Gets the clock the VIAs run on, one cycle every <see cref="ClocksPerViaCycle"/> 68000 clocks.
    /// </summary>
    public CycleClock ViaClock { get; } = new();

    /// <summary>
    ///  Gets the speaker, which the keyboard VIA's CB2 and PB1-PB3 drive, sampled each VIA cycle.
    /// </summary>
    public LisaAudio Audio { get; } = new();

    /// <summary>
    ///  Gets the keyboard VIA, which talks to the keyboard, mouse and clock COP on port A and drives the speaker and
    ///  two parallel port lines. It interrupts at level 2.
    /// </summary>
    public Via6522 KeyboardVia { get; }

    /// <summary>
    ///  Gets the parallel port VIA, whose port A also loads the contrast latch. It interrupts at level 1.
    /// </summary>
    public Via6522 ParallelVia { get; }

    /// <summary>
    ///  Gets the I/O board's serial controller, for the two serial ports, run in 68000 clocks. Its PCLK is 4 MHz and
    ///  channel B's RTxC a 3.6864 MHz crystal (manual sections 2.5.2 and 6.4), which at one clock a bit give the
    ///  manual's time constants:
    ///  <c>4,000,000 / (2 * baud) - 2</c> for channel A and <c>3,686,400 / (2 * baud) - 2</c> for channel B. It
    ///  interrupts at level 6.
    /// </summary>
    public Scc8530 Scc { get; } = new(LisaMachine.ClocksPerSecond, SccPclk, rtxcA: 0, rtxcB: SccCrystal);

    /// <summary>
    ///  Gets serial port A, the serial controller's channel A.
    /// </summary>
    public SccSerialPort SerialA { get; }

    /// <summary>
    ///  Gets serial port B, the serial controller's channel B.
    /// </summary>
    public SccSerialPort SerialB { get; }

    /// <summary>
    ///  Gets the I/O board's and the keyboard's COPs, which run from power-up; the 68000 waits in reset until
    ///  <see cref="LisaCops.PowerOn"/> (see <see cref="LisaMachine"/>).
    /// </summary>
    public LisaCops Cops { get; }

    /// <summary>
    ///  Gets the floppy disk controller, which runs from power-up. Getting it brings it up to now, so get it again after
    ///  running the machine, rather than keep it. Its drive can be kept.
    /// </summary>
    public LisaFloppyController Floppy
    {
        get
        {
            _floppy.CatchUp(_clock);
            return _floppy;
        }
    }

    /// <summary>
    ///  Gets whether the floppy disk controller is asleep, which a look at it would end.
    /// </summary>
    internal bool IsFloppyAsleep => _floppy.IsAsleep;

    /// <summary>
    ///  Gets the interrupt level the boards request: 7 for a hard memory error, else 6 for the serial controller, else
    ///  2 for the keyboard VIA, else 1 for the vertical retrace interrupt, the parallel port VIA or the floppy disk
    ///  controller, else 0. All are autovectored.
    /// </summary>
    public int InterruptLevel => HardError
        ? 7
        : Scc.InterruptRequest
            ? 6
            : KeyboardVia.InterruptRequested
                ? 2
                : Video.InterruptRequest || ParallelVia.InterruptRequested || _floppy.InterruptRequest ? 1 : 0;

    /// <summary>
    ///  Gets the clock that a change of <see cref="InterruptLevel"/>, found once the boards have run to the end of a step, is
    ///  taken to be from: the last of E's falls for the VIAs' timers and shift registers, the serial controller's last
    ///  event if the step had one, and otherwise the step's end.
    /// </summary>
    /// <param name="start">The clock the step started at.</param>
    /// <returns>The clock.</returns>
    internal ulong InterruptClock(ulong start)
    {
        if (HardError) { return _clock; }
        ulong clock = _clock;
        if (Scc.InterruptRequest) { clock = Scc.LastEvent; }
        else if ((KeyboardVia.InterruptRequested && !KeyboardVia.PinInterruptRequested)
            || (InterruptLevel == 1
                && ParallelVia.InterruptRequested
                && !ParallelVia.PinInterruptRequested
                && !Video.InterruptRequest
                && !_floppy.InterruptRequest))
        {
            clock -= clock % ClocksPerViaCycle;
        }

        return clock > start ? clock : _clock;
    }

    /// <summary>
    ///  Runs the video, the serial controller, the VIAs, the COPs and the floppy disk controller to a 68000 clock, the
    ///  VIAs, the COPs and the floppy disk controller in step, each cycle in the order it ends.
    /// </summary>
    /// <param name="clocks">The 68000 clocks since power-up.</param>
    /// <exception cref="ArgumentOutOfRangeException">
    ///  <paramref name="clocks"/> is before <see cref="LisaVideo.Clock"/>.
    /// </exception>
    public void RunTo(ulong clocks)
    {
        // A disk that went in or out since then ends the controller's sleep at the clock before.
        if (_floppy.IsDisturbed) { _floppy.CatchUp(_clock); }
        ulong scans = Video.Scans;
        Video.RunTo(clocks);
        if (Video.Scans != scans) { CheckShownParity(); }

        Scc.RunTo(clocks);
        int elapsed = (int)Math.Min(clocks - _clock, int.MaxValue);
        SerialA.Sender.Advance(elapsed);
        SerialB.Sender.Advance(elapsed);

        // When the drive finishes a block, BSY/ rises on the VIA cycle that reaches it.
        long? driveReady = ProFile.Drive.ReadyTime;
        _clock = clocks;
        ulong nextVia = (ulong)(ViaClock.Cycles + 1) * ClocksPerViaCycle;
        while (true)
        {
            ulong cop = Cops.NextCycleClock;
            ulong floppy = _floppy.NextCycleClock;
            if (nextVia <= clocks && nextVia <= cop && nextVia <= floppy)
            {
                if (driveReady is { } ready && (long)nextVia >= ready)
                {
                    driveReady = null;
                    ProFile.LinesChanged();
                }

                ViaClock.Advance();
                nextVia += ClocksPerViaCycle;
                Audio.Tick(KeyboardVia.CB2Output, (KeyboardVia.PortBOutput >> 1) & LisaAudio.LoudestVolume);
            }
            else if (cop <= floppy && cop <= clocks)
            {
                Cops.Step();
            }
            else if (floppy <= clocks)
            {
                _floppy.Step();
                _floppy.TrySleep();
            }
            else
            {
                break;
            }
        }
    }

    /// <summary>
    ///  Gets whether the DIAG1 latch is set, which forces soft memory errors on ECC boards.
    /// </summary>
    public bool DiagnosticOne { get; private set; }

    /// <summary>
    ///  Gets whether the DIAG2 latch is set, which writes bad parity, to test hard memory error detection.
    /// </summary>
    public bool DiagnosticTwo { get; private set; }

    /// <summary>
    ///  Gets whether soft memory errors are detected.
    /// </summary>
    public bool SoftErrorDetect { get; private set; }

    /// <summary>
    ///  Gets whether hard memory errors are detected.
    /// </summary>
    public bool HardErrorDetect { get; private set; }

    /// <summary>
    ///  Gets whether a hard memory error is latched: the 68000 or the video read a byte written with bad parity while
    ///  <see cref="HardErrorDetect"/> was set. It requests the level 7 interrupt, clears the status register's bit 1,
    ///  and holds the error address latch (<c>$F000</c>), until the latch at <c>$E01C</c> masks detection.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Parity is odd and byte-wide (manual section 5.3.2): a write while <see cref="DiagnosticTwo"/> is set stores
    ///   bad parity with the bytes it writes, any other write good parity, and a read checks only the bytes it reads.
    ///   The video checks the words it shows too, once a frame when it ends the picture, and latches the first bad
    ///   one it finds with bit 0 of the error address latch set.
    ///  </para>
    /// </remarks>
    public bool HardError { get; private set; }

    /// <summary>
    ///  Resets the board: setup mode in context 0, interrupts and error detection off, and the video address latch at
    ///  <see cref="LisaVideo.PageAtReset"/>, and the VIAs, the serial controller and the ProFile's controller reset.
    ///  Memory, the MMU's registers, the video's timing, the COPs and the floppy disk controller keep on.
    /// </summary>
    public void Reset()
    {
        Mmu.Reset();
        DiagnosticOne = false;
        DiagnosticTwo = false;
        SoftErrorDetect = false;
        HardErrorDetect = false;
        HardError = false;
        Video.Reset();
        KeyboardVia.Reset();
        ParallelVia.Reset();
        ClockContrast();
        Scc.Reset();

        // RESET/ pulls CRES/ low for the pulse, which resets the drive's controller.
        ProFile.Reset();
        ProFile.LinesChanged();
    }

    /// <inheritdoc/>
    public BusResponse Read(uint address, M68000BusAccess access, out ushort value)
    {
        value = 0;
        LastAddress = address;
        LastStrobes = access.Strobes;
        LastWasProgram = access.IsProgram;
        if (access.IsInterruptAcknowledge)
        {
            // Every level is autovectored.
            LastOperation = BusOperation.InterruptAcknowledge;
            LastValue = 0;
            return PeripheralCycle(_clock);
        }

        int phase = PhaseWait;
        BusResponse response = ReadDecoded(address, access, out value).Delayed(phase);
        LastOperation = BusOperation.Read;
        LastValue = value;
        return response;
    }

    /// <inheritdoc/>
    public BusResponse Write(uint address, M68000BusAccess access, ushort value)
    {
        LastOperation = BusOperation.Write;
        LastAddress = address;
        LastStrobes = access.Strobes;
        LastValue = value;
        LastWasProgram = false;
        if (access.IsInterruptAcknowledge)
        {
            return BusResponse.BusError;
        }

        int phase = PhaseWait;
        return WriteDecoded(address, access, value).Delayed(phase);
    }

    /// <summary>
    ///  Gets the program counter the boot ROM's reset vector gives: its long word at offset 4, which the 68000 reads in
    ///  setup mode.
    /// </summary>
    public uint ResetProgramCounter => BinaryPrimitives.ReadUInt32BigEndian(_rom.AsSpan(4));

    /// <summary>
    ///  Gets the last bus cycle's operation since <see cref="ClearLastAccess"/>: a read, a write, an interrupt
    ///  acknowledge, or none.
    /// </summary>
    public BusOperation LastOperation { get; private set; }

    /// <summary>
    ///  Gets the last bus cycle's address, as the 68000 drove it.
    /// </summary>
    public uint LastAddress { get; private set; }

    /// <summary>
    ///  Gets the last bus cycle's data strobes: which bytes of the word at <see cref="LastAddress"/> it moved.
    /// </summary>
    public M68000DataStrobes LastStrobes { get; private set; }

    /// <summary>
    ///  Gets the word the last bus cycle read or wrote.
    /// </summary>
    public ushort LastValue { get; private set; }

    /// <summary>
    ///  Gets whether the last bus cycle read program space: a prefetch of an instruction word, a PC-relative operand
    ///  or a reset vector.
    /// </summary>
    public bool LastWasProgram { get; private set; }

    /// <summary>
    ///  Forgets the last bus cycle, so <see cref="LastOperation"/> tells whether the next step had one.
    /// </summary>
    public void ClearLastAccess()
    {
        LastOperation = BusOperation.None;
        LastStrobes = M68000DataStrobes.None;
    }

    /// <summary>
    ///  Reads the byte the 68000 would read at an address, without side effects: no device sees the read, no latch
    ///  changes and parity isn't checked.
    /// </summary>
    /// <param name="address">The logical address; the low 24 bits are used.</param>
    /// <param name="supervisor">Whether to translate as supervisor mode does, in context 0.</param>
    /// <returns>
    ///  The byte; <c>$FF</c> where the read would end in a bus error, for the floppy disk controller's RAM while DIS
    ///  is set (a read waits for the 6504 then), for the serial controller, whose reads change its register pointer,
    ///  and for the high byte of a device on the low byte of the bus.
    /// </returns>
    public byte Peek(uint address, bool supervisor)
    {
        switch (Mmu.Translate(address, supervisor, write: false, out uint physical))
        {
            case LisaSpace.Memory:
                return physical < (uint)_ram.Length ? _ram[physical] : (byte)0;
            case LisaSpace.SpecialIo:
                switch (physical & SpecialSelectMask)
                {
                    case 0:
                        return _rom[(int)(physical & (BootRomSize - 1))];
                    case SpecialRegisters:
                        int segment = Segment(physical);
                        ushort value = (physical & OriginSelect) != 0 ? Mmu.ReadOrigin(segment) : Mmu.ReadLimit(segment);
                        if (Video.SerialNumberBit) { value |= 0x8000; }
                        return ByteOf(value, physical);
                    default:
                        return 0xFF;
                }

            case LisaSpace.Io:
                return PeekIo(physical);
            default:
                return 0xFF;
        }
    }

    /// <summary>
    ///  Gets what backs an address for the 68000 now.
    /// </summary>
    /// <param name="address">The logical address; the low 24 bits are used.</param>
    /// <param name="supervisor">Whether to translate as supervisor mode does, in context 0.</param>
    /// <param name="write">Whether for a write, which a read-only segment refuses.</param>
    /// <returns>The area.</returns>
    public LisaMemoryArea Area(uint address, bool supervisor, bool write)
    {
        switch (Mmu.Translate(address, supervisor, write, out uint physical))
        {
            case LisaSpace.Memory:
                return physical < (uint)_ram.Length ? LisaMemoryArea.Ram : LisaMemoryArea.None;
            case LisaSpace.SpecialIo:
                return SpecialArea(physical);
            case LisaSpace.Io:
                return IoArea(physical, _floppy.IsDisabled);
            default:
                return LisaMemoryArea.None;
        }
    }

    /// <summary>
    ///  Writes a byte of main memory or of the floppy disk controller's shared RAM where the 68000 reads it, for a
    ///  debugger: a read-only segment is written too, parity is stored good, and nothing else sees the write.
    /// </summary>
    /// <param name="address">The logical address; the low 24 bits are used.</param>
    /// <param name="supervisor">Whether to translate as supervisor mode does, in context 0.</param>
    /// <param name="value">The byte.</param>
    /// <returns>Whether the 68000 reads RAM at the address (see <see cref="Area"/>).</returns>
    public bool TryPoke(uint address, bool supervisor, byte value)
    {
        switch (Area(address, supervisor, write: false))
        {
            case LisaMemoryArea.Ram:
                Mmu.Translate(address, supervisor, write: false, out uint physical);
                _ram[physical] = value;
                ClearParity((int)physical);
                return true;
            case LisaMemoryArea.FloppyRam:
                Mmu.Translate(address, supervisor, write: false, out uint shared);
                Floppy.Ram[SharedIndex(shared)] = value;
                return true;
            default:
                return false;
        }
    }

    // A cycle that VPA ends, from the clock it starts at: the 68000 ends it with the first of E's falls at least ten clocks
    // on. The VIAs' cycle is E's, so it falls at each multiple of ten.
    private static BusResponse PeripheralCycle(ulong start)
    {
        int sinceFall = (int)(start % ClocksPerViaCycle);
        int clocks = sinceFall == 0 ? ClocksPerViaCycle : (2 * ClocksPerViaCycle) - sinceFall;
        return BusResponse.Peripheral.Delayed(clocks - ShortestCycle);
    }

    // Runs the boards to the E cycle in which a VIA answers, the last of the 68000's.
    private BusResponse StartViaCycle()
    {
        ulong start = _clock + (ulong)PhaseWait;
        BusResponse response = PeripheralCycle(start);
        RunTo(start + response.WaitClocks + ShortestCycle - ClocksPerViaCycle);
        return response;
    }

    // The clocks to the next memory cycle's start.
    private int PhaseWait => (int)((0u - (uint)_clock) & (MemoryCycleClocks - 1));

    private BusResponse ReadDecoded(uint address, M68000BusAccess access, out ushort value)
    {
        value = 0;
        switch (Mmu.Translate(address, access.IsSupervisor, write: false, out uint physical))
        {
            case LisaSpace.Memory:
                if (physical >= (uint)_ram.Length) { return BusResponse.Acknowledged; }
                int word = (int)(physical & ~1u);
                value = BinaryPrimitives.ReadUInt16BigEndian(_ram.AsSpan(word));
                if (_badBytes != 0)
                {
                    CheckParity(word, access.Strobes);
                }

                return BusResponse.Acknowledged;
            case LisaSpace.SpecialIo:
                return ReadSpecial(physical, out value);
            case LisaSpace.Io:
                return ReadIo(physical, access.Strobes, out value);
            default:
                return BusResponse.BusError;
        }
    }

    private BusResponse WriteDecoded(uint address, M68000BusAccess access, ushort value)
    {
        switch (Mmu.Translate(address, access.IsSupervisor, write: true, out uint physical))
        {
            case LisaSpace.Memory:
                if (physical >= (uint)_ram.Length) { return BusResponse.Acknowledged; }
                int even = (int)(physical & ~1u);
                if (!DiagnosticTwo && _badBytes == 0)
                {
                    if (access.Strobes == M68000DataStrobes.Word)
                    {
                        BinaryPrimitives.WriteUInt16BigEndian(_ram.AsSpan(even), value);
                    }
                    else if (access.Strobes == M68000DataStrobes.Upper)
                    {
                        _ram[even] = (byte)(value >> 8);
                    }
                    else if (access.Strobes == M68000DataStrobes.Lower)
                    {
                        _ram[even + 1] = (byte)value;
                    }

                    return BusResponse.Acknowledged;
                }

                if ((access.Strobes & M68000DataStrobes.Upper) != 0)
                {
                    _ram[even] = (byte)(value >> 8);
                    SetParity(even);
                }

                if ((access.Strobes & M68000DataStrobes.Lower) != 0)
                {
                    _ram[even + 1] = (byte)value;
                    SetParity(even + 1);
                }

                return BusResponse.Acknowledged;
            case LisaSpace.SpecialIo:
                return WriteSpecial(physical, access.Strobes, value);
            case LisaSpace.Io:
                return WriteIo(physical, access.Strobes, value);
            default:
                return BusResponse.BusError;
        }
    }

    private BusResponse ReadSpecial(uint address, out ushort value)
    {
        switch (address & SpecialSelectMask)
        {
            case 0:
                value = BinaryPrimitives.ReadUInt16BigEndian(_rom.AsSpan((int)(address & (BootRomSize - 2))));
                return BusResponse.Acknowledged;
            case SpecialRegisters:
                int segment = Segment(address);

                // Bit 15 of a register read is the serial number bit the video state PROM gives at the time.
                value = (address & OriginSelect) != 0 ? Mmu.ReadOrigin(segment) : Mmu.ReadLimit(segment);
                if (Video.SerialNumberBit) { value |= 0x8000; }
                return BusResponse.Acknowledged;
            default:
                value = 0;
                return BusResponse.BusError;
        }
    }

    private BusResponse WriteSpecial(uint address, M68000DataStrobes strobes, ushort value)
    {
        switch (address & SpecialSelectMask)
        {
            case 0:
                // The boot ROM ignores writes.
                return BusResponse.Acknowledged;
            case SpecialRegisters:
                int segment = Segment(address);
                bool origin = (address & OriginSelect) != 0;
                ushort old = origin ? Mmu.ReadOrigin(segment) : Mmu.ReadLimit(segment);
                ushort merged = Merge(old, value, strobes);
                if (origin)
                {
                    Mmu.WriteOrigin(segment, merged);
                }
                else
                {
                    Mmu.WriteLimit(segment, merged);
                }

                return BusResponse.Acknowledged;
            default:
                return BusResponse.BusError;
        }
    }

    private BusResponse ReadIo(uint address, M68000DataStrobes strobes, out ushort value)
    {
        value = 0;
        switch (IoBlock(address))
        {
            case IoDecode.Slot:
                value = 0xFFFF;
                return BusResponse.Acknowledged;
            case IoDecode.FloppyRam:
                return ReadFloppy(address, strobes, out value);
            case IoDecode.KeyboardVia:
                BusResponse response = StartViaCycle();
                value = ReadVia(KeyboardVia, (byte)((address >> 1) & 0xF), strobes);
                return response;
            case IoDecode.ParallelVia:
                response = StartViaCycle();
                value = AccessParallelVia(address, strobes, write: false, 0);
                return response;
            case IoDecode.Scc:
                value = ReadScc(address, strobes);
                return BusResponse.Acknowledged;
            case IoDecode.Latches:
                // A read sets or clears a latch as a write does, and reads nothing in particular.
                Latch(address);
                return BusResponse.Acknowledged;
            case IoDecode.VideoLatch:
                value = (ushort)(Video.Page << 8);
                return BusResponse.Acknowledged;
            case IoDecode.ErrorLatch:
                value = _errorLatch;
                return BusResponse.Acknowledged;
            case IoDecode.Status:
                value = (ushort)(StatusFixed | Video.StatusBits | (HardError ? 0 : StatusNoHardError));
                return BusResponse.Acknowledged;
            default:
                return BusResponse.BusError;
        }
    }

    private BusResponse WriteIo(uint address, M68000DataStrobes strobes, ushort value)
    {
        switch (IoBlock(address))
        {
            case IoDecode.Slot:
                return BusResponse.Acknowledged;
            case IoDecode.FloppyRam:
                return WriteFloppy(address, strobes, value);
            case IoDecode.KeyboardVia:
                BusResponse response = StartViaCycle();
                WriteVia(KeyboardVia, (byte)((address >> 1) & 0xF), strobes, value);
                ProFile.LinesChanged();
                return response;
            case IoDecode.ParallelVia:
                response = StartViaCycle();
                AccessParallelVia(address, strobes, write: true, value);
                return response;
            case IoDecode.Scc:
                WriteScc(address, strobes, value);
                return BusResponse.Acknowledged;
            case IoDecode.Latches:
                Latch(address);
                return BusResponse.Acknowledged;
            case IoDecode.VideoLatch:
                // The latch is a byte at the even address, on the upper half of the bus.
                if ((strobes & M68000DataStrobes.Upper) != 0) { Video.Page = (byte)(value >> 8); }
                return BusResponse.Acknowledged;
            case IoDecode.ErrorLatch or IoDecode.Status:
                // Read-only; the write is answered and lost.
                return BusResponse.Acknowledged;
            default:
                return BusResponse.BusError;
        }
    }

    // The processor board decodes $E000-$FFFF in 2K blocks, as the manual's section 4.7.1 gives them: the control
    // latches (whose LS259 sees only A1-A4, so they repeat through their block, where figure 2-5 calls $E01F-$E7FF
    // unused), the video address latch, the memory error address latch and the status register. Below them are
    // the expansion slots and the I/O board.
    // The enum's blocks are in address order from Latches.
    private static IoDecode IoBlock(uint address) => address switch
    {
        < SlotsEnd => IoDecode.Slot,
        >= FloppyRamStart and < FloppyRamEnd => IoDecode.FloppyRam,
        >= KeyboardViaStart and < KeyboardViaEnd => IoDecode.KeyboardVia,
        >= ParallelViaStart and < ParallelViaEnd => IoDecode.ParallelVia,
        >= SccStart and < SccEnd => IoDecode.Scc,
        < BoardStart => IoDecode.None,
        < 0x1_0000 => (IoDecode)((int)IoDecode.Latches + (int)((address >> 11) & 3)),
        _ => IoDecode.None
    };

    // The processor board's latches, an LS259 on A1-A4: each pair of words resets then sets one, on a read or a write.
    private void Latch(uint address)
    {
        bool set = (address & 2) != 0;
        switch ((address >> 2) & 7)
        {
            case 0:
                DiagnosticOne = set;
                break;
            case 1:
                DiagnosticTwo = set;
                break;
            case 2:
                Mmu.Context = set ? Mmu.Context | 1 : Mmu.Context & ~1;
                break;
            case 3:
                Mmu.Context = set ? Mmu.Context | 2 : Mmu.Context & ~2;
                break;
            case 4:
                // $E010 enters setup mode and $E012 leaves it.
                Mmu.IsSetup = !set;
                break;
            case 5:
                SoftErrorDetect = set;
                break;
            case 6:
                // $E01A enables the vertical retrace interrupt and $E018 disables it, ending a request.
                Video.InterruptEnabled = set;
                break;
            default:
                // $E01E detects hard errors and $E01C masks them, ending a latched error.
                HardErrorDetect = set;
                if (!set) { HardError = false; }
                break;
        }
    }

    // A VIA is on the low byte of the bus; an access that doesn't strobe it doesn't reach the VIA. What the high byte
    // reads isn't known; it reads $FF here, as the empty slots do.
    private static ushort ReadVia(Via6522 via, byte register, M68000DataStrobes strobes) =>
        (strobes & M68000DataStrobes.Lower) != 0 ? (ushort)(0xFF00 | via.Read(register)) : (ushort)0xFFFF;

    private static void WriteVia(Via6522 via, byte register, M68000DataStrobes strobes, ushort value)
    {
        if ((strobes & M68000DataStrobes.Lower) != 0) { via.Write(register, (byte)value); }
    }

    // The parallel port VIA, with the ProFile's lines on its inputs before the access and the strobe it makes passed
    // to the drive after.
    private ushort AccessParallelVia(uint address, M68000DataStrobes strobes, bool write, ushort value)
    {
        if ((strobes & M68000DataStrobes.Lower) == 0) { return 0xFFFF; }
        byte register = (byte)((address >> 3) & 0xF);
        ProFile.BeforeAccess();
        byte control = ParallelVia.Peek(ParallelControlRegister);
        ushort result = 0xFFFF;
        if (write)
        {
            ParallelVia.Write(register, (byte)value);
        }
        else
        {
            result = (ushort)(0xFF00 | ParallelVia.Read(register));
        }

        ProFile.AfterAccess(register, write, control);
        if (write) { ClockContrast(); }
        return result;
    }

    // The contrast latch loads port A's output as the parallel port VIA's PB7 rises (the boot ROM's SetContrast and
    // LisaEm's edge, whatever DEN/ is; the manual, 6.7.3, has the data come in through the VIA's port). Here PB7 and
    // port A as inputs read high, as pull-ups leave them, so a reset while PB7 is low loads $FF, off, where LisaEm
    // loads only from outputs.
    private void ClockContrast()
    {
        bool high = (ParallelVia.PortBOutput & ContrastClock) != 0;
        if (high && !_contrastClock) { Video.Contrast = ParallelVia.PortAOutput; }
        _contrastClock = high;
    }

    // A byte's parity bit records only whether it is bad.
    private void SetParity(int address)
    {
        if (DiagnosticTwo)
        {
            ulong bit = 1UL << (address & 63);
            if ((_badParity[address >> 6] & bit) == 0)
            {
                _badParity[address >> 6] |= bit;
                _badBytes++;
            }
        }
        else
        {
            ClearParity(address);
        }
    }

    private void ClearParity(int address)
    {
        ulong bit = 1UL << (address & 63);
        if ((_badParity[address >> 6] & bit) != 0)
        {
            _badParity[address >> 6] &= ~bit;
            _badBytes--;
        }
    }

    private void CheckParity(int word, M68000DataStrobes strobes)
    {
        ulong bits = _badParity[word >> 6] >> (word & 63);
        bool upper = (strobes & M68000DataStrobes.Upper) != 0 && (bits & 1) != 0;
        bool lower = (strobes & M68000DataStrobes.Lower) != 0 && (bits & 2) != 0;
        if ((upper || lower) && HardErrorDetect && !HardError)
        {
            // The latch holds A6-A20 in bits 1-15, and bit 0 clear for an error on a CPU access (manual section
            // 2.7), where MAME's gives A5 in bit 0. Until the first error it reads $FFFF, as MAME's does.
            HardError = true;
            _errorLatch = (ushort)((word >> 5) & 0xFFFE);
        }
    }

    // The video checks the parity of each word it shows, reporting a bad one once a frame, 60 times a second,
    // until detection is masked or the word is written again (manual section 5.3.2).
    private void CheckShownParity()
    {
        if (_badBytes == 0 || !HardErrorDetect || HardError) { return; }
        if (Video.TryFindBadParity(_badParity, out int word))
        {
            // For a video access the latch sets bit 0, and the manual (section 2.7) gives only bits 10-15, A15-A20,
            // as valid; bits 1-9 hold A6-A14 here, as for a CPU access.
            HardError = true;
            _errorLatch = (ushort)(((word >> 5) & 0xFFFE) | 1);
        }
    }

    // The serial controller is on the low byte of the bus: A1 selects channel A, A2 the data port.
    private ushort ReadScc(uint address, M68000DataStrobes strobes)
    {
        if ((strobes & M68000DataStrobes.Lower) == 0) { return 0xFFFF; }
        bool channelB = (address & 2) == 0;
        byte value = (address & 4) != 0 ? Scc.ReadData(channelB) : Scc.ReadControl(channelB);
        return (ushort)(0xFF00 | value);
    }

    private void WriteScc(uint address, M68000DataStrobes strobes, ushort value)
    {
        if ((strobes & M68000DataStrobes.Lower) == 0) { return; }
        bool channelB = (address & 2) == 0;
        if ((address & 4) != 0)
        {
            Scc.WriteData(channelB, (byte)value);
        }
        else
        {
            Scc.WriteControl(channelB, (byte)value);
        }
    }

    // The floppy disk controller's RAM is on the low byte of the bus, as the VIAs are; its high byte reads $FF here
    // too. While DIS is set the controller doesn't answer (see WaitForFloppy).
    private BusResponse ReadFloppy(uint address, M68000DataStrobes strobes, out ushort value)
    {
        value = 0xFFFF;
        int wait = WaitForFloppy();
        if (wait < 0)
        {
            return new BusResponse(BusEnding.BusError, BusTimeoutClocks);
        }

        if ((strobes & M68000DataStrobes.Lower) != 0)
        {
            Floppy.TryRead(SharedIndex(address), out byte data);
            value = (ushort)(0xFF00 | data);
        }

        return BusResponse.AcknowledgedAfter(wait);
    }

    private BusResponse WriteFloppy(uint address, M68000DataStrobes strobes, ushort value)
    {
        int wait = WaitForFloppy();
        if (wait < 0)
        {
            return new BusResponse(BusEnding.BusError, BusTimeoutClocks);
        }

        if ((strobes & M68000DataStrobes.Lower) != 0)
        {
            Floppy.TryWrite(SharedIndex(address), (byte)value);
        }

        return BusResponse.AcknowledgedAfter(wait);
    }

    // While DIS is set the controller holds back DTACK (Hardware Reference Manual section 6.2.2), so the cycle waits,
    // the boards running on, until the 6504 clears DIS, or until the bus timer ends it with a bus error. Returns the
    // clocks waited, or -1 for the bus error, with the boards run to the timeout. The 68000 makes one access a step,
    // so the boards stay behind the clock LisaMachine moves on to after it, which adds the wait.
    private int WaitForFloppy()
    {
        ulong start = _clock;
        ulong timeout = start + BusTimeoutClocks;
        while (_floppy.IsDisabled)
        {
            ulong next = _floppy.NextCycleClock;
            if (next >= timeout)
            {
                RunTo(timeout);
                return _floppy.IsDisabled ? -1 : BusTimeoutClocks;
            }

            RunTo(next);
        }

        return (int)(_clock - start);
    }

    private static LisaMemoryArea SpecialArea(uint address) => (address & SpecialSelectMask) switch
    {
        0 => LisaMemoryArea.Rom,
        SpecialRegisters => LisaMemoryArea.MmuRegisters,
        _ => LisaMemoryArea.None
    };

    // A device on the low byte of the bus answers only at odd addresses, and the floppy disk controller's shared RAM
    // not at all while DIS is set.
    private static LisaMemoryArea IoArea(uint address, bool floppyDisabled)
    {
        bool odd = (address & 1) != 0;
        return IoBlock(address) switch
        {
            IoDecode.Slot => LisaMemoryArea.Slots,
            IoDecode.FloppyRam when odd && !floppyDisabled => LisaMemoryArea.FloppyRam,
            IoDecode.KeyboardVia or IoDecode.ParallelVia or IoDecode.Scc when odd => LisaMemoryArea.Devices,
            IoDecode.Latches or IoDecode.VideoLatch or IoDecode.ErrorLatch or IoDecode.Status => LisaMemoryArea.Board,
            _ => LisaMemoryArea.None
        };
    }

    // What a read of the I/O space gives, without its side effects.
    private byte PeekIo(uint address)
    {
        bool odd = (address & 1) != 0;
        switch (IoBlock(address))
        {
            case IoDecode.FloppyRam:
                return odd && !_floppy.IsDisabled ? Floppy.Ram[SharedIndex(address)] : (byte)0xFF;
            case IoDecode.KeyboardVia:
                return odd ? KeyboardVia.Peek((byte)((address >> 1) & 0xF)) : (byte)0xFF;
            case IoDecode.ParallelVia:
                if (!odd) { return 0xFF; }

                // A read puts the drive's levels on the VIA's port inputs first (see AccessParallelVia); a BSY/ edge
                // it would pass to CA1 is not seen here.
                ProFile.PeekInputs(out byte portA, out byte portB);
                return ParallelVia.Peek((byte)((address >> 3) & 0xF), portA, portB);
            case IoDecode.Latches:
                return 0;
            case IoDecode.VideoLatch:
                return odd ? (byte)0 : Video.Page;
            case IoDecode.ErrorLatch:
                return ByteOf(_errorLatch, address);
            case IoDecode.Status:
                return ByteOf((ushort)(StatusFixed | Video.StatusBits | (HardError ? 0 : StatusNoHardError)), address);
            default:
                // The slots, the serial controller and addresses nothing answers.
                return 0xFF;
        }
    }

    // The floppy disk controller's shared RAM byte an odd address reaches.
    private static int SharedIndex(uint address) => (int)((address >> 1) & (LisaFloppyController.RamSize - 1));

    private static byte ByteOf(ushort word, uint address) => (address & 1) != 0 ? (byte)word : (byte)(word >> 8);

    private static int Segment(uint address) => (int)((address >> 17) & 0x7F);

    private static ushort Merge(ushort old, ushort value, M68000DataStrobes strobes) => strobes switch
    {
        M68000DataStrobes.Upper => (ushort)((value & 0xFF00) | (old & 0x00FF)),
        M68000DataStrobes.Lower => (ushort)((old & 0xFF00) | (value & 0x00FF)),
        _ => value
    };
}
