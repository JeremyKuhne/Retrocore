// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media.Sinclair;

/// <summary>
///  A Spectrum's, a Jupiter Ace's, a ZX80's or ZX81's, or an Amstrad CPC's cassette, as the blocks of a TZX image,
///  which a CPC's <c>.cdt</c> is too. A TAP image's blocks are TZX's standard ones, a second apart, and a ZX80's or
///  ZX81's are <see cref="Zx81Tape"/>'s.
/// </summary>
/// <remarks>
///  <para>
///   A TAP image is each block's length in two bytes, low first, and its bytes: the flag, the data and their checksum
///   (<i>TAP format</i>, Sinclair Wiki). It holds no timing.
///  </para>
/// </remarks>
public sealed class SpectrumTape : IMedium
{
    /// <summary>
    ///  The <see cref="MediumSnapshot.Kind"/> of a tape's snapshot, whose image is a TZX file.
    /// </summary>
    public const string SnapshotKind = "spectrum-tzx";

    /// <summary>
    ///  The milliseconds after a block of a TAP image, or one recorded as the ROM does: what it leaves after a header.
    /// </summary>
    public const int StandardPause = 1000;

    // A Jupiter Ace's header and its checksum.
    private const int AceHeader = JupiterAceTape.HeaderSize + 1;

    private readonly List<ReadOnlyMemory<byte>> _blocks;
    private bool _writeProtected;

    /// <summary>
    ///  Creates a blank tape.
    /// </summary>
    public SpectrumTape() : this([]) { }

    private SpectrumTape(IEnumerable<ReadOnlyMemory<byte>> blocks)
    {
        _blocks = [.. blocks];
        Blocks = _blocks.AsReadOnly();
    }

    /// <summary>
    ///  Gets a view of the blocks as a TZX image has them, each from its ID, including later recordings.
    /// </summary>
    public IReadOnlyList<ReadOnlyMemory<byte>> Blocks { get; }

    /// <summary>
    ///  Gets the bytes of the blocks.
    /// </summary>
    public long Size => _blocks.Sum(block => (long)block.Length);

    /// <inheritdoc/>
    public long Version { get; private set; }

    /// <inheritdoc/>
    public bool IsDirty { get; private set; }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Neither format keeps a record tab, so the lock lasts only as long as the session.
    ///  </para>
    /// </remarks>
    public bool IsWriteProtected
    {
        get => _writeProtected;
        set
        {
            if (value == _writeProtected) { return; }
            _writeProtected = value;
            Version++;
        }
    }

    /// <summary>
    ///  Reads a TZX image.
    /// </summary>
    /// <param name="image">The file.</param>
    /// <returns>The tape.</returns>
    /// <exception cref="InvalidDataException">The file isn't one, or is damaged.</exception>
    public static SpectrumTape FromTzx(ReadOnlySpan<byte> image) => new(TzxFormat.Read(image));

    /// <summary>
    ///  Reads a TAP image.
    /// </summary>
    /// <param name="image">The file.</param>
    /// <returns>The tape.</returns>
    /// <exception cref="InvalidDataException">A block goes past the file's end.</exception>
    public static SpectrumTape FromTap(ReadOnlySpan<byte> image)
    {
        List<ReadOnlyMemory<byte>> blocks = [];
        while (!image.IsEmpty)
        {
            int length = image.Length < 2 ? int.MaxValue : BinaryPrimitives.ReadUInt16LittleEndian(image);
            if (length > image.Length - 2)
            {
                throw new InvalidDataException($"The TAP image's block {blocks.Count + 1} goes past the end of the file.");
            }

            if (length > 0) { blocks.Add(StandardBlock(image.Slice(2, length), StandardPause)); }
            image = image[(2 + length)..];
        }

        return new(blocks);
    }

    /// <summary>
    ///  Reads a Jupiter Ace's TAP image, whose blocks don't have their first byte, the kind that the ROM records.
    /// </summary>
    /// <param name="image">The file.</param>
    /// <returns>The tape, with the kinds that the lengths tell: a header's 0, and a file's data's 255.</returns>
    /// <exception cref="InvalidDataException">A block goes past the file's end or is too long.</exception>
    /// <remarks>
    ///  <para>
    ///   A file is a header of 25 bytes and its data, each with a checksum that doesn't count the kind (the Jupiter Ace
    ///   Resource Site's <i>TAP file format</i>, and the ROM at <c>$1820</c>). A block of 26 bytes is taken as the data
    ///   when a header is before it.
    ///  </para>
    /// </remarks>
    public static SpectrumTape FromAceTap(ReadOnlySpan<byte> image)
    {
        List<ReadOnlyMemory<byte>> blocks = [];
        bool isHeader = false;
        foreach (ReadOnlyMemory<byte> block in FromTap(image).Blocks)
        {
            ReadOnlySpan<byte> data = StandardData(block.Span);
            if (data.Length == ushort.MaxValue) { throw new InvalidDataException("A block of the tape is too long."); }
            isHeader = !isHeader && data.Length == AceHeader;
            blocks.Add(StandardBlock([isHeader ? byte.MinValue : byte.MaxValue, .. data], StandardPause));
        }

        return new(blocks);
    }

    /// <summary>
    ///  Creates a tape of one block.
    /// </summary>
    /// <param name="block">The block, from its ID.</param>
    /// <returns>The tape.</returns>
    internal static SpectrumTape FromBlock(byte[] block) => new([block]);

    /// <summary>
    ///  Gets the tape's TZX image.
    /// </summary>
    /// <returns>The image.</returns>
    public byte[] ToTzx() => TzxFormat.Write(_blocks);

    /// <summary>
    ///  Gets the data of a block recorded as the ROM records it.
    /// </summary>
    /// <param name="block">The block, from its ID.</param>
    /// <returns>The flag, the data and the checksum, or an empty span for any other block.</returns>
    public static ReadOnlySpan<byte> StandardData(ReadOnlySpan<byte> block) =>
        block.Length > 5 && block[0] == TzxFormat.StandardData ? block[5..] : default;

    /// <summary>
    ///  Records a block, as the ROM does, after what is on the tape.
    /// </summary>
    /// <param name="data">The flag, the data and the checksum.</param>
    /// <exception cref="ArgumentOutOfRangeException">There are more than 65535 bytes.</exception>
    /// <exception cref="InvalidOperationException">The tape is write protected.</exception>
    public void Append(ReadOnlySpan<byte> data) => AppendBlock(StandardBlock(data, StandardPause));

    /// <summary>
    ///  Records a silence after what is on the tape.
    /// </summary>
    /// <param name="milliseconds">How long, 1 to 65535.</param>
    /// <exception cref="InvalidOperationException">The tape is write protected.</exception>
    public void AppendPause(int milliseconds)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(milliseconds, 1);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(milliseconds, ushort.MaxValue);
        byte[] block = new byte[3];
        block[0] = TzxFormat.Pause;
        BinaryPrimitives.WriteUInt16LittleEndian(block.AsSpan(1), (ushort)milliseconds);
        AppendBlock(block);
    }

    /// <summary>
    ///  Records data with its own timing after what is on the tape, with no silence after it.
    /// </summary>
    /// <param name="data">The data.</param>
    /// <param name="lastBits">The bits of the last byte that are recorded, 1 to 8, from bit 7 down.</param>
    /// <param name="timing">The timing.</param>
    /// <exception cref="ArgumentOutOfRangeException">
    ///  There are more than 16777215 bytes, or <paramref name="lastBits"/> is out of range.
    /// </exception>
    /// <exception cref="InvalidOperationException">The tape is write protected.</exception>
    public void Append(ReadOnlySpan<byte> data, int lastBits, SpectrumTapeTiming timing)
    {
        ArgumentOutOfRangeException.ThrowIfGreaterThan(data.Length, 0xFF_FFFF, nameof(data));
        ArgumentOutOfRangeException.ThrowIfLessThan(lastBits, 1);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(lastBits, 8);
        byte[] block = new byte[0x13 + data.Length];
        block[0] = TzxFormat.TurboData;
        ReadOnlySpan<ushort> values =
        [
            timing.Pilot, timing.FirstSync, timing.SecondSync, timing.Zero, timing.One, timing.PilotPulses
        ];

        for (int i = 0; i < values.Length; i++)
        {
            BinaryPrimitives.WriteUInt16LittleEndian(block.AsSpan(1 + (i * 2)), values[i]);
        }

        block[0x0D] = (byte)lastBits;
        BinaryPrimitives.WriteUInt16LittleEndian(block.AsSpan(0x10), (ushort)data.Length);
        block[0x12] = (byte)(data.Length >> 16);
        data.CopyTo(block.AsSpan(0x13));
        AppendBlock(block);
    }

    /// <summary>
    ///  Records a block of a TZX image after what is on the tape.
    /// </summary>
    /// <param name="block">The block, from its ID.</param>
    /// <exception cref="InvalidOperationException">The tape is write protected.</exception>
    internal void AppendBlock(byte[] block)
    {
        if (_writeProtected) { throw new InvalidOperationException("The tape is write protected."); }
        _blocks.Add(block);
        Version++;
        IsDirty = true;
    }

    /// <inheritdoc/>
    public MediumSnapshot Snapshot() => new(SnapshotKind, Version, _writeProtected, ToTzx());

    /// <inheritdoc/>
    public void MarkSaved() => IsDirty = false;

    /// <inheritdoc/>
    public void MarkChanged() => IsDirty = true;

    private static byte[] StandardBlock(ReadOnlySpan<byte> data, int pause)
    {
        ArgumentOutOfRangeException.ThrowIfGreaterThan(data.Length, ushort.MaxValue, nameof(data));
        byte[] block = new byte[5 + data.Length];
        block[0] = TzxFormat.StandardData;
        BinaryPrimitives.WriteUInt16LittleEndian(block.AsSpan(1), (ushort)pause);
        BinaryPrimitives.WriteUInt16LittleEndian(block.AsSpan(3), (ushort)data.Length);
        data.CopyTo(block.AsSpan(5));
        return block;
    }
}
