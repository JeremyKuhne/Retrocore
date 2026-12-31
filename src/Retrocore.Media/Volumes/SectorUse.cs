// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  What has one of a volume's sectors.
/// </summary>
/// <param name="Kind">What the volume says of it.</param>
/// <param name="Files">The paths of the files that have it, which is one at most on a whole disk.</param>
public readonly record struct SectorUse(SectorKind Kind, IReadOnlyList<string> Files)
{
    /// <summary>
    ///  Gets the sector's place among all of those that files have, which is in the order of each file's contents, or -1
    ///  when no file has it or it holds none of a file's contents, as a list of its sectors does.
    /// </summary>
    public int Order { get; init; } = -1;

    /// <summary>
    ///  Gets what is wrong with the sector itself, such as a bad checksum, or null.
    /// </summary>
    public string? Damage { get; init; }

    /// <summary>
    ///  Gets what is wrong with the sector or its use, or null.
    /// </summary>
    public string? Problem => Damage ?? (Files.Count, Kind) switch
    {
        (0, _) or (1, SectorKind.Used) => null,
        ( > 1, _) => "More than one file has it.",
        (_, SectorKind.Free) => "A file has it, but the disk says that it is free.",
        (_, SectorKind.Outside) => "A file has it, but the file system does not.",
        (_, SectorKind.Directory) => "A file has it, but it is the directory's.",
        _ => "A file has it, but it is the system's."
    };
}
