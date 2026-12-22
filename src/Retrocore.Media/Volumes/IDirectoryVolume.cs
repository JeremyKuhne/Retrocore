// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  A volume whose files can be changed, with directories that can be made and deleted.
/// </summary>
public interface IDirectoryVolume : IEditableVolume
{
    /// <summary>
    ///  Makes an empty directory. <see cref="IEditableVolume.Delete"/> deletes one that is empty.
    /// </summary>
    /// <param name="path">The directory's path, whose parent is there.</param>
    /// <returns>The new image.</returns>
    /// <exception cref="ArgumentException">The file system takes no such name.</exception>
    /// <exception cref="FileNotFoundException">The volume has no such parent.</exception>
    /// <exception cref="InvalidDataException">The volume is damaged.</exception>
    /// <exception cref="NotSupportedException">A file is stored in a way Retrocore does not read.</exception>
    /// <exception cref="IOException">The volume has the name, or no room, or its image is locked.</exception>
    byte[] MakeDirectory(string path);
}
