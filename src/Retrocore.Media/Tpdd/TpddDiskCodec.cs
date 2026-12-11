// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Tpdd;

/// <summary>
///  Writes a <see cref="TpddDisk"/> as a <c>.pdd1</c> or <c>.pdd2</c> image.
/// </summary>
public sealed class TpddDiskCodec : IImageCodec
{
    private TpddDiskCodec(string format) => Format = format;

    /// <inheritdoc/>
    public string Format { get; }

    /// <summary>
    ///  Gets the codec for an extension.
    /// </summary>
    /// <param name="extension">The extension, with or without its dot.</param>
    /// <returns>The codec, or null for an extension that isn't a TPDD image.</returns>
    public static TpddDiskCodec? For(string extension)
    {
        string format = extension.TrimStart('.').ToUpperInvariant();
        return format is "PDD1" or "PDD2" ? new(format) : null;
    }

    /// <inheritdoc/>
    public EncodedImage Encode(MediumSnapshot snapshot)
    {
        ArgumentNullException.ThrowIfNull(snapshot);
        string kind = Format == "PDD1" ? TpddDisk.Tpdd1SnapshotKind : TpddDisk.Tpdd2SnapshotKind;
        if (snapshot.Kind != kind)
        {
            throw new ArgumentException(
                $"A {Format} image holds a {(kind == TpddDisk.Tpdd1SnapshotKind ? "TPDD" : "TPDD-2")} disk, not a {snapshot.Kind} snapshot.",
                nameof(snapshot));
        }

        return new(snapshot.Image.ToArray(), []);
    }
}
