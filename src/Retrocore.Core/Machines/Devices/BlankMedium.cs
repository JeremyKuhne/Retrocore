// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices;

/// <summary>
///  A kind of blank medium a drive makes for a new image, such as a 400K floppy disk, a 10 MB hard disk or a tape.
/// </summary>
/// <remarks>
///  <para>
///   A blank with no <see cref="FileSystem"/> is as one came from the box, for the machine's own software to format:
///   Initialize, INIT or FORMAT. An image format that cannot hold a disk with nothing on it, as a sector image cannot,
///   holds its sectors zeroed. One with a file system is already formatted, empty, as that file system's own format
///   leaves a disk. A blank tape (<see cref="Tape"/>) has nothing recorded on it.
///  </para>
/// </remarks>
public sealed record BlankMedium
{
    /// <summary>
    ///  The id of a blank tape.
    /// </summary>
    public const string TapeId = "tape";

    /// <summary>
    ///  Gets a tape drive's blank tape, with nothing recorded on it, for the machine to save onto.
    /// </summary>
    /// <param name="formats">The image file extensions that hold it, without dots, the usual one first.</param>
    /// <returns>The kind.</returns>
    public static BlankMedium Tape(params string[] formats) => new()
    {
        Id = TapeId,
        Label = "Tape",
        Description = "Nothing recorded on it, for the machine to save onto",
        Formats = formats
    };

    /// <summary>
    ///  Gets a tape blank made by starting the machine's RECORD action to a new file.
    /// </summary>
    /// <param name="formats">The image file extensions that hold it, without dots, the usual one first.</param>
    /// <returns>The kind.</returns>
    public static BlankMedium RecordingTape(params string[] formats)
    {
        return Tape(formats) with
        {
            Creation = BlankCreation.Record
        };

    }

    /// <summary>
    ///  Gets the kind's id, which a host names it by, such as <c>400K</c> or <c>10MB</c>.
    /// </summary>
    public required string Id { get; init; }

    /// <summary>
    ///  Gets what a person picks it as, such as <c>10 MB ProFile</c>.
    /// </summary>
    public required string Label { get; init; }

    /// <summary>
    ///  Gets what it is, such as <c>19,456 blocks, as the Lisa 2/10's</c>.
    /// </summary>
    public string Description { get; init; } = "";

    /// <summary>
    ///  Gets the image file extensions that hold it whole, without dots, the usual one first; empty for the drive's
    ///  <see cref="DeviceInfo.SaveFormats"/>.
    /// </summary>
    public IReadOnlyList<string> Formats { get; init; } = [];

    /// <summary>
    ///  Gets how the blank is made ready in its drive.
    /// </summary>
    public BlankCreation Creation { get; init; }

    /// <summary>
    ///  Gets the file system it is formatted with, such as <c>DOS 3.3</c>, or null for one the machine formats.
    /// </summary>
    public string? FileSystem { get; init; }

    /// <summary>
    ///  Gets the sizes a person picks one of, or null for a kind of one size.
    /// </summary>
    public BlankSize? Size { get; init; }
}
