// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;

namespace Retrocore.Machines.Coleco;

/// <summary>
///  Writes a Digital Data Pack as a <c>.ddp</c> image: its 256 blocks of 1K, in the order MAME keeps them.
/// </summary>
/// <remarks>
///  <para>
///   The image holds the blocks the pack's tracks decode to (<see cref="AdamDataPack.ToImage"/>); a block that
///   doesn't decode keeps what the pack was made with.
///  </para>
/// </remarks>
public sealed class AdamDataPackCodec : IImageCodec
{
    /// <summary>
    ///  The format's name.
    /// </summary>
    public const string Name = "DDP";

    /// <inheritdoc/>
    public string Format => Name;

    /// <inheritdoc/>
    /// <exception cref="ArgumentException">The snapshot isn't a data pack's.</exception>
    public EncodedImage Encode(MediumSnapshot snapshot)
    {
        ArgumentNullException.ThrowIfNull(snapshot);
        if (snapshot.Kind != AdamDataPack.SnapshotKind)
        {
            throw new ArgumentException(
                $"A DDP file holds a data pack, not a {snapshot.Kind} snapshot.",
                nameof(snapshot));
        }

        return new(snapshot.Image.ToArray(), []);
    }
}
