// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting.Catalog;
using Retrocore.Machines.Devices;
using Retrocore.Media.Volumes;

namespace Retrocore.Desktop;

/// <summary>
///  A formatted, empty disk that can be made for a drive.
/// </summary>
/// <param name="Kind">The kind of disk.</param>
/// <param name="Formats">The images the drive takes and saves it as, without dots, the usual first.</param>
/// <param name="Kilobytes">What it holds, in K, or null for the kind's usual.</param>
/// <param name="AsksSize">Whether the person says what it holds, as for a hard disk.</param>
internal sealed record BlankDisk(NewImageKind Kind, IReadOnlyList<string> Formats, int? Kilobytes = null, bool AsksSize = false)
{
    private const int Inch35Kilobytes = 800;

    /// <summary>
    ///  Gets the disks that can be made for a drive.
    /// </summary>
    /// <param name="machine">The machine option, such as <c>apple2</c>.</param>
    /// <param name="model">The model, as <see cref="MachineCatalog.Model"/> gives it.</param>
    /// <param name="card">The card the drive is on, as its hardware row says it, or null.</param>
    /// <param name="drive">The drive.</param>
    /// <returns>
    ///  The disks its machine's systems use, the usual first; none for a drive that makes its own
    ///  (<see cref="DeviceInfo.Blanks"/>), or whose systems' disks <see cref="NewImage"/> doesn't make.
    /// </returns>
    internal static IReadOnlyList<BlankDisk> For(string machine, string model, string? card, DeviceState drive)
    {
        DeviceInfo info = drive.Info;
        if (info.Blanks.Count != 0 || !drive.Can(MediaOperations.Insert) || drive.Kind == DeviceKind.Cartridge)
        {
            return [];
        }

        bool apple = machine is "apple2" or "apple2gs" or "apple3";
        if (apple && drive.Kind == DeviceKind.BlockStorage) { return Make(info, ["prodos"], asksSize: true); }
        if (apple && info.FloppySize == FloppySize.Inch35)
        {
            return Make(info, ["prodos", "pascal-35"], Inch35Kilobytes);
        }

        if (card?.Contains("13-sector", StringComparison.Ordinal) == true) { return Make(info, ["dos32"]); }

        string[] kinds = machine switch
        {
            // The IIc and IIc Plus have no slot for a SoftCard.
            "apple2" when model is "iic" or "iic-plus" => ["dos33", "prodos", "pascal"],
            "apple2" => ["dos33", "prodos", "pascal", "cpm-softcard"],
            "apple2gs" => ["prodos", "dos33", "pascal"],
            "apple3" => ["prodos", "pascal"],
            "atari800" => info.Controller.Contains("1050", StringComparison.Ordinal)
                ? ["atari", "atari-enhanced", "mydos", "mydos-enhanced"]
                : ["atari", "mydos"],
            "atarist" => ["atarist", "atarist-360"],
            "msx" => ["msx", "msx-360"],
            // The AT's High Capacity Diskette Drive reads the PC's disks too, but what it writes on them a PC may not read.
            "ibmpc" when info.Description.Contains("1.2 MB", StringComparison.Ordinal) => ["msdos-1200", "msdos"],
            "ibmpc" when info.Description.Contains("1.44 MB", StringComparison.Ordinal) => ["msdos-1440", "msdos-720"],
            "ibmpc" when info.FloppySize == FloppySize.Inch35 => ["msdos-720"],
            "ibmpc" or "pcjr" => ["msdos", "msdos-180", "msdos-320", "msdos-160"],
            "tandy1000" => info.FloppySize == FloppySize.Inch35 ? ["msdos-720"] : ["msdos", "msdos-180", "msdos-320", "msdos-160"],
            "bbc" => ["acorn"],
            "coco" => ["rsdos", "os9", "os9-180", "os9-360", "os9-720"],
            "dragon" => ["dragondos", "dragondos-360", "dragondos-720", "os9-180", "os9-360", "os9-720"],
            // A 2040's DOS 1 writes only its own disks.
            "pet" => info.Description.Contains("2040", StringComparison.Ordinal) ? ["commodore-2040"] : ["commodore"],
            "vic20" => ["commodore"],
            "c64" => ["commodore", "commodore-1581"],
            "c128" => ["commodore-1571", "commodore", "cpm-c128-ds", "cpm-c128", "commodore-1581", "cpm-c128-1581"],
            "adam" => ["adam", "cpm-adam"],
            // North Star's drives take only .nsi images, which none of these are saved as.
            "altair" when info.Formats.Contains("nsi") => [],
            "altair" => info.FloppySize == FloppySize.Inch525 ? ["cpm-altair-minidisk"] : ["cpm-altair"],
            "imsai" => ["cpm-8inch"],
            "trs80-model2" => ["trsdos-model2", "trsdos-model2-12", "cpm-8inch"],
            "kaypro2" => [info.Sides == 2 ? "cpm-kaypro4" : "cpm-kaypro2"],
            "ti99-4a" => ["ti99", "ti99-double", "ti99-pascal", "ti99-pascal-ds"],
            "trs80-model100" => ["tpdd", "tpdd2"],

            // LDOS's disks are double density, which a Model I reads only with a doubler.
            "trs80-model1" => info.Controller.Contains("doubler", StringComparison.Ordinal) ? ["ldos", "ldos-360", "ldos-720"] : [],
            "trs80-model3" when model is "4" or "4p" =>
            [
                "lsdos", "lsdos-360", "lsdos-720", "trsdos6", "trsdos6-360", "trsdos6-720", "ldos", "ldos-360", "ldos-720", "cpm-model4"
            ],
            "trs80-model3" => ["ldos", "ldos-360", "ldos-720"],
            _ => [],
        };

        return Make(info, kinds);
    }

    /// <summary>
    ///  Gets a volume's name from its image's, so that two disks in one machine don't share one.
    /// </summary>
    /// <param name="path">The image's path.</param>
    /// <returns>
    ///  The name, or null for a plain one, when the kind has no names or nothing in the file's is one.
    /// </returns>
    internal string? VolumeName(string path)
    {
        if (Kind.LongestName == 0) { return null; }
        IEnumerable<char> plain = Path.GetFileNameWithoutExtension(path).Where(char.IsAsciiLetterOrDigit);
        string letters = string.Concat(plain.SkipWhile(char.IsAsciiDigit));
        string name = letters.Length > Kind.LongestName ? letters[..Kind.LongestName] : letters;
        return NewImage.NameProblem(Kind, name) is null ? name : null;
    }

    private static List<BlankDisk> Make(DeviceInfo info, string[] ids, int? kilobytes = null, bool asksSize = false)
    {
        List<BlankDisk> disks = [];
        foreach (string id in ids)
        {
            NewImageKind kind = NewImage.Kinds.First(candidate => candidate.Id == id);

            // One whose size is asked for later is of blocks alone, which any size can be.
            string[] formats =
            [
                .. NewImage.ExtensionsOf(kind, kilobytes).Select(extension => extension.TrimStart('.'))
                    .Where(format => info.Formats.Contains(format) && Saves(info, format))
                    .Where(format => !asksSize || format is "po" or "2mg" or "hdv"),
            ];

            // A kind of one size says it by itself.
            int? asked = kind.Kilobytes is null ? null : kilobytes;
            if (formats.Length != 0) { disks.Add(new(kind, formats, asked, asksSize)); }
        }

        return disks;
    }

    // A new disk for a 1571 is a GCR one, also while an MFM disk is in it, whose own formats the drive then names.
    private static bool Saves(DeviceInfo info, string format) => info.Formats.Contains("g71")
        ? format is "d64" or "d71" or "g64" or "g71"
        : info.SaveFormats.Contains(format);
}
