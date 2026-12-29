// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Catalog;

/// <summary>
///  The platform a machine is of, as a library names it: that of the software that several models run.
/// </summary>
internal static class LibraryPlatform
{
    /// <summary>
    ///  Gets the platforms of the catalog's machines, by name.
    /// </summary>
    internal static IReadOnlyList<string> All { get; } =
        [.. MachineCatalog.Machines.Select(Of).Distinct().Order(StringComparer.OrdinalIgnoreCase)];

    /// <summary>
    ///  Gets a machine's platform.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <returns>The platform, such as <c>Apple II</c> for an Apple IIe.</returns>
    internal static string Of(CatalogMachine machine) => machine.Configuration["machine"] switch
    {
        "apple2" => "Apple II",
        "apple2gs" => "Apple IIgs",
        "apple3" => "Apple III",
        "trs80-model1" => "TRS-80 Model I",
        "trs80-model2" => "TRS-80 Model II",
        "trs80-model3" => "TRS-80 Model III",
        "trs80-model100" => "TRS-80 Model 100",
        "coco" => "Color Computer",
        "dragon" => "Dragon",
        "pet" => "Commodore PET",
        "bbc" => "BBC Micro",
        "atari800" => "Atari 8-bit",
        "atarist" => "Atari ST",
        "kaypro2" => "Kaypro",
        "mac128k" or "mac512k" or "macplus" or "macse" => "Macintosh",
        "alto" => "Xerox Alto",
        "ti99-4a" => "TI-99/4A",
        "msx" => "MSX",
        "spectrum" => "ZX Spectrum",
        "zx81" => "ZX80 and ZX81",
        "jupiterace" => "Jupiter Ace",
        "cpc" => "Amstrad CPC",
        "ibmpc" => "IBM PC",
        "tandy1000" => "Tandy 1000",
        _ => machine.Label
    };
}
