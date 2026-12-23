// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Basic;
using Retrocore.Hosting;
using Retrocore.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Debug;

/// <summary>
///  Reads and writes a machine's BASIC programs as files on disk images, for <b>Import</b> and <b>Export</b>.
/// </summary>
/// <remarks>
///  <para>
///   A program reads from any disk whose files <see cref="FilePreview"/> knows as this BASIC's. AppleSoft and Integer
///   BASIC programs are written to DOS 3.3, DOS 3.2 and ProDOS disks, and Business BASIC's to SOS and ProDOS disks, with
///   the type and address <c>SAVE</c> gives. The volumes are numbered as <see cref="MediaCommand"/> numbers them.
///  </para>
/// </remarks>
internal static class BasicDiskFiles
{
    // SOS's type for a BASIC program, and the auxiliary type that SAVE gives one: a record length of 512 bytes. Most
    // SOS disks without the kernel read as ProDOS ones, so the type is given by its number.
    private const string BusinessType = "$09";
    private const int BusinessRecord = 0x200;

    // Where AppleSoft's programs start, which ProDOS keeps with a program.
    private const int AppleSoftStart = 0x0801;

    /// <summary>
    ///  Tells whether a file is the image of a disk that Retrocore reads.
    /// </summary>
    /// <param name="path">The file's path.</param>
    /// <returns><see langword="true"/> when a volume reads.</returns>
    internal static bool IsDisk(string path) => MediaCommand.Read(path).Any(reading => reading.Volumes.Count != 0);

    /// <summary>
    ///  Lists the volumes of an image with the programs of a BASIC on each.
    /// </summary>
    /// <param name="image">The image's path.</param>
    /// <param name="dialect">The BASIC.</param>
    /// <returns>The volumes, none when the file is no image of a disk Retrocore reads.</returns>
    internal static JsonObject List(string image, BasicDialect dialect)
    {
        JsonArray volumes = [];
        foreach (IMediaVolume volume in MediaCommand.Read(image).SelectMany(reading => reading.Volumes))
        {
            JsonArray files = [];
            foreach (MediaFile file in Programs(volume, dialect, directory: ""))
            {
                files.Add((JsonNode)new JsonObject { ["path"] = file.Path, ["locked"] = file.Locked });
            }

            volumes.Add((JsonNode)new JsonObject
            {
                ["number"] = volumes.Count + 1,
                ["fileSystem"] = volume.FileSystem,
                ["name"] = volume.Name,
                ["writable"] = volume is IEditableVolume && Options(volume, dialect) is not null,
                ["files"] = files
            });
        }

        return new JsonObject { ["volumes"] = volumes };
    }

    /// <summary>
    ///  Reads a program.
    /// </summary>
    /// <param name="image">The image's path.</param>
    /// <param name="number">The volume's number, or null for the first.</param>
    /// <param name="path">The file's path on the volume.</param>
    /// <param name="dialect">The BASIC it is to be in.</param>
    /// <returns>The program.</returns>
    /// <exception cref="FileNotFoundException">The volume has no such file.</exception>
    /// <exception cref="InvalidDataException">The image has no such volume, or the file is damaged.</exception>
    /// <exception cref="InvalidOperationException">The file is not a program of this BASIC.</exception>
    internal static BasicProgram Read(string image, int? number, string path, BasicDialect dialect)
    {
        IMediaVolume volume = MediaCommand.Open(image, number).Volume;
        MediaFile file = MediaCommand.Find(volume, path);
        byte[] contents = file.IsDirectory ? [] : volume.Read(file.Path);
        BasicProgram? program = file.IsDirectory ? null : FilePreview.Program(volume.FileSystem, file, contents);
        if (dialect is AtariBasicDialect && program?.Dialect is AtariBasicDialect && !AtariBasicDialect.HasOwnNames(contents, program))
        {
            throw new InvalidOperationException(
                $"{file.Path} is protected: its variables' names were changed. Load it with the machine's own LOAD.");
        }

        // The machine's own dialect, as one name can be several machines', such as Commodore's, which keep a program at
        // different places. But a program of the Atari's has its variables' names, which its lines have the numbers of, there.
        return program?.Dialect.Name == dialect.Name
            ? new(dialect is AtariBasicDialect ? program.Dialect : dialect, program.Lines)
            : throw new InvalidOperationException(program is null
                ? $"{file.Path} is not a BASIC program."
                : $"{file.Path} is a program in {program.Dialect.DisplayName}, not {dialect.DisplayName}.");
    }

    /// <summary>
    ///  Writes a program, and saves the image, keeping the one it replaces as its backup.
    /// </summary>
    /// <param name="image">The image's path.</param>
    /// <param name="number">The volume's number, or null for the first.</param>
    /// <param name="path">The file's path on the volume.</param>
    /// <param name="program">The program.</param>
    /// <param name="overwrite">Whether an unlocked file may be replaced.</param>
    /// <returns>What the save has to say, or null.</returns>
    /// <exception cref="ArgumentException">The file system takes no such name.</exception>
    /// <exception cref="InvalidDataException">The image has no such volume, or the volume is damaged.</exception>
    /// <exception cref="IOException">
    ///  The volume has the file, or no room for it, or the image is locked or could not be written.
    /// </exception>
    /// <exception cref="NotSupportedException">BASIC does not save to such a disk.</exception>
    internal static string? Write(string image, int? number, string path, BasicProgram program, bool overwrite)
    {
        using StringWriter notes = new();
        MediaCommand.Change(image, number, notes, volume =>
        {
            MediaFileOptions options = Options(volume, program.Dialect)
                ?? throw new NotSupportedException($"{program.Dialect.DisplayName} programs are not written to {volume.FileSystem} disks.");

            return !overwrite && MediaCommand.Seek(volume, path) is { } there
                ? throw new IOException($"The disk already has {there.Path}.")
                : volume.Write(path, program.ToImage(), options, overwrite);
        });

        string note = notes.ToString().Trim();
        return note.Length == 0 ? null : note;
    }

    // What SAVE says of a program's file on a volume, or null where the BASIC has no such disks.
    private static MediaFileOptions? Options(IMediaVolume volume, BasicDialect dialect) =>
        (volume.FileSystem, dialect.Name) switch
        {
            ("DOS 3.2" or "DOS 3.3", "applesoft") => new("A"),
            ("DOS 3.2" or "DOS 3.3", "integer") => new("I"),
            ("ProDOS", "applesoft") => new("BAS", AppleSoftStart),
            ("ProDOS", "integer") => new("INT"),
            ("ProDOS" or "SOS", "business") => new(BusinessType, BusinessRecord),
            _ => null
        };

    private static IEnumerable<MediaFile> Programs(IMediaVolume volume, BasicDialect dialect, string directory)
    {
        IReadOnlyList<MediaFile> files;
        try
        {
            files = volume.List(directory);
        }
        catch (InvalidDataException)
        {
            // A damaged directory's programs cannot be told, but the others can.
            yield break;
        }

        foreach (MediaFile file in files)
        {
            if (file.IsDirectory)
            {
                foreach (MediaFile inner in Programs(volume, dialect, file.Path)) { yield return inner; }
            }
            else if (IsProgram(volume, file, dialect))
            {
                yield return file;
            }
        }
    }

    private static bool IsProgram(IMediaVolume volume, MediaFile file, BasicDialect dialect)
    {
        try
        {
            return FilePreview.Program(volume.FileSystem, file, volume.Read(file.Path))?.Dialect.Name == dialect.Name;
        }
        catch (Exception exception) when (exception is IOException or InvalidDataException or NotSupportedException)
        {
            return false;
        }
    }
}
