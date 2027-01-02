// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Retrocore.Machines.Pc;

namespace Retrocore.Hosting;

/// <summary>
///  Builds the ROM library's ROMs of the PC, the PC XT and the PC AT, and of their adapters, from the SDK's sources.
/// </summary>
internal static class PcSdkRoms
{
    private const string Family = "ibm-";

    // The VGA's chip, whose last 8K are zeros.
    private const int VgaChipSize = 0x8000;

    // The first parts of the names, before the chip and the version.
    private const string PcBasic = "ibm-pc/basic-";
    private const string PcBios = "ibm-pc/bios-";
    private const string Xt = "ibm-xt/";
    private const string Xt1986 = "ibm-xt/1986-";
    private const string FixedDisk1982 = "ibm-fixed-disk/bios-1982";
    private const string FixedDisk1985 = "ibm-fixed-disk/bios-1985";

    // What the fixed disk adapter's BIOS of 1985 shares with the one of 1982.
    private static string FixedDiskEquates { get; } = Path.Join("FixedDisk", "Equates.asm");

    // The PC's characters, which the AT's BIOS and the XT's of 1986 include.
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
            FixedDisk1982 => [PcSdkModules.FixedDiskSource],
            FixedDisk1985 => [PcSdkModules.FixedDisk1985Source, FixedDiskEquates],
            _ when name.StartsWith(PcBasic, StringComparison.Ordinal) => [PcSdkModules.BasicSource],
            _ when name.StartsWith(PcBios, StringComparison.Ordinal) => [PcSdkModules.BiosSource],
            _ when name.StartsWith(Xt1986, StringComparison.Ordinal) =>
                [PcSdkModules.XtBios1986Source, FontSource, FontMacrosSource, PcSdkModules.BasicSource],
            _ when name.StartsWith(Xt, StringComparison.Ordinal) => [PcSdkModules.BiosSource, PcSdkModules.BasicSource],
            _ => [PcSdkModules.AtBiosSource, FontSource, FontMacrosSource, PcSdkModules.BasicSource],
        };

        return needed.All(source => SdkFiles.Exists(Path.Join(sources, source)));
    }

    /// <summary>
    ///  Gets what builds them.
    /// </summary>
    /// <param name="sdk">The SDK ROM directory, or null for the one beside the host.</param>
    /// <returns>
    ///  Builds a ROM by the name its entry has, such as <c>ibm-at/even-3</c>: what is after the last dash is the
    ///  version of its BIOS or Cassette BASIC.
    /// </returns>
    internal static Func<string, byte[]> Builder(string? sdk = null)
    {
        string sources = PcSdkModules.SourceDirectory(sdk);
        Dictionary<string, byte[]> boards = [];
        return Build;

        byte[] Build(string name) => name switch
        {
            "ibm-cga/characters" => PcSdkModules.AssembleCharacters(sources).Sections[0].Bytes.ToArray(),
            "ibm-ega/bios" => [.. PcSdkModules.AssembleEgaBios(sources).Sections[0].Bytes.ToArray().AsEnumerable().Reverse()],
            "ibm-vga/bios" => Padded(PcSdkModules.AssembleVgaBios(sources).Sections[0].Bytes),
            FixedDisk1982 => PcSdkModules.AssembleFixedDisk(sources).Sections[0].Bytes.ToArray(),
            FixedDisk1985 => PcSdkModules.FixedDisk1985(sources),
            _ when name.StartsWith(PcBios, StringComparison.Ordinal) =>
                PcSdkModules.AssembleBios(sources, Version(name)).Sections[0].Bytes.ToArray(),
            _ when name.StartsWith(PcBasic, StringComparison.Ordinal) => BasicChip(name),
            _ when name.StartsWith(Xt, StringComparison.Ordinal) => XtChip(name),
            _ when name.StartsWith("ibm-at/even-", StringComparison.Ordinal) => Half(name, 0),
            _ when name.StartsWith("ibm-at/odd-", StringComparison.Ordinal) => Half(name, 1),
            _ => throw new InvalidDataException($"The SDK builds no ROM named {name}."),
        };

        // One of Cassette BASIC's four, such as ibm-pc/basic-f8-2.
        byte[] BasicChip(string name)
        {
            int version = Version(name);
            byte[] basic = Board($"basic {version}", () => PcSdkModules.AssembleBasic(sources, version).Sections[0].Bytes.ToArray());
            int segment = int.Parse(name.AsSpan(PcBasic.Length, 2), NumberStyles.HexNumber, CultureInfo.InvariantCulture);
            return basic[((segment - 0xF6) << 12)..][..PcRoms.BiosSize];
        }

        // One of an XT's two, such as ibm-xt/1982-high-5.
        byte[] XtChip(string name)
        {
            int version = Version(name);
            byte[] system = name.StartsWith(Xt1986, StringComparison.Ordinal)
                ? Board($"xt 1986 {version}", () => PcSdkModules.XtSystem1986(sdk, version))
                : Board($"xt {version}", () => PcSdkModules.XtSystem(sdk, version));

            int half = system.Length / 2;
            return name.Contains("-low-", StringComparison.Ordinal) ? system[..half] : system[half..];
        }

        byte[] Board(string key, Func<byte[]> make)
        {
            if (!boards.TryGetValue(key, out byte[]? board)) { boards[key] = board = make(); }
            return board;
        }

        byte[] Half(string name, int first)
        {
            int version = Version(name);
            byte[] system = Board($"at {version}", () => PcSdkModules.AtSystem(sdk, version));
            byte[] half = new byte[AtRoms.HalfSize];
            for (int index = 0; index < half.Length; index++) { half[index] = system[(index * 2) + first]; }
            return half;
        }
    }

    private static int Version(string name) => int.Parse(name.AsSpan(name.LastIndexOf('-') + 1), CultureInfo.InvariantCulture);

    private static byte[] Padded(ReadOnlyMemory<byte> bios)
    {
        byte[] chip = new byte[VgaChipSize];
        bios.CopyTo(chip);
        return chip;
    }
}
