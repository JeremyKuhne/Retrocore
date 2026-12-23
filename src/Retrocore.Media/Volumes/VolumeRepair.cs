// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  A repair of a volume, which makes a new image as any other change does.
/// </summary>
/// <param name="Name">What it does, such as <c>Give LETTER Its Own Copy</c>.</param>
/// <param name="Kind">The kind of repair.</param>
/// <param name="Path">The file that <see cref="VolumeRepairKind.Separate"/> is for, or null.</param>
public sealed record VolumeRepair(string Name, VolumeRepairKind Kind, string? Path = null)
{
    /// <summary>
    ///  Makes the repair.
    /// </summary>
    /// <param name="volume">The volume, which may have changed since it was checked.</param>
    /// <returns>The new image.</returns>
    /// <exception cref="InvalidDataException">The volume is damaged too badly.</exception>
    /// <exception cref="IOException">
    ///  The image is locked, or there is no room, or the volume no longer needs the repair.
    /// </exception>
    /// <exception cref="NotSupportedException">The volume has no such repair.</exception>
    public byte[] Apply(IMediaVolume volume)
    {
        ArgumentNullException.ThrowIfNull(volume);
        if (volume is not IRepairableVolume repairable)
        {
            throw new NotSupportedException($"Retrocore repairs no {volume.FileSystem} volume.");
        }

        // What was found then may be mended, or may no longer be safe to repair.
        if (!VolumeCheck.Check(volume).Any(fault => fault.Repair == this))
        {
            throw new IOException($"The volume no longer needs this repair: {Name}.");
        }

        return Kind switch
        {
            VolumeRepairKind.Separate => repairable.Separate(Path ?? ""),
            VolumeRepairKind.MarkUsed => repairable.Mark(VolumeCheck.Unmarked(repairable.Map()), free: false),
            _ => repairable.Mark(VolumeCheck.Lost(repairable.Map()), free: true)
        };
    }
}
