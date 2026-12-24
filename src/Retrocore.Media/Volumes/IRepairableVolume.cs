// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  A volume whose damage can be repaired (<see cref="VolumeCheck"/>).
/// </summary>
public interface IRepairableVolume : IEditableVolume, ISectorVolume
{
    /// <summary>
    ///  Gets whether the volume's own table of what is free can be told that sectors are free, or that they are in use.
    /// </summary>
    /// <param name="free">Whether they are free.</param>
    /// <returns>Whether it can: some systems have no such table, or keep the files' own places in it.</returns>
    bool CanMark(bool free);

    /// <summary>
    ///  Says in the volume's own table that sectors are free, or in use, and changes nothing else but its count of them.
    /// </summary>
    /// <param name="sectors">Their places in the <see cref="ISectorVolume.Map"/>.</param>
    /// <param name="free">Whether they are free.</param>
    /// <returns>The new image.</returns>
    /// <exception cref="InvalidDataException">The volume is damaged.</exception>
    /// <exception cref="IOException">The image is locked.</exception>
    /// <exception cref="NotSupportedException"><see cref="CanMark"/> says that it cannot.</exception>
    byte[] Mark(IReadOnlyList<int> sectors, bool free);

    /// <summary>
    ///  Gets whether the <see cref="ISectorVolume.Map"/> has all that every file has. It does not when a file has fewer
    ///  sectors than the directory counts for it, or the directory has something that cannot be followed or shows that
    ///  part of it is gone.
    /// </summary>
    /// <param name="exactly">
    ///  Whether a file must have no more sectors than are counted for it either, on a system whose directory counts them.
    ///  One that has more can have had its list of them written over by another's.
    /// </param>
    /// <returns>Whether it has.</returns>
    bool KnowsEveryFile(bool exactly);

    /// <summary>
    ///  Gets whether <see cref="Separate"/> can copy what a file shares.
    /// </summary>
    /// <param name="path">The file's path.</param>
    /// <returns>Whether it can.</returns>
    bool CanSeparate(string path);

    /// <summary>
    ///  Gives a file its own copy of what it shares with others, whose sectors stay as they are.
    /// </summary>
    /// <param name="path">The file's path, as <see cref="IMediaVolume.Read"/> takes it.</param>
    /// <returns>The new image, on which the file reads as it did.</returns>
    /// <exception cref="FileNotFoundException">The volume has no such file.</exception>
    /// <exception cref="InvalidDataException">The volume or the file is damaged.</exception>
    /// <exception cref="IOException">
    ///  The image is locked, or on some systems the file is, or there is no room for the copy.
    /// </exception>
    /// <exception cref="NotSupportedException">The file is stored in a way Retrocore does not read.</exception>
    byte[] Separate(string path);
}
