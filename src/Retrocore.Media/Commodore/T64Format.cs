// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media.Commodore;

/// <summary>
///  Reads a C64S T64 program archive as a Commodore cassette, synthesizing a standard tape recording of each
///  program in directory order, and writes one of programs.
/// </summary>
/// <remarks>
///  See <see href="https://ist.uwaterloo.ca/~schepers/formats/T64.TXT">Peter Schepers's T64 format notes</see>.
///  T64 does not store pulses. Only normal records (type 1) with PRG file types or the legacy program markers
///  <c>$01</c> and <c>$44</c> can be played; archives containing other active entries are refused.
///  The CONV64 end address <c>$C3C6</c> is repaired only when its declared length is impossible.
/// </remarks>
public static class T64Format
{
    private const int HeaderSize = 64;
    private const int EntrySize = 32;
    private const int TitleOffset = 0x28;
    private const int TitleLength = 24;
    private const int MaximumPulses = 16 * 1024 * 1024;
    private const int Conv64EndAddress = 0xC3C6;

    /// <summary>
    ///  Gets whether the bytes start with a known T64 signature.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <returns>Whether the signature is known.</returns>
    public static bool IsT64(ReadOnlySpan<byte> image)
    {
        if (image.StartsWith("C64S tape image file"u8)) { return true; }
        return image.StartsWith("C64S tape file"u8) || image.StartsWith("C64 tape image file"u8);
    }

    /// <summary>
    ///  Reads a T64 image, preserving its programs' names, load addresses and bytes.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <returns>A tape with the programs in directory order.</returns>
    /// <exception cref="InvalidDataException">
    ///  The image is invalid, holds an unsupported entry, or is too large to expand into cassette pulses.
    /// </exception>
    public static CommodoreTape Read(ReadOnlySpan<byte> image)
    {
        List<T64Program> programs = Programs(image);
        if (programs.Count == 0)
        {
            throw new InvalidDataException("The T64 image has no programs or its used entry count is incorrect.");
        }

        long pulseCount = programs.Sum(program => (long)CommodoreTapeBuilder.ProgramPulseCount(program.Bytes.Length));
        if (pulseCount > MaximumPulses)
        {
            throw new InvalidDataException("The T64 image contains too much program data to expand into a cassette.");
        }

        List<int> pulses = [];
        pulses.EnsureCapacity((int)pulseCount);
        foreach (T64Program program in programs)
        {
            CommodoreTapeBuilder.AppendProgram(pulses, program.Name, program.Start, program.Bytes);
        }

        return new(pulses);
    }

    /// <summary>
    ///  Reads a T64 image's programs, in directory order.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <returns>The programs, or none for an image whose directory is empty.</returns>
    /// <exception cref="InvalidDataException">The image is invalid, or holds an unsupported entry.</exception>
    internal static List<T64Program> Programs(ReadOnlySpan<byte> image)
    {
        if (!IsT64(image) || image.Length < HeaderSize)
        {
            throw new InvalidDataException("The file does not have a complete T64 header.");
        }

        // Some legacy single-program archives left either count unset.
        int slots = Math.Max(1, (int)BinaryPrimitives.ReadUInt16LittleEndian(image[0x22..]));
        int used = Math.Max(1, (int)BinaryPrimitives.ReadUInt16LittleEndian(image[0x24..]));
        int directoryEnd = HeaderSize + (slots * EntrySize);
        if (used > slots || directoryEnd > image.Length)
        {
            throw new InvalidDataException("The T64 image has an invalid or truncated directory.");
        }

        List<(int Index, int Offset, ushort Start, int End)> entries = [];
        for (int index = 0; index < slots; index++)
        {
            ReadOnlySpan<byte> record = Record(image, index);
            if (record[0] == 0) { continue; }
            if (record[0] != 1)
            {
                throw new InvalidDataException($"T64 entry {index + 1} is not a normal tape file.");
            }

            byte fileType = record[1];
            if (fileType is not (0x01 or 0x44) && (CbmDosFileType)(fileType & 0x07) != CbmDosFileType.Program)
            {
                throw new InvalidDataException($"T64 entry {index + 1} has unsupported CBM file type ${fileType:X2}; only programs can be played.");
            }

            ushort start = BinaryPrimitives.ReadUInt16LittleEndian(record[2..]);
            int end = BinaryPrimitives.ReadUInt16LittleEndian(record[4..]);
            uint offset = BinaryPrimitives.ReadUInt32LittleEndian(record[8..]);
            if (offset < directoryEnd || offset >= image.Length)
            {
                throw new InvalidDataException($"T64 entry {index + 1} points outside the program data.");
            }

            entries.Add((index, (int)offset, start, end == 0 ? 0x10000 : end));
        }

        if (entries.Count == 0 && BinaryPrimitives.ReadUInt16LittleEndian(image[0x24..]) == 0) { return []; }
        if (entries.Count != used)
        {
            throw new InvalidDataException("The T64 image has no programs or its used entry count is incorrect.");
        }

        // Check the physical extents without changing the order in which the programs will play.
        entries.Sort(static (left, right) => left.Offset.CompareTo(right.Offset));
        for (int i = 0; i < entries.Count; i++)
        {
            var entry = entries[i];
            int available = (i + 1 < entries.Count ? entries[i + 1].Offset : image.Length) - entry.Offset;
            int length = entry.End - entry.Start;
            if (entry.End == Conv64EndAddress && (length <= 0 || length > available))
            {
                // CONV64 wrote a fixed end address, but a valid extent ending there can be followed by padding.
                length = available;
            }

            if (length <= 0 || length > available || length > 0x10000 - entry.Start)
            {
                throw new InvalidDataException($"T64 entry {entry.Index + 1} has an invalid or truncated program.");
            }

            entry.End = entry.Start + length;
            entries[i] = entry;
        }

        entries.Sort(static (left, right) => left.Index.CompareTo(right.Index));
        List<T64Program> programs = [];
        foreach (var (index, offset, start, end) in entries)
        {
            programs.Add(new(Record(image, index)[16..].ToArray(), start, image.Slice(offset, end - start).ToArray()));
        }

        return programs;
    }

    /// <summary>
    ///  Writes programs as a T64 image, one after another in directory order.
    /// </summary>
    /// <param name="programs">The programs.</param>
    /// <param name="title">The tape's name, 24 bytes of PETSCII, or fewer.</param>
    /// <param name="slots">The least entries its directory has.</param>
    /// <returns>The image.</returns>
    /// <exception cref="ArgumentException">There are more programs than a directory counts.</exception>
    internal static byte[] Write(IReadOnlyList<T64Program> programs, ReadOnlySpan<byte> title, int slots = 1)
    {
        slots = Math.Max(Math.Max(slots, programs.Count), 1);
        if (slots > ushort.MaxValue)
        {
            throw new ArgumentException("A T64 image holds at most 65,535 programs.", nameof(programs));
        }

        int directoryEnd = HeaderSize + (slots * EntrySize);
        byte[] image = new byte[directoryEnd + programs.Sum(program => program.Bytes.Length)];
        "C64S tape image file"u8.CopyTo(image);

        // Version 1.0, as the notes have it.
        BinaryPrimitives.WriteUInt16LittleEndian(image.AsSpan(0x20), 0x0100);
        BinaryPrimitives.WriteUInt16LittleEndian(image.AsSpan(0x22), (ushort)slots);
        BinaryPrimitives.WriteUInt16LittleEndian(image.AsSpan(0x24), (ushort)programs.Count);
        Span<byte> name = image.AsSpan(TitleOffset, TitleLength);
        name.Fill((byte)' ');
        title[..Math.Min(title.Length, TitleLength)].CopyTo(name);
        int offset = directoryEnd;
        for (int index = 0; index < programs.Count; index++)
        {
            T64Program program = programs[index];
            Span<byte> record = image.AsSpan(HeaderSize + (index * EntrySize), EntrySize);

            // A normal tape file, of the type that a 1541 gives a closed program.
            record[0] = 1;
            record[1] = 0x82;
            BinaryPrimitives.WriteUInt16LittleEndian(record[2..], program.Start);
            BinaryPrimitives.WriteUInt16LittleEndian(record[4..], (ushort)(program.Start + program.Bytes.Length));
            BinaryPrimitives.WriteUInt32LittleEndian(record[8..], (uint)offset);
            program.Name.CopyTo(record[16..]);
            program.Bytes.CopyTo(image.AsSpan(offset));
            offset += program.Bytes.Length;
        }

        return image;
    }

    /// <summary>
    ///  Gives an image's name for the tape, and how many entries its directory has.
    /// </summary>
    /// <param name="image">The file's bytes, which <see cref="Programs"/> reads.</param>
    /// <returns>The name's bytes and the entries.</returns>
    internal static (byte[] Title, int Slots) Header(ReadOnlySpan<byte> image) =>
        (image.Slice(TitleOffset, TitleLength).ToArray(), BinaryPrimitives.ReadUInt16LittleEndian(image[0x22..]));

    private static ReadOnlySpan<byte> Record(ReadOnlySpan<byte> image, int index) =>
        image.Slice(HeaderSize + (index * EntrySize), EntrySize);
}
