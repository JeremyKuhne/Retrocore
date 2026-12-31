// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Commodore.C128;

/// <summary>
///  The 128's 8722 MMU: its registers, which processor and mode run, and where in the two 64K RAM banks an 8502
///  access lands.
/// </summary>
/// <remarks>
///  <para>
///   From the <em>Commodore 128 Programmer's Reference Guide</em>, chapter 13 ("The Memory Management Unit" to "The
///   System Version Register") and chapter 16 ("The Memory Management Unit", "C128 RAM memory organization"), and
///   <em>Mapping the Commodore 128</em>'s entries for <c>$D500-$D5FF</c> and <c>$FF00-$FF04</c>, which give what the
///   guide leaves out: which bits read back as 1 and which keep what is written.
///  </para>
///  <para>
///   The registers at <c>$D500</c>, in the I/O: the configuration register (CR, also at <c>$FF00</c>), the four
///   preconfiguration registers (PCR A-D), the mode configuration register (MCR), the RAM configuration register
///   (RCR), the page 0 and page 1 pointers, each a page byte and a bank byte, and the version register, which reads
///   <c>$20</c> (two 64K banks, MMU version 0). <c>$D50C-$D5FF</c> read <c>$FF</c> and ignore writes. At
///   <c>$FF00-$FF04</c>, there in every configuration: the CR again and the four load configuration registers (LCR
///   A-D); a write to an LCR, of any value, loads its PCR into the CR, and a read returns the PCR. In C64 mode none of
///   the registers is in the map.
///  </para>
///  <para>
///   The MCR: bit 0 is the 8502 when high and the Z80 when low, as at reset, so the Z80 starts the machine; bits 1-2
///   read 1; bit 3 is FSDIR, the fast serial bus's direction, output when high (the guide and <em>Mapping</em> agree;
///   the plans repository's <c>registers_mmu.html</c> has it the other way); bits 4 and 5 are the expansion port's GAME
///   and EXROM, and bit 7 the 40/80 key, each a latch that drives the line high or low and reads the line, which the
///   port's cartridge or the key can pull low, so a bit reads 0 if either holds it low; bit 6 is C64 mode. The latches
///   of bits 4, 5 and 7 reset high: the guide's "The Mode Configuration Register" has GAME and EXROM pulled as inputs
///   at power-up, for the Z80's start-up to read the cartridge; that bit 7 is a latch too is <em>Mapping</em>'s (the
///   guide calls it read-only), and its reset high is inferred from the guide's chapter 16 pin description, an input
///   with a pull-up.
///  </para>
///  <para>
///   The CR's bits 6-7 choose the RAM bank; only bit 6 is wired in a 128K machine, so banks 2 and 3 are banks 0 and 1.
///   The RCR's bits 0-1 size the common RAM (1K, 4K, 8K or 16K), bit 2 makes it common at the bottom of memory and bit
///   3 at the top, and common RAM is always bank 0's; bit 6 is the VIC-IIe's bank. CR bit 7 and RCR bit 7 keep what is
///   written (<em>Mapping</em>), and so do RCR bits 4-5, which have no function (<em>Mapping</em>, <c>$D506</c>). A
///   page pointer's bank byte keeps bits 0-3, reads 1 in bits 4-7, and only its bit 0 matters; it waits in a latch
///   until the page byte is written, and the two take effect then, when the bank byte reads back as written (VICE's
///   <c>p0h-is-set-after-p0l</c> and <c>p1h-is-set-after-p1l</c> programs).
///  </para>
///  <para>
///   Relocating a page is a swap: the processor's page 0 goes to the page the pointer names, and that page comes back
///   to page 0, but only when the pointed-to page is RAM in the bank the pointer names, as the MMU's comparator
///   matches both. With common RAM at the bottom, pages 0 and 1 are in bank 0 whatever their bank bytes say, while the
///   page named in bank 1 still comes back to bank 1's page 0. A page both pointers name comes back to page 1 here, as
///   on seven of the eleven 128s VICE's <c>mmuswap-06</c> lists; on three others it comes back to page 0, and the
///   fourth's results disagree. All these are what the <c>mmuswap</c> programs measured on real machines. Reads of
///   <c>$00</c> and <c>$01</c> are the 8502's own port, whatever the pointers say, which the bus answers.
///  </para>
///  <para>
///   In C64 mode the registers keep working out of sight, as VICE's <c>c64modemmu</c> and <c>b1c64victest</c> programs
///   find: the CR's bank is still the processor's and the RCR's the VIC-IIe's, and the page a pointer names still comes
///   back to page 0 or 1, though pages 0 and 1 no longer go out to it. The common RAM still applies too, against the guide (chapter
///   13, the RCR: "These bits have no effect in Commodore 64 mode"): <c>b1c64victest</c> starts C64 mode in bank 1 with
///   its code in the common 8K.
///  </para>
///  <para>
///   At reset the page pointers point at the true pages 0 and 1, page 1's pointer reading 1 (guide, chapter 16,
///   "C128 RAM memory organization": "upon system reset, the pointers are set to true zero page and true page one";
///   chapter 13's "initialized to 0" is looser). The guide says "Common memory overrides the page pointers" but not
///   whether common RAM at the top overrides a pointer's bank byte as the bottom's does; here only the bottom's does.
///  </para>
/// </remarks>
public sealed class C128Mmu
{
    /// <summary>
    ///  The version register's value: two 64K banks, MMU version 0.
    /// </summary>
    public const byte Version = 0x20;

    /// <summary>
    ///  The MCR bit that runs the 8502; low runs the Z80.
    /// </summary>
    public const int Mcr8502 = 0x01;

    /// <summary>
    ///  The MCR's FSDIR bit: the fast serial bus outputs when high.
    /// </summary>
    public const int McrFastSerialOut = 0x08;

    /// <summary>
    ///  The MCR's GAME bit.
    /// </summary>
    public const int McrGame = 0x10;

    /// <summary>
    ///  The MCR's EXROM bit.
    /// </summary>
    public const int McrExRom = 0x20;

    /// <summary>
    ///  The MCR bit that selects C64 mode.
    /// </summary>
    public const int McrC64 = 0x40;

    /// <summary>
    ///  The MCR's 40/80 bit: high while the 40/80 key is up.
    /// </summary>
    public const int Mcr4080 = 0x80;

    // MCR bits 1 and 2 are not there and read 1.
    private const int McrUnused = 0x06;

    // The latches' state at reset: GAME, EXROM and 40/80 high, as inputs; the Z80, C128 mode, fast serial in.
    private const int McrReset = McrGame | McrExRom | Mcr4080;

    private readonly byte[] _preconfiguration = new byte[4];
    private byte _configuration;
    private byte _mode;
    private byte _ramConfiguration;
    private byte _page0;
    private byte _page0Bank;
    private byte _page0BankLatch;
    private byte _page1;
    private byte _page1Bank;
    private byte _page1BankLatch;

    /// <summary>
    ///  Creates the MMU as at power-on.
    /// </summary>
    public C128Mmu() => Reset();

    /// <summary>
    ///  Gets the configuration register.
    /// </summary>
    public byte Configuration => _configuration;

    /// <summary>
    ///  Gets the mode configuration register's latches, as written (or as reset), without the lines' levels.
    /// </summary>
    public byte ModeLatches => _mode;

    /// <summary>
    ///  Gets the RAM configuration register.
    /// </summary>
    public byte RamConfiguration => _ramConfiguration;

    /// <summary>
    ///  Gets whether the Z80 has the bus: MCR bit 0 low.
    /// </summary>
    public bool Z80Enabled => (_mode & Mcr8502) == 0;

    /// <summary>
    ///  Gets whether the machine is in C64 mode: MCR bit 6.
    /// </summary>
    public bool C64Mode => (_mode & McrC64) != 0;

    /// <summary>
    ///  Gets whether the fast serial bus is set to output: the FSDIR pin, MCR bit 3.
    /// </summary>
    public bool FastSerialOut => (_mode & McrFastSerialOut) != 0;

    /// <summary>
    ///  Gets the 8502's RAM bank, 0 or 1, from the configuration register's bit 6.
    /// </summary>
    public int ProcessorBank => (_configuration >> 6) & 1;

    /// <summary>
    ///  Gets the VIC-IIe's RAM bank, 0 or 1, from the RAM configuration register's bit 6.
    /// </summary>
    public int VideoBank => (_ramConfiguration >> 6) & 1;

    /// <summary>
    ///  Gets or sets whether the 40/80 key is down (the 80-column position), which pulls its line low.
    /// </summary>
    public bool Key4080Down { get; set; }

    /// <summary>
    ///  Gets or sets whether a cartridge holds the expansion port's GAME line low.
    /// </summary>
    public bool GameLow { get; set; }

    /// <summary>
    ///  Gets or sets whether a cartridge holds the expansion port's EXROM line low.
    /// </summary>
    public bool ExRomLow { get; set; }

    /// <summary>
    ///  Gets the GAME line's level: high unless the latch or a cartridge pulls it low.
    /// </summary>
    public bool GameLine => (_mode & McrGame) != 0 && !GameLow;

    /// <summary>
    ///  Gets the EXROM line's level: high unless the latch or a cartridge pulls it low.
    /// </summary>
    public bool ExRomLine => (_mode & McrExRom) != 0 && !ExRomLow;

    /// <summary>
    ///  Resets the registers, as the system's RESET line does.
    /// </summary>
    public void Reset()
    {
        _configuration = 0;
        Array.Clear(_preconfiguration);
        _mode = McrReset;
        _ramConfiguration = 0;
        _page0 = 0;
        _page0Bank = 0;
        _page0BankLatch = 0;
        _page1 = 1;
        _page1Bank = 0;
        _page1BankLatch = 0;
    }

    /// <summary>
    ///  Reads a register in the MMU's page of the I/O, <c>$D500-$D5FF</c>.
    /// </summary>
    /// <param name="offset">The address's low byte.</param>
    /// <returns>The register.</returns>
    public byte ReadIo(int offset) => (offset & 0xFF) switch
    {
        0 => _configuration,
        >= 1 and <= 4 => _preconfiguration[(offset & 0xFF) - 1],
        5 => ReadMode(),
        6 => _ramConfiguration,
        7 => _page0,
        8 => (byte)(_page0Bank | 0xF0),
        9 => _page1,
        10 => (byte)(_page1Bank | 0xF0),
        11 => Version,
        _ => 0xFF
    };

    /// <summary>
    ///  Writes a register in the MMU's page of the I/O, <c>$D500-$D5FF</c>.
    /// </summary>
    /// <param name="offset">The address's low byte.</param>
    /// <param name="value">The value.</param>
    public void WriteIo(int offset, byte value)
    {
        switch (offset & 0xFF)
        {
            case 0:
                _configuration = value;
                break;
            case >= 1 and <= 4:
                _preconfiguration[(offset & 0xFF) - 1] = value;
                break;
            case 5:
                _mode = (byte)(value & ~McrUnused);
                break;
            case 6:
                _ramConfiguration = value;
                break;
            case 7:
                _page0 = value;
                _page0Bank = _page0BankLatch;
                break;
            case 8:
                _page0BankLatch = (byte)(value & 0x0F);
                break;
            case 9:
                _page1 = value;
                _page1Bank = _page1BankLatch;
                break;
            case 10:
                _page1BankLatch = (byte)(value & 0x0F);
                break;
        }
    }

    /// <summary>
    ///  Reads the configuration register or a load configuration register, at <c>$FF00-$FF04</c>.
    /// </summary>
    /// <param name="offset">The offset from <c>$FF00</c>, 0-4.</param>
    /// <returns>
    ///  The configuration register at 0, or a load configuration register's preconfiguration register.
    /// </returns>
    public byte ReadHigh(int offset) => offset == 0 ? _configuration : _preconfiguration[(offset - 1) & 3];

    /// <summary>
    ///  Writes the configuration register or a load configuration register, at <c>$FF00-$FF04</c>.
    /// </summary>
    /// <param name="offset">The offset from <c>$FF00</c>, 0-4.</param>
    /// <param name="value">The value, which a load configuration register ignores.</param>
    public void WriteHigh(int offset, byte value) =>
        _configuration = offset == 0 ? value : _preconfiguration[(offset - 1) & 3];

    /// <summary>
    ///  Translates a processor's RAM access into the 128K of RAM: the bank, common RAM and the page pointers.
    /// </summary>
    /// <param name="address">The processor's address.</param>
    /// <param name="ram">
    ///  Whether the configuration puts RAM at the address, as only RAM swaps back to page 0 or 1 (guide, chapter 16:
    ///  "Swapping occurs only if the swapped area is defined as RAM"): the PLA's read map, so false for a write that
    ///  bleeds through a ROM.
    /// </param>
    /// <returns>The RAM address, bank 1's from <c>$10000</c>.</returns>
    public int Translate(int address, bool ram = true)
    {
        int page = (address >> 8) & 0xFF;
        int offset = address & 0xFF;
        if (page == 0 && !C64Mode)
        {
            return Physical(_page0, offset, PointerBank(_page0Bank));
        }

        if (page == 1 && !C64Mode)
        {
            return Physical(_page1, offset, PointerBank(_page1Bank));
        }

        int bank = Common(address) ? 0 : ProcessorBank;
        if (ram && (page == _page0 || page == _page1))
        {
            // The comparator matches the bank byte's own bit 0, whatever the bottom common RAM makes of it, and page
            // 1's pointer comes first.
            if (page == _page1 && bank == (_page1Bank & 1))
            {
                return (bank << 16) | 0x100 | offset;
            }

            if (page == _page0 && bank == (_page0Bank & 1))
            {
                return (bank << 16) | offset;
            }
        }

        return (bank << 16) | (address & 0xFFFF);
    }

    /// <summary>
    ///  Gets whether an address is in common RAM, which is always bank 0's.
    /// </summary>
    /// <param name="address">The processor's address.</param>
    /// <returns>Whether the RAM configuration register makes it common.</returns>
    public bool Common(int address)
    {
        if ((_ramConfiguration & 0x0C) == 0)
        {
            return false;
        }

        // 1K, 4K, 8K or 16K at the bottom (bit 2) and the top (bit 3).
        int sizeIndex = _ramConfiguration & 3;
        int size = sizeIndex == 0 ? 0x400 : 0x800 << sizeIndex;
        address &= 0xFFFF;
        return ((_ramConfiguration & 4) != 0 && address < size)
            || ((_ramConfiguration & 8) != 0 && address >= 0x10000 - size);
    }

    private byte ReadMode()
    {
        int value = _mode | McrUnused;
        if (GameLow)
        {
            value &= ~McrGame;
        }

        if (ExRomLow)
        {
            value &= ~McrExRom;
        }

        if (Key4080Down)
        {
            value &= ~Mcr4080;
        }

        return (byte)value;
    }

    // Pages 0 and 1 are in common RAM, so bank 0, while the bottom of memory is common.
    private int PointerBank(byte bankByte) => (_ramConfiguration & 4) != 0 ? 0 : bankByte & 1;

    private static int Physical(byte page, int offset, int bank) => (bank << 16) | (page << 8) | offset;
}
