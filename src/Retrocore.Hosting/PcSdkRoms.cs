// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Retrocore.Machines.Pc;

namespace Retrocore.Hosting;

/// <summary>
///  Builds the ROM library's ROMs of the PC AT and of the display adapters from the SDK's sources.
/// </summary>
internal static class PcSdkRoms
{
    private const string Family = "ibm-";

    // The VGA's chip, whose last 8K are zeros.
    private const int VgaChipSize = 0x8000;

    // The PC's characters, which the AT's BIOS includes.
    private static string FontSource { get; } = Path.Join("Bios", "Font.asm");
    private static string FontMacrosSource { get; } = Path.Join("Bios", "FontMacros.asm");

    /// <summary>
    ///  Gets whether a ROM's name is one of these.
    /// </summary>
    /// <param name="name">What its entry says the SDK calls it.</param>
    /// <returns>Whether it is.</returns>
    internal static bool Has(string name) => name.StartsWith(Family, StringComparison.Ordinal);

    /// <summary>
    ///  Gets whether the SDK has the sources that one of them is built from.
    /// </summary>
    /// <param name="name">The name the ROM's entry has, such as <c>ibm-at/even-3</c>.</param>
    /// <param name="sdk">The SDK ROM directory, or null for the one beside the host.</param>
    /// <returns>Whether it can be built.</returns>
    internal static bool HasSources(string name, string? sdk = null)
    {
        string sources = PcSdkModules.SourceDirectory(sdk);
        string[] needed = name switch
        {
            "ibm-cga/characters" => [PcSdkModules.CharacterSource],
            "ibm-ega/bios" => [PcSdkModules.EgaSource],
            "ibm-vga/bios" => [PcSdkModules.VgaSource],
            _ => [PcSdkModules.AtBiosSource, FontSource, FontMacrosSource, PcSdkModules.BasicSource],
        };

        return needed.All(source => SdkFiles.Exists(Path.Join(sources, source)));
    }

    /// <summary>
    ///  Gets what builds them.
    /// </summary>
    /// <param name="sdk">The SDK ROM directory, or null for the one beside the host.</param>
    /// <returns>
    ///  Builds a ROM by the name its entry has, such as <c>ibm-at/even-3</c>: what is after the last dash is the BIOS's
    ///  version.
    /// </returns>
    internal static Func<string, byte[]> Builder(string? sdk = null)
    {
        string sources = PcSdkModules.SourceDirectory(sdk);
        Dictionary<int, byte[]> boards = [];
        return Build;

        byte[] Build(string name) => name switch
        {
            "ibm-cga/characters" => PcSdkModules.AssembleCharacters(sources).Sections[0].Bytes.ToArray(),
            "ibm-ega/bios" => [.. PcSdkModules.AssembleEgaBios(sources).Sections[0].Bytes.ToArray().AsEnumerable().Reverse()],
            "ibm-vga/bios" => Padded(PcSdkModules.AssembleVgaBios(sources).Sections[0].Bytes),
            _ when name.StartsWith("ibm-at/even-", StringComparison.Ordinal) => Half(name, 0),
            _ when name.StartsWith("ibm-at/odd-", StringComparison.Ordinal) => Half(name, 1),
            _ => throw new InvalidDataException($"The SDK builds no ROM named {name}."),
        };

        byte[] Half(string name, int first)
        {
            int version = int.Parse(name.AsSpan(name.LastIndexOf('-') + 1), CultureInfo.InvariantCulture);
            if (!boards.TryGetValue(version, out byte[]? system))
            {
                boards[version] = system = PcSdkModules.AtSystem(sdk, version);
            }

            byte[] half = new byte[AtRoms.HalfSize];
            for (int index = 0; index < half.Length; index++) { half[index] = system[(index * 2) + first]; }
            return half;
        }
    }

    private static byte[] Padded(ReadOnlyMemory<byte> bios)
    {
        byte[] chip = new byte[VgaChipSize];
        bios.CopyTo(chip);
        return chip;
    }
}
