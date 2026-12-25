// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Fat;

/// <summary>
///  Makes an IBM PC's or a compatible's disk that starts its DOS and has files of one's own, from a disk of the DOS.
/// </summary>
/// <remarks>
///  <para>
///   The disk keeps its boot sector and the files the DOS starts from (<see cref="SystemFiles"/>), which stay where they
///   are, as the boot sector reads the first two there. The rest goes, as a DOS's utilities leave little room.
///  </para>
///  <para>
///   Each file it adds has the same date, so the same files make the same disk whenever that is.
///  </para>
/// </remarks>
public static class DosBootDisk
{
    private static readonly FixedFileTime s_time = new();

    /// <summary>
    ///  Gets the files that PC DOS, and the Tandy 1000's MS-DOS, start from: the hardware's half, the DOS's, and the
    ///  command processor.
    /// </summary>
    public static IReadOnlyList<string> SystemFiles { get; } = ["IBMBIO.COM", "IBMDOS.COM", "COMMAND.COM"];

    /// <summary>
    ///  Makes the disk.
    /// </summary>
    /// <param name="disk">The DOS's disk, as sectors in order.</param>
    /// <param name="files">The files to put on it, by their names there.</param>
    /// <returns>The new disk, as sectors in order.</returns>
    /// <exception cref="InvalidDataException">
    ///  The disk has no file system, or lacks a file that the DOS starts from.
    /// </exception>
    /// <exception cref="ArgumentException">A file's name is not one that DOS takes.</exception>
    /// <exception cref="IOException">The files don't fit, or two have one name.</exception>
    public static byte[] Make(ReadOnlySpan<byte> disk, IEnumerable<(string Name, byte[] Contents)> files)
    {
        ArgumentNullException.ThrowIfNull(files);
        byte[] made = disk.ToArray();
        IReadOnlyList<MediaFile> there = Read(made).List();
        foreach (string name in SystemFiles)
        {
            if (!there.Any(file => file.Name == name))
            {
                throw new InvalidDataException($"The disk has no {name}, so it doesn't start a DOS.");
            }
        }

        foreach (MediaFile file in there)
        {
            if (!SystemFiles.Contains(file.Name)) { made = Read(made).Delete(file.Path); }
        }

        foreach ((string name, byte[] contents) in files)
        {
            made = Read(made).Write(name, contents);
        }

        return made;
    }

    private static FatVolume Read(ReadOnlySpan<byte> disk) =>
        FatVolume.Read(disk, FatMedium.Other, clock: s_time)
            ?? throw new InvalidDataException("The disk has no file system that DOS reads.");
}
