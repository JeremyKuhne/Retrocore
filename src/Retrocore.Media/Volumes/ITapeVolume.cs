// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  The files along a tape, which can be changed and put in another order.
/// </summary>
/// <remarks>
///  <para>
///   A tape has no directory and no free space: a new file goes after the last, and one that is replaced stays where it
///   is. Two files can have one name.
///  </para>
///  <para>
///   Unlike a disk, a tape with a <see cref="IMediaVolume.Problems">problem</see> is changed: each file's part of it is
///   known without the others.
///  </para>
/// </remarks>
public interface ITapeVolume : IEditableVolume
{
    /// <summary>
    ///  Gets each file's part of the tape, in order.
    /// </summary>
    IReadOnlyList<TapePart> Parts { get; }

    /// <summary>
    ///  Moves a file along the tape.
    /// </summary>
    /// <param name="path">The file's path, as <see cref="IMediaVolume.Read"/> takes it.</param>
    /// <param name="place">The place it has afterward among the files, from 0.</param>
    /// <returns>The new image.</returns>
    /// <exception cref="ArgumentOutOfRangeException">The tape has no such place.</exception>
    /// <exception cref="FileNotFoundException">The tape has no such file.</exception>
    byte[] Move(string path, int place);
}
