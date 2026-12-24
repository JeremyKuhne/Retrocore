// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media.Commodore;

namespace Retrocore.Media.Volumes;

/// <summary>
///  The files of a Commodore's tape, which the kernal recorded, as a TAP image or a recording of sound has its pulses.
/// </summary>
/// <remarks>
///  <para>
///   A file has the contents that a Commodore disk gives it: a program its address before its bytes, and a data file its
///   bytes without the zero that ends them. It keeps its own part of the tape, from its header's leader on, so that a
///   change leaves the others as they were recorded, with what a fast loader reads after it.
///  </para>
/// </remarks>
internal abstract class CommodoreTapeFiles : TapeFiles
{
    // A header's block of a data file has its type first.
    private const int DataBytes = CommodoreTapeBuilder.HeaderLength - 1;

    private readonly IReadOnlyList<CommodoreTapeEntry> _entries;

    /// <summary>
    ///  Creates the volume.
    /// </summary>
    /// <param name="tape">The bytes that the pulses are in.</param>
    /// <param name="found">What <see cref="Find(byte[])"/> gives for them.</param>
    protected CommodoreTapeFiles(byte[] tape, CommodoreTapeContents found)
        : base(CommodoreTapeNames.FileSystem, tape, found.Recordings, found.End)
    {
        _entries = found.Entries;
        Pulses = found.Pulses;
        IReadOnlyList<MediaFile> files = List();
        for (int index = 0; index < files.Count; index++)
        {
            if (!found.Recordings[index].HasOthers) { continue; }
            Report($"Beside '{files[index].Path}' is a recording that the kernal does not read, such as a fast loader's, which is moved, replaced and deleted with it.");
        }

        if (found.HasOthers)
        {
            Report("The tape has a recording, but no file that the kernal reads.");
        }
    }

    /// <summary>
    ///  Gets the tape's pulses, in microseconds.
    /// </summary>
    internal int[] Pulses { get; }

    /// <summary>
    ///  Gets the files as the kernal has them, in the order that they are listed.
    /// </summary>
    internal IReadOnlyList<CommodoreTapeEntry> Entries => _entries;

    /// <summary>
    ///  Finds the files in a tape's pulses.
    /// </summary>
    /// <param name="pulses">The pulses, in microseconds.</param>
    /// <param name="places">Where the bytes of each are, and the end of the last one's.</param>
    /// <param name="length">How many bytes there are.</param>
    /// <returns>The files.</returns>
    protected static CommodoreTapeContents Find(int[] pulses, IReadOnlyList<int> places, int length)
    {
        (List<CommodoreTapeEntry> entries, int? mark, List<CommodoreTapeBlock> marks) = CommodoreTapeReader.Files(pulses);
        int last = mark ?? pulses.Length;
        List<TapeRecording> recordings = [];
        for (int index = 0; index < entries.Count; index++)
        {
            CommodoreTapeEntry entry = entries[index];
            int next = index + 1 == entries.Count ? last : entries[index + 1].Start;
            string name = CommodoreTapeNames.Text(entry.Header.AsSpan(CommodoreTapeReader.NameAt, CommodoreTapeNames.Length));
            MediaFile file = CommodoreTapeNames.File(name, entry.IsData, entry.Contents, entry.Problem);
            recordings.Add(new(
                index == 0 ? 0 : places[entry.Start],
                next == pulses.Length ? length : places[next],
                NameAt: places[entry.Start],
                file,
                entry.Contents,
                CommodoreTapeNames.HostName(file))
            {
                HeaderEnd = places[entry.HeaderEnd],
                HasOthers = CommodoreTapeReader.HasOthers(pulses, entry.End, next, marks)
                    || (index == 0 && CommodoreTapeReader.HasOthers(pulses, 0, entry.Start, marks))
            });
        }

        bool hasOthers = entries.Count == 0 && CommodoreTapeReader.HasOthers(pulses, 0, pulses.Length, marks);
        return new(pulses, entries, recordings, mark is { } end ? places[end] : length, hasOthers);
    }

    /// <summary>
    ///  Finds the files on a tape.
    /// </summary>
    /// <param name="tape">The bytes that the pulses are in.</param>
    /// <returns>The files.</returns>
    protected abstract CommodoreTapeContents Find(byte[] tape);

    /// <summary>
    ///  Gives the bytes of new pulses.
    /// </summary>
    /// <param name="pulses">The pulses, in microseconds.</param>
    /// <returns>The bytes.</returns>
    protected abstract byte[] Encode(List<int> pulses);

    /// <summary>
    ///  Gets whether the tape's machine reads the header of a program that always loads at its own address.
    /// </summary>
    protected abstract bool HasFixedPrograms { get; }

    /// <summary>
    ///  Makes the refusal of a change after which a file would not read back.
    /// </summary>
    /// <returns>The exception.</returns>
    protected virtual IOException Unreadable() => new("The machine could not read the changed tape.");

    /// <inheritdoc/>
    public override string FitName(string name, int number = 1) => CommodoreTapeNames.Fit(name, number);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A name on a Commodore can have a period of its own.
    ///  </para>
    /// </remarks>
    protected override string OnTape(string name) => name;

    /// <inheritdoc/>
    protected override IReadOnlyList<TapeRecording> Reads(byte[] tape) => Find(tape).Recordings;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A pause between two parts can be found in either, so the files say that they are the same, not where they are.
    ///  </para>
    /// </remarks>
    protected override bool AreApart(byte[] tape, List<byte[]> parts)
    {
        IReadOnlyList<TapeRecording> found = Reads(tape);
        return found.Count == parts.Count
            && parts.Index().All(part => Reads(part.Item) is [{ } alone] && IsSame(alone, found[part.Index]));
    }

    private static bool IsSame(TapeRecording one, TapeRecording other) =>
        one.File == other.File && one.Contents.AsSpan().SequenceEqual(other.Contents);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A type is <c>PRG</c> or <c>SEQ</c>. A new file without one is a data file when its contents are text, and
    ///   otherwise a program, whose first two bytes are its address.
    ///  </para>
    /// </remarks>
    protected override byte[] Record(string name, ReadOnlySpan<byte> contents, MediaFileOptions options, TapeRecording? there)
    {
        // A megabyte would play for over five hours.
        const int Most = 0x100000;
        bool isData = CommodoreTapeNames.IsData(contents, options, there);
        if (contents.Length > Most)
        {
            throw new ArgumentException("The file is larger than a Commodore tape takes here, 1 MB.", nameof(contents));
        }

        CommodoreTapeEntry? old = there is null ? null : _entries[IndexOf(there)];

        // Nothing is kept of a header that did not read whole.
        if (old is { IsHeaderWhole: false })
        {
            old = null;
            name = FitName(name);
        }

        byte[] label = old is null
            ? CommodoreTapeNames.Bytes(name)
            : old.Header[CommodoreTapeReader.NameAt..(CommodoreTapeReader.NameAt + CommodoreTapeNames.Length)];

        List<int> pulses = [];
        if (isData)
        {
            // The kernal takes a zero for the file's end.
            if (contents.Contains((byte)0))
            {
                throw new ArgumentException("A zero ends a data file on a Commodore tape, and the contents have one.", nameof(contents));
            }

            CommodoreTapeBuilder.Block(pulses, CommodoreTapeBuilder.HeaderLeader, Header(CommodoreTapeReader.DataHeader, 0, 0, label));
            for (int at = 0; at <= contents.Length; at += DataBytes)
            {
                byte[] block = new byte[CommodoreTapeBuilder.HeaderLength];
                block[0] = CommodoreTapeReader.DataBlock;
                contents[at..Math.Min(at + DataBytes, contents.Length)].CopyTo(block.AsSpan(1));
                CommodoreTapeBuilder.Block(pulses, CommodoreTapeBuilder.ProgramLeader, block);
            }
        }
        else
        {
            ushort start = CommodoreTapeNames.Address(contents);
            byte type = IsBasicStart(start) || !HasFixedPrograms
                ? CommodoreTapeReader.ProgramHeader
                : CommodoreTapeReader.FixedHeader;

            // A program that stays where it was keeps its kind.
            if (old is { IsData: false } && BinaryPrimitives.ReadUInt16LittleEndian(old.Header.AsSpan(1)) == start)
            {
                type = old.Header[0];
            }

            byte[] header = Header(type, start, start + contents.Length - 2, label);
            CommodoreTapeBuilder.Block(pulses, CommodoreTapeBuilder.HeaderLeader, header);
            CommodoreTapeBuilder.Block(pulses, CommodoreTapeBuilder.ProgramLeader, contents[2..]);
        }

        byte[] recording = Encode(pulses);
        if (Reads(recording) is not [{ File.Problem: null } read] || !read.Contents.AsSpan().SequenceEqual(contents))
        {
            throw Unreadable();
        }

        // What was before its header stays.
        byte[] before = there is { NameAt: { } leader } ? Image[there.Start..leader].ToArray() : [];
        return [.. before, .. recording];
    }

    // The header of SAVE and OPEN: spaces where nothing else is.
    private static byte[] Header(byte type, int start, int end, byte[] name)
    {
        byte[] header = new byte[CommodoreTapeBuilder.HeaderLength];
        header.AsSpan().Fill((byte)' ');
        header[0] = type;
        BinaryPrimitives.WriteUInt16LittleEndian(header.AsSpan(1), (ushort)start);
        BinaryPrimitives.WriteUInt16LittleEndian(header.AsSpan(3), (ushort)end);
        name.CopyTo(header, CommodoreTapeReader.NameAt);
        return header;
    }

    // Where BASIC has its programs on a PET, a VIC-20 as its memory is, a C64 and a C128.
    private static bool IsBasicStart(int address) => address is 0x0401 or 0x1001 or 0x1201 or 0x0801 or 0x1C01;

    /// <inheritdoc/>
    protected override byte[] Renamed(int at, string name, TapeRecording recording)
    {
        // Its own blocks follow a header with the rest of what the old one had, which can be a program's code.
        int index = IndexOf(recording);
        if (!_entries[index].IsHeaderWhole)
        {
            throw new IOException("The file's header did not read whole. Write the file again to give it a name.");
        }

        byte[] header = [.. _entries[index].Header];
        CommodoreTapeNames.Bytes(name).CopyTo(header, CommodoreTapeReader.NameAt);
        List<int> pulses = [];
        CommodoreTapeBuilder.Block(pulses, CommodoreTapeBuilder.HeaderLeader, header);
        byte[] tape = [.. Image[..at], .. Encode(pulses), .. Image[recording.HeaderEnd..]];
        IReadOnlyList<TapeRecording> found = Reads(tape);
        string shown = CommodoreTapeNames.Text(CommodoreTapeNames.Bytes(name));
        return found.Count == Recordings.Count
            && found.Index().All(each => each.Index == index
                ? each.Item.File.Name == shown && each.Item.Contents.AsSpan().SequenceEqual(recording.Contents)
                : IsSame(each.Item, Recordings[each.Index]))
                    ? tape
                    : throw Unreadable();
    }

    private int IndexOf(TapeRecording recording) => Recordings.TakeWhile(each => !ReferenceEquals(each, recording)).Count();
}
