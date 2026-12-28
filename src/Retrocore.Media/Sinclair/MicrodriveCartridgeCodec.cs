// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Sinclair;

/// <summary>
///  The codec of a Microdrive cartridge's <c>.mdr</c> image.
/// </summary>
public sealed class MicrodriveCartridgeCodec : IImageCodec
{
    /// <summary>
    ///  The format's name.
    /// </summary>
    public const string Name = "MDR";

    /// <inheritdoc/>
    public string Format => Name;

    /// <inheritdoc/>
    public bool KeepsLock => true;

    /// <inheritdoc/>
    /// <exception cref="ArgumentException">The snapshot isn't a Microdrive cartridge's.</exception>
    public EncodedImage Encode(MediumSnapshot snapshot)
    {
        ArgumentNullException.ThrowIfNull(snapshot);
        return snapshot.Kind == MicrodriveCartridge.SnapshotKind
            ? new(snapshot.Image.ToArray(), [])
            : throw new ArgumentException(
                $"An MDR file holds a Microdrive cartridge, not a {snapshot.Kind} snapshot.",
                nameof(snapshot));
    }
}
