// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;

namespace Retrocore.Machines.Alto;

/// <summary>
///  Reads and writes a Diablo 31 pack's <c>.dsk</c> image (<see cref="DiabloPack"/>), which keeps every word of
///  every sector; the snapshot it encodes already has each sector's words (a sector whose written bits don't decode
///  has its earlier words).
/// </summary>
public sealed class DiabloPackCodec : IImageCodec
{
    /// <summary>
    ///  The format's name.
    /// </summary>
    public const string Name = "DSK";

    /// <inheritdoc/>
    public string Format => Name;

    /// <summary>
    ///  Reads a pack from its image.
    /// </summary>
    /// <param name="image">The image's bytes.</param>
    /// <returns>The pack and the codec that writes it back.</returns>
    /// <exception cref="ArgumentException">The image isn't a Diablo 31 pack's size.</exception>
    public static (DiabloPack Pack, DiabloPackCodec Codec) Load(ReadOnlySpan<byte> image) => (DiabloPack.FromImage(image), new());

    /// <inheritdoc/>
    public EncodedImage Encode(MediumSnapshot snapshot)
    {
        ArgumentNullException.ThrowIfNull(snapshot);
        if (snapshot.Kind != DiabloPack.SnapshotKind)
        {
            throw new ArgumentException($"A {Name} image holds a Diablo pack, not a {snapshot.Kind} snapshot.", nameof(snapshot));
        }

        return new(snapshot.Image.ToArray(), []);
    }
}
