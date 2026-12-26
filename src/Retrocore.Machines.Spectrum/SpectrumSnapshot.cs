// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Cpu.Z80;

namespace Retrocore.Machines.Spectrum;

/// <summary>
///  A Spectrum's state from a <c>.sna</c> or <c>.z80</c> file: its registers, RAM and border, a 128's bank register and,
///  from a <c>.z80</c> file, its sound chip and a +2A's or +3's second bank register.
/// </summary>
/// <remarks>
///  <para>
///   A <c>.sna</c> file is 27 bytes of registers and the RAM from <c>$4000</c>. A 48K machine's has the program counter
///   on the stack; a 128's has after the RAM the program counter, the bank register, a byte for a disk interface and
///   then, in order, the pages that weren't in the Z80's space (<i>SNA format</i>, Sinclair Wiki). A <c>.z80</c> file
///   has 30 bytes of registers and then, in version 1, the RAM, or in versions 2 and 3 more of the machine's state and
///   the RAM in 16K blocks, most of it with runs shortened (<i>Z80 File Format</i>, comp.sys.sinclair FAQ).
///  </para>
/// </remarks>
public sealed class SpectrumSnapshot
{
    private const int RamSize = 0xC000;
    private const int SnaHeader = 27;
    private const int Z80Header = 30;

    // The bytes up to the length of what version 2 adds, which every .z80 file goes past.
    private const int SmallestZ80 = Z80Header + 2;

    // A 128's .sna file has these after the 48K one's, then five pages, or six when the one at $C000 is also below it.
    private const int SnaExtra = 4;
    private const int Sna128 = SnaHeader + RamSize + SnaExtra + (5 * SpectrumBus.PageSize);
    private const int LongSna128 = Sna128 + SpectrumBus.PageSize;

    // The RAM's pages, null for those the file hasn't.
    private readonly byte[]?[] _pages;

    private SpectrumSnapshot(Z80Registers registers, byte[]?[] pages)
    {
        Registers = registers;
        _pages = pages;
    }

    /// <summary>
    ///  Gets the Z80's registers.
    /// </summary>
    public Z80Registers Registers { get; }

    /// <summary>
    ///  Gets a page of RAM, by the 128's numbers: a 48K machine has 5, 2 and 0, and a 16K one 5.
    /// </summary>
    /// <param name="number">The page, 0 to 7.</param>
    /// <returns>Its 16K, or nothing for one the machine hasn't.</returns>
    public ReadOnlyMemory<byte> Page(int number) => _pages[number];

    /// <summary>
    ///  Gets the border's colour, 0 to 7.
    /// </summary>
    public byte Border { get; private init; }

    /// <summary>
    ///  Gets the T-state of the frame, from the interrupt, or null when the file doesn't say.
    /// </summary>
    public int? FrameCycle { get; private init; }

    /// <summary>
    ///  Gets whether the file is of a 16K machine.
    /// </summary>
    public bool Is16K => _pages[2] is null;

    /// <summary>
    ///  Gets a 128's bank register, or null for a 16K or 48K machine.
    /// </summary>
    public byte? BankRegister { get; private init; }

    /// <summary>
    ///  Gets a +2A's or +3's second bank register, or null for another machine.
    /// </summary>
    public byte? SecondBankRegister { get; private init; }

    /// <summary>
    ///  Gets the sound chip's 16 registers, or nothing when the file hasn't them.
    /// </summary>
    public ReadOnlyMemory<byte> ChipRegisters { get; private init; }

    /// <summary>
    ///  Gets the sound chip's register chosen last.
    /// </summary>
    public byte ChipAddress { get; private init; }

    /// <summary>
    ///  Reads a file: a <c>.sna</c> one by its size, or else a <c>.z80</c> one.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <returns>The snapshot.</returns>
    /// <exception cref="InvalidDataException">
    ///  The file is damaged, or of another machine than Sinclair's and Amstrad's.
    /// </exception>
    public static SpectrumSnapshot Read(ReadOnlySpan<byte> file) => file.Length switch
    {
        SnaHeader + RamSize => ReadSna(file),
        Sna128 or LongSna128 => ReadSna(file),
        < SmallestZ80 => throw new InvalidDataException("The file is too short for a snapshot."),
        _ => ReadZ80(file)
    };

    /// <summary>
    ///  Gets the first model that a snapshot runs on as it is.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <returns>
    ///  The +3 for a +2A or +3 one, the 128, or the 48K for any other, one that can't be read included.
    /// </returns>
    public static SpectrumModel ModelOf(ReadOnlySpan<byte> file)
    {
        try
        {
            SpectrumSnapshot snapshot = Read(file);
            if (snapshot.SecondBankRegister is not null) { return SpectrumModel.Plus3; }
            return snapshot.BankRegister is null ? SpectrumModel.Spectrum48K : SpectrumModel.Spectrum128;
        }
        catch (InvalidDataException)
        {
            return SpectrumModel.Spectrum48K;
        }
    }

    private static SpectrumSnapshot ReadSna(ReadOnlySpan<byte> file)
    {
        ReadOnlySpan<byte> ram = file.Slice(SnaHeader, RamSize);
        ReadOnlySpan<byte> rest = file[(SnaHeader + RamSize)..];
        bool is128 = !rest.IsEmpty;
        ushort stack = Word(file, 0x17);
        if (!is128 && stack is < 0x4000 or 0xFFFF)
        {
            throw new InvalidDataException($"The snapshot's stack, at ${stack:X4}, has no place for the program counter.");
        }

        // The program starts as RETN starts it, which copies IFF2 to IFF1.
        bool interrupts = (file[0x13] & 4) != 0;
        Z80Registers registers = new()
        {
            I = file[0],
            AlternateHL = Word(file, 0x01),
            AlternateDE = Word(file, 0x03),
            AlternateBC = Word(file, 0x05),
            AlternateAF = Word(file, 0x07),
            HL = Word(file, 0x09),
            DE = Word(file, 0x0B),
            BC = Word(file, 0x0D),
            IY = Word(file, 0x0F),
            IX = Word(file, 0x11),
            Iff1 = interrupts,
            Iff2 = interrupts,
            R = file[0x14],
            AF = Word(file, 0x15),
            SP = is128 ? stack : (ushort)(stack + 2),
            PC = is128 ? Word(rest, 0) : Word(ram, stack - 0x4000),
            InterruptMode = Mode(file[0x19])
        };

        byte[]?[] pages = new byte[]?[8];
        int upper = is128 ? rest[2] & 7 : 0;
        pages[upper] = ram[0x8000..].ToArray();
        pages[5] = ram[..0x4000].ToArray();
        pages[2] = ram[0x4000..0x8000].ToArray();
        if (is128)
        {
            if ((upper is 2 or 5) != (file.Length == LongSna128))
            {
                throw new InvalidDataException($"The snapshot, with page {upper} at $C000, has the wrong length.");
            }

            ReadOnlySpan<byte> others = rest[SnaExtra..];
            for (int page = 0; page < pages.Length; page++)
            {
                if (pages[page] is not null) { continue; }
                pages[page] = others[..SpectrumBus.PageSize].ToArray();
                others = others[SpectrumBus.PageSize..];
            }
        }

        return new(registers, pages) { Border = (byte)(file[0x1A] & 7), BankRegister = is128 ? rest[2] : null };
    }

    private static SpectrumSnapshot ReadZ80(ReadOnlySpan<byte> file)
    {
        // Byte 12 of 255 is an old writer's 1.
        byte flags = file[12] == 0xFF ? (byte)1 : file[12];
        Z80Registers registers = new()
        {
            A = file[0],
            F = file[1],
            BC = Word(file, 2),
            HL = Word(file, 4),
            PC = Word(file, 6),
            SP = Word(file, 8),
            I = file[10],
            R = (byte)((file[11] & 0x7F) | (flags << 7)),
            DE = Word(file, 13),
            AlternateBC = Word(file, 15),
            AlternateDE = Word(file, 17),
            AlternateHL = Word(file, 19),
            AlternateAF = (ushort)((file[21] << 8) | file[22]),
            IY = Word(file, 23),
            IX = Word(file, 25),
            Iff1 = file[27] != 0,
            Iff2 = file[28] != 0,
            InterruptMode = Mode((byte)(file[29] & 3))
        };

        byte border = (byte)((flags >> 1) & 7);
        byte[]?[] pages = new byte[]?[8];
        if (registers.PC != 0)
        {
            byte[] ram = new byte[RamSize];
            ReadOnlySpan<byte> data = file[Z80Header..];
            if ((flags & 0x20) == 0)
            {
                if (data.Length != RamSize)
                {
                    throw new InvalidDataException("The snapshot doesn't have 48K of RAM.");
                }

                data.CopyTo(ram);
            }
            else
            {
                // A marker of 00 ED ED 00 ends the RAM.
                if (!data.EndsWith((ReadOnlySpan<byte>)[0x00, 0xED, 0xED, 0x00]))
                {
                    throw new InvalidDataException("The snapshot's RAM has no end marker.");
                }

                Expand(data[..^4], ram);
            }

            pages[5] = ram[..0x4000];
            pages[2] = ram[0x4000..0x8000];
            pages[0] = ram[0x8000..];
            return new(registers, pages) { Border = border };
        }

        int extra = Word(file, Z80Header);
        int offset = Z80Header + 2 + extra;
        if (extra < 23 || file.Length < offset)
        {
            throw new InvalidDataException("The file is neither a .sna nor a .z80 snapshot.");
        }

        // Version 2's machine 3 is the 128; version 3's is a 48K machine with a disk interface. 12 is another
        // program's number for the +2, 13 for the +2A, and 7 and 8 for the +3.
        byte hardware = file[34];
        bool isPlus3 = hardware is 7 or 8 or 13;
        bool is128 = isPlus3 || hardware is 4 or 12 || (extra == 23 ? hardware == 3 : hardware is 5 or 6);
        if (!is128 && hardware is not (0 or 1) && (hardware != 3 || extra == 23))
        {
            throw new InvalidDataException("The snapshot is of another machine than Sinclair's and Amstrad's Spectrums.");
        }

        registers.PC = Word(file, 32);
        int? cycle = null;
        if (extra >= 54)
        {
            // The low counter counts each quarter of a frame down; the high one is 3 in the first.
            int quarter = (is128 ? SpectrumTiming.Spectrum128 : SpectrumTiming.Spectrum48K).CyclesPerFrame / 4;
            int low = Word(file, 55);
            if (low < quarter) { cycle = (((file[57] + 1) & 3) * quarter) + (quarter - 1 - low); }
        }

        while (offset < file.Length)
        {
            int length = file.Length - offset < 3 ? int.MaxValue : Word(file, offset);
            bool whole = length == 0xFFFF;
            if (whole) { length = SpectrumBus.PageSize; }
            if (length > file.Length - offset - 3)
            {
                throw new InvalidDataException("The snapshot's RAM is cut short.");
            }

            // A 48K machine's blocks have other numbers than a 128's.
            int number = file[offset + 2] switch
            {
                byte block and >= 3 and <= 10 when is128 => block - 3,
                8 => 5,
                4 => 2,
                5 => 0,
                _ => -1
            };

            if (number >= 0)
            {
                ReadOnlySpan<byte> data = file.Slice(offset + 3, length);
                byte[] page = new byte[SpectrumBus.PageSize];
                if (whole) { data.CopyTo(page); }
                else { Expand(data, page); }
                pages[number] = page;
            }

            offset += 3 + length;
        }

        // The flag means a 16K machine in a 48K file. In a 128 or +3 file it means a +2 or +2A,
        // which reads the same.
        bool is16K = !is128 && (file[37] & 0x80) != 0;
        ReadOnlySpan<int> needed = is16K ? [5] : is128 ? [0, 1, 2, 3, 4, 5, 6, 7] : [5, 2, 0];
        foreach (int number in needed)
        {
            if (pages[number] is null) { throw new InvalidDataException("The snapshot lacks some of its RAM."); }
        }

        if (is16K) { pages[2] = pages[0] = null; }
        return new(registers, pages)
        {
            Border = border,
            FrameCycle = cycle,
            BankRegister = is128 ? file[35] : null,
            SecondBankRegister = isPlus3 ? (extra >= 55 ? file[86] : SpectrumBus.BasicSecondBank) : null,
            ChipRegisters = is128 ? file.Slice(39, 16).ToArray() : default,
            ChipAddress = file[38]
        };
    }

    // ED ED n b is n of the byte b.
    private static void Expand(ReadOnlySpan<byte> data, Span<byte> ram)
    {
        int written = 0;
        for (int i = 0; i < data.Length;)
        {
            int count = 1;
            byte value = data[i];
            if (value == 0xED && i + 3 < data.Length && data[i + 1] == 0xED)
            {
                count = data[i + 2];
                value = data[i + 3];
                i += 4;
            }
            else
            {
                i++;
            }

            if (count > ram.Length - written) { throw new InvalidDataException("The snapshot's RAM is too long."); }
            ram.Slice(written, count).Fill(value);
            written += count;
        }

        if (written != ram.Length) { throw new InvalidDataException("The snapshot's RAM is cut short."); }
    }

    private static byte Mode(byte mode) => mode <= 2
        ? mode
        : throw new InvalidDataException($"The snapshot has interrupt mode {mode}, which the Z80 hasn't.");

    private static ushort Word(ReadOnlySpan<byte> bytes, int offset) =>
        BinaryPrimitives.ReadUInt16LittleEndian(bytes[offset..]);
}
