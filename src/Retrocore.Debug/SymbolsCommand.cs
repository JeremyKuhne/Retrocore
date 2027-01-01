// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Debug;

/// <summary>
///  Writes the symbol files of a family of machines' ROMs from their sources: <c>--symbols family folder</c>.
/// </summary>
/// <remarks>
///  <para>
///   A symbol file is a source of equates alone: each routine and table of a ROM with its address, its documentation
///   and its historical names, and the ROM's range and SHA-256. It has no instruction and no byte of the ROM.
///  </para>
/// </remarks>
internal static partial class SymbolsCommand
{
    /// <summary>
    ///  Gets the families, each with what writes its files to a folder.
    /// </summary>
    internal static (string Name, Action<string> Write)[] Families { get; } =
    [
        ("apple2", WriteApple2),
        ("commodore", WriteCommodore),
        ("lisa", WriteLisa),
        ("macintosh", WriteMacintosh),
        ("pc", WritePc),
        ("tandy1000", WriteTandy1000),
        ("ti99", WriteTi99),
        ("apple1", WriteApple1),
        ("apple3", WriteApple3),
        ("osi", WriteOsi),
        ("bbc", WriteBbc),
        ("atari", WriteAtari),
        ("coco", WriteCoco),
        ("spectrum", WriteSpectrum),
        ("zx81", WriteZx81),
        ("jupiterace", WriteJupiterAce),
        ("trs80", WriteTrs80),
        ("model100", WriteModel100),
        ("kaypro", WriteKaypro),
        ("s100", WriteS100Cards),
        ("sol", WriteSol),
        ("imsai", WriteImsai),
        ("coleco", WriteColeco),
        ("msx", WriteMsx),
        ("altair", WriteAltair),
        ("cpc", WriteCpc),
        ("atarist", WriteAtariST)
    ];

    /// <summary>
    ///  Runs the command.
    /// </summary>
    /// <param name="args">The arguments after <c>--symbols</c>.</param>
    /// <returns>The process exit code.</returns>
    internal static int Run(string[] args)
    {
        if (args is not [string name, string folder] || Array.Find(Families, family => family.Name == name).Write is not { } write)
        {
            Console.Error.WriteLine($"Usage: --symbols {string.Join('|', Families.Select(family => family.Name))} folder");
            return 2;
        }

        Directory.CreateDirectory(folder);
        write(folder);
        return 0;
    }
}
