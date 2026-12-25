// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Atari;

/// <summary>
///  Writes an <see cref="AtariDisk"/> as an ATR or XFD image. Neither holds the tracks of a disk read from an ATX
///  image or flux captures, so the losses say what of them goes.
/// </summary>
public sealed class AtariDiskCodec : IImageCodec
{
    private AtariDiskCodec(string format) => Format = format;

    /// <inheritdoc/>
    public string Format { get; }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   An ATR keeps the lock in its header's flags; an XFD has no header.
    ///  </para>
    /// </remarks>
    public bool KeepsLock => Format == "ATR";

    /// <summary>
    ///  Gets the codec for an extension.
    /// </summary>
    /// <param name="extension">The extension, with or without its dot.</param>
    /// <returns>The codec, or null for an extension that isn't an Atari disk image.</returns>
    public static AtariDiskCodec? For(string extension)
    {
        string format = extension.TrimStart('.').ToUpperInvariant();
        return format is "ATR" or "XFD" ? new(format) : null;
    }

    /// <inheritdoc/>
    public EncodedImage Encode(MediumSnapshot snapshot)
    {
        ArgumentNullException.ThrowIfNull(snapshot);
        if (snapshot.Kind != AtariDisk.SnapshotKind)
        {
            throw new ArgumentException($"An Atari disk image holds an Atari disk, not a {snapshot.Kind} snapshot.", nameof(snapshot));
        }

        bool atr = Format == "ATR";
        if (atr && AtariDisk.IsAtr(snapshot.Image.Span)) { return new(snapshot.Image.ToArray(), []); }
        AtariDisk disk = AtariDisk.Load(snapshot.Image.Span, snapshot.WriteProtected);
        if (atr) { return new(disk.ToAtr(), disk.TrackLosses()); }
        if (disk.SectorSize != 128)
        {
            throw new ArgumentException(
                "An XFD image holds only single- and enhanced-density disks; save it as an ATR.", nameof(snapshot));
        }

        return new(disk.ToXfd(), disk.TrackLosses());
    }
}
