// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;

namespace Retrocore.Machines.Alto;

/// <summary>
///  Reads and writes a Trident pack's image (<see cref="TridentPack"/>).
/// </summary>
public sealed class TridentPackCodec : IImageCodec
{
    /// <summary>
    ///  The format's name.
    /// </summary>
    public const string Name = "Trident";

    /// <inheritdoc/>
    public string Format => Name;

    /// <summary>
    ///  Reads a pack from its image.
    /// </summary>
    /// <param name="image">The image's bytes.</param>
    /// <returns>The pack and the codec that writes it back.</returns>
    /// <exception cref="ArgumentException">The image isn't a Trident pack's size.</exception>
    public static (TridentPack Pack, TridentPackCodec Codec) Load(ReadOnlySpan<byte> image) =>
        (TridentPack.FromImage(image), new());

    /// <inheritdoc/>
    public EncodedImage Encode(MediumSnapshot snapshot)
    {
        ArgumentNullException.ThrowIfNull(snapshot);
        if (snapshot.Kind != TridentPack.SnapshotKind)
        {
            throw new ArgumentException($"A {Name} image holds a Trident pack, not a {snapshot.Kind} snapshot.", nameof(snapshot));
        }

        return new(snapshot.Image.ToArray(), []);
    }
}
