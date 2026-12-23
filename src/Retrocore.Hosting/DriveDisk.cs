// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  The disk in a drive of the machine that is on, as an image that can be changed beside it: the changes go in the drive
///  when they are saved.
/// </summary>
/// <param name="key">What names the drive, as an image file's path names it.</param>
/// <param name="name">The drive's name, with its machine's.</param>
/// <param name="extension">The image's extension, without the dot.</param>
/// <param name="stamp">Which disk the image was made from, and how it was.</param>
/// <param name="fixedAs">Why the disk cannot be changed, a sentence, or null when it can.</param>
/// <param name="write">
///  Puts a changed image in the drive, unless the disk is not the one given: gives the disk's stamp then, or null when
///  nothing was done. A stamp of null replaces any disk.
/// </param>
internal sealed class DriveDisk(
    string key,
    string name,
    string extension,
    DiskStamp stamp,
    string? fixedAs,
    Func<byte[], DiskStamp?, DiskStamp?> write)
{
    // What starts a drive's key. No file's full path starts so.
    private const string Start = "drive:";

    /// <summary>
    ///  Gets whether a name is a drive's key rather than a file's path.
    /// </summary>
    /// <param name="path">The name.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsKey(string path) => path.StartsWith(Start, StringComparison.Ordinal);

    /// <summary>
    ///  Makes a drive's key.
    /// </summary>
    /// <param name="machine">The machine's name.</param>
    /// <param name="id">The drive's id.</param>
    /// <returns>The key.</returns>
    internal static string KeyOf(string machine, string id) => $"{Start}{machine}/{id}";

    /// <summary>
    ///  Gets the drive's id from its key.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <returns>The id.</returns>
    internal static string IdOf(string key) => key[(key.LastIndexOf('/') + 1)..];

    /// <summary>
    ///  Gets whether a drive is one of a machine's.
    /// </summary>
    /// <param name="key">The drive's key.</param>
    /// <param name="machine">The machine's name.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsOf(string key, string machine) => key == KeyOf(machine, IdOf(key));

    /// <summary>
    ///  Gets what names the drive, as an image file's path names it.
    /// </summary>
    internal string Key => key;

    /// <summary>
    ///  Gets the drive's name, with its machine's.
    /// </summary>
    internal string Name => name;

    /// <summary>
    ///  Gets the image's extension, without the dot.
    /// </summary>
    internal string Extension => extension;

    /// <summary>
    ///  Gets which disk the image was made from, and how it was.
    /// </summary>
    internal DiskStamp Stamp => stamp;

    /// <summary>
    ///  Gets why the disk cannot be changed, a sentence, or null when it can.
    /// </summary>
    internal string? FixedAs => fixedAs;

    /// <summary>
    ///  Puts a changed image in the drive.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <param name="expected">The disk to replace, or null for any.</param>
    /// <returns>
    ///  The disk that is in the drive now, or null when it has another than the one expected, or the machine wrote to it
    ///  since; nothing is done then.
    /// </returns>
    internal DiskStamp? Write(byte[] image, DiskStamp? expected) => write(image, expected);
}
