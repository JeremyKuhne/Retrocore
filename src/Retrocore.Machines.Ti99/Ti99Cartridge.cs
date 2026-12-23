// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;
using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Ti99;

/// <summary>
///  A cartridge on the standard board: ROM at <c>&gt;6000</c>-<c>&gt;7FFF</c>, GROMs on the port's GROM lines, or both;
///  on the paged board, two banks of ROM there, as Extended BASIC's; on Mini Memory's board, 4 KB of ROM at
///  <c>&gt;6000</c> and 4 KB of RAM at <c>&gt;7000</c>; or on another maker's board, more banks of ROM or RAM
///  (<see cref="Ti99CartridgeBoard"/>).
/// </summary>
/// <remarks>
///  <para>
///   The cartridge (GROM) port carries ROMG, which selects <c>&gt;6000</c>-<c>&gt;7FFF</c>, and the GROM lines (console
///   I/O pin assignments; Technical Data B.1.2.2). The console's GROMs are 0-2, and a cartridge has up to five more,
///   GROMs 3-7, GROM n starting at G<c>&gt;2000</c> times n (Editor/Assembler manual §24.2.1.3).
///  </para>
///  <para>
///   The standard board's ROM answers reads and ignores writes. The paged board has a second bank: writing to
///   <c>&gt;6000</c> selects the first and writing to <c>&gt;6002</c> the second (the Tech Pages' "General
///   architecture", "Cartridge ROM"). Extended BASIC's board is said there to switch the whole 8 KB with its first 4 KB
///   the same in both banks, which looks like the upper 4 KB alone paged (Technical Data B.1.6.1); a bank here is the
///   whole 8 KB. Mini Memory's board decodes its ROM at <c>&gt;6000</c>-<c>&gt;6FFF</c> (ROMG ORed with A3) and its two
///   2 KB static RAMs at <c>&gt;7000</c>-<c>&gt;7FFF</c>, A4 choosing the chip; a battery keeps the RAM when the
///   console is off or the cartridge is out (the Tech Pages' "The Mini-memory module"). The images are the chips'
///   contents as the address space holds them: the ROM's from <c>&gt;6000</c>, up to 8 KB (4 KB on Mini Memory's board,
///   and the banks in order on the boards with more), and the GROMs' from G<c>&gt;6000</c>, 8 KB of space per GROM of
///   which the GROM holds the first 6 KB (the rest is ignored), the last GROM's image possibly shorter. Emulated GROMs
///   hold the whole 8 KB. That is this model's input, not a format in circulation; those are read into it.
///  </para>
///  <para>
///   DataBioTics' SUPER SPACE II has 32 KB of battery-backed RAM in four 8 KB banks. Its manual's commands for the
///   SUPERBUG II debugger select bank n by writing a byte to CRU address <c>&gt;0800</c> with bit 2n + 1 alone set
///   (<c>&gt;02</c>, <c>&gt;08</c>, <c>&gt;20</c> or <c>&gt;80</c>); reading there gives zeros, and power-on selects
///   bank 0 (<i>SUPER SPACE and SUPER SPACE II</i>, "Bank Switching SUPER SPACE II"). This model decodes those four
///   bits alone, and a one written to one selects its bank; a zero does nothing. The manual's routine for programs
///   writes 16 bits, the same values but for bank 0, where its <c>SLA R1,0</c>, with 0 in R0, shifts 16 places and it
///   writes zeros: here that leaves the bank as it was, since the manual doesn't say what the board does. DataBioTics'
///   ROM cartridges bank the same way (WHTech's dump of Desk Top Publisher has code that writes <c>&gt;0008</c> and
///   <c>&gt;0080</c> there), and the manual gives its bank logic up to 64 KB of ROM: eight banks, whose bits by the
///   same rule are the 16 the routine writes.
///  </para>
///  <para>
///   An MBX cartridge keeps the first 4 KB of its ROM at <c>&gt;6000</c> and selects one of up to four 4 KB banks for
///   <c>&gt;7000</c>-<c>&gt;7FFF</c> by the number, 0-3, written to <c>&gt;6FFE</c>; its RAM is at
///   <c>&gt;6C00</c>-<c>&gt;6FFF</c>, over the ROM, so the number written can be read back (MICROpendium, March/April
///   1997, page 8, which counts 256 bytes of RAM; Ninerpedia's "MESS cartridge handling" gives the board 1 KB, as the
///   addresses are). Bank 0 is the first 4 KB again: dumps made at power-on hold it twice, but for the 1 KB of RAM over
///   the first.
///  </para>
///  <para>
///   The boards named for a 74LS379, 74LS378 or 74LS377 keep the bank number in that latch: four, six or eight bits, so
///   up to 128 KB, 512 KB or 2 MB (Ninerpedia's sizes). They carry on the paged board's addresses, <c>&gt;6000</c> for
///   the first number, <c>&gt;6002</c> for the second and so on, as the Tech Pages say the Gram Karte does for 16
///   pages. The 74LS379's outputs used are its inverted ones, so its image holds the banks in the opposite order, the
///   last one selected by <c>&gt;6000</c>, and here only a power of two of them; the others' are in order (the
///   <i>Classic99 Manual</i>, "Cartridge ROMs"). This model takes as many bits of the number as the image's banks need,
///   any write in the space latching it, and the latch at zero at power-on. The real chips come up at random, so
///   software for them starts from any bank.
///  </para>
/// </remarks>
public sealed class Ti99Cartridge : ITi99CartridgeRom
{
    /// <summary>
    ///  The first GROM number a cartridge has.
    /// </summary>
    public const int FirstGrom = Ti99Roms.ConsoleGroms;

    /// <summary>
    ///  The most GROMs a cartridge has.
    /// </summary>
    public const int MaximumGroms = 8 - FirstGrom;

    /// <summary>
    ///  The bytes of cartridge ROM space.
    /// </summary>
    public const int RomSpace = 0x2000;

    /// <summary>
    ///  The bytes of RAM on Mini Memory's board, at <c>&gt;7000</c>.
    /// </summary>
    public const int MiniMemoryRamSize = 0x1000;

    /// <summary>
    ///  The bytes of ROM on Mini Memory's board, at <c>&gt;6000</c>.
    /// </summary>
    public const int MiniMemoryRomSize = 0x1000;

    /// <summary>
    ///  The bytes of RAM on SUPER SPACE II's board, in four banks at <c>&gt;6000</c>.
    /// </summary>
    public const int SuperSpaceRamSize = 0x8000;

    /// <summary>
    ///  The bytes of RAM on an MBX cartridge's board, at <c>&gt;6C00</c>.
    /// </summary>
    public const int MbxRamSize = 0x400;

    /// <summary>
    ///  The most bytes of ROM on an MBX cartridge's board.
    /// </summary>
    public const int MbxRomSize = MbxBanks * MbxBankSize;

    // The CRU bit addresses of the CRU-banked boards: 16 from software's address >0800.
    private const int CruStart = 0x0800 >> 1;
    private const int CruBits = 16;

    private const ushort RomStart = 0x6000;

    /// <summary>
    ///  The address of an MBX cartridge's selected 4 KB bank.
    /// </summary>
    public const ushort MbxBankStart = 0x7000;

    // An MBX cartridge's bank register.
    private const ushort MbxRegister = 0x6FFE;
    private const int MbxBankSize = 0x1000;
    private const int MbxBanks = 4;

    // The ROM's banks: the first alone on the boards without them, and none on SUPER SPACE's.
    private readonly ReadOnlyMemory<byte>[] _banks;
    private readonly byte[]? _ram;

    /// <summary>
    ///  Creates the cartridge.
    /// </summary>
    /// <param name="rom">The ROM's contents from <c>&gt;6000</c>, at most 8 KB; empty for none.</param>
    /// <param name="groms">
    ///  The GROMs' contents from G<c>&gt;6000</c>, 8 KB of space per GROM, the first 6 KB of each held; empty for none.
    /// </param>
    /// <exception cref="ArgumentException">The ROM is over 8 KB, or the GROMs' space is over 40 KB.</exception>
    public Ti99Cartridge(ReadOnlySpan<byte> rom, ReadOnlySpan<byte> groms)
        : this(Ti99CartridgeBoard.Standard, [Whole(rom, nameof(rom))], groms)
    {
    }

    /// <summary>
    ///  Creates a cartridge on the paged board: two banks of ROM, each at <c>&gt;6000</c>, and GROMs.
    /// </summary>
    /// <param name="rom">The first bank's contents from <c>&gt;6000</c>, at most 8 KB.</param>
    /// <param name="rom2">The second bank's contents from <c>&gt;6000</c>, at most 8 KB.</param>
    /// <param name="groms">
    ///  The GROMs' contents from G<c>&gt;6000</c>, 8 KB of space per GROM, the first 6 KB of each held; empty for none.
    /// </param>
    /// <exception cref="ArgumentException">A bank is over 8 KB, or the GROMs' space is over 40 KB.</exception>
    public Ti99Cartridge(ReadOnlySpan<byte> rom, ReadOnlySpan<byte> rom2, ReadOnlySpan<byte> groms)
        : this(Ti99CartridgeBoard.Paged, [Whole(rom, nameof(rom)), Whole(rom2, nameof(rom2))], groms)
    {
    }

    private Ti99Cartridge(
        Ti99CartridgeBoard board,
        ReadOnlyMemory<byte>[] banks,
        ReadOnlySpan<byte> groms,
        byte[]? ram = null,
        int gromSize = Tmc0430.Size)
    {
        if (groms.Length > MaximumGroms * Tmc0430.Space)
        {
            throw new ArgumentException(
                $"A cartridge has at most {MaximumGroms} GROMs, {MaximumGroms * Tmc0430.Space / 1024} KB of space.",
                nameof(groms));
        }

        Board = board;
        _banks = banks;
        _ram = ram;
        int count = (groms.Length + Tmc0430.Space - 1) / Tmc0430.Space;
        Tmc0430[] chips = new Tmc0430[count];
        for (int index = 0; index < count; index++)
        {
            // The last 2 KB of each GROM's space are past what a TMC0430 holds, but not an emulated one.
            int start = index * Tmc0430.Space;
            ReadOnlySpan<byte> held = groms[start..Math.Min(groms.Length, start + gromSize)];
            chips[index] = new(FirstGrom + index, held, gromSize);
        }

        Groms = chips;
        PowerOn();
    }

    // A bank of ROM at >6000, at most the space.
    private static ReadOnlyMemory<byte> Whole(ReadOnlySpan<byte> rom, string name) => rom.Length > RomSpace
        ? throw new ArgumentException("A cartridge's ROM space is 8 KB.", name)
        : rom.ToArray();

    // A ROM's banks in order, the last possibly shorter; one empty bank for no ROM.
    private static ReadOnlyMemory<byte>[] Split(ReadOnlySpan<byte> rom, int size)
    {
        ReadOnlyMemory<byte> image = rom.ToArray();
        ReadOnlyMemory<byte>[] banks = new ReadOnlyMemory<byte>[Math.Max(1, (image.Length + size - 1) / size)];
        for (int index = 0; index < banks.Length; index++)
        {
            int start = index * size;
            banks[index] = image[start..Math.Min(image.Length, start + size)];
        }

        return banks;
    }

    // A board's RAM with its battery's contents, or zeros for none.
    private static byte[] Backed(ReadOnlySpan<byte> ram, int size, string board)
    {
        if (!ram.IsEmpty && ram.Length != size)
        {
            throw new ArgumentException($"{board}'s RAM is {size / 1024} KB.", nameof(ram));
        }

        byte[] contents = new byte[size];
        ram.CopyTo(contents);
        return contents;
    }

    /// <summary>
    ///  Creates a cartridge on Mini Memory's board: ROM at <c>&gt;6000</c>, RAM at <c>&gt;7000</c> and GROMs.
    /// </summary>
    /// <param name="rom">The ROM's contents from <c>&gt;6000</c>, at most 4 KB.</param>
    /// <param name="groms">
    ///  The GROMs' contents from G<c>&gt;6000</c>, 8 KB of space per GROM, the first 6 KB of each held; empty for none.
    /// </param>
    /// <param name="ram">
    ///  The RAM's contents from <c>&gt;7000</c>, 4 KB, as its battery kept them; empty for RAM of zeros, as for a board
    ///  whose RAM was never written.
    /// </param>
    /// <returns>The cartridge.</returns>
    /// <exception cref="ArgumentException">
    ///  The ROM is over 4 KB, the RAM's contents are neither empty nor 4 KB, or the GROMs' space is over 40 KB.
    /// </exception>
    public static Ti99Cartridge MiniMemory(ReadOnlySpan<byte> rom, ReadOnlySpan<byte> groms, ReadOnlySpan<byte> ram)
    {
        if (rom.Length > MiniMemoryRomSize)
        {
            throw new ArgumentException("Mini Memory's ROM is 4 KB.", nameof(rom));
        }

        byte[] contents = Backed(ram, MiniMemoryRamSize, "Mini Memory");
        return new(Ti99CartridgeBoard.MiniMemory, [rom.ToArray()], groms, contents);
    }

    /// <summary>
    ///  Creates a cartridge on SUPER SPACE II's board: 32 KB of RAM in four banks at <c>&gt;6000</c>, and GROMs, the
    ///  Editor/Assembler's on the real one.
    /// </summary>
    /// <param name="groms">
    ///  The GROMs' contents from G<c>&gt;6000</c>, 8 KB of space per GROM, the first 6 KB of each held; empty for none.
    /// </param>
    /// <param name="ram">The RAM's contents, the banks in order, as its battery kept them; empty for zeros.</param>
    /// <returns>The cartridge.</returns>
    /// <exception cref="ArgumentException">
    ///  The RAM's contents are neither empty nor 32 KB, or the GROMs' space is over 40 KB.
    /// </exception>
    public static Ti99Cartridge SuperSpace(ReadOnlySpan<byte> groms, ReadOnlySpan<byte> ram) =>
        new(Ti99CartridgeBoard.SuperSpace, [], groms, Backed(ram, SuperSpaceRamSize, "SUPER SPACE II"));

    /// <summary>
    ///  Creates a cartridge on an MBX cartridge's board: ROM at <c>&gt;6000</c> and in banks at <c>&gt;7000</c>, RAM at
    ///  <c>&gt;6C00</c>, and GROMs.
    /// </summary>
    /// <param name="rom">The ROM's contents, up to four 4 KB banks, the first also at <c>&gt;6000</c>.</param>
    /// <param name="groms">
    ///  The GROMs' contents from G<c>&gt;6000</c>, 8 KB of space per GROM, the first 6 KB of each held; empty for none.
    /// </param>
    /// <param name="ram">The RAM's contents from <c>&gt;6C00</c>, 1 KB; empty for zeros.</param>
    /// <returns>The cartridge.</returns>
    /// <exception cref="ArgumentException">
    ///  The ROM is over 16 KB, the RAM's contents are neither empty nor 1 KB, or the GROMs' space is over 40 KB.
    /// </exception>
    public static Ti99Cartridge Mbx(ReadOnlySpan<byte> rom, ReadOnlySpan<byte> groms, ReadOnlySpan<byte> ram)
    {
        if (rom.Length > MbxRomSize)
        {
            throw new ArgumentException("An MBX cartridge's ROM is at most 16 KB.", nameof(rom));
        }

        byte[] contents = Backed(ram, MbxRamSize, "An MBX cartridge");
        return new(Ti99CartridgeBoard.Mbx, Split(rom, MbxBankSize), groms, contents);
    }

    /// <summary>
    ///  Creates a cartridge on one of the boards whose ROM is many 8 KB banks, and GROMs.
    /// </summary>
    /// <param name="board">
    ///  The board: <see cref="Ti99CartridgeBoard.Paged379"/>, <see cref="Ti99CartridgeBoard.Paged378"/>,
    ///  <see cref="Ti99CartridgeBoard.Paged377"/> or <see cref="Ti99CartridgeBoard.PagedCru"/>.
    /// </param>
    /// <param name="rom">The ROM's contents, its 8 KB banks in order.</param>
    /// <param name="groms">
    ///  The GROMs' contents from G<c>&gt;6000</c>, 8 KB of space per GROM, the first 6 KB of each held; empty for none.
    /// </param>
    /// <returns>The cartridge.</returns>
    /// <exception cref="ArgumentException">
    ///  The ROM is over the board's most (<see cref="MaximumRom"/>), its banks on the 74LS379's board aren't a power of
    ///  two, so that the first number would select none, or the GROMs' space is over 40 KB.
    /// </exception>
    /// <exception cref="ArgumentOutOfRangeException">The board is another one.</exception>
    public static Ti99Cartridge Banked(Ti99CartridgeBoard board, ReadOnlySpan<byte> rom, ReadOnlySpan<byte> groms)
    {
        if (board is < Ti99CartridgeBoard.Paged379 or > Ti99CartridgeBoard.PagedCru)
        {
            throw new ArgumentOutOfRangeException(nameof(board), board, "Its ROM isn't many 8 KB banks.");
        }

        int most = MaximumRom(board);
        if (rom.Length > most)
        {
            throw new ArgumentException($"The board's ROM is at most {most / 1024:N0} KB.", nameof(rom));
        }

        ReadOnlyMemory<byte>[] banks = Split(rom, RomSpace);
        if (board is Ti99CartridgeBoard.Paged379 && !BitOperations.IsPow2(banks.Length))
        {
            throw new ArgumentException(
                "The 74LS379 board's banks are in the opposite order, so there must be 1, 2, 4, 8 or 16 of them.",
                nameof(rom));
        }

        return new(board, banks, groms);
    }

    /// <summary>
    ///  Creates a cartridge whose GROMs are emulated, each holding its whole 8 KB of space, with a ROM on the standard
    ///  or the paged board.
    /// </summary>
    /// <param name="rom">The ROM's contents from <c>&gt;6000</c>, or its first bank's, at most 8 KB.</param>
    /// <param name="rom2">The second bank's contents, at most 8 KB; empty for the standard board.</param>
    /// <param name="groms">The GROMs' contents from G<c>&gt;6000</c>, 8 KB each; empty for none.</param>
    /// <returns>The cartridge.</returns>
    /// <exception cref="ArgumentException">A bank is over 8 KB, or the GROMs' space is over 40 KB.</exception>
    public static Ti99Cartridge EmulatedGroms(
        ReadOnlySpan<byte> rom,
        ReadOnlySpan<byte> rom2,
        ReadOnlySpan<byte> groms)
    {
        ReadOnlyMemory<byte> first = Whole(rom, nameof(rom)), second = Whole(rom2, nameof(rom2));
        return second.IsEmpty
            ? new(Ti99CartridgeBoard.Standard, [first], groms, gromSize: Tmc0430.Space)
            : new(Ti99CartridgeBoard.Paged, [first, second], groms, gromSize: Tmc0430.Space);
    }

    /// <summary>
    ///  Gets the most bytes of ROM a board has.
    /// </summary>
    /// <param name="board">The board.</param>
    /// <returns>The bytes, all its banks'.</returns>
    public static int MaximumRom(Ti99CartridgeBoard board) => board switch
    {
        Ti99CartridgeBoard.Paged => 2 * RomSpace,
        Ti99CartridgeBoard.MiniMemory => MiniMemoryRomSize,
        Ti99CartridgeBoard.SuperSpace => 0,
        Ti99CartridgeBoard.Mbx => MbxRomSize,
        Ti99CartridgeBoard.Paged379 => 16 * RomSpace,
        Ti99CartridgeBoard.Paged378 => 64 * RomSpace,
        Ti99CartridgeBoard.Paged377 => 256 * RomSpace,
        Ti99CartridgeBoard.PagedCru => CruBits / 2 * RomSpace,
        _ => RomSpace
    };

    /// <summary>
    ///  Gets the board the cartridge is on.
    /// </summary>
    public Ti99CartridgeBoard Board { get; }

    /// <summary>
    ///  Gets the ROM's banks in the image's order: one on a board without them, 4 KB each on an MBX cartridge's, and
    ///  none on SUPER SPACE's.
    /// </summary>
    public IReadOnlyList<ReadOnlyMemory<byte>> RomBanks => _banks;

    /// <summary>
    ///  Gets the first bank's bytes from <c>&gt;6000</c>, all the ROM on a board without banks; empty for no ROM.
    /// </summary>
    public ReadOnlyMemory<byte> Rom => _banks is [var first, ..] ? first : default;

    /// <summary>
    ///  Gets the second bank's bytes; empty on a board without one.
    /// </summary>
    public ReadOnlyMemory<byte> Rom2 => _banks is [_, var second, ..] ? second : default;

    /// <summary>
    ///  Gets the RAM, which the program changes, a board's banks of it in order; empty on the boards without any. A
    ///  power cycle keeps it, as the battery does.
    /// </summary>
    public Memory<byte> Ram => _ram;

    /// <summary>
    ///  Gets the address the RAM starts at: <c>&gt;7000</c> on Mini Memory's board, <c>&gt;6C00</c> on an MBX
    ///  cartridge's and <c>&gt;6000</c> on SUPER SPACE's. The space's end on the others.
    /// </summary>
    public ushort RamStart => Board switch
    {
        Ti99CartridgeBoard.MiniMemory => 0x7000,
        Ti99CartridgeBoard.Mbx => 0x6C00,
        Ti99CartridgeBoard.SuperSpace => RomStart,
        _ => RomStart + RomSpace
    };

    /// <summary>
    ///  Gets the bytes of RAM the address space holds at once: all of it, but for SUPER SPACE's one bank of 8 KB.
    /// </summary>
    public int RamWindow => Math.Min(Ram.Length, RomSpace);

    /// <summary>
    ///  Gets the banks the board can select, of ROM or on SUPER SPACE's board of RAM; 1 on a board without them.
    /// </summary>
    public int BankCount => Board is Ti99CartridgeBoard.SuperSpace ? SuperSpaceRamSize / RomSpace : _banks.Length;

    /// <summary>
    ///  Gets or sets the selected bank by its place in the image, 0 for the first.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   It starts at the bank the board's power-on selects (<see cref="PowerOn"/>). A program can select a bank past
    ///   the image's end, when the image isn't a power of two of them, where nothing answers.
    ///  </para>
    /// </remarks>
    /// <exception cref="ArgumentOutOfRangeException">The board has no such bank.</exception>
    public int Bank
    {
        get;
        set
        {
            ArgumentOutOfRangeException.ThrowIfNegative(value);
            ArgumentOutOfRangeException.ThrowIfGreaterThan(value, BankMask);
            field = value;
        }
    }

    // The bits of a bank's number the board takes: enough for the image's banks.
    private int BankMask => (int)BitOperations.RoundUpToPowerOf2((uint)BankCount) - 1;

    /// <summary>
    ///  Puts the board in the bank it has at power-on, since the cartridge is switched off and on with the console:
    ///  the first, but on the 74LS379's board, whose latch at zero is the last.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   SUPER SPACE's manual says bank 0. The Tech Pages don't say which bank the paged board's latch holds, and the
    ///   latched boards' come up at random, so those are this model's reading; so is the MBX board's, which its dumps
    ///   support.
    ///  </para>
    /// </remarks>
    public void PowerOn() => Bank = Latched(0);

    // The bank a latched number selects, through the 74LS379's inverted outputs on its board.
    private int Latched(int number) =>
        (Board is Ti99CartridgeBoard.Paged379 ? ~number : number) & BankMask;

    /// <summary>
    ///  Gets whether an address is in the board's RAM.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>Whether it is.</returns>
    public bool IsRam(uint address) => address >= RamStart && address < (uint)(RamStart + RamWindow);

    /// <summary>
    ///  Gets the cartridge's GROMs, numbered from <see cref="FirstGrom"/>.
    /// </summary>
    public IReadOnlyList<Tmc0430> Groms { get; }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Past the image's end, and with no ROM, nothing drives the bus. That is this model's reading: the documents
    ///   don't say whether a chip smaller than the space repeats in it.
    ///  </para>
    /// </remarks>
    public byte? Read(ushort address) => Peek(address);

    /// <inheritdoc/>
    public byte? Peek(ushort address)
    {
        if (IsRam(address)) { return Ram.Span[RamOffset(address)]; }

        int bank = Bank, offset = address - RomStart;
        if (Board is Ti99CartridgeBoard.Mbx)
        {
            // The first bank stays below >7000.
            if (address >= MbxBankStart) { offset -= MbxBankSize; }
            else { bank = 0; }
        }

        if (offset < 0 || bank >= _banks.Length) { return null; }
        ReadOnlySpan<byte> rom = _banks[bank].Span;
        return offset < rom.Length ? rom[offset] : null;
    }

    /// <summary>
    ///  Stores a byte in the RAM for the debugger, without a bus cycle: an MBX cartridge's bank stays, though its
    ///  register's address is in the RAM.
    /// </summary>
    /// <param name="address">The byte's address, where <see cref="IsRam"/> is so.</param>
    /// <param name="value">The byte.</param>
    public void Poke(ushort address, byte value) => Ram.Span[RamOffset(address)] = value;

    // An address's place in the RAM, in the selected bank on SUPER SPACE's board.
    private int RamOffset(ushort address) =>
        address - RamStart + (Board is Ti99CartridgeBoard.SuperSpace ? Bank * RomSpace : 0);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   RAM stores it and ROM ignores it, but on the boards whose banks a write selects. On the paged board writing
    ///   to <c>&gt;6000</c> selects the first and to <c>&gt;6002</c> the second. They differ only in A14 (weight 2),
    ///   which is all this board decodes, so any write in the space selects the bank A14 names and either byte of a
    ///   word selects the same one. That decoding is this model's reading: the Tech Pages give only the two addresses.
    ///   The latched boards take the lines above A14 too, as many as their banks need. An MBX cartridge's bank is the
    ///   number written to <c>&gt;6FFE</c>, which its RAM keeps as well.
    ///  </para>
    /// </remarks>
    public void Write(ushort address, byte value)
    {
        if (IsRam(address)) { Ram.Span[RamOffset(address)] = value; }

        switch (Board)
        {
            case Ti99CartridgeBoard.Mbx when address == MbxRegister:
                Bank = value & BankMask;
                break;
            case Ti99CartridgeBoard.Paged:
            case Ti99CartridgeBoard.Paged379:
            case Ti99CartridgeBoard.Paged378:
            case Ti99CartridgeBoard.Paged377:
                Bank = Latched((address - RomStart) >> 1);
                break;
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   On SUPER SPACE's board and the CRU-banked one a one written to bit 2n + 1 from software's <c>&gt;0800</c>
    ///   selects bank n.
    ///  </para>
    /// </remarks>
    public void WriteCru(ushort bitAddress, bool value)
    {
        int bit = bitAddress - CruStart;
        if (Board is not (Ti99CartridgeBoard.SuperSpace or Ti99CartridgeBoard.PagedCru)
            || !value
            || bit is < 0 or >= CruBits
            || (bit & 1) == 0)
        {
            return;
        }

        int bank = bit >> 1;
        if (bank <= BankMask) { Bank = bank; }
    }
}
