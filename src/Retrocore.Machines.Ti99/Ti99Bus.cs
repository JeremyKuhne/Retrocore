// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.Tms9900;
using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Ti99;

/// <summary>
///  The TI-99/4A console's memory and CRU as its TMS 9900 sees them: the ROM and the scratchpad RAM on the 16-bit
///  side, the video display processor, the sound chip, the GROMs, the cartridge and the I/O port behind the wait-state
///  logic, and the TMS 9901 on the CRU.
/// </summary>
/// <remarks>
///  <para>
///   Designed from the documents of <c>docs/Ti99.md</c>, by their numbers there: [1] the TMS 9900 data manual, [2] the
///   TMS 9901 data manual, [3] the <i>Console and Peripheral Expansion System Technical Data</i>, [5] the
///   <i>Editor/Assembler</i> manual, [8] the console schematic (sheet 2, the processor and the data multiplexer; sheet
///   3, the 9901; sheet 4, the decoding, GROMs, sound chip and I/O port), [10] the port pin assignments, [12] the
///   SN76489 data sheet and [47] a MICROpendium article on the 32K modification's wait states.
///  </para>
///  <para>
///   The 16-bit side: the console ROM's two 4 KB chips (<c>&gt;0000</c>-<c>&gt;1FFF</c>, -ROMEN) and the two
///   128-byte RAMs (<c>&gt;8000</c>-<c>&gt;83FF</c>) are on the processor's own data bus [8, sheet 2]. The RAM is
///   selected by -MB4 (<c>&gt;8000</c>-<c>&gt;9FFF</c>) with A3-A5 low and addressed by A8-A14, so its 256 bytes
///   repeat at <c>&gt;8000</c>, <c>&gt;8100</c>, <c>&gt;8200</c> and <c>&gt;8300</c> [8, sheets 2 and 4] [3 B.1.2].
///   Neither adds wait states; code that must keep off the 8-bit peripheral bus, such as the speech module's reads,
///   runs from the area the 16-bit bus reaches, for example the scratchpad at <c>&gt;8328</c> [5 §22.1.1].
///  </para>
///  <para>
///   A console may have the 32K modification of its time, which puts the memory expansion's RAM on the 16-bit side:
///   <see cref="ExpansionRam"/>, at the card's addresses. The modification eliminates the wait states there [47], and
///   the RAM, on the processor's own data bus, takes a word in one cycle.
///  </para>
///  <para>
///   Every other memory cycle starts the wait-state generator [8, sheet 2] and is two byte cycles, the odd byte's
///   first; Figure B marks clock cycles 2-5 as wait states, and the processor takes the word at φ1 of clock cycle 6
///   [3 A.6, Figure B]. That is <see cref="MultiplexedWaitClocks"/> wait clocks. The video display processor is on the
///   16-bit bus's even byte [8, sheet 2] and the sound chip, the GROMs, the cartridge and the I/O port on the 8-bit
///   D0-D7 [8, sheets 2 and 4].
///  </para>
///  <para>
///   The devices at <c>&gt;8400</c>-<c>&gt;9FFF</c> are selected by a 74LS138 (U505) on A3-A5 with -MB4 and A15 as
///   enables, so a device sees only the even byte's cycle, the word's most significant byte. Its other enable is
///   low only for a read with A5 high, so reads of <c>&gt;8400</c>, <c>&gt;8C00</c>, <c>&gt;9400</c> and
///   <c>&gt;9C00</c>, the write-only blocks, select nothing, which keeps the read the processor makes before each
///   write from reaching them [8, sheet 4]. In each 1 KB block [3 A.3] [5 §16.5, §24.2]:
///  </para>
///  <list type="bullet">
///   <item>
///    <description>
///     <c>&gt;8400</c>: the sound chip's CE, with WE [8, sheet 4].
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>&gt;8800</c>: the VDP's CSR; A14 is its MODE, data or status.
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>&gt;8C00</c>: the VDP's CSW, with WE; A14 is its MODE, data or address.
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>&gt;9000</c>-<c>&gt;97FF</c>: SBE, the speech module's select on the I/O port.
///    </description>
///   </item>
///   <item>
///    <description>
///     <c>&gt;9800</c>-<c>&gt;9FFF</c>: the GROMs' GS, with M0 on A14 (data or address) and M1 on DBIN (read or
///     write) [8, sheet 4] [10].
///    </description>
///   </item>
///  </list>
///  <para>
///   The sound chip's READY joins the processor's READY [8, sheet 4], so a write waits while the chip takes about 32
///   of its clocks to load the byte [12]: <see cref="SoundReadyClocks"/> more, for the SN76489 on its 3.58 MHz clock
///   [8, sheet 4].
///  </para>
///  <para>
///   The 9901 is the console's only CRU device: its chip enable is A3-A5 low, the CRU's <c>&gt;0000</c>-
///   <c>&gt;03FE</c> in software addresses, and its select lines S0-S4 are A10-A14, so its 32 bits repeat through
///   that space [8, sheet 3] [3 A.4, D.3.2]. The select lines see every memory cycle too, which can update the 9901's
///   clock read register [2 §2.5]. The I/O port sees every CRU write and answers the reads the 9901 does not.
///  </para>
///  <para>
///   This model's reading of the schematic (the console's ROMs run on it, which doesn't test each point):
///  </para>
///  <list type="bullet">
///   <item>
///    <description>
///     A byte nothing drives reads as <c>&gt;FF</c>, from the pull-ups on D0-D7 [8, sheet 4], and the 16-bit side's
///     odd byte of a VDP read is the latched odd-byte cycle's, so also <c>&gt;FF</c>. An undriven CRUIN reads 0.
///    </description>
///   </item>
///   <item>
///    <description>
///     A write in <c>&gt;8800</c>-<c>&gt;8BFF</c> selects the VDP's CSR too, so the VDP makes a read, which
///     advances its address or clears its status; a write in <c>&gt;9000</c>-<c>&gt;93FF</c> or
///     <c>&gt;9800</c>-<c>&gt;9BFF</c> is a speech or GROM write, since DBIN, not A5, gives the direction.
///    </description>
///   </item>
///   <item>
///    <description>
///     The VDP's cycles take the same wait states as the 8-bit side's, since only -ROMEN and the RAM's select keep
///     an unmodified console's generator from starting [8, sheet 2].
///    </description>
///   </item>
///   <item>
///    <description>
///     The 16-bit side's expansion RAM answers alone: the data multiplexer doesn't run, and the I/O port sees none of
///     its cycles.
///    </description>
///   </item>
///   <item>
///    <description>
///     The sound chip's READY time is added whole to the cycle's wait states; how much of it overlaps the byte
///     cycle's own is not worked out. The I/O port's READY, which a disk controller holds until its data is ready,
///     is added to the instruction's clocks by the console (<see cref="ITi99IoPort.TakeReadyClocks"/>). GROM READY is
///     not modeled.
///    </description>
///   </item>
///   <item>
///    <description>
///     The external instructions (<c>IDLE</c>, <c>RSET</c>, <c>CKON</c>, <c>CKOF</c>, <c>LREX</c>) pulse CRUCLK,
///     which the console decodes without A0-A2 [3 B.1.3.1], but what A3-A14 and CRUOUT carry meanwhile is not
///     documented [1 §2.6], so they write nothing here.
///    </description>
///   </item>
///  </list>
/// </remarks>
public sealed class Ti99Bus : ISignaledBus<ushort, ushort, Tms9900BusAccess>, ITms9900CruBus
{
    /// <summary>
    ///  The console ROM's size.
    /// </summary>
    public const int RomSize = 0x2000;

    /// <summary>
    ///  The scratchpad RAM's size.
    /// </summary>
    public const int RamSize = 0x100;

    /// <summary>
    ///  The wait clocks a cycle off the 16-bit side takes: clock cycles 2-5 of the six in which the processor
    ///  takes the word at clock cycle 6 [3 A.6, Figure B] [8, sheet 2].
    /// </summary>
    public const int MultiplexedWaitClocks = 4;

    /// <summary>
    ///  The wait clocks the sound chip's READY adds to a write: 32 clocks [12] of its 3.58 MHz clock [8, sheet 4]
    ///  (3.579545 MHz, the VDP's 10.738635 MHz over 3 [22]) in 3 MHz processor clocks [8, sheet 2], rounded up.
    /// </summary>
    public const int SoundReadyClocks = 27;

    private const byte OpenBus = 0xFF;

    // The CRU bit addresses the 9901's chip enable covers: A3-A5 low, the top three of A3-A14.
    private const int PsiBits = 0x200;
    private const int PsiSelectMask = 0x1F;

    private readonly byte[] _rom = new byte[RomSize];
    private readonly byte[] _ram = new byte[RamSize];
    private Tmc0430[] _groms = [];
    private byte[]? _expansionRam;

    /// <summary>
    ///  Creates the bus.
    /// </summary>
    /// <param name="rom">
    ///  The console ROM, at most <see cref="RomSize"/> bytes from <c>&gt;0000</c>, each word's even byte first.
    /// </param>
    /// <param name="video">The video display processor.</param>
    /// <param name="sound">The sound chip.</param>
    /// <param name="psi">The TMS 9901.</param>
    /// <param name="groms">The GROMs on the GROM lines: the console's and a cartridge's.</param>
    /// <exception cref="ArgumentOutOfRangeException">
    ///  <paramref name="rom"/> is longer than <see cref="RomSize"/>.
    /// </exception>
    public Ti99Bus(ReadOnlySpan<byte> rom, Tms9918 video, Sn76489 sound, Tms9901 psi, IReadOnlyList<Tmc0430> groms)
    {
        ArgumentOutOfRangeException.ThrowIfGreaterThan(rom.Length, RomSize, nameof(rom));
        ArgumentNullException.ThrowIfNull(video);
        ArgumentNullException.ThrowIfNull(sound);
        ArgumentNullException.ThrowIfNull(psi);
        ArgumentNullException.ThrowIfNull(groms);
        rom.CopyTo(_rom);
        Video = video;
        Sound = sound;
        Psi = psi;
        Groms = groms;
    }

    /// <summary>
    ///  Gets the video display processor.
    /// </summary>
    public Tms9918 Video { get; }

    /// <summary>
    ///  Gets the sound chip.
    /// </summary>
    public Sn76489 Sound { get; }

    /// <summary>
    ///  Gets the TMS 9901.
    /// </summary>
    public Tms9901 Psi { get; }

    /// <summary>
    ///  Gets or sets the GROMs on the GROM lines, which all see every GROM access.
    /// </summary>
    public IReadOnlyList<Tmc0430> Groms
    {
        get => _groms;
        set
        {
            ArgumentNullException.ThrowIfNull(value);
            _groms = value as Tmc0430[] ?? [.. value];
        }
    }

    /// <summary>
    ///  Gets or sets the cartridge's memory at <c>&gt;6000</c>-<c>&gt;7FFF</c>, or null for none.
    /// </summary>
    public ITi99CartridgeRom? Cartridge { get; set; }

    /// <summary>
    ///  Gets or sets the keyboard and joysticks on the 9901's P2-P5 and INT3-INT10, or null for none: the bus puts
    ///  their rows on the 9901's pins before each 9901 CRU read and after each 9901 CRU write.
    /// </summary>
    public Ti99Keyboard? Keyboard { get; set; }

    /// <summary>
    ///  Gets or sets the cassette interface, told when the tape input's CRU bit is read, or null for none.
    /// </summary>
    public Ti99Cassette? Cassette { get; set; }

    /// <summary>
    ///  Gets or sets what is plugged into the I/O port, or null for nothing.
    /// </summary>
    public ITi99IoPort? IoPort { get; set; }

    /// <summary>
    ///  Gets the scratchpad RAM.
    /// </summary>
    public Span<byte> Ram => _ram;

    /// <summary>
    ///  Gets the memory expansion's RAM on the 16-bit side, in the card's order (<see cref="Ti99MemoryExpansion"/>), or an
    ///  empty span in a console without the modification (<see cref="AddExpansionRam"/>).
    /// </summary>
    public Span<byte> ExpansionRam => _expansionRam;

    /// <summary>
    ///  Adds the memory expansion's 32K to the 16-bit side, at <c>&gt;2000</c>-<c>&gt;3FFF</c> and
    ///  <c>&gt;A000</c>-<c>&gt;FFFF</c>, as the console's modification does; it starts as zeros.
    /// </summary>
    public void AddExpansionRam() => _expansionRam ??= new byte[Ti99MemoryExpansion.Size];

    /// <summary>
    ///  Gets the console ROM.
    /// </summary>
    public ReadOnlySpan<byte> Rom => _rom;

    /// <summary>
    ///  Gets what an address reaches.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The area.</returns>
    public static Ti99MemoryArea AreaAt(ushort address) => address switch
    {
        < 0x2000 => Ti99MemoryArea.Rom,
        < 0x4000 => Ti99MemoryArea.LowExpansion,
        < 0x6000 => Ti99MemoryArea.Dsr,
        < 0x8000 => Ti99MemoryArea.Cartridge,
        < 0xA000 => Ti99MemoryArea.Scratchpad + ((address - 0x8000) >> 10),
        _ => Ti99MemoryArea.HighExpansion
    };

    /// <summary>
    ///  Gets what a write at an address reaches: as <see cref="AreaAt"/>, but a write in the speech module's or the
    ///  GROMs' read block goes to its write port, since only a read is decoded by A5 there.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The area.</returns>
    public static Ti99MemoryArea WriteAreaAt(ushort address) => AreaAt(address) switch
    {
        Ti99MemoryArea.SpeechRead => Ti99MemoryArea.SpeechWrite,
        Ti99MemoryArea.GromRead => Ti99MemoryArea.GromWrite,
        Ti99MemoryArea area => area
    };

    /// <summary>
    ///  Reads a byte without a bus cycle: the ROM's, the scratchpad's, the 16-bit side's expansion RAM's, or what the
    ///  cartridge or the I/O port's memory peeks. Everything else gives <c>&gt;FF</c>: the devices are reached only by
    ///  bus cycles, which can have effects.
    /// </summary>
    /// <param name="address">The byte's address.</param>
    /// <returns>The byte.</returns>
    public byte Peek(ushort address) => address switch
    {
        < 0x2000 => _rom[address],
        >= 0x6000 and < 0x8000 => Cartridge?.Peek(address) ?? OpenBus,
        >= 0x8000 and < 0x8400 => _ram[address & (RamSize - 1)],
        _ when IsExpansionRam(address, out int offset) => ExpansionRam[offset],
        < 0x6000 or >= 0xA000 => IoPort?.PeekMemory(address) ?? OpenBus,
        _ => OpenBus
    };

    /// <summary>
    ///  Gets or sets the list each memory cycle is added to, for a debugger; null, the default, to keep none.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A cycle for a byte operand (<see cref="Tms9900BusAccess.EvenByte"/> or
    ///   <see cref="Tms9900BusAccess.OddByte"/>) is the byte's, though its whole word moves; any other is the word's.
    ///   The cycles are not numbered.
    ///  </para>
    /// </remarks>
    public List<ProcessorCycle>? Trace { get; set; }

    /// <summary>
    ///  Gets or sets the console, whose chips catch up with the processor before it reaches one, or null for a bus alone.
    /// </summary>
    internal Ti99Console? Console { get; set; }

    /// <inheritdoc/>
    public BusResponse Read(ushort address, Tms9900BusAccess access, out ushort value)
    {
        BusResponse response = ReadCycle(address, out value);
        Trace?.Add(Cycle(address, access, value, BusOperation.Read));
        return response;
    }

    private static ProcessorCycle Cycle(ushort address, Tms9900BusAccess access, ushort value, BusOperation operation)
    {
        bool even = (access & Tms9900BusAccess.EvenByte) != 0;
        bool odd = (access & Tms9900BusAccess.OddByte) != 0;
        return new()
        {
            Address = (uint)((address & 0xFFFE) | (odd ? 1 : 0)),
            Value = even ? (ushort)(value >> 8) : odd ? (byte)value : value,
            Operation = operation,
            IsOpcodeFetch = (access & Tms9900BusAccess.InstructionAcquisition) != 0,
            IsWord = !even && !odd
        };
    }

    // Whether an address is in the 16-bit side's expansion RAM, and where.
    private bool IsExpansionRam(ushort address, out int offset)
    {
        offset = _expansionRam is null ? -1 : Ti99MemoryExpansion.OffsetOf(address);
        return offset >= 0;
    }

    private BusResponse ReadCycle(ushort address, out ushort value)
    {
        address &= 0xFFFE;
        Psi.Select(PsiSelect(address));
        switch (address)
        {
            case < 0x2000:
                value = (ushort)((_rom[address] << 8) | _rom[address + 1]);
                return BusResponse.Acknowledged;
            case >= 0x8000 and < 0x8400:
                int ramRead = address & (RamSize - 1);
                value = (ushort)((_ram[ramRead] << 8) | _ram[ramRead + 1]);
                return BusResponse.Acknowledged;
            case >= 0x8000 and < 0xA000:
                value = (ushort)((ReadDevice(address) << 8) | OpenBus);
                return BusResponse.AcknowledgedAfter(MultiplexedWaitClocks);
            case var _ when IsExpansionRam(address, out int offset):
                value = (ushort)((ExpansionRam[offset] << 8) | ExpansionRam[offset + 1]);
                return BusResponse.Acknowledged;
            default:
                byte odd = ReadByte((ushort)(address | 1));
                value = (ushort)((ReadByte(address) << 8) | odd);
                return BusResponse.AcknowledgedAfter(MultiplexedWaitClocks);
        }
    }

    /// <inheritdoc/>
    public BusResponse Write(ushort address, Tms9900BusAccess access, ushort value)
    {
        Trace?.Add(Cycle(address, access, value, BusOperation.Write));
        address &= 0xFFFE;
        Psi.Select(PsiSelect(address));
        switch (address)
        {
            case < 0x2000:
                return BusResponse.Acknowledged;
            case >= 0x8000 and < 0x8400:
                int ramWrite = address & (RamSize - 1);
                _ram[ramWrite] = (byte)(value >> 8);
                _ram[ramWrite + 1] = (byte)value;
                return BusResponse.Acknowledged;
            case >= 0x8000 and < 0xA000:
                return BusResponse.AcknowledgedAfter(MultiplexedWaitClocks + WriteDevice(address, (byte)(value >> 8)));
            case var _ when IsExpansionRam(address, out int offset):
                ExpansionRam[offset] = (byte)(value >> 8);
                ExpansionRam[offset + 1] = (byte)value;
                return BusResponse.Acknowledged;
            default:
                WriteByte((ushort)(address | 1), (byte)value);
                WriteByte(address, (byte)(value >> 8));
                return BusResponse.AcknowledgedAfter(MultiplexedWaitClocks);
        }
    }

    /// <inheritdoc/>
    public bool ReadCru(ushort bitAddress)
    {
        Synchronize(bitAddress, isWrite: false);
        int select = bitAddress & PsiSelectMask;
        if (bitAddress < PsiBits)
        {
            Keyboard?.Apply(Psi);
            Keyboard?.InputRead(Psi, select);
            if (select == Ti99Cassette.InputBit) { Cassette?.InputRead(Psi); }
            return Psi.ReadBit(select);
        }

        Psi.Select(select);
        return IoPort?.ReadCru(bitAddress) ?? false;
    }

    /// <inheritdoc/>
    public void WriteCru(ushort bitAddress, bool value)
    {
        Synchronize(bitAddress, isWrite: true);
        int select = bitAddress & PsiSelectMask;
        if (bitAddress < PsiBits)
        {
            Psi.WriteBit(select, value);
            Keyboard?.Apply(Psi);
        }
        else
        {
            Psi.Select(select);
        }

        Cartridge?.WriteCru(bitAddress, value);
        IoPort?.WriteCru(bitAddress, value);
    }

    /// <inheritdoc/>
    public void External(Tms9900ExternalInstruction instruction)
    {
        // What A3-A14 and CRUOUT carry during an external instruction is not documented (see the remarks).
    }

    // The 9901's S0-S4 are A10-A14 [8, sheet 3].
    private static int PsiSelect(ushort address) => (address >> 1) & PsiSelectMask;

    // A read of the even byte's cycle at >8400->9FFF, the devices U505 selects [8, sheet 4].
    private byte ReadDevice(ushort address)
    {
        bool modeHigh = (address & 2) != 0;
        switch (address & 0x1C00)
        {
            case 0x0800:
                Synchronize();
                return modeHigh ? Video.ReadStatus() : Video.ReadData();
            case 0x1000:
                Synchronize();
                return IoPort?.ReadSpeech() ?? OpenBus;
            case 0x1800:
                return modeHigh ? ReadGromAddress() : ReadGromData();
            default:
                // >8400, >8C00, >9400 and >9C00: A5 high with DBIN selects nothing.
                return OpenBus;
        }
    }

    // A write of the even byte's cycle at >8400->9FFF; returns the wait clocks a device adds.
    private int WriteDevice(ushort address, byte value)
    {
        bool modeHigh = (address & 2) != 0;
        switch (address & 0x1C00)
        {
            case 0x0400:
                Synchronize();
                Sound.Write(value);
                return SoundReadyClocks;
            case 0x0800:
                // CSR is decoded without DBIN: the VDP makes a read (see the remarks).
                Synchronize();
                _ = modeHigh ? Video.ReadStatus() : Video.ReadData();
                break;
            case 0x0C00:
                Synchronize();
                if (modeHigh)
                {
                    Video.WriteControl(value);
                }
                else
                {
                    Video.WriteData(value);
                }

                break;
            case 0x1000 or 0x1400:
                Synchronize();
                IoPort?.WriteSpeech(value);
                break;
            default:
                // >9800->9FFF: GS with M1 low is a write whatever A5 is.
                foreach (Tmc0430 grom in _groms)
                {
                    if (modeHigh)
                    {
                        grom.WriteAddress(value);
                    }
                    else
                    {
                        grom.WriteData(value);
                    }
                }

                break;
        }

        return 0;
    }

    private byte ReadGromData()
    {
        byte? value = null;
        foreach (Tmc0430 grom in _groms)
        {
            value = grom.ReadData() ?? value;
        }

        return value ?? OpenBus;
    }

    private byte ReadGromAddress()
    {
        // Every GROM drives the address, all with the same value, and each one's counter shifts.
        byte value = OpenBus;
        bool first = true;
        foreach (Tmc0430 grom in _groms)
        {
            byte read = grom.ReadAddress();
            if (first)
            {
                value = read;
                first = false;
            }
        }

        return value;
    }

    // The even byte's cycle is the second, which ends as the processor takes the word, so its device is reached there.
    private void Synchronize() => Console?.Synchronize(MultiplexedWaitClocks);

    // A scan of the keyboard, the CRU's commonest use, meets nothing the time changes: it reads the rows (bits 3-10) and
    // writes the column (18-21), and the rows' bits are the 9901's clock only in its clock mode. A write to bit 3 isn't
    // one: it clears the timer's interrupt.
    private void Synchronize(ushort bitAddress, bool isWrite)
    {
        uint keyboardBits = isWrite ? 0x003C_0000u : 0x0000_07F8u;
        if (bitAddress < PsiBits && !Psi.IsClockMode && ((keyboardBits >> (bitAddress & PsiSelectMask)) & 1) != 0)
        {
            return;
        }

        Console?.SynchronizeCru();
    }

    // One byte cycle of the 8-bit side outside >8000->9FFF.
    private byte ReadByte(ushort address)
    {
        if (address is >= 0x6000 and < 0x8000) { return Cartridge?.Read(address) ?? OpenBus; }

        // The cards' registers are at the top of the DSR space's 4 KB halves. The rest is ROM or RAM, which only the HFDC's
        // DMA changes with time: a program that polls the controller's status for its end brings
        // the DMA up to then.
        if ((address & 0xEF00) == 0x4F00) { Synchronize(); }
        return IoPort?.ReadMemory(address) ?? OpenBus;
    }

    private void WriteByte(ushort address, byte value)
    {
        if (address is >= 0x6000 and < 0x8000)
        {
            Cartridge?.Write(address, value);
        }
        else
        {
            if ((address & 0xE000) == 0x4000) { Synchronize(); }
            IoPort?.WriteMemory(address, value);
        }
    }
}
