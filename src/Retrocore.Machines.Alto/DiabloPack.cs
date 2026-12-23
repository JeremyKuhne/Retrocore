// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;

namespace Retrocore.Machines.Alto;

/// <summary>
///  A Diablo disk pack: 203 cylinders (a Model 31's) or 406 (a Model 44's) of 2 tracks of 12 sectors, each sector a
///  2-word header, an 8-word label and 256 data words.
/// </summary>
/// <remarks>
///  <para>
///   The geometry is the <i>Alto Hardware Manual</i>'s (May 1979, section 6.0, figure 7). The image is Bitsavers'
///   <c>.dsk</c> form: the sectors in order of their disk address, cylinder by cylinder, head 0's track before head
///   1's, each sector 267 little-endian words. The first word of each is the sector's index in the image, which the
///   disk doesn't record; then come the header, the label and the data, each in memory order, the word a command
///   block's pointer addresses first. The packs show the order: each header's second word is its own disk address,
///   and a file's sectors' labels start with the next and previous sectors' addresses.
///  </para>
///  <para>
///   On the disk each record is recorded the way the controller writes it (section 6.1): a preamble of zeros ended by a
///   single 1 bit, the record's words from the last to the first (the controller moves words from high to low memory
///   addresses), and a checksum word, the words' XOR with 521B (ROM0's seed). <see cref="Track"/> holds a sector's
///   bits; a sector that has never been written has the bits that the standard microcode would have written, at the
///   places where its writes put them.
///  </para>
///  <para>
///   A write-protected pack keeps its bits: the Diablo drive's write protect option "prevents writing by inhibiting
///   Write Current" (<i>Series 30 Disk Drive Maintenance Manual</i>, 81503-03, option 005).
///  </para>
/// </remarks>
public sealed class DiabloPack : IMedium
{
    /// <summary>
    ///  The kind of a pack's snapshot, its <c>.dsk</c> image.
    /// </summary>
    public const string SnapshotKind = "alto-dsk";

    /// <summary>
    ///  The heads, one for each side.
    /// </summary>
    public const int Heads = 2;

    /// <summary>
    ///  The sectors on a track.
    /// </summary>
    public const int Sectors = 12;

    /// <summary>
    ///  The words in a header.
    /// </summary>
    public const int HeaderWords = 2;

    /// <summary>
    ///  The words in a label.
    /// </summary>
    public const int LabelWords = 8;

    /// <summary>
    ///  The words in a sector's data.
    /// </summary>
    public const int DataWords = 256;

    /// <summary>
    ///  The words of a sector in an image: its index, the header, the label and the data.
    /// </summary>
    public const int ImageSectorWords = 1 + HeaderWords + LabelWords + DataWords;

    /// <summary>
    ///  The value a record's checksum starts from, 521B, as ROM0's word task seeds it (<c>KwdChecksumSeed</c>).
    /// </summary>
    public const ushort ChecksumSeed = 0x151;

    private readonly ushort[][] _sectors;
    private readonly DiabloTrack?[] _tracks;
    private bool _writeProtected;

    /// <summary>
    ///  Creates a pack whose every word is 0.
    /// </summary>
    /// <param name="model">The drive model it is for, or <see langword="null"/> for a Model 31.</param>
    public DiabloPack(DiabloModel? model = null)
    {
        Model = model ?? DiabloModel.Model31;
        _tracks = new DiabloTrack?[Model.SectorCount];
        _sectors = new ushort[Model.SectorCount][];
        for (int i = 0; i < _sectors.Length; i++)
        {
            _sectors[i] = new ushort[ImageSectorWords - 1];
        }
    }

    /// <summary>
    ///  The drive model the pack is for.
    /// </summary>
    public DiabloModel Model { get; }

    /// <summary>
    ///  Loads a pack from a <c>.dsk</c> image, whose size gives its model.
    /// </summary>
    /// <param name="image">The image's bytes.</param>
    /// <returns>The pack.</returns>
    /// <exception cref="ArgumentException">The image isn't a Diablo pack's size.</exception>
    public static DiabloPack FromImage(ReadOnlySpan<byte> image)
    {
        DiabloModel model = DiabloModel.ForImage(image.Length)
            ?? throw new ArgumentException(
                $"A Diablo pack image is {DiabloModel.Model31.ImageBytes} bytes (Model 31) or "
                    + $"{DiabloModel.Model44.ImageBytes} (Model 44), not {image.Length}.",
                nameof(image));

        DiabloPack pack = new(model);
        for (int sector = 0; sector < model.SectorCount; sector++)
        {
            ReadOnlySpan<byte> bytes = image.Slice(sector * ImageSectorWords * 2, ImageSectorWords * 2);
            ushort[] words = pack._sectors[sector];
            for (int i = 0; i < words.Length; i++)
            {
                words[i] = BinaryPrimitives.ReadUInt16LittleEndian(bytes[((i + 1) * 2)..]);
            }
        }

        return pack;
    }

    /// <summary>
    ///  Writes the pack as a <c>.dsk</c> image.
    /// </summary>
    /// <returns>The image's bytes.</returns>
    /// <remarks>
    ///  <para>
    ///   The image holds words, not bits: a sector whose written bits decode has the words they hold, and one whose
    ///   bits don't (a write stopped partway, say) has the words it had before. The pack itself is left as it is.
    ///  </para>
    /// </remarks>
    public byte[] ToImage()
    {
        byte[] image = new byte[Model.ImageBytes];
        Span<ushort> words = stackalloc ushort[ImageSectorWords - 1];
        for (int sector = 0; sector < Model.SectorCount; sector++)
        {
            Span<byte> bytes = image.AsSpan(sector * ImageSectorWords * 2, ImageSectorWords * 2);
            BinaryPrimitives.WriteUInt16LittleEndian(bytes, (ushort)sector);
            _sectors[sector].CopyTo(words);
            if (_tracks[sector] is { Written: true } track)
            {
                track.TryDecode(words);
            }

            for (int i = 0; i < words.Length; i++)
            {
                BinaryPrimitives.WriteUInt16LittleEndian(bytes[((i + 1) * 2)..], words[i]);
            }
        }

        return image;
    }

    /// <inheritdoc/>
    public long Version { get; private set; }

    /// <inheritdoc/>
    public bool IsDirty { get; private set; }

    /// <inheritdoc/>
    public bool IsWriteProtected
    {
        get => _writeProtected;
        set
        {
            if (value == _writeProtected)
            {
                return;
            }

            _writeProtected = value;
            Version++;
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The snapshot is the pack's <c>.dsk</c> image (<see cref="ToImage"/>), so a sector whose written bits don't
    ///   decode has the words it had before; taking it doesn't change the pack.
    ///  </para>
    /// </remarks>
    public MediumSnapshot Snapshot() => new(SnapshotKind, Version, _writeProtected, ToImage());

    /// <inheritdoc/>
    public void MarkSaved() => IsDirty = false;

    /// <inheritdoc/>
    public void MarkChanged() => IsDirty = true;

    /// <summary>
    ///  Loads a pack from a snapshot's image.
    /// </summary>
    /// <param name="image">The <c>.dsk</c> image.</param>
    /// <param name="writeProtected">Whether the pack is write-protected.</param>
    /// <returns>The pack.</returns>
    /// <exception cref="ArgumentException">The image isn't a Diablo pack's size.</exception>
    public static DiabloPack FromSnapshot(ReadOnlySpan<byte> image, bool writeProtected)
    {
        DiabloPack pack = FromImage(image);
        pack._writeProtected = writeProtected;
        return pack;
    }

    /// <summary>
    ///  Writes a bit to a sector's cell, as the heads do, unless the pack is write-protected; a bit that changes makes
    ///  the pack changed.
    /// </summary>
    /// <param name="index">The sector's index (<see cref="Index"/>).</param>
    /// <param name="cell">The cell, from the sector's mark.</param>
    /// <param name="bit">The bit, 0 or 1.</param>
    public void Write(int index, int cell, int bit)
    {
        if (_writeProtected)
        {
            return;
        }

        DiabloTrack track = Track(index);
        bool changes = track[cell] != (bit & 1);
        track[cell] = bit;
        if (changes)
        {
            IsDirty = true;
            Version++;
        }
    }

    /// <summary>
    ///  The image's index of a sector.
    /// </summary>
    /// <param name="cylinder">The cylinder, 0-202 on a Model 31 pack, 0-405 (as this checks) on a Model 44's.</param>
    /// <param name="head">The head, 0-1.</param>
    /// <param name="sector">The sector, 0-11.</param>
    /// <returns>The index, 0-4871, or 0-9743 on a Model 44 pack.</returns>
    public static int Index(int cylinder, int head, int sector)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(cylinder);
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual(cylinder, DiabloModel.Model44.Cylinders);
        ArgumentOutOfRangeException.ThrowIfNegative(head);
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual(head, Heads);
        ArgumentOutOfRangeException.ThrowIfNegative(sector);
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual(sector, Sectors);
        return ((cylinder * Heads) + head) * Sectors + sector;
    }

    /// <summary>
    ///  A sector's header, label and data words, in that order, as they are now on the disk: a sector whose bits
    ///  have been written since it was last read this way is decoded from them first.
    /// </summary>
    /// <param name="index">The sector's index (<see cref="Index"/>).</param>
    /// <returns>The sector's 266 words.</returns>
    public ReadOnlySpan<ushort> Words(int index)
    {
        Settle(index);
        return _sectors[index];
    }

    /// <summary>
    ///  Replaces a sector's header, label and data words.
    /// </summary>
    /// <param name="index">The sector's index (<see cref="Index"/>).</param>
    /// <param name="words">The 266 words.</param>
    public void SetWords(int index, ReadOnlySpan<ushort> words)
    {
        ArgumentOutOfRangeException.ThrowIfNotEqual(words.Length, ImageSectorWords - 1);
        words.CopyTo(_sectors[index]);
        _tracks[index] = null;
        IsDirty = true;
        Version++;
    }

    /// <summary>
    ///  A sector's recorded bits, made from its words the first time they're asked for.
    /// </summary>
    /// <param name="index">The sector's index (<see cref="Index"/>).</param>
    /// <returns>The sector's bits.</returns>
    public DiabloTrack Track(int index) => _tracks[index] ??= DiabloTrack.Format(Model, _sectors[index]);

    /// <summary>
    ///  Decodes a sector's bits into its words, if they have been written and decode whole.
    /// </summary>
    /// <param name="index">The sector's index (<see cref="Index"/>).</param>
    /// <remarks>
    ///  A sector whose bits don't decode (a write stopped partway, say) keeps them, and its words stay as they were.
    /// </remarks>
    public void Settle(int index)
    {
        DiabloTrack? track = _tracks[index];
        if (track is null || !track.Written)
        {
            return;
        }

        track.Written = false;
        if (track.TryDecode(_sectors[index]))
        {
            _tracks[index] = null;
        }
    }
}
