// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Coco;

/// <summary>
///  A Color Computer's or a compatible's system ROMs: Color BASIC and an optional Extended Color BASIC on a CoCo 1 or
///  2, the CoCo 3's single 32 KB ROM, or a Dragon's 16 KB BASIC, with a Dragon 64's
///  second one.
/// </summary>
public sealed class CocoRoms
{
    /// <summary>
    ///  The size of each CoCo 1 and 2 ROM.
    /// </summary>
    public const int BasicSize = 0x2000;

    /// <summary>
    ///  The size of the CoCo 3's ROM.
    /// </summary>
    public const int Coco3Size = 0x8000;

    /// <summary>
    ///  The size of a Dragon's BASIC, two 8 KB ROMs on a Dragon 32.
    /// </summary>
    public const int DragonBasicSize = 2 * BasicSize;

    private CocoRoms(ReadOnlyMemory<byte> colorBasic, ReadOnlyMemory<byte> extendedBasic, ReadOnlyMemory<byte> coco3)
    {
        ColorBasic = colorBasic;
        ExtendedBasic = extendedBasic;
        Coco3 = coco3;
    }

    /// <summary>
    ///  Gets Color BASIC, at <c>$A000-$BFFF</c> on a CoCo 1 or 2, or the second half of a Dragon's BASIC; empty for a
    ///  CoCo 3.
    /// </summary>
    public ReadOnlyMemory<byte> ColorBasic { get; }

    /// <summary>
    ///  Gets Extended Color BASIC, at <c>$8000-$9FFF</c> on a CoCo 1 or 2, or the first half of a Dragon's BASIC; empty
    ///  when it is not fitted.
    /// </summary>
    public ReadOnlyMemory<byte> ExtendedBasic { get; }

    /// <summary>
    ///  Gets the CoCo 3's ROM, at <c>$8000-$FFFF</c>; empty for a CoCo 1 or 2.
    /// </summary>
    public ReadOnlyMemory<byte> Coco3 { get; }

    /// <summary>
    ///  Gets whether these are the CoCo 3's ROM.
    /// </summary>
    public bool IsCoco3 => !Coco3.IsEmpty;

    /// <summary>
    ///  Gets whether these are a Dragon's BASIC.
    /// </summary>
    public bool IsDragon { get; private init; }

    /// <summary>
    ///  Gets a Dragon 64's second ROM, whose BASIC its 64K mode runs from RAM, 16 KB; empty for another machine.
    /// </summary>
    public ReadOnlyMemory<byte> Basic64 { get; private init; }

    /// <summary>
    ///  Creates CoCo 1 or 2 ROMs.
    /// </summary>
    /// <param name="colorBasic">Color BASIC, 8 KB.</param>
    /// <param name="extendedBasic">Extended Color BASIC, 8 KB, or empty for a machine without it.</param>
    /// <returns>The ROMs.</returns>
    /// <exception cref="ArgumentException">A ROM is the wrong size.</exception>
    public static CocoRoms ForCoco12(ReadOnlySpan<byte> colorBasic, ReadOnlySpan<byte> extendedBasic)
    {
        if (colorBasic.Length != BasicSize)
        {
            throw new ArgumentException("Color BASIC is an 8 KB ROM.", nameof(colorBasic));
        }

        if (!extendedBasic.IsEmpty && extendedBasic.Length != BasicSize)
        {
            throw new ArgumentException("Extended Color BASIC is an 8 KB ROM.", nameof(extendedBasic));
        }

        return new(colorBasic.ToArray(), extendedBasic.ToArray(), coco3: default);
    }

    /// <summary>
    ///  Creates the CoCo 3's ROM.
    /// </summary>
    /// <param name="rom">The 32 KB ROM.</param>
    /// <returns>The ROMs.</returns>
    /// <exception cref="ArgumentException">The ROM is the wrong size.</exception>
    public static CocoRoms ForCoco3(ReadOnlySpan<byte> rom) => rom.Length == Coco3Size
        ? new(colorBasic: default, extendedBasic: default, coco3: rom.ToArray())
        : throw new ArgumentException("The CoCo 3's ROM is 32 KB.", nameof(rom));

    /// <summary>
    ///  Creates a Dragon 32's ROMs.
    /// </summary>
    /// <param name="basic">Its BASIC, 16 KB, at <c>$8000-$BFFF</c>.</param>
    /// <returns>The ROMs.</returns>
    /// <exception cref="ArgumentException">The ROM is the wrong size.</exception>
    public static CocoRoms ForDragon32(ReadOnlySpan<byte> basic) => basic.Length == DragonBasicSize
        ? new(basic[BasicSize..].ToArray(), basic[..BasicSize].ToArray(), coco3: default) { IsDragon = true }
        : throw new ArgumentException("The Dragon's BASIC is a 16 KB ROM.", nameof(basic));

    /// <summary>
    ///  Creates a Dragon 64's ROMs, or those of a machine built as it is.
    /// </summary>
    /// <param name="basic">The BASIC it starts in, 16 KB, at <c>$8000-$BFFF</c>.</param>
    /// <param name="basic64">The 64K mode's, 16 KB, at the same addresses while PIA 1's PB2 is low.</param>
    /// <returns>The ROMs.</returns>
    /// <exception cref="ArgumentException">A ROM is the wrong size.</exception>
    public static CocoRoms ForDragon64(ReadOnlySpan<byte> basic, ReadOnlySpan<byte> basic64)
    {
        if (basic.Length != DragonBasicSize)
        {
            throw new ArgumentException("The Dragon's BASIC is a 16 KB ROM.", nameof(basic));
        }

        if (basic64.Length != DragonBasicSize)
        {
            throw new ArgumentException("The Dragon 64's second BASIC is a 16 KB ROM.", nameof(basic64));
        }

        return new(basic[BasicSize..].ToArray(), basic[..BasicSize].ToArray(), coco3: default)
        {
            IsDragon = true,
            Basic64 = basic64.ToArray()
        };
    }

    /// <summary>
    ///  Loads dumps by MAME's file names, such as <c>bas12.rom</c>, <c>extbas11.rom</c>, <c>coco3.rom</c> and
    ///  <c>d32.rom</c>, from a directory or its <c>coco</c>, <c>coco2b</c> and <c>coco3</c> subdirectories, or a
    ///  Dragon's set, named as MAME's driver: <c>dragon32</c>, <c>dragon64</c>, <c>tanodr64</c> or <c>dragon200</c>.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A Dragon 32's two ROMs may be one file, <c>d32.rom</c>, or the two of MAME's later sets, and a Tano's have the
    ///   names of either set. The older set's first ROM is the Dragon 64's own, which runs as well.
    ///  </para>
    /// </remarks>
    /// <param name="model">The model.</param>
    /// <param name="directory">The directory.</param>
    /// <param name="colorBasicVersion">Color BASIC's version, such as <c>12</c> for 1.2; null for 1.2.</param>
    /// <param name="extendedBasicVersion">Extended BASIC's version, 10 or 11; 0 for none; null for 1.1.</param>
    /// <returns>The ROMs.</returns>
    /// <exception cref="FileNotFoundException">A dump is missing.</exception>
    public static CocoRoms Load(
        CocoModel model,
        string directory,
        int? colorBasicVersion = null,
        int? extendedBasicVersion = null)
    {
        ArgumentNullException.ThrowIfNull(directory);
        if (model == CocoModel.Coco3)
        {
            return ForCoco3(File.ReadAllBytes(Find(directory, "coco3.rom")));
        }

        switch (model)
        {
            case CocoModel.Dragon32:
                return ForDragon32(LoadDragon32(directory));
            case CocoModel.Dragon64:
                return LoadDragon64(directory, "dragon64", ("d64_1.rom", "d64_2.rom"));
            case CocoModel.Tano64:
                return LoadDragon64(directory, "tanodr64", ("tano_1.ic18", "tano_2.ic17"), ("d64_1.rom", "d64_2.rom"));
            case CocoModel.Dragon200:
                return LoadDragon64(directory, "dragon200", ("ic18.rom", "ic17.rom"));
        }

        int color = colorBasicVersion ?? 12;
        int extended = extendedBasicVersion ?? 11;
        byte[] colorBasic = File.ReadAllBytes(Find(directory, $"bas{color}.rom"));
        byte[] extendedBasic = extended == 0 ? [] : File.ReadAllBytes(Find(directory, $"extbas{extended}.rom"));
        return ForCoco12(colorBasic, extendedBasic);
    }

    /// <summary>
    ///  Loads Disk Extended Color BASIC's 8 KB ROM, <c>disk10.rom</c> or <c>disk11.rom</c>, for the disk controller
    ///  cartridge, from a directory or its <c>coco_fdc</c>, <c>coco</c>, <c>coco2b</c>, <c>coco3</c> and
    ///  <c>coco_rs232</c> subdirectories.
    /// </summary>
    /// <param name="directory">The directory.</param>
    /// <param name="version">The version, 10 or 11.</param>
    /// <returns>The ROM.</returns>
    /// <exception cref="FileNotFoundException">The dump is missing.</exception>
    public static byte[] LoadDiskBasic(string directory, int version = 11)
    {
        ArgumentNullException.ThrowIfNull(directory);
        return File.ReadAllBytes(Find(directory, $"disk{version}.rom"));
    }

    /// <summary>
    ///  Loads the 8 KB DOS of a Dragon's disk controller, from a directory or the folder in it named as MAME's set for the
    ///  controller or for a machine with it.
    /// </summary>
    /// <param name="directory">The directory.</param>
    /// <param name="superDos">
    ///  Whether it is SuperDOS for the Color Computer's controller, <c>sdtandy.rom</c>, rather than DragonDOS,
    ///  <c>ddos10.rom</c>.
    /// </param>
    /// <returns>The ROM.</returns>
    /// <exception cref="FileNotFoundException">The dump is missing.</exception>
    public static byte[] LoadDragonDos(string directory, bool superDos = false)
    {
        ArgumentNullException.ThrowIfNull(directory);
        (string name, string[] folders) = superDos
            ? ("sdtandy.rom", (string[])["", "sdtandy_fdc", "tanodr64"])
            : ("ddos10.rom", ["", "dragon_fdc", "dragon64", "dragon32", "dragon200"]);

        return TryFind(directory, name, folders) is { } path
            ? File.ReadAllBytes(path)
            : throw new FileNotFoundException($"'{name}' was not found in '{directory}'.", name);
    }

    /// <summary>
    ///  Loads the Deluxe RS-232 Program Pak's 4 KB ROM, <see cref="CocoRs232Pak.RomFileName"/>, from a directory or
    ///  its <c>coco_fdc</c>, <c>coco</c>, <c>coco2b</c>, <c>coco3</c> and <c>coco_rs232</c> subdirectories.
    /// </summary>
    /// <param name="directory">The directory.</param>
    /// <returns>The ROM, or null when the dump is not there.</returns>
    public static byte[]? LoadRs232Pak(string directory)
    {
        ArgumentNullException.ThrowIfNull(directory);
        return TryFind(directory, CocoRs232Pak.RomFileName) is { } path ? File.ReadAllBytes(path) : null;
    }

    // A Dragon 32's BASIC, in one file or its two ROMs' own.
    private static byte[] LoadDragon32(string directory)
    {
        const string One = "d32.rom";
        const string First = "dragon_data_ltd_1-0.ic18";
        const string Second = "dragon_data_ltd_1-1.ic17";
        string[] folders = ["", "dragon32"];
        if (TryFind(directory, One, folders) is { } whole) { return File.ReadAllBytes(whole); }
        return TryFind(directory, First, folders) is { } first && TryFind(directory, Second, folders) is { } second
            ? [.. File.ReadAllBytes(first), .. File.ReadAllBytes(second)]
            : throw new FileNotFoundException($"'{One}' was not found in '{directory}'.", One);
    }

    // The two ROMs of a machine built as a Dragon 64, by the first pair of names that is there: both beside each other in
    // the directory, or in the machine's own folder, as other sets use the same names.
    private static CocoRoms LoadDragon64(string directory, string set, params (string First, string Second)[] names)
    {
        foreach ((string first, string second) in names)
        {
            foreach (string folder in (string[])[directory, Path.Join(directory, set)])
            {
                (string basic, string basic64) = (Path.Join(folder, first), Path.Join(folder, second));
                if (File.Exists(basic) && File.Exists(basic64))
                {
                    return ForDragon64(File.ReadAllBytes(basic), File.ReadAllBytes(basic64));
                }
            }
        }

        (string missing, string other) = names[0];
        throw new FileNotFoundException($"'{missing}' and '{other}' were not found in '{directory}'.", missing);
    }

    private static string Find(string directory, string name) =>
        TryFind(directory, name) ?? throw new FileNotFoundException($"'{name}' was not found in '{directory}'.", name);

    private static string? TryFind(string directory, string name) =>
        TryFind(directory, name, ["", "coco_fdc", "coco", "coco2b", "coco3", "coco_rs232"]);

    private static string? TryFind(string directory, string name, string[] folders)
    {
        foreach (string folder in folders)
        {
            string path = Path.Join(directory, folder, name);
            if (File.Exists(path)) { return path; }
        }

        return null;
    }
}
