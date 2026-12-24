// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media;

/// <summary>
///  Writes a 3.5-inch disk as a WOZ or a MOOF image (<see cref="RecordedDisk35"/>), which holds all of its
///  tracks, and the lock.
/// </summary>
/// <remarks>
///  <para>
///   A disk of sectors is written as the tracks that a formatted disk has with those sectors on it.
///  </para>
/// </remarks>
/// <param name="isMoof">Whether it writes a MOOF, rather than a WOZ.</param>
public sealed class RecordedDisk35Codec(bool isMoof) : IImageCodec
{
    /// <inheritdoc/>
    public string Format => IsMoof ? "MOOF" : "WOZ";

    /// <inheritdoc/>
    public bool KeepsLock => true;

    /// <summary>
    ///  Gets whether it writes a MOOF, rather than a WOZ.
    /// </summary>
    public bool IsMoof { get; } = isMoof;

    /// <summary>
    ///  Gets the codec for an image file's extension and a kind of disk.
    /// </summary>
    /// <param name="extension">The extension, with or without its dot, such as <c>.moof</c>.</param>
    /// <param name="format">The kind of disk.</param>
    /// <returns>
    ///  The codec, or null for another extension or a kind of disk that the image has no name for: a WOZ is of an Apple
    ///  disk of 400K or 800K, and a MOOF of one of those or of a 1440K one.
    /// </returns>
    public static RecordedDisk35Codec? For(string extension, Disk35Format format) =>
        (extension.TrimStart('.').ToUpperInvariant(), format) switch
        {
            ("WOZ", Disk35Format.Gcr400 or Disk35Format.Gcr800) => new(isMoof: false),
            ("MOOF", Disk35Format.Gcr400 or Disk35Format.Gcr800 or Disk35Format.Mfm1440) => new(isMoof: true),
            _ => null
        };

    /// <inheritdoc/>
    public EncodedImage Encode(MediumSnapshot snapshot)
    {
        ArgumentNullException.ThrowIfNull(snapshot);
        return snapshot.Kind switch
        {
            RecordedDisk35.WozSnapshotKind or RecordedDisk35.MoofSnapshotKind => Copy(snapshot),
            DiskCopyImage.SnapshotKind => Record(DiskCopyImage.Load(snapshot.Image.Span), snapshot.WriteProtected),
            TwoImgContainer.SnapshotKind => RecordBlocks(snapshot),
            _ => throw new ArgumentException($"A {Format} image holds a 3.5-inch disk, not a {snapshot.Kind} snapshot.", nameof(snapshot))
        };
    }

    private EncodedImage Copy(MediumSnapshot snapshot)
    {
        bool wasMoof = snapshot.Kind == RecordedDisk35.MoofSnapshotKind;
        if (wasMoof == IsMoof) { return new(snapshot.Image.ToArray(), []); }
        RecordedDisk35 disk = RecordedDisk35.Load(snapshot.Image.Span, writable: true);
        return new(disk.As(IsMoof).ToImage(), [])
        {
            Notes = disk.HasOtherChunks ? [$"What the {(wasMoof ? "MOOF" : "WOZ")} says of its disk, such as its title, is not kept."] : []
        };
    }

    private EncodedImage Record(DiskCopyImage sectors, bool writeProtected)
    {
        sectors.IsWriteProtected = writeProtected;
        return new(RecordedSectors35.Record(sectors, IsMoof).ToImage(), [])
        {
            Notes = sectors.Name.Length != 0 ? [$"{Format} does not keep the name that DiskCopy gave the disk."] : []
        };
    }

    private EncodedImage RecordBlocks(MediumSnapshot snapshot)
    {
        TwoImgContainer container = TwoImgContainer.Read(snapshot.Image.Span, out ReadOnlySpan<byte> blocks, out _);
        Disk35Disk disk = Disk35Disk.Load(blocks, snapshot.WriteProtected);
        return new(RecordedSectors35.Record(disk, IsMoof).ToImage(), [])
        {
            Notes = container.HasExtras ? [$"{Format} does not keep the 2MG's comment and creator data."] : []
        };
    }
}
