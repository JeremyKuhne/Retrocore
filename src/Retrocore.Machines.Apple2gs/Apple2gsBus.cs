// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.W65C816;
using Retrocore.Machines.Apple2;

namespace Retrocore.Machines.Apple2gs;

/// <summary>
///  The Apple IIgs's memory as its 65C816 sees it: the FPI's fast RAM and ROM, and through it the Mega II's banks
///  <c>$E0</c> and <c>$E1</c>, soft switches and slots, each cycle taking the time the FPI gives it.
/// </summary>
/// <remarks>
///  <para>
///   Designed from the documents of <c>docs/AppleIIgsHardware.md</c>, by their numbers there: the memory map, shadowing
///   and the Shadow and Speed registers from [1 ch. 2, Tables 2-1 and 2-2] and [1 ch. 3], the registers' bits also from
///   [2 App. E], and what runs slow from [1 ch. 2, "I/O space addresses"] and the technical notes' account of the Mega
///   II select signal [4].
///  </para>
///  <para>
///   Banks <c>$00</c> and <c>$01</c> are fast RAM under the IIe's rules. A bank <c>$00</c> address goes to bank
///   <c>$01</c> where the switches choose auxiliary memory, <c>$C000</c>-<c>$CFFF</c> is the I/O space and
///   <c>$D000</c>-<c>$FFFF</c> the language card, until bit 6 of the Shadow register makes both plain RAM. A write to a
///   display page the Shadow register leaves enabled is written to the Mega II's RAM too. Banks <c>$E0</c> and
///   <c>$E1</c> are always under the IIe's rules.
///  </para>
///  <para>
///   Time: a fast cycle is <see cref="Apple2gsClock.FastCyclePeriods"/> clock periods. A cycle that needs the Mega II
///   waits for its next cycle to start and lasts as long as it does: the FPI stretches the processor's clock, so the
///   processor sees one long clock and no wait states [1 ch. 2, "Synchronization"]. At the slow speed every cycle is
///   one. The FPI refreshes its RAM about every 3.5 µs, during a cycle that is not one of its RAM's when there is one,
///   and otherwise by holding a RAM cycle for one fast cycle [1 ch. 2, "RAM control"] [4 IIgs #68].
///  </para>
///  <para>
///   This model's readings, where the documents are silent:
///  </para>
///  <list type="bullet">
///   <item>
///    <description>
///     A refresh comes due every <see cref="RefreshPeriods"/> periods (3.49 µs). A program running wholly from RAM
///     without an internal cycle then loses 10 percent, and one with some less; [1 ch. 2] says about 8 percent.
///    </description>
///   </item>
///   <item>
///    <description>
///     A bank with no memory reads as its own number, the byte the 65C816 leaves on the data bus.
///    </description>
///   </item>
///   <item>
///    <description>
///     A full card, 1 MB or 4 MB, repeats through bank <c>$7F</c> [1 ch. 3, Figure 3-9]. A card of another size
///     is taken to decode its own banks alone; the document leaves that to the card.
///    </description>
///   </item>
///   <item>
///    <description>
///     The disk motor detectors follow the motor switches whatever the Speed register's bits, which choose the slots
///     that slow the machine.
///    </description>
///   </item>
///   <item>
///    <description>
///     Bit 4 of the Speed register shadows the display pages of every fast bank, by its low bit, and not its
///     <c>$C000</c>-<c>$FFFF</c>. Apple says never to set it.
///    </description>
///   </item>
///   <item>
///    <description>
///     Through banks <c>$E0</c> and <c>$E1</c> every access is slow, the FPI's own registers and ROM included, as an
///     access to those banks selects the Mega II [4].
///    </description>
///   </item>
///  </list>
/// </remarks>
public sealed class Apple2gsBus : ISignaledBus<uint, byte, W65C816BusAccess>, IApple2SlotHost
{
    /// <summary>
    ///  The size of a 64 KB bank.
    /// </summary>
    public const int BankSize = 0x1_0000;

    /// <summary>
    ///  The most RAM a memory expansion card can add: 4 MB [1 ch. 3].
    /// </summary>
    public const int MaximumExpansion = 0x40_0000;

    /// <summary>
    ///  The clock periods from one refresh of the fast RAM to the next.
    /// </summary>
    public const int RefreshPeriods = 50;

    // Four rows of 256 KB, the most a card of 256-kilobit chips holds [1 ch. 3].
    private const int FullSmallCard = 0x10_0000;
    private const byte InhibitIo = 0x40;
    private const byte FastSpeed = 0x80;
    private const byte PowerOnStatus = 0x40;
    private const byte ShadowAllBanks = 0x10;
    private const byte MotorDetectors = 0x0F;
    private readonly int[] _readPages = new int[0x10000];
    private readonly byte[] _ram;
    private readonly byte[] _rom;
    private readonly int _firstRomBank;
    private readonly bool _shadowsTextPage2;
    private readonly int _boardSize;
    private readonly bool _expansionRepeats;
    private ulong _refreshDue = RefreshPeriods;
    private byte _motors;
    private bool _timed;

    /// <summary>
    ///  Creates the bus of a logic board, as power-up leaves it.
    /// </summary>
    /// <param name="version">The ROM, which chooses the logic board.</param>
    /// <param name="rom">The ROM's image, copied: 128 KB, or 256 KB for ROM 03, its lowest bank first.</param>
    /// <param name="expansion">
    ///  The memory expansion card's RAM in bytes: whole banks, up to 4 MB; none by default.
    /// </param>
    /// <param name="characters">The character generator (see <see cref="Apple2gsVideo"/>), or empty for none.</param>
    /// <exception cref="ArgumentException"><paramref name="rom"/> is the wrong size.</exception>
    /// <exception cref="ArgumentOutOfRangeException">
    ///  <paramref name="version"/> is not a ROM, or <paramref name="expansion"/> is out of range.
    /// </exception>
    public Apple2gsBus(
        Apple2gsRomVersion version,
        ReadOnlySpan<byte> rom,
        int expansion = 0,
        ReadOnlySpan<byte> characters = default)
    {
        if (!Enum.IsDefined(version)) { throw new ArgumentOutOfRangeException(nameof(version)); }
        ArgumentOutOfRangeException.ThrowIfNegative(expansion);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(expansion, MaximumExpansion);
        if (expansion % BankSize != 0)
        {
            throw new ArgumentOutOfRangeException(nameof(expansion), "Expansion RAM comes in 64 KB banks.");
        }

        bool largeBoard = version == Apple2gsRomVersion.Rom03;
        int romSize = largeBoard ? 4 * BankSize : 2 * BankSize;
        if (rom.Length != romSize)
        {
            throw new ArgumentException($"The ROM is {romSize} bytes, not {rom.Length}.", nameof(rom));
        }

        Version = version;
        _rom = rom.ToArray();
        _firstRomBank = 0x100 - romSize / BankSize;
        _shadowsTextPage2 = largeBoard;
        _boardSize = (largeBoard ? 16 : 2) * BankSize;
        _ram = new byte[_boardSize + expansion];
        _expansionRepeats = expansion is FullSmallCard or MaximumExpansion;
        MegaII = new(Clock, host: this, characters);
        Speed = largeBoard ? PowerOnStatus : (byte)0;
    }

    /// <summary>
    ///  Gets the ROM version, which chooses the logic board.
    /// </summary>
    public Apple2gsRomVersion Version { get; }

    /// <summary>
    ///  Gets a bank of the ROM, whatever the memory map shows.
    /// </summary>
    /// <param name="bank">The bank, up to <c>$FF</c>.</param>
    /// <returns>Its 64 KB, or none for a bank that this ROM doesn't have.</returns>
    public ReadOnlyMemory<byte> RomBank(int bank) =>
        bank < _firstRomBank || bank > 0xFF ? ReadOnlyMemory<byte>.Empty : _rom.AsMemory((bank - _firstRomBank) * BankSize, BankSize);

    /// <summary>
    ///  Gets the time.
    /// </summary>
    public Apple2gsClock Clock { get; } = new();

    /// <summary>
    ///  Gets the slow side.
    /// </summary>
    public MegaII MegaII { get; }

    /// <summary>
    ///  Gets the video.
    /// </summary>
    public Apple2gsVideo Video => MegaII.Video;

    /// <summary>
    ///  Gets the fast RAM, from bank <c>$00</c>: the board's, then the expansion card's.
    /// </summary>
    public Span<byte> FastRam => _ram;

    /// <summary>
    ///  Gets the Shadow register, <c>$C035</c>: a set bit inhibits shadowing of its area, and
    ///  bit 6 instead the I/O space and language card of banks <c>$00</c> and <c>$01</c>.
    /// </summary>
    public byte Shadow { get; private set; }

    /// <summary>
    ///  Gets the Speed register, <c>$C036</c>. Only the 1 MB board's has the power-on bit, 6 [1 ch. 2, Table 2-2].
    /// </summary>
    public byte Speed { get; private set; }

    /// <summary>
    ///  Gets the DMA register, <c>$C037</c>: the bank of a slot card's DMA.
    /// </summary>
    public byte DmaBank { get; private set; }

    /// <summary>
    ///  Gets whether the processor runs fast now: bit 7 of the Speed register, and no disk motor on in a slot whose
    ///  detector is enabled.
    /// </summary>
    public bool IsFast { get; private set; }

    /// <summary>
    ///  Resets the registers and switches, keeping the RAM and the time. The Speed register's power-on bit stays set,
    ///  since only the power switch sets it and only a program clears it.
    /// </summary>
    internal void Reset()
    {
        Shadow = 0;
        Speed &= PowerOnStatus;
        DmaBank = 0;
        _motors = 0;
        UpdateSpeed();
        MegaII.Reset();
    }

    /// <summary>
    ///  Clears the cached fast reads of banks <c>$00</c> and <c>$01</c>, the only fast banks whose mapping can change.
    /// </summary>
    internal void InvalidateReadPages() => Array.Clear(_readPages, 0, 2 * (BankSize >> 8));

    /// <summary>
    ///  Changes the RAM an address reads, with no time passing and no shadowing.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The value.</param>
    /// <returns>Whether the address reads RAM.</returns>
    public bool Poke(uint address, byte value)
    {
        Apple2gsTarget target = DecodeRead(address, vector: false);
        switch (target.Area)
        {
            case Apple2gsMemoryArea.FastRam: _ram[target.Offset] = value; return true;
            case Apple2gsMemoryArea.SlowRam: MegaII.Ram[target.Offset] = value; return true;
            default: return false;
        }
    }

    /// <summary>
    ///  Starts a processor clock.
    /// </summary>
    internal void BeginClock() => _timed = false;

    /// <summary>
    ///  Gets whether the processor has made an access in this clock, which gave the clock its time.
    /// </summary>
    internal bool ClockMadeAccess => _timed;

    /// <summary>
    ///  Ends an internal clock of the processor, which the FPI takes for an access to the address on the bus.
    /// </summary>
    /// <param name="address">The address the clock drove.</param>
    /// <param name="write">Whether it drove the write level.</param>
    /// <param name="value">The byte it drove, for a write.</param>
    /// <remarks>
    ///  <para>
    ///   VDA and VPA, which tell such a clock from an access, are not connected [6, sheet 1]. So it works the switches
    ///   and the cards, the "false" reads and writes of [2 ch. 2], and is slow where an access is.
    ///  </para>
    ///  <para>
    ///   RDY goes to the FPI's input for an invalid address, so a clock it holds is no access, nor is one after
    ///   <c>STP</c> or in reset here.
    ///  </para>
    /// </remarks>
    internal void FinishInternalClock(uint address, bool write, byte value)
    {
        if (write)
        {
            Apple2gsTarget target = DecodeWrite(address);
            if (target.Slow || target.InSlotSpace || target.Area == Apple2gsMemoryArea.Io || IsShadowed(target))
            {
                Write(address, W65C816BusAccess.None, value);
                return;
            }
        }
        else if (!IsFast || _readPages[address >> 8] == 0)
        {
            Apple2gsTarget target = DecodeRead(address, vector: false);
            if (target.Slow || target.InSlotSpace || target.Area == Apple2gsMemoryArea.Io)
            {
                ReadDecoded(address, vector: false, out _);
                return;
            }
        }

        FinishIdleClock();
    }

    /// <summary>
    ///  Ends a clock in which nothing reached the bus, giving it its time.
    /// </summary>
    internal void FinishIdleClock()
    {
        if (IsFast) { FastCycle(usesRam: false); }
        else
        {
            Clock.Synchronize();
            SlowCycle();
        }
    }

    /// <inheritdoc/>
    public BusResponse Read(uint address, W65C816BusAccess access, out byte value)
    {
        bool vector = (access & W65C816BusAccess.VectorPull) != 0;
        if (IsFast && !vector)
        {
            int page = _readPages[address >> 8];
            if (page != 0)
            {
                int low = (byte)address;
                value = page > 0 ? _ram[(page - 1) + low] : _rom[~page + low];
                _timed = true;
                FastCycle(usesRam: page > 0);
                return BusResponse.Acknowledged;
            }
        }

        return ReadDecoded(address, vector, out value);
    }

    private BusResponse ReadDecoded(uint address, bool vector, out byte value)
    {
        ushort offset = (ushort)address;
        Apple2gsTarget target = DecodeRead(address, vector);
        bool slow = target.Slow || !IsFast;
        if (slow) { Clock.Synchronize(); }
        else if (!vector && !target.InSlotSpace && (offset >> 8) != 0xC0)
        {
            // Only the $C0 page can mix I/O and memory. Slot ROMs also have access side effects.
            _readPages[address >> 8] = target.Area switch
            {
                Apple2gsMemoryArea.FastRam => (target.Offset & ~0xFF) + 1,
                Apple2gsMemoryArea.Rom => ~(target.Offset & ~0xFF),
                _ => 0
            };
        }

        if (target.Area == Apple2gsMemoryArea.Io) { value = ReadIo(offset); }
        else
        {
            value = target.Area == Apple2gsMemoryArea.Card ? ReadCard(offset) : Fetch(target, address);
            if (target.InSlotSpace) { MegaII.AccessSlotRom(offset); }
        }

        FinishAccess(slow, target.Area == Apple2gsMemoryArea.FastRam);
        return BusResponse.Acknowledged;
    }

    /// <inheritdoc/>
    public BusResponse Write(uint address, W65C816BusAccess access, byte value)
    {
        Apple2gsTarget target = DecodeWrite(address);
        bool shadowed = IsShadowed(target);
        bool slow = target.Slow || shadowed || !IsFast;
        if (slow) { Clock.Synchronize(); }
        Store(target, shadowed, address, value);
        FinishAccess(slow, target.Area == Apple2gsMemoryArea.FastRam);
        return BusResponse.Acknowledged;
    }

    private void Store(Apple2gsTarget target, bool shadowed, uint address, byte value)
    {
        ushort offset = (ushort)address;
        switch (target.Area)
        {
            case Apple2gsMemoryArea.FastRam:
                _ram[target.Offset] = value;

                // The Mega II sees the processor's own bank bit, and applies its switches itself.
                if (shadowed)
                {
                    MegaII.Ram[MegaII.RamOffset((address & BankSize) != 0, offset, write: true)] = value;
                }

                break;
            case Apple2gsMemoryArea.SlowRam: MegaII.Ram[target.Offset] = value; break;
            case Apple2gsMemoryArea.Io: WriteIo(offset, value); break;
            case Apple2gsMemoryArea.Card:
                WriteCard(offset, value);
                MegaII.AccessSlotRom(offset);
                break;
            default:
                if (target.InSlotSpace) { MegaII.AccessSlotRom(offset); }
                break;
        }
    }

    /// <summary>
    ///  Reads what the processor would, changing nothing and taking no time.
    /// </summary>
    /// <param name="address">The 24-bit address.</param>
    /// <returns>The value.</returns>
    public byte Peek(uint address)
    {
        address &= 0xFF_FFFF;
        Apple2gsTarget target = DecodeRead(address, vector: false);
        return target.Area == Apple2gsMemoryArea.Io ? PeekIo((ushort)address) : Fetch(target, address);
    }

    /// <summary>
    ///  Gets what a read of an address reaches now.
    /// </summary>
    /// <param name="address">The 24-bit address.</param>
    /// <returns>The area.</returns>
    public Apple2gsMemoryArea ReadArea(uint address) => DecodeRead(address & 0xFF_FFFF, vector: false).Area;

    /// <summary>
    ///  Gets what a write to an address reaches now; a shadowed write reaches the slow RAM as well.
    /// </summary>
    /// <param name="address">The 24-bit address.</param>
    /// <returns>The area.</returns>
    public Apple2gsMemoryArea WriteArea(uint address) => DecodeWrite(address & 0xFF_FFFF).Area;

    private byte Fetch(Apple2gsTarget target, uint address) => target.Area switch
    {
        Apple2gsMemoryArea.FastRam => _ram[target.Offset],
        Apple2gsMemoryArea.SlowRam => MegaII.Ram[target.Offset],
        Apple2gsMemoryArea.Rom => _rom[target.Offset],
        Apple2gsMemoryArea.Card => PeekCard((ushort)address),
        _ => target.InSlotSpace ? (byte)0 : (byte)(address >> 16)
    };

    private void FinishAccess(bool slow, bool usesRam)
    {
        _timed = true;
        if (slow) { SlowCycle(); }
        else { FastCycle(usesRam); }
    }

    private void FastCycle(bool usesRam)
    {
        int periods = Apple2gsClock.FastCyclePeriods;
        if (Refresh() && usesRam) { periods += Apple2gsClock.FastCyclePeriods; }
        Clock.Advance(periods);
    }

    // A slow cycle leaves the fast RAM idle for long enough to hide the refreshes that come due in it.
    private void SlowCycle()
    {
        Clock.FinishCycle();
        Refresh();
    }

    // Does the refresh that has come due, if one has, and sets the next in step with it.
    private bool Refresh()
    {
        if (Clock.Now < _refreshDue) { return false; }
        _refreshDue += (Clock.Now - _refreshDue) / RefreshPeriods * RefreshPeriods + RefreshPeriods;
        return true;
    }

    private Apple2gsTarget DecodeRead(uint address, bool vector)
    {
        int bank = (int)(address >> 16);
        ushort offset = (ushort)address;
        bool slowSide = (bank & 0xFE) == 0xE0;
        if (bank >= _firstRomBank) { return Rom(bank, offset, slow: false); }
        if (IsPlainRam(bank, offset)) { return Fast(bank, offset, write: false); }

        // The vectors come from ROM while the I/O space is on, whatever the language card reads [2 ch. 8].
        if (vector && !slowSide) { return Rom(0xFF, offset, slow: false); }

        // The interrupt handler's entry code [2 ch. 8], which no switch hides while the I/O space is on
        // [1 ch. 8].
        if (offset is >= 0xC071 and <= 0xC07F) { return Rom(0xFF, offset, slowSide); }
        if (offset is >= 0xC000 and < 0xC100)
        {
            bool fast = offset is (>= 0xC035 and <= 0xC037) or 0xC02D or 0xC068;
            return new(Apple2gsMemoryArea.Io, 0, slowSide || !fast);
        }

        if (offset is >= 0xC100 and < 0xD000)
        {
            return MegaII.IsInternalRom(offset)
                ? Rom(0xFF, offset, slowSide) with { InSlotSpace = true }
                : CardTarget(offset);
        }

        if (offset >= 0xD000 && !MegaII.LanguageCardRead) { return Rom(0xFF, offset, slowSide); }
        return slowSide ? Slow(bank, offset, write: false) : Fast(bank, offset, write: false);
    }

    private Apple2gsTarget DecodeWrite(uint address)
    {
        int bank = (int)(address >> 16);
        ushort offset = (ushort)address;
        bool slowSide = (bank & 0xFE) == 0xE0;
        if (bank >= _firstRomBank) { return new(Apple2gsMemoryArea.None, 0, Slow: false); }
        if (IsPlainRam(bank, offset)) { return Fast(bank, offset, write: true); }
        if (offset is >= 0xC000 and < 0xC100)
        {
            return new(Apple2gsMemoryArea.Io, 0, slowSide || offset is not (>= 0xC035 and <= 0xC037));
        }

        if (offset is >= 0xC100 and < 0xD000)
        {
            return MegaII.IsInternalRom(offset)
                ? new(Apple2gsMemoryArea.None, 0, slowSide, InSlotSpace: true)
                : CardTarget(offset);
        }

        if (offset >= 0xD000 && !MegaII.LanguageCardWrite) { return new(Apple2gsMemoryArea.None, 0, slowSide); }
        return slowSide ? Slow(bank, offset, write: true) : Fast(bank, offset, write: true);
    }

    private Apple2gsTarget CardTarget(ushort offset) => new(
        MegaII.Slots.At(offset) is null ? Apple2gsMemoryArea.None : Apple2gsMemoryArea.Card,
        0,
        Slow: true,
        InSlotSpace: true);

    private byte PeekCard(ushort offset)
    {
        IApple2SlotCard? card = MegaII.Slots.At(offset);
        return card is null ? (byte)0 : offset >= 0xC800 ? card.PeekExpansion(offset) : card.PeekPage((byte)offset);
    }

    private byte ReadCard(ushort offset) =>
        offset < 0xC800 && MegaII.Slots.At(offset) is { } card ? card.ReadPage((byte)offset) : PeekCard(offset);

    private void WriteCard(ushort offset, byte value)
    {
        IApple2SlotCard? card = MegaII.Slots.At(offset);
        if (offset >= 0xC800) { card?.WriteExpansion(offset, value); }
        else { card?.WritePage((byte)offset, value); }
    }

    // Whether an address below the ROM is outside the I/O space and the language card, on the fast side.
    private bool IsPlainRam(int bank, ushort offset) =>
        (bank & 0xFE) != 0xE0 && (bank > 1 || offset < 0xC000 || (Shadow & InhibitIo) != 0);

    private Apple2gsTarget Rom(int bank, ushort offset, bool slow) =>
        new(Apple2gsMemoryArea.Rom, ((bank - _firstRomBank) << 16) | offset, slow);

    private Apple2gsTarget Slow(int bank, ushort offset, bool write) =>
        new(Apple2gsMemoryArea.SlowRam, MegaII.RamOffset((bank & 1) != 0, offset, write), Slow: true);

    // With the I/O space and the language card off, $C000-$FFFF of banks $00 and $01 is the bank's own RAM, which ALTZP
    // moves only as part of the language card.
    private Apple2gsTarget Fast(int bank, ushort offset, bool write)
    {
        int stored = offset;
        if (bank <= 1 && (offset < 0xC000 || (Shadow & InhibitIo) == 0))
        {
            if (bank == 0 && MegaII.IsAuxiliary(offset, write)) { bank = 1; }
            if (offset >= 0xD000) { stored = MegaII.LanguageCardOffset(offset); }
        }

        int target = (bank << 16) | stored;
        if (target >= _ram.Length && bank < 0x80 && _expansionRepeats)
        {
            target = _boardSize + (target - _boardSize) % (_ram.Length - _boardSize);
        }

        return target < _ram.Length
            ? new(Apple2gsMemoryArea.FastRam, target, Slow: false)
            : new(Apple2gsMemoryArea.None, 0, Slow: false);
    }

    // Whether a write to a place in the fast RAM is written to the Mega II's too [1 ch. 2, Table 2-1]. The bank is the
    // one the switches chose. Auxiliary hi-res pages lie in the Super Hi-Res buffer, so either bit's shadowing reaches
    // them.
    private bool IsShadowed(Apple2gsTarget target) =>
        target.Area == Apple2gsMemoryArea.FastRam && IsShadowed(target.Offset);

    private bool IsShadowed(int target)
    {
        if (target >= 2 * BankSize && (Speed & ShadowAllBanks) == 0) { return false; }
        bool auxiliary = (target & BankSize) != 0;
        int page = (target >> 8) & 0xFF;
        return page switch
        {
            < 0x04 => false,
            < 0x08 => (Shadow & 0x01) == 0,
            < 0x0C => _shadowsTextPage2 && (Shadow & 0x20) == 0,
            < 0x20 or >= 0xA0 => false,
            _ => (auxiliary && (Shadow & 0x08) == 0)
                || (page < 0x60
                    && (Shadow & (page < 0x40 ? 0x02 : 0x04)) == 0
                    && !(auxiliary && (Shadow & 0x10) != 0))
        };
    }

    /// <inheritdoc/>
    ulong IApple2SlotHost.CycleCount => Clock.Cycles;

    /// <inheritdoc/>
    byte IApple2SlotHost.Peek(ushort address) => Peek(address);

    /// <inheritdoc/>
    void IApple2SlotHost.Write(ushort address, byte value)
    {
        Apple2gsTarget target = DecodeWrite(address);
        Store(target, IsShadowed(target), address, value);
    }

    private byte PeekIo(ushort address) => address switch
    {
        0xC035 => Shadow,
        0xC036 => Speed,
        0xC037 => DmaBank,
        _ => MegaII.Peek(address)
    };

    private byte ReadIo(ushort address)
    {
        DetectMotor(address);
        return address is >= 0xC035 and <= 0xC037 ? PeekIo(address) : MegaII.Read(address);
    }

    private void WriteIo(ushort address, byte value)
    {
        DetectMotor(address);
        switch (address)
        {
            case 0xC035:
                if (Shadow != value)
                {
                    Shadow = value;
                    InvalidateReadPages();
                }

                break;
            case 0xC036:
                Speed = value;
                UpdateSpeed();
                break;
            case 0xC037: DmaBank = value; break;
            default: MegaII.Write(address, value); break;
        }
    }

    // $C0n9 turns a Disk II's motor on and $C0n8 off, for slots 4 to 7 at $C0C0 up [1 ch. 2, Table 2-2].
    private void DetectMotor(ushort address)
    {
        if (address < 0xC0C0 || (address & 0x0E) != 0x08) { return; }
        byte motor = (byte)(1 << (((address >> 4) & 0x0F) - 0x0C));
        _motors = (address & 1) != 0 ? (byte)(_motors | motor) : (byte)(_motors & ~motor);
        UpdateSpeed();
    }

    private void UpdateSpeed() => IsFast = (Speed & FastSpeed) != 0 && (_motors & Speed & MotorDetectors) == 0;
}