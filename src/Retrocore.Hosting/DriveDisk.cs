// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  The disk or tape in a drive of the machine that is on, as an image that can be changed beside it: the changes go in
///  the drive when they are saved.
/// </summary>
/// <param name="machine">The machine's name.</param>
/// <param name="id">The drive's id.</param>
/// <param name="label">The disk's label, its image's path when it has one.</param>
/// <param name="name">The drive's name, with its machine's.</param>
/// <param name="extension">The image's extension, without the dot.</param>
/// <param name="stamp">Which disk the image was made from, and how it was.</param>
/// <param name="fixedAs">Gives why the disk cannot be changed now, a sentence, or null when it can.</param>
/// <param name="write">Puts a changed image in the drive in place of the disk given (<see cref="Write"/>).</param>
internal sealed class DriveDisk(
    string machine,
    string id,
    string label,
    string name,
    string extension,
    DiskStamp stamp,
    Func<string?> fixedAs,
    Func<byte[], DiskStamp, DriveWrite> write)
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
    ///  Gets what names the disk, as an image file's path names it: its drive and its label, so changes made to one are
    ///  not taken for changes to the next disk in the drive.
    /// </summary>
    internal string Key { get; } = $"{Start}{machine}/{id}/{label}";

    /// <summary>
    ///  Gets whether it is a tape, which starts from its beginning again once it is changed.
    /// </summary>
    internal bool IsTape { get; init; }

    /// <summary>
    ///  Gets what a sentence calls it.
    /// </summary>
    internal string Medium => IsTape ? "tape" : "disk";

    /// <summary>
    ///  Gets the machine's name.
    /// </summary>
    internal string Machine => machine;

    /// <summary>
    ///  Gets the drive's id.
    /// </summary>
    internal string Id => id;

    /// <summary>
    ///  Gets the disk's label, its image's path when it has one.
    /// </summary>
    internal string Label => label;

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
    ///  Finds why the disk cannot be changed.
    /// </summary>
    /// <returns>The reason, a sentence, or null when it can.</returns>
    /// <exception cref="IOException">Its machine is not the one that is on.</exception>
    internal string? WhyFixed() => fixedAs();

    /// <summary>
    ///  Puts a changed image in the drive.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <param name="expected">The disk to replace, as it was then.</param>
    /// <returns>What came of it.</returns>
    /// <exception cref="IOException">
    ///  The drive has no disk of this label that can be changed, or its machine is not the one that is on.
    /// </exception>
    internal DriveWrite Write(byte[] image, DiskStamp expected) => write(image, expected);
}
