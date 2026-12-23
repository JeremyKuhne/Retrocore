// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  A volume whose files can be changed.
/// </summary>
/// <remarks>
///  <para>
///   No change alters the volume, or the image it was read from: each gives a whole new image, in the format the volume
///   came from, for <see cref="MediaRecognizer"/> to read again. A change that cannot be made whole is not made at all,
///   and nothing outside the volume's own sectors changes.
///  </para>
///  <para>
///   A volume with a <see cref="IMediaVolume.Problems">problem</see> is not changed, since what its files use is not
///   known, nor is one whose image says that its disk is locked. A damaged file stops the others from changing only
///   where every file is needed to tell what is free, as on ProDOS.
///  </para>
/// </remarks>
public interface IEditableVolume : IMediaVolume
{
    /// <summary>
    ///  Gets whether a file here has an Apple II type and address, which an exact copy's name gives, as in
    ///  <c>MAZE#062000</c>.
    /// </summary>
    bool HasAppleTypes { get; }

    /// <summary>
    ///  Gets whether a new file's name keeps its small letters, where the system's usual names are not capitals.
    /// </summary>
    bool KeepsCase { get; }

    /// <summary>
    ///  Gets the nearest name to a file's that the file system takes: the same one when it does, or else one with its
    ///  extension, in capitals unless <see cref="KeepsCase"/>, what cannot be in it replaced or left out, and
    ///  cut to the length there is.
    /// </summary>
    /// <param name="name">The name, without a directory.</param>
    /// <param name="number">A number to tell it from another file by, put before the extension, or 1 for none.</param>
    /// <returns>The name.</returns>
    string FitName(string name, int number = 1);

    /// <summary>
    ///  Adds a file, or replaces one.
    /// </summary>
    /// <param name="path">The file's path. A file with the same name in another case is the one replaced.</param>
    /// <param name="contents">Its contents, as <see cref="IMediaVolume.Read"/> gives them.</param>
    /// <param name="options">
    ///  Its type, address and lock. A replaced file keeps the type and address this leaves out.
    /// </param>
    /// <param name="overwrite">Whether an unlocked file may be replaced.</param>
    /// <returns>The new image.</returns>
    /// <exception cref="ArgumentException">The file system takes no such name, type, address or length.</exception>
    /// <exception cref="InvalidDataException">The volume is damaged.</exception>
    /// <exception cref="NotSupportedException">A file is stored in a way Retrocore does not read.</exception>
    /// <exception cref="IOException">The volume has the file, or no room for it, or its image is locked.</exception>
    byte[] Write(string path, ReadOnlySpan<byte> contents, MediaFileOptions? options = null, bool overwrite = false);

    /// <summary>
    ///  Deletes a file.
    /// </summary>
    /// <param name="path">The file's path, as <see cref="IMediaVolume.Read"/> takes it.</param>
    /// <returns>The new image.</returns>
    /// <exception cref="FileNotFoundException">The volume has no such file.</exception>
    /// <exception cref="InvalidDataException">The volume is damaged.</exception>
    /// <exception cref="NotSupportedException">A file is stored in a way Retrocore does not read.</exception>
    /// <exception cref="IOException">The file or the image is locked.</exception>
    byte[] Delete(string path);

    /// <summary>
    ///  Renames a file.
    /// </summary>
    /// <param name="path">The file's path, as <see cref="IMediaVolume.Read"/> takes it.</param>
    /// <param name="name">Its new name.</param>
    /// <returns>The new image.</returns>
    /// <exception cref="ArgumentException">The file system takes no such name.</exception>
    /// <exception cref="FileNotFoundException">The volume has no such file.</exception>
    /// <exception cref="InvalidDataException">The volume is damaged.</exception>
    /// <exception cref="IOException">The file or the image is locked, or another file has the name.</exception>
    byte[] Rename(string path, string name);

    /// <summary>
    ///  Locks or unlocks a file.
    /// </summary>
    /// <param name="path">The file's path, as <see cref="IMediaVolume.Read"/> takes it.</param>
    /// <param name="locked">Whether to lock it.</param>
    /// <returns>The new image.</returns>
    /// <exception cref="FileNotFoundException">The volume has no such file.</exception>
    /// <exception cref="InvalidDataException">The volume is damaged.</exception>
    /// <exception cref="IOException">The image is locked.</exception>
    /// <exception cref="NotSupportedException">The file system has no locked files.</exception>
    byte[] SetLocked(string path, bool locked);
}
