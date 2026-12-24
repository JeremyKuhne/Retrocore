// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  A volume whose deleted files can be found and recovered, as deleting one leaves its contents and
///  something that says where they were.
/// </summary>
/// <remarks>
///  <para>
///   Not every system's does: Disk BASIC's clears the list of the file's granules, and Pascal's and others' close up the
///   directory over its entry.
///  </para>
/// </remarks>
public interface IRecoverableVolume : IRepairableVolume
{
    /// <summary>
    ///  Finds the deleted files that no file has written over.
    /// </summary>
    /// <returns>The files, in the directory's order, or none when the volume is damaged.</returns>
    IReadOnlyList<DeletedFile> Deleted();

    /// <summary>
    ///  Recovers a deleted file.
    /// </summary>
    /// <param name="file">The file, as <see cref="Deleted"/> gives it.</param>
    /// <param name="name">A name for it, without a directory, or null for <see cref="DeletedFile.Name"/>.</param>
    /// <returns>The new image.</returns>
    /// <exception cref="ArgumentException">The file system takes no such name.</exception>
    /// <exception cref="InvalidDataException">The volume is damaged.</exception>
    /// <exception cref="IOException">
    ///  The file can no longer be recovered, or another has the name, or the image is locked.
    /// </exception>
    byte[] Recover(DeletedFile file, string? name = null);
}
