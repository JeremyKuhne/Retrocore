// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Apple2;

namespace Retrocore.Machines.Apple2gs;

/// <summary>
///  The Mega II: a IIe's memory switches and soft switches over the 128 KB of slow RAM in banks <c>$E0</c> (main) and
///  <c>$E1</c> (auxiliary).
/// </summary>
/// <remarks>
///  <para>
///   Designed from the documents of <c>docs/backlog/AppleIIgs.md</c>, by their numbers there: the switches from [1 ch.
///   3, Tables 3-1 and 3-3] [2 App. E], the State register from [1 ch. 3, Table 3-2] with bits 7 and 2 as [4 IIgs #30]
///   corrects them, the Slot register from [2 App. E] and the video counters from [4 IIgs #39]. The FPI holds copies of
///   the switches that map memory, for banks <c>$00</c> and <c>$01</c>; here both read this one set.
///  </para>
///  <para>
///   An access through an odd bank reaches auxiliary memory only while bit 0 of the New-Video register is set;
///   otherwise the Mega II ignores the bank bit and the switches choose [1 ch. 2, "Mega II auxiliary memory bank
///   access"].
///  </para>
///  <para>
///   Not modeled yet, and reading 0: the keyboard and mouse (<c>$C000</c>'s data, <c>$C010</c>,
///   <c>$C024</c>-<c>$C027</c>), the clock (<c>$C033</c>, <c>$C034</c>), the VGC's and the Mega II's interrupts
///   (<c>$C023</c>, <c>$C032</c>, <c>$C041</c>, <c>$C046</c>, <c>$C047</c>), the disk port, the serial ports, the
///   sound chip, the game port, the test-mode registers and the slots. What a read nothing answers sees on the slow
///   side is the video's fetch on a IIe; it reads 0 until the video is modeled.
///  </para>
/// </remarks>
public sealed class MegaII
{
    private const ushort LanguageCardStart = 0xD000;
    private readonly Apple2gsClock _clock;
    private readonly byte[] _ram = new byte[0x2_0000];
    private bool _prewrite;
    private bool _internalC8;
    private bool _romBank;

    /// <summary>
    ///  Creates the Mega II as a reset leaves it.
    /// </summary>
    /// <param name="clock">The clock its cycles and counters run from.</param>
    internal MegaII(Apple2gsClock clock)
    {
        _clock = clock;
        Reset();
    }

    /// <summary>
    ///  Gets the slow RAM: bank <c>$E0</c>, then bank <c>$E1</c>.
    /// </summary>
    public Span<byte> Ram => _ram;

    /// <summary>
    ///  Gets the IIe's soft switches.
    /// </summary>
    public Apple2Switches Switches { get; private set; }

    /// <summary>
    ///  Gets whether <c>$D000</c>-<c>$FFFF</c> reads the language card's RAM rather than ROM.
    /// </summary>
    public bool LanguageCardRead { get; private set; }

    /// <summary>
    ///  Gets whether writes to <c>$D000</c>-<c>$FFFF</c> reach the language card's RAM.
    /// </summary>
    public bool LanguageCardWrite { get; private set; }

    /// <summary>
    ///  Gets whether <c>$D000</c>-<c>$DFFF</c> is the language card's bank 2 rather than bank 1.
    /// </summary>
    public bool LanguageCardBank2 { get; private set; }

    /// <summary>
    ///  Gets the New-Video register, <c>$C029</c>.
    /// </summary>
    public byte NewVideo { get; private set; }

    /// <summary>
    ///  Gets the Slot register, <c>$C02D</c>: a set bit gives a slot's <c>$Cn00</c> page to its card, a clear one to
    ///  the built-in firmware.
    /// </summary>
    public byte SlotSelect { get; private set; }

    /// <summary>
    ///  Gets the text color register, <c>$C022</c>: the text's color in the high four bits, the background's in the
    ///  low four.
    /// </summary>
    public byte TextColor { get; private set; }

    /// <summary>
    ///  Gets the speaker's toggle state.
    /// </summary>
    public bool Speaker { get; private set; }

    /// <summary>
    ///  Gets the State register, <c>$C068</c>: eight switches in one byte.
    /// </summary>
    public byte State
    {
        get
        {
            int state = 0;
            if (Has(Apple2Switches.AltZeroPage)) { state |= 0x80; }
            if (Has(Apple2Switches.Page2)) { state |= 0x40; }
            if (Has(Apple2Switches.RamRead)) { state |= 0x20; }
            if (Has(Apple2Switches.RamWrite)) { state |= 0x10; }
            if (!LanguageCardRead) { state |= 0x08; }
            if (LanguageCardBank2) { state |= 0x04; }
            if (_romBank) { state |= 0x02; }
            if (Has(Apple2Switches.InternalCxRom)) { state |= 0x01; }
            return (byte)state;
        }
    }

    /// <summary>
    ///  Puts the switches as a reset leaves them, keeping the RAM: main memory, and the language card reading ROM and
    ///  writing its bank 2 [1 ch. 3].
    /// </summary>
    internal void Reset()
    {
        Switches = Apple2Switches.Text;
        LanguageCardRead = false;
        LanguageCardWrite = true;
        LanguageCardBank2 = true;
        NewVideo = 0;
        SlotSelect = 0;
        _prewrite = false;
        _internalC8 = false;
        _romBank = false;
    }

    /// <summary>
    ///  Gets whether an access through an even bank reaches auxiliary memory, by the IIe's rules: ALTZP for the first
    ///  two pages and the language card, 80STORE with PAGE2 (and HIRES) for the display pages, and RAMRD or RAMWRT for
    ///  the rest [1 ch. 3].
    /// </summary>
    /// <param name="address">The address in the bank, outside <c>$C000</c>-<c>$CFFF</c>.</param>
    /// <param name="write">Whether it is a write.</param>
    /// <returns>Whether it is auxiliary memory.</returns>
    internal bool IsAuxiliary(ushort address, bool write)
    {
        if (address is < 0x0200 or >= LanguageCardStart) { return Has(Apple2Switches.AltZeroPage); }
        bool displayPage = address is >= 0x0400 and < 0x0800
            || (address is >= 0x2000 and < 0x4000 && Has(Apple2Switches.HiRes));

        if (displayPage && Has(Apple2Switches.Store80)) { return Has(Apple2Switches.Page2); }
        return Has(write ? Apple2Switches.RamWrite : Apple2Switches.RamRead);
    }

    /// <summary>
    ///  Gets where in a bank's 64 KB a language-card address is stored: bank 1 of <c>$D000</c>-<c>$DFFF</c> is the RAM
    ///  that <c>$C000</c>-<c>$CFFF</c> shows when the language card is off [1 ch. 3, Figure 3-4].
    /// </summary>
    /// <param name="address">The address, <c>$D000</c> or above.</param>
    /// <returns>The offset.</returns>
    internal int LanguageCardOffset(ushort address) =>
        address < 0xE000 && !LanguageCardBank2 ? address - 0x1000 : address;

    /// <summary>
    ///  Gets where an access through bank <c>$E0</c> or <c>$E1</c>, or a shadowed write, lands in <see cref="Ram"/>.
    /// </summary>
    /// <param name="oddBank">Whether the bank is odd.</param>
    /// <param name="address">The address in the bank, outside <c>$C000</c>-<c>$CFFF</c>.</param>
    /// <param name="write">Whether it is a write.</param>
    /// <returns>The offset.</returns>
    internal int RamOffset(bool oddBank, ushort address, bool write)
    {
        bool auxiliary = (oddBank && (NewVideo & 1) != 0) || IsAuxiliary(address, write);
        int offset = address >= LanguageCardStart ? LanguageCardOffset(address) : address;
        return (auxiliary ? 0x1_0000 : 0) | offset;
    }

    /// <summary>
    ///  Gets whether a <c>$C100</c>-<c>$CFFF</c> address reads the built-in ROM rather than a card: with INTCXROM all
    ///  of it, else each slot by the Slot register, slot 3 by SLOTC3ROM, and <c>$C800</c>-<c>$CFFF</c> while slot 3's
    ///  built-in firmware holds it.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>Whether it reads ROM.</returns>
    internal bool IsInternalRom(ushort address)
    {
        if (Has(Apple2Switches.InternalCxRom)) { return true; }
        if (address >= 0xC800) { return _internalC8; }
        int slot = (address >> 8) & 7;
        return slot == 3 ? !Has(Apple2Switches.SlotC3Rom) : (SlotSelect & (1 << slot)) == 0;
    }

    /// <summary>
    ///  Follows an access to <c>$C100</c>-<c>$CFFF</c>: one to slot 3's built-in firmware page gives it
    ///  <c>$C800</c>-<c>$CFFF</c>, and one to <c>$CFFF</c> gives that up, as on the IIe.
    /// </summary>
    /// <param name="address">The address.</param>
    internal void AccessSlotRom(ushort address)
    {
        if (address == 0xCFFF)
        {
            _internalC8 = false;
            return;
        }

        if ((address & 0xFF00) == 0xC300 && !Has(Apple2Switches.SlotC3Rom)) { _internalC8 = true; }
    }

    /// <summary>
    ///  Reads a <c>$C000</c>-<c>$C0FF</c> address, changing nothing.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The value.</returns>
    internal byte Peek(ushort address) => address switch
    {
        0xC011 => Flag(LanguageCardBank2),
        0xC012 => Flag(LanguageCardRead),
        0xC013 => Flag(Has(Apple2Switches.RamRead)),
        0xC014 => Flag(Has(Apple2Switches.RamWrite)),
        0xC015 => Flag(Has(Apple2Switches.InternalCxRom)),
        0xC016 => Flag(Has(Apple2Switches.AltZeroPage)),
        0xC017 => Flag(Has(Apple2Switches.SlotC3Rom)),
        0xC018 => Flag(Has(Apple2Switches.Store80)),

        // Set in blanking, the opposite of the IIe [4 IIgs #40].
        0xC019 => Flag(_clock.IsVerticalBlanking),
        0xC01A => Flag(Has(Apple2Switches.Text)),
        0xC01B => Flag(Has(Apple2Switches.Mixed)),
        0xC01C => Flag(Has(Apple2Switches.Page2)),
        0xC01D => Flag(Has(Apple2Switches.HiRes)),
        0xC01E => Flag(Has(Apple2Switches.AlternateCharacters)),
        0xC01F => Flag(Has(Apple2Switches.Column80)),
        0xC022 => TextColor,
        0xC029 => NewVideo,
        0xC02D => SlotSelect,
        0xC02E => (byte)(_clock.VerticalCounter >> 1),
        0xC02F => (byte)((_clock.VerticalCounter << 7) | _clock.HorizontalCounter),
        0xC068 => State,
        _ => 0
    };

    /// <summary>
    ///  Reads a <c>$C000</c>-<c>$C0FF</c> address, with what the read does.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The value.</returns>
    internal byte Read(ushort address)
    {
        byte value = Peek(address);
        Access(address, write: false);
        return value;
    }

    /// <summary>
    ///  Writes a <c>$C000</c>-<c>$C0FF</c> address.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The value.</param>
    internal void Write(ushort address, byte value)
    {
        switch (address)
        {
            case 0xC022: TextColor = value; break;
            case 0xC029: NewVideo = value; break;
            case 0xC02D: SlotSelect = value; break;
            case 0xC068: SetState(value); break;
            default: Access(address, write: true); break;
        }
    }

    private static byte Flag(bool set) => set ? (byte)0x80 : (byte)0;

    private bool Has(Apple2Switches flag) => (Switches & flag) != 0;

    private void Set(Apple2Switches flag, bool on) => Switches = on ? Switches | flag : Switches & ~flag;

    private void SetState(byte value)
    {
        Set(Apple2Switches.AltZeroPage, (value & 0x80) != 0);
        Set(Apple2Switches.Page2, (value & 0x40) != 0);
        Set(Apple2Switches.RamRead, (value & 0x20) != 0);
        Set(Apple2Switches.RamWrite, (value & 0x10) != 0);
        LanguageCardRead = (value & 0x08) == 0;
        LanguageCardBank2 = (value & 0x04) != 0;
        _romBank = (value & 0x02) != 0;
        Set(Apple2Switches.InternalCxRom, (value & 0x01) != 0);
    }

    // The switches an address alone changes: $C000-$C00F by writing only, the display's and the language card's by
    // reading or writing.
    private void Access(ushort address, bool write)
    {
        bool odd = (address & 1) != 0;
        switch (address)
        {
            case <= 0xC00F when write:
                Apple2Switches flag = ((address >> 1) & 7) switch
                {
                    0 => Apple2Switches.Store80,
                    1 => Apple2Switches.RamRead,
                    2 => Apple2Switches.RamWrite,
                    3 => Apple2Switches.InternalCxRom,
                    4 => Apple2Switches.AltZeroPage,
                    5 => Apple2Switches.SlotC3Rom,
                    6 => Apple2Switches.Column80,
                    _ => Apple2Switches.AlternateCharacters
                };

                Set(flag, odd);
                break;
            case 0xC030:
                Speaker = !Speaker;
                break;
            case 0xC050 or 0xC051:
                Set(Apple2Switches.Text, odd);
                break;
            case 0xC052 or 0xC053:
                Set(Apple2Switches.Mixed, odd);
                break;
            case 0xC054 or 0xC055:
                Set(Apple2Switches.Page2, odd);
                break;
            case 0xC056 or 0xC057:
                Set(Apple2Switches.HiRes, odd);
                break;
            case 0xC05E or 0xC05F:
                Set(Apple2Switches.DoubleHiRes, !odd);
                break;
            case >= 0xC080 and <= 0xC08F:
                AccessLanguageCard(address, write);
                break;
        }
    }

    // Two reads in a row of an odd address enable writing, and any access to an even one disables it [1 ch. 3, Table
    // 3-1]; a write between the reads starts the count again, as on the IIe.
    private void AccessLanguageCard(ushort address, bool write)
    {
        bool odd = (address & 1) != 0;
        if (!odd) { LanguageCardWrite = false; }
        else if (!write && _prewrite) { LanguageCardWrite = true; }

        _prewrite = odd && !write;
        LanguageCardBank2 = (address & 8) == 0;
        LanguageCardRead = (address & 3) is 0 or 3;
    }
}