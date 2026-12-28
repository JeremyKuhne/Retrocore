// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Catalog;

/// <summary>
///  The files a machine can start with, as the extension's catalog (<c>machines.ts</c>) lists them: file extensions
///  without the dot.
/// </summary>
/// <param name="Disks">The disk images it boots or mounts (<c>diskFormats</c>).</param>
/// <param name="Tapes">The tapes it plays (<c>tapeFormats</c>).</param>
/// <param name="Cartridges">
///  The cartridge images it plugs in at launch (<c>cartridgeFormats</c>); no save-back is implied.
/// </param>
/// <param name="Executables">The executables it boots from a disk built for them (<c>executableFormats</c>).</param>
/// <param name="TapeOption">
///  The launch option a tape goes in (<c>tapeOption</c>): <c>cassette</c> unless it says.
/// </param>
/// <param name="DiskOption">
///  The launch option a disk goes in (<c>diskOption</c>): <c>disks</c> as a one-file list unless it says, or
///  <c>microdrives</c>, a list too.
/// </param>
internal sealed record MachineMedia(
    IReadOnlyList<string> Disks,
    IReadOnlyList<string> Tapes,
    IReadOnlyList<string> Cartridges,
    IReadOnlyList<string> Executables,
    string TapeOption = "cassette",
    string DiskOption = "disks")
{
    /// <summary>
    ///  Gets whether the launch option a disk goes in is a list, of a disk for each drive.
    /// </summary>
    internal bool ListsDisks => DiskOption is "disks" or "microdrives";

    /// <summary>
    ///  Gets the media of a machine that starts with none.
    /// </summary>
    internal static MachineMedia None { get; } = new([], [], [], []);
}
