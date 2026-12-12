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
///  I/O space; and of the I/O board, so far, its two VIAs, the COPs and the floppy disk controller.
/// </summary>
/// <remarks>
///  <para>
///   The I/O board's VIAs answer at <c>$DD81</c> (the keyboard VIA, registers two bytes apart) and <c>$D901</c> (the
///   parallel port VIA, eight apart), on the low byte of the bus, as the manual's figures 2-12 and 2-13 give them,
///   ending their cycles with VPA; the floppy disk controller's shared RAM answers at <c>$C001</c>-<c>$C7FF</c>, on the
///   low byte too (see <see cref="LisaFloppyController"/>). The serial controller comes in a later slice; until then an
///   access to it, or to an address in <c>$C000</c>-<c>$DFFF</c> nothing answers, ends in a bus error, as a cycle
///   nothing answers does on the Lisa, whose bus timer ends it after 30-300 µs. The expansion slots,
///   <c>$0000</c>-<c>$BFFF</c>, are empty and read <c>$FFFF</c>, as MAME's do.
///  </para>
///  <para>
///   Main memory starts at physical address 0 and is <see cref="RamSize"/> bytes; an access above it ends in a bus
///   error. Where the memory boards sit for sizes under 2 MB, and what the boot ROM expects of the space above them,
///   is still to check against the boot ROM.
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
    ///  The status register's bits the video doesn't drive: bits 0 and 1, the soft and hard memory errors, active low,
    ///  read 1 with no memory error; bit 7 reads 1, and bit 3, the bus timeout, 0, as MAME's do.
    /// </summary>
    public const ushort StatusFixed = 0x0083;

    /// <summary>
    ///  The 68000 clocks in a cycle of the VIAs' clock, the 68000's E clock, on the Lisa and Lisa 2/5 (MAME gives the
    ///  Lisa 2/10's and the Macintosh XL's VIAs a cycle of four 68000 clocks).
    /// </summary>
    public const int ClocksPerViaCycle = 10;

    // Special I/O decodes the logical address. The manual's section 2.4 gives the fields: bits 14-16 clear for the
    // boot ROM and 010 for the MMU's registers, bits 17-23 a register's segment, and bit 3 the origin (1) or the
    // limit (0). Its section 4 is not consistent about the levels; MAME selects with the same bits.
    private const uint SpecialSelectMask = 0x1_C000;
    private const uint SpecialRegisters = 0x8000;
    private const uint OriginSelect = 0x0008;

    // I/O space.
    private const uint SlotsEnd = 0xC000;
    private const uint BoardStart = 0xE000;
    private const uint FloppyRamStart = 0xC000;
    private const uint FloppyRamEnd = 0xC800;
    private const uint KeyboardViaStart = 0xDD80;
    private const uint KeyboardViaEnd = 0xDDA0;
    private const uint ParallelViaStart = 0xD900;
    private const uint ParallelViaEnd = 0xD980;

    private readonly byte[] _rom;
    private readonly byte[] _ram;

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
        Video = new LisaVideo(videoProm, _ram);
        KeyboardVia = new Via6522(ViaClock);
        ParallelVia = new Via6522(ViaClock);
        Cops = new LisaCops(copRom, KeyboardVia);
        Floppy = new LisaFloppyController(floppyRom, floppyStateProm, KeyboardVia, ParallelVia);
        Reset();
    }

    /// <summary>
    ///  Gets the MMU.
    /// </summary>
    public LisaMmu Mmu { get; } = new();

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
    ///  Gets the keyboard VIA, which talks to the keyboard, mouse and clock COP on port A and drives the speaker and
    ///  two parallel port lines. It interrupts at level 2.
    /// </summary>
    public Via6522 KeyboardVia { get; }

    /// <summary>
    ///  Gets the parallel port VIA, whose port A also loads the contrast latch. It interrupts at level 1.
    /// </summary>
    public Via6522 ParallelVia { get; }

    /// <summary>
    ///  Gets the I/O board's and the keyboard's COPs, which run from power-up: the 68000 is to be held in reset until
    ///  <see cref="LisaCops.PowerOn"/>.
    /// </summary>
    public LisaCops Cops { get; }

    /// <summary>
    ///  Gets the floppy disk controller, which runs from power-up.
    /// </summary>
    public LisaFloppyController Floppy { get; }

    /// <summary>
    ///  Gets the interrupt level the boards request: 2 for the keyboard VIA, else 1 for the vertical retrace interrupt,
    ///  the parallel port VIA or the floppy disk controller, else 0. All are autovectored.
    /// </summary>
    public int InterruptLevel => KeyboardVia.InterruptRequested
        ? 2
        : Video.InterruptRequest || ParallelVia.InterruptRequested || Floppy.InterruptRequest ? 1 : 0;

    /// <summary>
    ///  Runs the video, the VIAs, the COPs and the floppy disk controller to a 68000 clock, all but the video in step,
    ///  each cycle in the order it ends.
    /// </summary>
    /// <param name="clocks">The 68000 clocks since power-up.</param>
    /// <exception cref="ArgumentOutOfRangeException">
    ///  <paramref name="clocks"/> is before <see cref="LisaVideo.Clock"/>.
    /// </exception>
    public void RunTo(ulong clocks)
    {
        Video.RunTo(clocks);
        long cycles = (long)(clocks / ClocksPerViaCycle);
        while (true)
        {
            ulong via = ViaClock.Cycles < cycles ? (ulong)(ViaClock.Cycles + 1) * ClocksPerViaCycle : ulong.MaxValue;
            ulong cop = Cops.NextCycleClock;
            ulong floppy = Floppy.NextCycleClock;
            if (via <= cop && via <= floppy && via != ulong.MaxValue)
            {
                ViaClock.Advance();
            }
            else if (cop <= floppy && cop <= clocks)
            {
                Cops.Step();
            }
            else if (floppy <= clocks)
            {
                Floppy.Step();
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
    ///  Resets the board: setup mode in context 0, interrupts and error detection off, and the video address latch at
    ///  <see cref="LisaVideo.PageAtReset"/>, and the VIAs reset. Memory, the MMU's registers, the video's timing, the
    ///  COPs and the floppy disk controller keep on.
    /// </summary>
    public void Reset()
    {
        Mmu.Reset();
        DiagnosticOne = false;
        DiagnosticTwo = false;
        SoftErrorDetect = false;
        HardErrorDetect = false;
        Video.Reset();
        KeyboardVia.Reset();
        ParallelVia.Reset();
    }

    /// <inheritdoc/>
    public BusResponse Read(uint address, M68000BusAccess access, out ushort value)
    {
        value = 0;
        if (access.IsInterruptAcknowledge)
        {
            // Every level is autovectored.
            return BusResponse.Peripheral;
        }

        switch (Mmu.Translate(address, access.IsSupervisor, write: false, out uint physical))
        {
            case LisaSpace.Memory:
                if (physical >= (uint)_ram.Length) { return BusResponse.BusError; }
                value = BinaryPrimitives.ReadUInt16BigEndian(_ram.AsSpan((int)(physical & ~1u)));
                return BusResponse.Acknowledged;
            case LisaSpace.SpecialIo:
                return ReadSpecial(physical, out value);
            case LisaSpace.Io:
                return ReadIo(physical, access.Strobes, out value);
            default:
                return BusResponse.BusError;
        }
    }

    /// <inheritdoc/>
    public BusResponse Write(uint address, M68000BusAccess access, ushort value)
    {
        if (access.IsInterruptAcknowledge)
        {
            return BusResponse.BusError;
        }

        switch (Mmu.Translate(address, access.IsSupervisor, write: true, out uint physical))
        {
            case LisaSpace.Memory:
                if (physical >= (uint)_ram.Length) { return BusResponse.BusError; }
                int even = (int)(physical & ~1u);
                if ((access.Strobes & M68000DataStrobes.Upper) != 0) { _ram[even] = (byte)(value >> 8); }
                if ((access.Strobes & M68000DataStrobes.Lower) != 0) { _ram[even + 1] = (byte)value; }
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
                value = ReadVia(KeyboardVia, (byte)((address >> 1) & 0xF), strobes);
                return BusResponse.Peripheral;
            case IoDecode.ParallelVia:
                value = ReadVia(ParallelVia, (byte)((address >> 3) & 0xF), strobes);
                return BusResponse.Peripheral;
            case IoDecode.Latches:
                // A read sets or clears a latch as a write does, and reads nothing in particular.
                Latch(address);
                return BusResponse.Acknowledged;
            case IoDecode.VideoLatch:
                value = (ushort)(Video.Page << 8);
                return BusResponse.Acknowledged;
            case IoDecode.ErrorLatch:
                // No memory error is recorded until memory errors are emulated; $FFFF is what MAME's latch reads with none.
                value = 0xFFFF;
                return BusResponse.Acknowledged;
            case IoDecode.Status:
                value = (ushort)(StatusFixed | Video.StatusBits);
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
                WriteVia(KeyboardVia, (byte)((address >> 1) & 0xF), strobes, value);
                return BusResponse.Peripheral;
            case IoDecode.ParallelVia:
                WriteVia(ParallelVia, (byte)((address >> 3) & 0xF), strobes, value);
                return BusResponse.Peripheral;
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
                HardErrorDetect = set;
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

    // The floppy disk controller's RAM is on the low byte of the bus, as the VIAs are; its high byte reads $FF here
    // too. While DIS is set the controller doesn't answer, and the bus timer ends the cycle with a bus error.
    private BusResponse ReadFloppy(uint address, M68000DataStrobes strobes, out ushort value)
    {
        value = 0xFFFF;
        if ((strobes & M68000DataStrobes.Lower) == 0)
        {
            return Floppy.IsDisabled ? BusResponse.BusError : BusResponse.Acknowledged;
        }

        if (!Floppy.TryRead((int)((address >> 1) & 0x3FF), out byte data))
        {
            return BusResponse.BusError;
        }

        value = (ushort)(0xFF00 | data);
        return BusResponse.Acknowledged;
    }

    private BusResponse WriteFloppy(uint address, M68000DataStrobes strobes, ushort value)
    {
        if ((strobes & M68000DataStrobes.Lower) == 0)
        {
            return Floppy.IsDisabled ? BusResponse.BusError : BusResponse.Acknowledged;
        }

        return Floppy.TryWrite((int)((address >> 1) & 0x3FF), (byte)value)
            ? BusResponse.Acknowledged
            : BusResponse.BusError;
    }

    private static int Segment(uint address) => (int)((address >> 17) & 0x7F);

    private static ushort Merge(ushort old, ushort value, M68000DataStrobes strobes) => strobes switch
    {
        M68000DataStrobes.Upper => (ushort)((value & 0xFF00) | (old & 0x00FF)),
        M68000DataStrobes.Lower => (ushort)((old & 0xFF00) | (value & 0x00FF)),
        _ => value
    };
}
