// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Ti99;

/// <summary>
///  A cartridge on the standard board: ROM at <c>&gt;6000</c>-<c>&gt;7FFF</c>, GROMs on the port's GROM lines, or both.
/// </summary>
/// <remarks>
///  <para>
///   The cartridge (GROM) port carries ROMG, which selects <c>&gt;6000</c>-<c>&gt;7FFF</c>, and the GROM lines
///   (console I/O pin assignments; Technical Data B.1.2.2). The console's GROMs are 0-2, and a cartridge has up to
///   five more, GROMs 3-7, GROM n starting at G<c>&gt;2000</c> times n (Editor/Assembler manual §24.2.1.3).
///  </para>
///  <para>
///   The ROM answers reads and ignores writes; a board that pages its upper 4 KB by a write, as Extended BASIC's does
///   (Technical Data B.1.6.1), is not this one. The images are the chips' contents as the address space holds them:
///   the ROM's from <c>&gt;6000</c>, up to 8 KB, and the GROMs' from G<c>&gt;6000</c>, 8 KB of space per GROM of which
///   the GROM holds the first 6 KB (the rest is ignored), the last GROM's image possibly shorter. That is this model's
///   input, not a format in circulation; those are read into it.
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

    private const ushort RomStart = 0x6000;

    private readonly byte[] _rom;

    /// <summary>
    ///  Creates the cartridge.
    /// </summary>
    /// <param name="rom">The ROM's contents from <c>&gt;6000</c>, at most 8 KB; empty for none.</param>
    /// <param name="groms">
    ///  The GROMs' contents from G<c>&gt;6000</c>, 8 KB of space per GROM, the first 6 KB of each held; empty for none.
    /// </param>
    /// <exception cref="ArgumentException">The ROM is over 8 KB, or the GROMs' space is over 40 KB.</exception>
    public Ti99Cartridge(ReadOnlySpan<byte> rom, ReadOnlySpan<byte> groms)
    {
        if (rom.Length > RomSpace)
        {
            throw new ArgumentException("A cartridge's ROM space is 8 KB.", nameof(rom));
        }

        if (groms.Length > MaximumGroms * Tmc0430.Space)
        {
            throw new ArgumentException(
                $"A cartridge has at most {MaximumGroms} GROMs, {MaximumGroms * Tmc0430.Space / 1024} KB of space.",
                nameof(groms));
        }

        _rom = rom.ToArray();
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
    ///  Gets the ROM's bytes from <c>&gt;6000</c>; empty for a cartridge of GROMs alone.
    /// </summary>
    public ReadOnlyMemory<byte> Rom => _rom;

    /// <summary>
    ///  Gets the cartridge's GROMs, numbered from <see cref="FirstGrom"/>.
    /// </summary>
    public IReadOnlyList<Tmc0430> Groms { get; }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Past the image's end, and with no ROM, nothing drives the bus. That is this model's reading: the documents
    ///   don't say whether a chip smaller than the space repeats in it, and an image of the whole space settles it.
    ///  </para>
    /// </remarks>
    public byte? Read(ushort address) => Peek(address);

    /// <inheritdoc/>
    public byte? Peek(ushort address)
    {
        int offset = address - RomStart;
        return offset >= 0 && offset < _rom.Length ? _rom[offset] : null;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   ROM ignores it.
    ///  </para>
    /// </remarks>
    public void Write(ushort address, byte value)
    {
    }
}
