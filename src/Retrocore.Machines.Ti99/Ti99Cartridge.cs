// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Ti99;

/// <summary>
///  A cartridge on the standard board: ROM at <c>&gt;6000</c>-<c>&gt;7FFF</c>, GROMs on the port's GROM lines, or both;
///  on the paged board, two banks of ROM there, as Extended BASIC's; or on Mini Memory's board, 4 KB of ROM at
///  <c>&gt;6000</c> and 4 KB of RAM at <c>&gt;7000</c>.
/// </summary>
/// <remarks>
///  <para>
///   The cartridge (GROM) port carries ROMG, which selects <c>&gt;6000</c>-<c>&gt;7FFF</c>, and the GROM lines
///   (console I/O pin assignments; Technical Data B.1.2.2). The console's GROMs are 0-2, and a cartridge has up to
///   five more, GROMs 3-7, GROM n starting at G<c>&gt;2000</c> times n (Editor/Assembler manual §24.2.1.3).
///  </para>
///  <para>
///   The standard board's ROM answers reads and ignores writes. The paged board has a second bank: writing to
///   <c>&gt;6000</c> selects the first and writing to <c>&gt;6002</c> the second (the Tech Pages' "General
///   architecture", "Cartridge ROM"). Extended BASIC's board is said there to switch the whole 8 KB with its first
///   4 KB the same in both banks, which looks like the upper 4 KB alone paged (Technical Data B.1.6.1); a bank here is
///   the whole 8 KB. Mini Memory's board decodes its ROM at <c>&gt;6000</c>-<c>&gt;6FFF</c> (ROMG ORed with A3) and
///   its two 2 KB static RAMs at <c>&gt;7000</c>-<c>&gt;7FFF</c>, A4 choosing the chip; a battery keeps the RAM when
///   the console is off or the cartridge is out (the Tech Pages' "The Mini-memory module"). The images are the chips'
///   contents as the address space holds them: the ROM's from <c>&gt;6000</c>, up to 8 KB (4 KB on Mini Memory's
///   board), and the GROMs' from G<c>&gt;6000</c>, 8 KB of space per GROM of which the GROM holds the first 6 KB (the
///   rest is ignored), the last GROM's image possibly shorter. That is this model's input, not a format in
///   circulation; those are read into it.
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

    private const ushort RomStart = 0x6000;
    private const ushort RamStart = 0x7000;

    private readonly byte[] _rom;
    private readonly byte[]? _rom2;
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
        : this(rom, rom2: null, groms)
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
        : this(rom, rom2.ToArray(), groms)
    {
    }

    private Ti99Cartridge(ReadOnlySpan<byte> rom, byte[]? rom2, ReadOnlySpan<byte> groms, byte[]? ram = null)
    {
        if (rom.Length > RomSpace)
        {
            throw new ArgumentException("A cartridge's ROM space is 8 KB.", nameof(rom));
        }

        if (rom2 is { Length: > RomSpace })
        {
            throw new ArgumentException("A cartridge's ROM space is 8 KB.", nameof(rom2));
        }

        if (groms.Length > MaximumGroms * Tmc0430.Space)
        {
            throw new ArgumentException(
                $"A cartridge has at most {MaximumGroms} GROMs, {MaximumGroms * Tmc0430.Space / 1024} KB of space.",
                nameof(groms));
        }

        _rom = rom.ToArray();
        _rom2 = rom2;
        _ram = ram;
        int count = (groms.Length + Tmc0430.Space - 1) / Tmc0430.Space;
        Tmc0430[] chips = new Tmc0430[count];
        for (int index = 0; index < count; index++)
        {
            // The last 2 KB of each GROM's space are past what it holds.
            int start = index * Tmc0430.Space;
            ReadOnlySpan<byte> held = groms[start..Math.Min(groms.Length, start + Tmc0430.Size)];
            chips[index] = new(FirstGrom + index, held);
        }

        Groms = chips;
    }

    /// <summary>
    ///  Creates a cartridge on Mini Memory's board: ROM at <c>&gt;6000</c>, RAM at <c>&gt;7000</c> and GROMs.
    /// </summary>
    /// <param name="rom">The ROM's contents from <c>&gt;6000</c>, at most 4 KB.</param>
    /// <param name="groms">
    ///  The GROMs' contents from G<c>&gt;6000</c>, 8 KB of space per GROM, the first 6 KB of each held; empty for none.
    /// </param>
    /// <param name="ram">
    ///  The RAM's contents from <c>&gt;7000</c>, 4 KB, as its battery kept them; empty for RAM of zeros, which is this
    ///  model's reading of a board whose battery was never fitted.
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

        if (!ram.IsEmpty && ram.Length != MiniMemoryRamSize)
        {
            throw new ArgumentException("Mini Memory's RAM is 4 KB.", nameof(ram));
        }

        byte[] contents = new byte[MiniMemoryRamSize];
        ram.CopyTo(contents);
        return new(rom, rom2: null, groms, contents);
    }

    /// <summary>
    ///  Gets the ROM's bytes from <c>&gt;6000</c>, the first bank's on the paged board; empty for a cartridge of GROMs
    ///  alone.
    /// </summary>
    public ReadOnlyMemory<byte> Rom => _rom;

    /// <summary>
    ///  Gets the paged board's second bank from <c>&gt;6000</c>; empty on the standard board.
    /// </summary>
    public ReadOnlyMemory<byte> Rom2 => _rom2;

    /// <summary>
    ///  Gets the RAM on Mini Memory's board, from <c>&gt;7000</c>, which the program changes; empty on the other
    ///  boards. A host keeps it as the battery does, from one launch to the next.
    /// </summary>
    public Memory<byte> Ram => _ram;

    /// <summary>
    ///  Gets a value indicating whether the cartridge is on the paged board.
    /// </summary>
    public bool IsPaged => _rom2 is not null;

    /// <summary>
    ///  Gets or sets the selected bank: 0 for the first, 1 for the paged board's second.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   It starts at the first bank, and <see cref="Ti99Machine.PowerOn"/> sets it there again, since the cartridge
    ///   is switched off and on with the console. The Tech Pages don't say which bank the board's latch holds at
    ///   power-on, so the first is this model's reading.
    ///  </para>
    /// </remarks>
    /// <exception cref="ArgumentOutOfRangeException">The board has no such bank.</exception>
    public int Bank
    {
        get;
        set
        {
            ArgumentOutOfRangeException.ThrowIfNegative(value);
            ArgumentOutOfRangeException.ThrowIfGreaterThan(value, IsPaged ? 1 : 0);
            field = value;
        }
    }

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
        if (_ram is { } ram && address >= RamStart)
        {
            return ram[address - RamStart];
        }

        byte[] rom = Bank == 1 && _rom2 is { } second ? second : _rom;
        int offset = address - RomStart;
        return offset >= 0 && offset < rom.Length ? rom[offset] : null;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   ROM ignores it. On the paged board it selects a bank: writing to <c>&gt;6000</c> the first, to
    ///   <c>&gt;6002</c> the second. They differ only in A14 (weight 2), which is all this board decodes, so any
    ///   write in the space selects the bank A14 names and either byte of a word selects the same one. That decoding
    ///   is this model's reading: the Tech Pages give only the two addresses. On Mini Memory's board a write to
    ///   <c>&gt;7000</c>-<c>&gt;7FFF</c> stores the byte in its RAM.
    ///  </para>
    /// </remarks>
    public void Write(ushort address, byte value)
    {
        if (_ram is { } ram && address >= RamStart)
        {
            ram[address - RamStart] = value;
        }
        else if (IsPaged)
        {
            Bank = (address >> 1) & 1;
        }
    }
}
