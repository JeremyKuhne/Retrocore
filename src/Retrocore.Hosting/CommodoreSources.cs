// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  Where the sources of the Commodore machines' and drives' ROMs are, each the SDK's own unless it is given.
/// </summary>
internal sealed record CommodoreSources
{
    /// <summary>
    ///  Gets the 64's sources' directory.
    /// </summary>
    internal string C64 { get; init; } = C64SdkModules.RomDirectory;

    /// <summary>
    ///  Gets the VIC-20's.
    /// </summary>
    internal string Vic20 { get; init; } = Vic20SdkModules.RomDirectory;

    /// <summary>
    ///  Gets the 128's.
    /// </summary>
    internal string C128 { get; init; } = C128SdkModules.RomDirectory;

    /// <summary>
    ///  Gets the drives'.
    /// </summary>
    internal string Drives { get; init; } = Cbm1541SdkModules.RomDirectory;

    /// <summary>
    ///  Gets the drives' sources' directory beside a machine's, as the SDK and the repository lay them out.
    /// </summary>
    /// <param name="board">The machine's sources' directory.</param>
    /// <returns>It, or null when it isn't there.</returns>
    internal static string? DrivesBeside(string board)
    {
        string dos = Path.GetFullPath(Path.Join(board, "..", "Serial"));
        return SdkFiles.Exists(Path.Join(dos, "Dos1541.asm")) ? dos : null;
    }
}
