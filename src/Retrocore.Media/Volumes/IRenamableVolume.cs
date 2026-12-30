// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  A volume whose own name, or the number it has for one, can be changed.
/// </summary>
public interface IRenamableVolume : IEditableVolume
{
    /// <summary>
    ///  Gets what a name can be, for a person to read, such as <c>A number from 1 to 254.</c>
    /// </summary>
    string VolumeNames { get; }

    /// <summary>
    ///  Gets whether the volume can have a name.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <returns>Whether it can.</returns>
    bool TakesVolumeName(string name);

    /// <summary>
    ///  Gives the volume another name.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <returns>The new image.</returns>
    /// <exception cref="ArgumentException">It can't have that name.</exception>
    /// <exception cref="InvalidDataException">The image can't be written with only that change.</exception>
    /// <exception cref="IOException">The image is locked.</exception>
    byte[] RenameVolume(string name);
}
