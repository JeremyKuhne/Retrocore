// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  The symbol files of one family of machines' ROMs, and the sources they stand for.
/// </summary>
/// <remarks>
///  <para>
///   A symbol file is <c>{part}.{variant}.asm</c> in the folder. The part is its source's name, and the variant a model or
///   a version of the ROM. No two families can have the same variant, as the editor tells a machine by it.
///  </para>
///  <para>
///   A family gives its set to <see cref="All"/>, and what writes its files to the debug host's <c>--symbols</c>. Its debug
///   target takes <see cref="RomListing.Find"/>'s assembly where a part has no source.
///  </para>
/// </remarks>
/// <param name="Folder">The folder of symbol files, from the family's folder of sources.</param>
/// <param name="Variants">The variants, in the order they are looked in.</param>
/// <param name="Sources">
///  Gets the sources in place of which a user can have their own (<see cref="SdkFiles.UserFolder"/>), from the ROM source
///  directory, or null for the copy beside the host.
/// </param>
/// <param name="Machines">The variant that is for each project machine's ROM, by the machine's id.</param>
internal sealed record RomSymbolSet(
    string Folder,
    string[] Variants,
    Func<string?, string[]> Sources,
    Dictionary<string, string> Machines)
{
    /// <summary>
    ///  Gets the sets of every family that has symbol files.
    /// </summary>
    internal static RomSymbolSet[] All { get; } =
    [
        SdkModules.Apple2Symbols,
        .. CommodoreSymbols.All,
        LisaDebugTarget.Symbols,
        MacDebugTarget.Symbols,
        PcSdkModules.Symbols,
        Tandy1000SdkModules.Symbols,
        Ti99SdkModules.Symbols,
        Apple1SdkModules.Symbols,
        Apple3SdkModules.Symbols,
        Osi400SdkModules.Symbols,
        BbcSdkModules.Symbols,
        AtariSdkModules.Symbols,
        CocoSdkModules.Symbols,
        SpectrumSdkModules.Symbols,
        Zx81SdkModules.Symbols,
        JupiterAceSdkModules.Symbols,
        Trs80SdkModules.Symbols,
        Trs80Model100SdkModules.Symbols,
        KayproSdkModules.Symbols,
        SolSdkModules.Symbols,
        AltairSdkModules.CardSymbols,
        ImsaiSdkModules.Symbols,
        ColecoSdkModules.Symbols,
        MsxSdkModules.Symbols,
        AltairSdkModules.Symbols,
        CpcSdkModules.Symbols,
        StSdkModules.Symbols
    ];

    /// <summary>
    ///  Gets the place of another variant of the family after a source's own, from 1, when names of several have to be told
    ///  apart: 1 for the nearest. By default they are all alike.
    /// </summary>
    internal Func<string, string, int> Nearness { get; init; } = static (_, _) => 1;

    /// <summary>
    ///  Gets the place of a variant among those a name is looked up in.
    /// </summary>
    /// <param name="other">The variant of a source, or null for a source for every variant.</param>
    /// <param name="variant">The variant the name is looked up for.</param>
    /// <returns>The place, from 0; another family's variants are last.</returns>
    internal static int Order(string? other, string variant)
    {
        if (other is null || other == variant) { return 0; }
        RomSymbolSet? set = Array.Find(All, set => set.Variants.Contains(variant));
        return set is not null && set.Variants.Contains(other) ? set.Nearness(other, variant) : int.MaxValue;
    }

    /// <summary>
    ///  Gets the variant that a file is for.
    /// </summary>
    /// <param name="path">The file, such as <c>Firmware.Enhanced.asm</c>.</param>
    /// <returns>The variant, or null for a file that isn't for one.</returns>
    internal static string? VariantOf(string path)
    {
        string[] parts = Path.GetFileName(path).Split('.')[1..];
        return All.SelectMany(set => set.Variants)
            .FirstOrDefault(variant => parts.Contains(variant, StringComparer.OrdinalIgnoreCase));
    }

    /// <summary>
    ///  Gets the variant that is for a project machine's ROM.
    /// </summary>
    /// <param name="machine">The machine's id, or null.</param>
    /// <returns>The variant, or null for a machine with no symbol files.</returns>
    internal static string? VariantFor(string? machine)
    {
        if (machine is null) { return null; }
        foreach (RomSymbolSet set in All)
        {
            if (set.Machines.TryGetValue(machine, out string? variant)) { return variant; }
        }

        return null;
    }
}
