// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Commodore;
using Retrocore.Media.Floppy;

namespace Retrocore.Media.Trs80;

/// <summary>
///  Writes a TRS-80, Color Computer, Dragon, Kaypro, Coleco Adam, TI-99/4A, Atari ST, MSX, IBM PC, IMSAI, Commodore 1581, ZX
///  Spectrum +3 or Amstrad CPC floppy disk as an image: JV1, JV3, JVC, VDK, DMK, IMD, HFE, a raw Kaypro image (IMG), a raw Adam image (ADAM, a
///  <c>.dsk</c> file), a TI sector dump (TI99, a <c>.dsk</c> file), an Atari ST's or an MSX's sectors (ST), an IBM PC's
///  (PC, an <c>.img</c> or <c>.ima</c> file), an Atari ST's packed tracks (MSA) or protected disk (STX), a Spectrum
///  +3's or an Amstrad CPC's (EDSK, a <c>.dsk</c> file), a 1581's sectors (D81), or an 8-inch
///  single-density disk's sectors (3740, a <c>.dsk</c> file).
/// </summary>
/// <remarks>
///  <para>
///   A disk's snapshot is a DMK image, which holds all of it and is what a new DMK has too, or a copy-protected disk's an
///   STX one. The other formats read the snapshot back and list what their format cannot hold. A codec
///   for an image that was read keeps what that image says beyond its sectors: a JVC image's header, and so its geometry,
///   and a DMK, IMD or VDK image's layout (<see cref="DmkFormat.Layout"/>, <see cref="ImdFormat.Layout"/>,
///   <see cref="VdkFormat.Header"/>), or an HFE image itself, so the disk saves back to the same tracks, gaps, ID offsets, modes and compression.
///  </para>
/// </remarks>
public sealed class FloppyImageCodec : IImageCodec
{
    private readonly byte[]? _jvcHeader;
    private readonly byte[]? _layout;

    private FloppyImageCodec(string format, byte[]? jvcHeader, byte[]? layout = null)
    {
        Format = format;
        _jvcHeader = jvcHeader;
        _layout = layout;
    }

    /// <inheritdoc/>
    public string Format { get; }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A JV3 keeps it in its last table byte, a DMK in its first byte and an HFE in its header; the other formats keep none.
    ///  </para>
    /// </remarks>
    public bool KeepsLock => Format is "JV3" or "DMK" or HfeFormat.Name;

    /// <summary>
    ///  Gets the header a JVC image was read with, which saving it back keeps; null for another format or a new image.
    /// </summary>
    public byte[]? JvcHeader => _jvcHeader is null ? null : [.. _jvcHeader];

    /// <summary>
    ///  Gets the layout a DMK or IMD image was read with, a VDK image's header, or an HFE image, which saving it back keeps; null for
    ///  another format or a new image.
    /// </summary>
    public byte[]? Layout => _layout is null ? null : [.. _layout];

    /// <summary>
    ///  Gets the codec that writes an image with an extension, for a drive that saves some formats.
    /// </summary>
    /// <param name="extension">The extension, with or without its dot, such as <c>.jv3</c>.</param>
    /// <param name="saveFormats">
    ///  The formats the drive saves; <c>dsk</c> is JVC on a drive that saves <c>jvc</c>, as the Color Computer's do,
    ///  a raw Kaypro image on one that saves <c>img</c> (<c>img</c> itself is an IBM PC's disk on one that saves
    ///  <c>ima</c>), JV1 on one that saves <c>jv1</c>, as the TRS-80s' do, and a
    ///  raw Adam image otherwise.
    /// </param>
    /// <param name="dskFormat">
    ///  The format a <c>dsk</c> file is on the drive, over the one the save formats would pick, such as <c>TI99</c>,
    ///  or null.
    /// </param>
    /// <returns>The codec, or null for an extension that is not a floppy image these write.</returns>
    public static FloppyImageCodec? For(string extension, IEnumerable<string> saveFormats, string? dskFormat = null)
    {
        ArgumentNullException.ThrowIfNull(extension);
        ArgumentNullException.ThrowIfNull(saveFormats);
        string format = extension.TrimStart('.').ToUpperInvariant();
        if (format == "DSK" && dskFormat is not null)
        {
            format = dskFormat;
        }
        else if (format == "DSK")
        {
            bool jvc = saveFormats.Contains("jvc", StringComparer.OrdinalIgnoreCase);
            bool kaypro = saveFormats.Contains("img", StringComparer.OrdinalIgnoreCase);
            bool jv1 = saveFormats.Contains("jv1", StringComparer.OrdinalIgnoreCase);
            format = jvc ? "JVC" : kaypro ? "IMG" : jv1 ? "JV1" : AdamDiskFormat.Name;
        }

        // An IBM PC's drives save .ima files too, which a Kaypro's don't.
        bool isPc = saveFormats.Contains("ima", StringComparer.OrdinalIgnoreCase);
        if (format == "IMA" || (format == "IMG" && isPc)) { format = PcDiskFormat.Name; }

        bool written = format is "JV1" or "JV3" or "JVC" or "DMK" or "IMD" or "IMG" or VdkFormat.Name or HfeFormat.Name;
        written |= format is StDiskFormat.Name or PcDiskFormat.Name or MsaFormat.Name or StxFormat.Name or CpcDskFormat.Name;
        return written || format is D81Format.Name or AdamDiskFormat.Name or Ti99DiskFormat.Name or Ibm3740Format.Name ? new(format, jvcHeader: null) : null;
    }

    /// <summary>
    ///  Gets the codec that writes a disk back to the image it was read from.
    /// </summary>
    /// <param name="format">The format the image was read as, such as <c>JV3</c>.</param>
    /// <param name="image">
    ///  The image's bytes, whose header a JVC or VDK codec keeps and whose layout a DMK, IMD or HFE codec does.
    /// </param>
    /// <returns>The codec, or null for a format with no writer.</returns>
    /// <exception cref="InvalidDataException">A DMK, IMD or VDK image is not in its format.</exception>
    public static FloppyImageCodec? ForImage(string format, ReadOnlySpan<byte> image) => format switch
    {
        "JV1" or "JV3" or "IMG" or AdamDiskFormat.Name or Ti99DiskFormat.Name or StDiskFormat.Name or PcDiskFormat.Name or MsaFormat.Name =>
            new(format, jvcHeader: null),

        Ibm3740Format.Name or StxFormat.Name or CpcDskFormat.Name or D81Format.Name => new(format, jvcHeader: null),

        "JVC" => new(format, JvcFormat.Header(image).ToArray()),
        "DMK" => new(format, jvcHeader: null, DmkFormat.Layout(image)),
        "IMD" => new(format, jvcHeader: null, ImdFormat.Layout(image)),
        VdkFormat.Name => new(format, jvcHeader: null, VdkFormat.Header(image).ToArray()),
        HfeFormat.Name => new(format, jvcHeader: null, image.ToArray()),
        _ => null,
    };

    /// <summary>
    ///  Gets the codec that writes a disk back in a layout kept from an image (<see cref="Layout"/>), as a recovery
    ///  journal keeps it.
    /// </summary>
    /// <param name="format">The format, <c>DMK</c>, <c>IMD</c>, <c>VDK</c> or <c>HFE</c>.</param>
    /// <param name="layout">The layout.</param>
    /// <returns>The codec, or null for another format.</returns>
    /// <exception cref="InvalidDataException">The layout is not in its format.</exception>
    public static FloppyImageCodec? ForLayout(string format, byte[] layout)
    {
        ArgumentNullException.ThrowIfNull(layout);
        return format switch
        {
            "DMK" when DmkFormat.IsDmk(layout) => new(format, jvcHeader: null, [.. layout]),
            "IMD" => new(format, jvcHeader: null, ImdFormat.Layout(layout)),
            HfeFormat.Name when HfeFormat.IsHfe(layout) => new(format, jvcHeader: null, [.. layout]),
            VdkFormat.Name when VdkFormat.IsHeader(layout) => new(format, jvcHeader: null, [.. layout]),
            "DMK" or VdkFormat.Name or HfeFormat.Name => throw new InvalidDataException($"The layout is not {format}."),
            _ => null,
        };
    }

    /// <inheritdoc/>
    public EncodedImage Encode(MediumSnapshot snapshot)
    {
        ArgumentNullException.ThrowIfNull(snapshot);
        FloppyDisk disk = FloppyDisk.FromSnapshot(snapshot) ?? throw new ArgumentException(
            $"A floppy image holds a floppy disk, not a {snapshot.Kind} snapshot.",
            nameof(snapshot));

        if (Format == StxFormat.Name) { return StxFormat.Encode(disk); }
        if (Format == CpcDskFormat.Name) { return CpcDskFormat.Encode(disk); }
        if (snapshot.Kind != StxFormat.SnapshotKind) { return Encode(disk); }

        // The other formats hold the sectors alone of a protected disk.
        (FloppyDisk plain, IReadOnlyList<string> losses) = StxFormat.Plain(disk);
        EncodedImage encoded = Encode(plain);
        return new(encoded.Bytes, [.. losses, .. encoded.Losses]);
    }

    private EncodedImage Encode(FloppyDisk disk)
    {
        return Format switch
        {
            "DMK" when _layout is not null => DmkFormat.Encode(disk, _layout),
            "DMK" => DmkFormat.Encode(disk),
            HfeFormat.Name when _layout is not null => HfeFormat.Encode(disk, _layout),
            HfeFormat.Name => HfeFormat.Encode(disk),
            "IMD" => ImdFormat.Encode(disk, _layout),
            VdkFormat.Name => VdkFormat.Encode(disk, _layout),
            "JV1" => Jv1Format.Encode(disk),
            "JV3" => Jv3Format.Encode(disk),
            "IMG" => KayproFormat.Encode(disk),
            AdamDiskFormat.Name => AdamDiskFormat.Encode(disk),
            Ti99DiskFormat.Name => Ti99DiskFormat.Encode(disk),
            StDiskFormat.Name => StDiskFormat.Encode(disk),
            PcDiskFormat.Name => PcDiskFormat.Encode(disk),
            MsaFormat.Name => MsaFormat.Encode(disk),
            D81Format.Name => D81Format.Encode(disk),
            Ibm3740Format.Name => Ibm3740Format.Encode(disk),
            _ when _jvcHeader is not null => JvcFormat.Encode(disk, _jvcHeader),
            _ => JvcFormat.Encode(disk),
        };
    }
}
