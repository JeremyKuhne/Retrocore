// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  A file system in an image, whatever computer it came from: its name, its room and its files.
/// </summary>
/// <remarks>
///  <para>
///   A damaged file does not stop a volume from opening: it is listed with a <see cref="MediaFile.Problem"/>, and the
///   other files read. What is wrong with the volume itself is in <see cref="Problems"/>, but a volume whose directory
///   cannot be followed at all does not open. A sector that the image marks bad, or
///   that does not decode from its tracks, is in the <see cref="MediaReading.Notes"/>, and the files that use it are not
///   marked.
///  </para>
///  <para>
///   Paths are the ones <see cref="List"/> gives. Only a volume with directories splits them at <c>/</c>; in any other, a
///   <c>/</c> is part of the file's name, as in LDOS's <c>BASIC/CMD</c>. When two files share a name, the second's path
///   ends in <c>#2</c>, the third's in <c>#3</c>, and so on.
///  </para>
/// </remarks>
public interface IMediaVolume
{
    /// <summary>
    ///  Gets the file system's name, such as <c>DOS 3.3</c>.
    /// </summary>
    string FileSystem { get; }

    /// <summary>
    ///  Gets the file system's name with the version that the volume says it is of, such as <c>DOS 3.2.1</c>, for a
    ///  person to read.
    /// </summary>
    string FileSystemVersion => FileSystem;

    /// <summary>
    ///  Gets the volume's name, or an empty string when it has none.
    /// </summary>
    string Name { get; }

    /// <summary>
    ///  Gets the volume's room, or null when its allocation table does not read.
    /// </summary>
    VolumeSpace? Space { get; }

    /// <summary>
    ///  Gets what is wrong with the volume, besides its files' own problems.
    /// </summary>
    IReadOnlyList<string> Problems { get; }

    /// <summary>
    ///  Gets whether files can be in directories, also where Retrocore does not make them, as in an archive.
    /// </summary>
    bool HasDirectories => this is IDirectoryVolume;

    /// <summary>
    ///  Lists a directory's files, in the file system's order.
    /// </summary>
    /// <param name="directory">The directory's path, or an empty string for the volume's root.</param>
    /// <returns>The files.</returns>
    /// <exception cref="FileNotFoundException">The volume has no such directory.</exception>
    /// <exception cref="InvalidDataException">The directory is damaged.</exception>
    IReadOnlyList<MediaFile> List(string directory = "");

    /// <summary>
    ///  Reads a file's contents, without what the file system keeps among them, such as a DOS 3.3 binary file's address
    ///  and length.
    /// </summary>
    /// <param name="path">The file's path, in any case when no file has it as it is.</param>
    /// <returns>The contents.</returns>
    /// <exception cref="FileNotFoundException">The volume has no such file.</exception>
    /// <exception cref="InvalidDataException">The file is damaged, or is a directory.</exception>
    /// <exception cref="NotSupportedException">The file is stored in a way Retrocore does not read.</exception>
    byte[] Read(string path);

    /// <summary>
    ///  Reads a file as an exact copy for the local file system, whose name keeps the type and address the file system
    ///  gives it.
    /// </summary>
    /// <param name="path">The file's path, as <see cref="Read"/> takes it.</param>
    /// <returns>The copy.</returns>
    /// <exception cref="FileNotFoundException">The volume has no such file.</exception>
    /// <exception cref="InvalidDataException">The file is damaged, or is a directory.</exception>
    /// <exception cref="NotSupportedException">The file is stored in a way Retrocore does not read.</exception>
    HostFile Export(string path);

    /// <summary>
    ///  Gets a path as the volume lists it, from another way that its system takes it, such as <c>NAME.EXT</c> for LDOS's
    ///  <c>NAME/EXT</c>.
    /// </summary>
    /// <param name="path">The path, which the volume may not have.</param>
    /// <returns>The path as a file there would have it, or as it was given.</returns>
    string Listed(string path) => path;

    /// <summary>
    ///  Gets whether a file is the volume's own directory, or its table of what is free, listed as LDOS's <c>DIR/SYS</c>
    ///  is. Any change to a file changes it.
    /// </summary>
    /// <param name="path">The file's path, as <see cref="List"/> gives it.</param>
    /// <returns>Whether it is.</returns>
    bool IsOwnDirectory(string path) => false;
}
