// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.NorthStar;

/// <summary>
///  Writes a North Star disk as its raw image, <c>NSI</c>: its sectors' data.
/// </summary>
public sealed class NorthStarDiskCodec : IImageCodec
{
    /// <summary>
    ///  The image format's name.
    /// </summary>
    public const string Name = "NSI";

    /// <inheritdoc/>
    public string Format => Name;

    /// <summary>
    ///  Reads a single density image.
    /// </summary>
    /// <param name="image">The image's bytes.</param>
    /// <returns>The disk and the codec that writes it back.</returns>
    /// <exception cref="InvalidDataException">The image is not a single density disk's size.</exception>
    public static (NorthStarDisk Disk, NorthStarDiskCodec Codec) Load(ReadOnlySpan<byte> image) =>
        (NorthStarDisk.Load(image), new());

    /// <summary>
    ///  Reads a single or double density image.
    /// </summary>
    /// <param name="image">The image's bytes.</param>
    /// <returns>The disk and the codec that writes it back.</returns>
    /// <exception cref="InvalidDataException">
    ///  The image is neither single density nor single-sided double density.
    /// </exception>
    public static (NorthStarDisk Disk, NorthStarDiskCodec Codec) LoadAny(ReadOnlySpan<byte> image) =>
        (NorthStarDisk.LoadAny(image), new());

    /// <inheritdoc/>
    public EncodedImage Encode(MediumSnapshot snapshot)
    {
        ArgumentNullException.ThrowIfNull(snapshot);
        if (snapshot.Kind != NorthStarDisk.SnapshotKind)
        {
            throw new ArgumentException($"A {Name} image holds a North Star disk, not a {snapshot.Kind} snapshot.", nameof(snapshot));
        }

        return new(snapshot.Image.ToArray(), []);
    }
}
