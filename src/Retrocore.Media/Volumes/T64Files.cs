// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media.Commodore;

namespace Retrocore.Media.Volumes;

/// <summary>
///  The programs in a T64 image, which can be changed. It has no pulses, only the programs that were on a tape, and no
///  data files.
/// </summary>
/// <remarks>
///  <para>
///   Each program's part here is its bytes' length, its address, its name and its bytes, and a change writes the image
///   anew from them, without what was between its programs.
///  </para>
/// </remarks>
internal sealed class T64Files : TapeFiles
{
    // The length and address of a program's part, before its name.
    private const int LabelAt = 6;
    private const int BytesAt = LabelAt + CommodoreTapeNames.Length;

    private readonly byte[] _title;
    private readonly int _slots;

    private T64Files(byte[] parts, byte[] title, int slots)
        : base(CommodoreTapeNames.FileSystem, parts, Find(parts))
    {
        _title = title;
        _slots = slots;
    }

    /// <summary>
    ///  Opens an image.
    /// </summary>
    /// <param name="image">The T64 image.</param>
    /// <returns>The volume, which can have no files.</returns>
    /// <exception cref="InvalidDataException">The image is damaged, or has a file that is no program.</exception>
    internal static T64Files Open(byte[] image)
    {
        byte[] parts = [.. T64Format.Programs(image).SelectMany(program => Part(program.Name, program.Start, program.Bytes))];
        (byte[] title, int slots) = T64Format.Header(image);
        return new(parts, title, slots);
    }

    /// <summary>
    ///  Gets the programs.
    /// </summary>
    internal IReadOnlyList<T64Program> Programs => [.. Recordings.Select(recording => Program(Image[recording.Start..recording.End]))];

    private static byte[] Part(ReadOnlySpan<byte> name, ushort start, ReadOnlySpan<byte> bytes)
    {
        byte[] part = new byte[BytesAt + bytes.Length];
        BinaryPrimitives.WriteInt32LittleEndian(part, bytes.Length);
        BinaryPrimitives.WriteUInt16LittleEndian(part.AsSpan(4), start);
        name.CopyTo(part.AsSpan(LabelAt));
        bytes.CopyTo(part.AsSpan(BytesAt));
        return part;
    }

    private static T64Program Program(ReadOnlySpan<byte> part) => new(
        part[LabelAt..BytesAt].ToArray(),
        BinaryPrimitives.ReadUInt16LittleEndian(part[4..]),
        part[BytesAt..].ToArray());

    private static List<TapeRecording> Find(byte[] parts)
    {
        List<TapeRecording> recordings = [];
        for (int at = 0; at < parts.Length;)
        {
            int end = at + BytesAt + BinaryPrimitives.ReadInt32LittleEndian(parts.AsSpan(at));
            byte[] contents = [.. parts.AsSpan(at + 4, 2), .. parts.AsSpan((at + BytesAt)..end)];
            string name = CommodoreTapeNames.Text(parts.AsSpan(at + LabelAt, CommodoreTapeNames.Length));
            MediaFile file = CommodoreTapeNames.File(name, isData: false, contents, problem: null);
            recordings.Add(new(at, end, at + LabelAt, file, contents, CommodoreTapeNames.HostName(file)));
            at = end;
        }

        return recordings;
    }

    /// <inheritdoc/>
    protected override IReadOnlyList<TapeRecording> Reads(byte[] tape) => Find(tape);

    /// <inheritdoc/>
    protected override bool CanBeEmpty => true;

    /// <summary>
    ///  Gets the bytes that play in a second, of which an image without pulses has none.
    /// </summary>
    protected override double BytesPerSecond => throw new NotSupportedException();

    /// <inheritdoc/>
    protected override double SecondsAt(int at) => Recordings
        .TakeWhile(recording => recording.Start < at)
        .Sum(recording => CommodoreTapeBuilder.ProgramDuration(recording.End - recording.Start - BytesAt)) / 1e6;

    /// <inheritdoc/>
    public override string FitName(string name, int number = 1) => CommodoreTapeNames.Fit(name, number);

    /// <inheritdoc/>
    protected override string OnTape(string name) => name;

    /// <inheritdoc/>
    protected override byte[] ToImage(byte[] tape) =>
        T64Format.Write([.. Find(tape).Select(recording => Program(tape.AsSpan(recording.Start..recording.End)))], _title, _slots);

    /// <inheritdoc/>
    protected override byte[] Record(string name, ReadOnlySpan<byte> contents, MediaFileOptions options, TapeRecording? there)
    {
        if (CommodoreTapeNames.IsData(contents, options, there))
        {
            throw new ArgumentException("A T64 image holds programs, and no data files.", nameof(options));
        }

        ushort start = CommodoreTapeNames.Address(contents);
        ReadOnlySpan<byte> label = there is null
            ? CommodoreTapeNames.Bytes(name)
            : Image.Slice(there.Start + LabelAt, CommodoreTapeNames.Length);

        return Part(label, start, contents[2..]);
    }

    /// <inheritdoc/>
    protected override byte[] Renamed(int at, string name, TapeRecording recording)
    {
        byte[] parts = [.. Image];
        CommodoreTapeNames.Bytes(name).CopyTo(parts, at);
        return parts;
    }
}
