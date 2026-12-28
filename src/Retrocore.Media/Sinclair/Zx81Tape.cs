// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media.Sinclair;

/// <summary>
///  A ZX80's or ZX81's programs on a tape, and the <c>.o</c>, <c>.p</c> and <c>.p81</c> files that hold one.
/// </summary>
/// <remarks>
///  <para>
///   <c>SAVE</c> writes memory as it is, without a check of any kind: a ZX81 the program's name, whose last character
///   has bit 7 set, and then what is from <c>VERSN</c>, <c>$4009</c>, to the byte before the one <c>E_LINE</c>,
///   <c>$4014</c>, has the address of; a ZX80, whose programs have no names, from <c>$4000</c> to the byte before
///   <c>E-LINE</c>'s, at <c>$400A</c>. A byte goes from bit 7 down, a 0 as four pulses and a 1 as nine, and the level
///   is low between them, for longer after a bit's last. (<i>The Complete Timex TS1000/Sinclair ZX81 ROM
///   Disassembly</i>, "The 'SAVE' command routine", and the ZX80's ROM at <c>$01B6</c>.)
///  </para>
///  <para>
///   A <c>.p</c> file is the ZX81's memory without the name, a <c>.p81</c> file has the name before it, and a <c>.o</c>
///   file is the ZX80's memory. In a TZX image a program is a generalized data block of two symbols.
///  </para>
/// </remarks>
public static class Zx81Tape
{
    // The T-states of the ZX81's SAVE at 3.25 MHz, by its ROM: a pulse, the low level after it, and that after a bit's last.
    private const int PulseCycles = 492;
    private const int GapCycles = 483;
    private const int LastGapCycles = 4872;
    private const int ClockHertz = 3_250_000;

    /// <summary>
    ///  The pulses of a 0.
    /// </summary>
    public const int ZeroPulses = 4;

    /// <summary>
    ///  The pulses of a 1.
    /// </summary>
    public const int OnePulses = 9;

    // Where memory starts on a tape, and where in it is the address of its end.
    private const int Zx81Start = 0x4009;
    private const int Zx81End = 0x4014;
    private const int Zx80Start = 0x4000;
    private const int Zx80End = 0x400A;

    // A name's last character's mark.
    private const byte LastCharacter = 0x80;

    // The ZX81's code of the quote, and the characters from there. A name can't have the quote, which ends it in
    // SAVE and LOAD.
    private const int FirstCode = 0x0B;
    private const string Characters = "\"\u00A3$:?()><=+-*/;,.0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ";

    // A generalized data block's fields and tables, from its ID.
    private const int BodyLength = 1;
    private const int PauseAfter = 5;
    private const int PilotLength = 7;
    private const int DataLength = 0x0D;
    private const int PulsesPerSymbol = 0x11;
    private const int SymbolCount = 0x12;
    private const int Symbols = 0x13;
    private const int Levels = 2 * OnePulses;
    private const int SymbolSize = 1 + (2 * Levels);
    private const int Data = Symbols + (2 * SymbolSize);

    /// <summary>
    ///  Records bytes, as the ROM does, after what is on a tape.
    /// </summary>
    /// <param name="tape">The tape.</param>
    /// <param name="bytes">The bytes, a ZX81's with the name.</param>
    /// <exception cref="InvalidOperationException">The tape is write protected.</exception>
    public static void Append(SpectrumTape tape, ReadOnlySpan<byte> bytes)
    {
        ArgumentNullException.ThrowIfNull(tape);
        tape.AppendBlock(Block(bytes));
    }

    /// <summary>
    ///  Gets the bytes of a block in the ROM's pulses.
    /// </summary>
    /// <param name="block">The block, from its ID.</param>
    /// <returns>The bytes, a ZX81's with the name, or an empty span for any other block.</returns>
    /// <remarks>
    ///  <para>
    ///   Any timing serves, as the ROM counts the pulses.
    ///  </para>
    /// </remarks>
    public static ReadOnlySpan<byte> BlockData(ReadOnlySpan<byte> block)
    {
        if (block.Length < Symbols
            || block[0] != TzxFormat.GeneralizedData
            || block[SymbolCount] != 2
            || BinaryPrimitives.ReadUInt32LittleEndian(block[PilotLength..]) != 0)
        {
            return default;
        }

        int size = 1 + (2 * block[PulsesPerSymbol]);
        uint bits = BinaryPrimitives.ReadUInt32LittleEndian(block[DataLength..]);
        int data = Symbols + (2 * size);
        if (bits % 8 != 0
            || data + (bits / 8) > block.Length
            || Pulses(block.Slice(Symbols, size)) != 2 * ZeroPulses
            || Pulses(block.Slice(Symbols + size, size)) != 2 * OnePulses)
        {
            return default;
        }

        return block.Slice(data, (int)(bits / 8));

        // A symbol's levels, high and low. The last's may be left to the pause after the block.
        static int Pulses(ReadOnlySpan<byte> symbol)
        {
            int count = 0;
            for (int i = 1; i < symbol.Length && (symbol[i] | symbol[i + 1]) != 0; i += 2) { count++; }
            return (count + 1) & ~1;
        }
    }

    /// <summary>
    ///  Reads a <c>.p</c>, <c>.p81</c> or <c>.o</c> file as a tape with the one program, or with none for an empty file.
    /// </summary>
    /// <param name="image">The file.</param>
    /// <param name="format">
    ///  <see cref="SpectrumTapeCodec.P"/>, <see cref="SpectrumTapeCodec.P81"/> or <see cref="SpectrumTapeCodec.O"/>.
    /// </param>
    /// <param name="name">The program's name for a <c>.p</c> file's, such as the file's own.</param>
    /// <returns>The tape.</returns>
    /// <exception cref="InvalidDataException">The file isn't such a program.</exception>
    public static SpectrumTape FromFile(ReadOnlySpan<byte> image, string format, string name)
    {
        if (image.IsEmpty) { return new(); }
        ReadOnlySpan<byte> memory = Memory(image, format, out ReadOnlySpan<byte> stored);
        byte[] prefix = format == SpectrumTapeCodec.P ? NameCodes(name) : stored.ToArray();
        return SpectrumTape.FromBlock(Block([.. prefix, .. memory]));
    }

    /// <summary>
    ///  Gets the memory in a <c>.p</c>, <c>.p81</c> or <c>.o</c> file: from <c>$4009</c>, or a <c>.o</c>'s from
    ///  <c>$4000</c>.
    /// </summary>
    /// <param name="image">The file.</param>
    /// <param name="format">Its format, as <see cref="FromFile"/> takes it.</param>
    /// <returns>The memory that <c>LOAD</c> would read, without anything after its end.</returns>
    /// <exception cref="InvalidDataException">The file isn't such a program.</exception>
    public static ReadOnlySpan<byte> Memory(ReadOnlySpan<byte> image, string format) => Memory(image, format, out _);

    private static ReadOnlySpan<byte> Memory(ReadOnlySpan<byte> image, string format, out ReadOnlySpan<byte> name)
    {
        name = image[..(format == SpectrumTapeCodec.P81 ? NameLength(image) : 0)];
        ReadOnlySpan<byte> memory = image[name.Length..];
        (int start, int end) = format == SpectrumTapeCodec.O ? (Zx80Start, Zx80End) : (Zx81Start, Zx81End);
        int length = ProgramLength(memory, start, end);
        return length >= 0
            ? memory[..length]
            : throw new InvalidDataException(
                $"The file isn't a {(start == Zx80Start ? "ZX80" : "ZX81")} program: its end isn't where it says it is.");
    }

    /// <summary>
    ///  Gets whether a file has the memory of a program.
    /// </summary>
    /// <param name="image">The file.</param>
    /// <param name="extension">Its extension: <c>p</c>, <c>p81</c> or <c>o</c>.</param>
    /// <returns>Whether it does, by the address of the program's end in it.</returns>
    public static bool IsProgram(ReadOnlySpan<byte> image, string extension)
    {
        bool isZx80 = extension == "o";
        ReadOnlySpan<byte> memory = image[(extension == "p81" ? NameLength(image) : 0)..];
        return ProgramLength(memory, isZx80 ? Zx80Start : Zx81Start, isZx80 ? Zx80End : Zx81End) >= 0;
    }

    /// <summary>
    ///  Gets which machine a TZX image's first program is for.
    /// </summary>
    /// <param name="image">The file.</param>
    /// <returns><c>zx81</c> or <c>zx80</c>, or null when it has no program of either.</returns>
    public static string? MachineOf(ReadOnlySpan<byte> image)
    {
        if (!TzxFormat.IsTzx(image)) { return null; }
        SpectrumTape tape;
        try
        {
            tape = SpectrumTape.FromTzx(image);
        }
        catch (InvalidDataException)
        {
            return null;
        }

        foreach (ReadOnlyMemory<byte> block in tape.Blocks)
        {
            ReadOnlySpan<byte> data = BlockData(block.Span);

            // A ZX80's memory may also pass for a name of one character and a ZX81's, whose end is before the block's, so
            // the one that ends where the block does goes first.
            if (ProgramLength(data, Zx80Start, Zx80End) == data.Length) { return "zx80"; }
            if (IsProgram(data, "p81")) { return "zx81"; }
        }

        return null;
    }

    /// <summary>
    ///  Makes a <c>.p</c>, <c>.p81</c> or <c>.o</c> file of a tape's program.
    /// </summary>
    /// <param name="tape">The tape.</param>
    /// <param name="format">The file's format, as <see cref="FromFile"/> takes it.</param>
    /// <returns>The file, empty when the tape has no program for it, and what of the tape it leaves out.</returns>
    internal static EncodedImage Encode(SpectrumTape tape, string format)
    {
        byte[] file = [];
        int programs = 0;
        int others = 0;
        foreach (ReadOnlyMemory<byte> block in tape.Blocks)
        {
            if (block.Span[0] == TzxFormat.Pause) { continue; }
            ReadOnlySpan<byte> data = BlockData(block.Span);
            int name = format == SpectrumTapeCodec.O ? 0 : NameLength(data);
            (int start, int end) = format == SpectrumTapeCodec.O ? (Zx80Start, Zx80End) : (Zx81Start, Zx81End);
            if (ProgramLength(data[name..], start, end) < 0)
            {
                others++;
            }
            else if (programs++ == 0)
            {
                file = data[(format == SpectrumTapeCodec.P ? name : 0)..].ToArray();
            }
        }

        List<string> losses = [];
        string machine = format == SpectrumTapeCodec.O ? "ZX80" : "ZX81";
        if (programs > 1) { losses.Add("The programs after the first."); }
        if (others > 0)
        {
            losses.Add($"{others} block{(others == 1 ? "" : "s")} that a {machine}'s SAVE doesn't make.");
        }

        return new(file, losses);
    }

    /// <summary>
    ///  Gets a ZX81's codes for a name, the last with its mark: letters as capitals, a space for what it can't have.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <returns>The codes, at least one.</returns>
    public static byte[] NameCodes(string name)
    {
        ArgumentNullException.ThrowIfNull(name);
        const int Longest = 32;
        name = name.Trim().ToUpperInvariant();
        byte[] codes = new byte[Math.Clamp(name.Length, 1, Longest)];
        for (int i = 0; i < codes.Length && i < name.Length; i++)
        {
            int index = Characters.IndexOf(name[i]);
            codes[i] = (byte)(index <= 0 ? 0 : index + FirstCode);
        }

        codes[^1] |= LastCharacter;
        return codes;
    }

    private static int NameLength(ReadOnlySpan<byte> bytes)
    {
        int last = bytes.IndexOfAnyInRange(LastCharacter, byte.MaxValue);
        return last + 1;
    }

    // The bytes of the memory that starts a span, from the address in it, or -1 when it can't be a program.
    private static int ProgramLength(ReadOnlySpan<byte> memory, int start, int end)
    {
        int offset = end - start;
        if (memory.Length < offset + 2) { return -1; }
        int length = BinaryPrimitives.ReadUInt16LittleEndian(memory[offset..]) - start;
        return length > offset && length <= memory.Length ? length : -1;
    }

    private static byte[] Block(ReadOnlySpan<byte> bytes)
    {
        byte[] block = new byte[Data + bytes.Length];
        block[0] = TzxFormat.GeneralizedData;
        BinaryPrimitives.WriteInt32LittleEndian(block.AsSpan(BodyLength), block.Length - PauseAfter);
        BinaryPrimitives.WriteUInt16LittleEndian(block.AsSpan(PauseAfter), SpectrumTape.StandardPause);
        BinaryPrimitives.WriteInt32LittleEndian(block.AsSpan(DataLength), 8 * bytes.Length);
        block[PulsesPerSymbol] = Levels;
        block[SymbolCount] = 2;
        Symbol(block.AsSpan(Symbols), ZeroPulses);
        Symbol(block.AsSpan(Symbols + SymbolSize), OnePulses);
        bytes.CopyTo(block.AsSpan(Data));
        return block;

        // It starts with a high level, whatever was before.
        static void Symbol(Span<byte> symbol, int pulses)
        {
            symbol[0] = 3;
            for (int i = 0; i < pulses; i++)
            {
                Span<byte> pulse = symbol[(1 + (4 * i))..];
                BinaryPrimitives.WriteUInt16LittleEndian(pulse, Units(PulseCycles));
                BinaryPrimitives.WriteUInt16LittleEndian(pulse[2..], Units(i == pulses - 1 ? LastGapCycles : GapCycles));
            }
        }

        static ushort Units(int cycles) =>
            (ushort)Math.Round((double)cycles * SpectrumTapeSignal.UnitsPerSecond / ClockHertz);
    }
}
