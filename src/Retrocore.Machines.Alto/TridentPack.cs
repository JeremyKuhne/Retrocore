// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;

namespace Retrocore.Machines.Alto;

/// <summary>
///  A Trident disk pack in the Trident file system's format: 815 cylinders of 5 tracks (a T-80's) or 19 (a T-300's), 9
///  sectors a track, each sector a 2-word header, a 10-word label and 1,024 data words.
/// </summary>
/// <remarks>
///  <para>
///   The format is section 3 of Bates's <i>Trident disk for the Alto</i>. The image is ContrAlto's <c>.dsk80</c> or
///   <c>.dsk300</c> form, as its Spruce print server's pack shows it: the sectors in order from the index pulse, cylinder
///   by cylinder and head by head, each 1,037 little-endian words, an unused one and then the header, the label and the
///   data. The first sector after the index is the one that a header calls sector 8, since the controller's sector count
///   names the next sector (<see cref="TridentController"/>).
///  </para>
///  <para>
///   The words are kept as the image has them, and a sector's bits (<see cref="Track"/>) are made as they are needed. A
///   sector whose written bits aren't the standard format's keeps them while the pack is in memory, but an image has no
///   place for them.
///  </para>
/// </remarks>
public sealed class TridentPack : IMedium
{
    /// <summary>
    ///  The kind of a pack's snapshot, its image.
    /// </summary>
    public const string SnapshotKind = "alto-trident";

    /// <summary>
    ///  The words in a sector's header, label and data.
    /// </summary>
    public const int SectorWords = 2 + 10 + 1024;

    /// <summary>
    ///  The words of a sector in an image: an unused one, the header, the label and the data.
    /// </summary>
    public const int ImageSectorWords = 1 + SectorWords;

    private readonly byte[] _image;
    private readonly Dictionary<int, TridentTrack> _kept = [];
    private TridentTrack? _track;
    private int _trackIndex;
    private bool _writeProtected;

    /// <summary>
    ///  Creates a pack whose every word is 0.
    /// </summary>
    /// <param name="model">The drive model it is for.</param>
    public TridentPack(TridentModel model)
    {
        ArgumentNullException.ThrowIfNull(model);
        Model = model;
        _image = new byte[model.ImageBytes];
    }

    private TridentPack(TridentModel model, byte[] image)
    {
        Model = model;
        _image = image;
    }

    /// <summary>
    ///  Gets the words in a sector's blocks: its header, label and data.
    /// </summary>
    internal static ReadOnlySpan<int> Blocks => [2, 10, 1024];

    /// <summary>
    ///  Gets the drive model the pack is for.
    /// </summary>
    public TridentModel Model { get; }

    /// <summary>
    ///  Loads a pack from an image, whose size gives its model.
    /// </summary>
    /// <param name="image">The image's bytes.</param>
    /// <returns>The pack.</returns>
    /// <exception cref="ArgumentException">The image isn't a Trident pack's size.</exception>
    public static TridentPack FromImage(ReadOnlySpan<byte> image)
    {
        TridentModel model = TridentModel.ForImage(image.Length)
            ?? throw new ArgumentException(
                $"A Trident pack image is {TridentModel.T80.ImageBytes} bytes (T-80) or {TridentModel.T300.ImageBytes} "
                    + $"(T-300), not {image.Length}.",
                nameof(image));

        return new(model, image.ToArray());
    }

    /// <summary>
    ///  Loads a pack from a snapshot's image.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <param name="writeProtected">Whether the pack is write-protected.</param>
    /// <returns>The pack.</returns>
    /// <exception cref="ArgumentException">The image isn't a Trident pack's size.</exception>
    public static TridentPack FromSnapshot(ReadOnlySpan<byte> image, bool writeProtected)
    {
        TridentPack pack = FromImage(image);
        pack._writeProtected = writeProtected;
        return pack;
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

    /// <summary>
    ///  Writes the pack as an image.
    /// </summary>
    /// <returns>The image's bytes.</returns>
    /// <remarks>
    ///  <para>
    ///   A sector whose bits aren't the standard format's (another format, or a write stopped partway) has the words it had
    ///   before. The pack itself is left as it is.
    ///  </para>
    /// </remarks>
    public byte[] ToImage()
    {
        byte[] image = _image.AsSpan().ToArray();
        if (_track is { Written: true } track)
        {
            Decode(track, _trackIndex, image);
        }

        return image;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The snapshot is the pack's image (<see cref="ToImage"/>); taking it doesn't change the pack.
    ///  </para>
    /// </remarks>
    public MediumSnapshot Snapshot() => new(SnapshotKind, Version, _writeProtected, ToImage());

    /// <inheritdoc/>
    public void MarkSaved() => IsDirty = false;

    /// <inheritdoc/>
    public void MarkChanged() => IsDirty = true;

    /// <summary>
    ///  Gets the image's index of a sector.
    /// </summary>
    /// <param name="cylinder">The cylinder, 0-814.</param>
    /// <param name="head">The head, 0-4 or 0-18.</param>
    /// <param name="sector">The sector, 0-8, from the index pulse.</param>
    /// <returns>The index.</returns>
    public int Index(int cylinder, int head, int sector)
    {
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual((uint)cylinder, (uint)TridentModel.Cylinders, nameof(cylinder));
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual((uint)head, (uint)Model.Heads, nameof(head));
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual((uint)sector, (uint)TridentModel.Sectors, nameof(sector));
        return ((cylinder * Model.Heads) + head) * TridentModel.Sectors + sector;
    }

    /// <summary>
    ///  Reads a sector's header, label and data words, in that order, as they are now on the disk.
    /// </summary>
    /// <param name="index">The sector's index (<see cref="Index"/>).</param>
    /// <returns>The sector's words.</returns>
    public ushort[] ReadWords(int index)
    {
        ushort[] words = new ushort[SectorWords];
        ReadImage(index, words);
        if (index == _trackIndex && _track is { Written: true } track)
        {
            track.TryDecode(words);
        }

        return words;
    }

    /// <summary>
    ///  Replaces a sector's header, label and data words.
    /// </summary>
    /// <param name="index">The sector's index (<see cref="Index"/>).</param>
    /// <param name="words">The <see cref="SectorWords"/> words.</param>
    public void SetWords(int index, ReadOnlySpan<ushort> words)
    {
        ArgumentOutOfRangeException.ThrowIfNotEqual(words.Length, SectorWords);
        if (index == _trackIndex)
        {
            _track = null;
        }

        _kept.Remove(index);
        WriteImage(_image, index, words);
        IsDirty = true;
        Version++;
    }

    /// <summary>
    ///  Gets a sector's recorded bits.
    /// </summary>
    /// <param name="index">The sector's index (<see cref="Index"/>).</param>
    /// <returns>The bits.</returns>
    internal TridentTrack Track(int index)
    {
        if (_track is { } current && _trackIndex == index)
        {
            return current;
        }

        Settle();
        if (!_kept.TryGetValue(index, out TridentTrack? track))
        {
            ushort[] words = new ushort[SectorWords];
            ReadImage(index, words);
            track = TridentTrack.Format(words);
        }

        _track = track;
        _trackIndex = index;
        return track;
    }

    /// <summary>
    ///  Writes 16 cells of a sector, as the heads do, unless the pack is write-protected; a bit that changes makes the
    ///  pack changed.
    /// </summary>
    /// <param name="index">The sector's index (<see cref="Index"/>).</param>
    /// <param name="cell">The first cell, from the sector's pulse.</param>
    /// <param name="value">The bits, the first in the high-order bit.</param>
    internal void Write(int index, int cell, ushort value)
    {
        if (!_writeProtected && Track(index).Write(cell, value))
        {
            IsDirty = true;
            Version++;
        }
    }

    // Puts the current sector's words in the image if it was written, and keeps its bits if they don't decode.
    private void Settle()
    {
        if (_track is not { Written: true } track)
        {
            return;
        }

        track.Written = false;
        if (Decode(track, _trackIndex, _image))
        {
            _kept.Remove(_trackIndex);
        }
        else
        {
            _kept[_trackIndex] = track;
        }
    }

    private static bool Decode(TridentTrack track, int index, Span<byte> image)
    {
        ushort[] words = new ushort[SectorWords];
        if (!track.TryDecode(words))
        {
            return false;
        }

        WriteImage(image, index, words);
        return true;
    }

    private void ReadImage(int index, Span<ushort> words)
    {
        ReadOnlySpan<byte> bytes = _image.AsSpan(((index * ImageSectorWords) + 1) * 2, SectorWords * 2);
        for (int i = 0; i < words.Length; i++)
        {
            words[i] = BinaryPrimitives.ReadUInt16LittleEndian(bytes[(i * 2)..]);
        }
    }

    private static void WriteImage(Span<byte> image, int index, ReadOnlySpan<ushort> words)
    {
        Span<byte> bytes = image.Slice(((index * ImageSectorWords) + 1) * 2, SectorWords * 2);
        for (int i = 0; i < words.Length; i++)
        {
            BinaryPrimitives.WriteUInt16LittleEndian(bytes[(i * 2)..], words[i]);
        }
    }
}
