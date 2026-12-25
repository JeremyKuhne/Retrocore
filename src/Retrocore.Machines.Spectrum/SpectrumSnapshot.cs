// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Cpu.Z80;

namespace Retrocore.Machines.Spectrum;

/// <summary>
///  A 16K or 48K Spectrum's state from a <c>.sna</c> or <c>.z80</c> file: its registers, RAM and border.
/// </summary>
/// <remarks>
///  <para>
///   A <c>.sna</c> file, always of a 48K machine here, is 27 bytes of registers and the RAM from <c>$4000</c>, with the program counter on the stack
///   (<i>SNA format</i>, Sinclair Wiki). A <c>.z80</c> file has 30 bytes of registers and then, in version 1, the RAM,
///   or in versions 2 and 3 more of the machine's state and the RAM in 16K blocks, most of it with runs shortened
///   (<i>Z80 File Format</i>, comp.sys.sinclair FAQ).
///  </para>
/// </remarks>
public sealed class SpectrumSnapshot
{
    private const int RamSize = 0xC000;
    private const int SnaHeader = 27;
    private const int Z80Header = 30;

    // The least a .z80 file has: its registers, and the length of what version 2 adds or some RAM.
    private const int SmallestZ80 = Z80Header + 2;

    private SpectrumSnapshot(Z80Registers registers, byte[] ram, byte border, int? frameCycle, bool is16K)
    {
        Registers = registers;
        Ram = ram;
        Border = border;
        FrameCycle = frameCycle;
        Is16K = is16K;
    }

    /// <summary>
    ///  Gets the Z80's registers.
    /// </summary>
    public Z80Registers Registers { get; }

    /// <summary>
    ///  Gets the RAM from <c>$4000</c>.
    /// </summary>
    public ReadOnlyMemory<byte> Ram { get; }

    /// <summary>
    ///  Gets the border's colour, 0 to 7.
    /// </summary>
    public byte Border { get; }

    /// <summary>
    ///  Gets the T-state of the frame, from the interrupt, or null when the file doesn't say.
    /// </summary>
    public int? FrameCycle { get; }

    /// <summary>
    ///  Gets whether the file is of a 16K machine.
    /// </summary>
    public bool Is16K { get; }

    /// <summary>
    ///  Reads a file: a <c>.sna</c> one by its size, or else a <c>.z80</c> one.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <returns>The snapshot.</returns>
    /// <exception cref="InvalidDataException">
    ///  The file is damaged, or of another machine than a 16K or 48K one.
    /// </exception>
    public static SpectrumSnapshot Read(ReadOnlySpan<byte> file) => file.Length switch
    {
        SnaHeader + RamSize => ReadSna(file),
        131_103 or 147_487 => throw new InvalidDataException("The snapshot is of a Spectrum 128, not a 48K one."),
        < SmallestZ80 => throw new InvalidDataException("The file is too short for a snapshot."),
        _ => ReadZ80(file)
    };

    private static SpectrumSnapshot ReadSna(ReadOnlySpan<byte> file)
    {
        byte[] ram = file[SnaHeader..].ToArray();
        ushort stack = Word(file, 0x17);
        if (stack is < 0x4000 or 0xFFFF)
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
            SP = (ushort)(stack + 2),
            PC = Word(ram, stack - 0x4000),
            InterruptMode = Mode(file[0x19])
        };

        return new(registers, ram, (byte)(file[0x1A] & 7), frameCycle: null, is16K: false);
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
        byte[] ram = new byte[RamSize];
        if (registers.PC != 0)
        {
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

            return new(registers, ram, border, frameCycle: null, is16K: false);
        }

        int extra = Word(file, Z80Header);
        int offset = Z80Header + 2 + extra;
        if (extra < 23 || file.Length < offset)
        {
            throw new InvalidDataException("The file is neither a .sna nor a .z80 snapshot.");
        }

        // Version 2's machine 3 is the 128; version 3's is a 48K machine with a disk interface.
        byte hardware = file[34];
        if (hardware is not (0 or 1) && (hardware != 3 || extra == 23))
        {
            throw new InvalidDataException("The snapshot is of another machine than a 16K or 48K Spectrum.");
        }

        registers.PC = Word(file, 32);
        int? cycle = null;
        if (extra >= 54)
        {
            // The low counter counts each quarter of a frame down; the high one is 3 in the first.
            const int Quarter = 69888 / 4;
            int low = Word(file, 55);
            if (low < Quarter) { cycle = (((file[57] + 1) & 3) * Quarter) + (Quarter - 1 - low); }
        }

        int found = 0;
        while (offset < file.Length)
        {
            int length = file.Length - offset < 3 ? int.MaxValue : Word(file, offset);
            bool whole = length == 0xFFFF;
            if (whole) { length = SpectrumBus.PageSize; }
            if (length > file.Length - offset - 3)
            {
                throw new InvalidDataException("The snapshot's RAM is cut short.");
            }

            int start = file[offset + 2] switch
            {
                8 => 0,
                4 => 0x4000,
                5 => 0x8000,
                _ => -1
            };

            if (start >= 0)
            {
                found |= 1 << (start / SpectrumBus.PageSize);
                ReadOnlySpan<byte> data = file.Slice(offset + 3, length);
                Span<byte> page = ram.AsSpan(start, SpectrumBus.PageSize);
                if (whole) { data.CopyTo(page); }
                else { Expand(data, page); }
            }

            offset += 3 + length;
        }

        bool is16K = (file[37] & 0x80) != 0;
        int needed = is16K ? 0b001 : 0b111;
        if ((found & needed) != needed) { throw new InvalidDataException("The snapshot lacks some of its RAM."); }
        return new(registers, ram, border, cycle, is16K);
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
