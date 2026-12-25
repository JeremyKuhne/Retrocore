// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  A volume whose sectors can be shown and changed one by one, whatever file has them.
/// </summary>
/// <remarks>
///  <para>
///   The sectors are the file system's own, in its own order, so the image's format does not matter. They read and
///   change on a damaged volume too, to look at the damage and to mend it.
///  </para>
/// </remarks>
public interface ISectorVolume : IMediaVolume
{
    /// <summary>
    ///  Gets what has each sector, as far as the directory and the files' own lists can be followed.
    /// </summary>
    /// <returns>The map.</returns>
    /// <exception cref="InvalidDataException">The image does not have a table that the map is made from.</exception>
    SectorMap Map();

    /// <summary>
    ///  Reads a sector.
    /// </summary>
    /// <param name="index">Its place in the <see cref="Map"/>.</param>
    /// <returns>
    ///  Its bytes, <see cref="SectorMap.Size"/> of them, unless the disk has sectors of several sizes, as a
    ///  <see cref="RawDisk"/> can.
    /// </returns>
    /// <exception cref="ArgumentOutOfRangeException">The volume has no such sector.</exception>
    /// <exception cref="InvalidDataException">The image does not have the sector.</exception>
    byte[] ReadSector(int index);

    /// <summary>
    ///  Changes a sector, and nothing else.
    /// </summary>
    /// <param name="index">Its place in the <see cref="Map"/>.</param>
    /// <param name="contents">Its new bytes, as many as <see cref="ReadSector"/> gives.</param>
    /// <returns>The new image, which may no longer read as the volume it was.</returns>
    /// <exception cref="ArgumentException">There are more or fewer bytes than the sector's.</exception>
    /// <exception cref="ArgumentOutOfRangeException">The volume has no such sector.</exception>
    /// <exception cref="InvalidDataException">The image does not have the sector, or not all of it reads.</exception>
    /// <exception cref="IOException">The image is locked.</exception>
    byte[] WriteSector(int index, ReadOnlySpan<byte> contents);
}
