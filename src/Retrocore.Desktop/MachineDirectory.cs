// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting.Catalog;

namespace Retrocore.Desktop;

/// <summary>
///  The catalog's machines as the <see cref="MachinePicker"/> shows them: in groups by maker or family, the versions of
///  a machine on one row, with the other names people know them by, and the search over them.
/// </summary>
internal static class MachineDirectory
{
    /// <summary>
    ///  The last group: the machines of makers with too few to have one.
    /// </summary>
    internal const string OtherMakers = "Other makers";

    // What a word found in the description, rather than in a name, adds to its score, for the names to come first.
    private const int Described = 4;

    /// <summary>
    ///  Gets the machines, each group's together.
    /// </summary>
    internal static IReadOnlyList<PickerMachine> Machines { get; } =
    [
        .. Group("Apple", "",
            Several("Apple IIe", "65C02 or 6502, 128 KB", "apple 2e\n//e", ("Enhanced", "apple2-iie-enhanced", ""), ("Original", "apple2-iie", "unenhanced")),
            One("apple2-iic", "Apple IIc", "65C02, 128 KB and a built-in drive", "apple 2c\n//c"),
            One("apple2-iic-plus", "Apple IIc Plus", "65C02 at 4 MHz, 128 KB and a built-in 3.5-inch drive", "apple 2c plus\n//c+\niic+"),
            One("apple2-iiplus", "Apple II Plus", "6502, 48 KB", "apple 2 plus\n]["),
            One("apple2-ii", "Apple II", "6502, 48 KB", "apple 2\n]["),
            Several("Apple IIgs", "65C816, 4.25 or 5.125 MB", "apple 2gs\ngs", ("ROM 01", "apple2gs", "rom 1"), ("ROM 03", "apple2gs-rom03", "rom 3")),
            One("mac128k", "Macintosh 128K", "68000, 128 KB", "mac\nmac 128k"),
            One("mac512k", "Macintosh 512K", "68000, 512 KB", "mac\nmac 512k\nfat mac"),
            One("mac512ke", "Macintosh 512K enhanced", "68000, 512 KB and an 800K drive", "mac\nmac 512ke"),
            One("macplus", "Macintosh Plus", "68000, 1 to 4 MB", "mac\nmac plus"),
            One("macse", "Macintosh SE", "68000, 1 to 4 MB", "mac\nmac se"),
            One("macsefdhd", "Macintosh SE FDHD", "68000, 1 to 4 MB and 1.4 MB drives", "mac\nmac se superdrive"),
            One("macclassic", "Macintosh Classic", "68000, 1 to 4 MB and a 1.4 MB drive", "mac\nmac classic"),
            One("lisa", "Apple Lisa 2", "68000, 1 MB", "macintosh xl"),
            One("apple3", "Apple III", "6502A, 256 KB", "apple 3\n///"),
            One("apple3-plus", "Apple III Plus", "6502A, 256 KB", "apple 3 plus\n///"),
            One("apple1", "Apple-1", "6502, 8 KB", "apple i")),
        .. Group("Commodore", "",
            One("c64", "Commodore 64", "6510, 64 KB", "c64\ncbm 64"),
            One("c128", "Commodore 128", "8502 and Z80, 128 KB", "c128\ncbm 128"),
            One("vic20", "Commodore VIC-20", "6502, 5 KB", "vc 20"),
            Several("Commodore PET 2001", "6502, 8 KB", "cbm", ("BASIC 2", "pet2001-basic2", ""), ("BASIC 1", "pet2001", "")),
            Several("Commodore PET 4032", "6502, 32 KB", "cbm", ("Graphics keyboard", "pet4032", ""), ("Business keyboard", "pet4032-business", ""))),
        .. Group("Atari", "",
            One("atari800", "Atari 800", "6502, 48 KB", ""),
            One("atari400", "Atari 400", "6502, 16 KB", ""),
            One("atari800xl", "Atari 800XL", "6502C, 64 KB", ""),
            One("atari600xl", "Atari 600XL", "6502C, 16 KB", ""),
            One("atari1200xl", "Atari 1200XL", "6502C, 64 KB", ""),
            One("atari65xe", "Atari 65XE", "6502C, 64 KB", ""),
            One("atari130xe", "Atari 130XE", "6502C, 128 KB", ""),
            One("atarist", "Atari ST", "68000, 512 KB to 4 MB", "520st\n1040st"),
            One("megast", "Atari Mega ST", "68000, 2 or 4 MB", "mega st 2\nmega st 4"),
            One("stacy", "Atari STacy", "68000, 1 to 4 MB, LCD", "laptop\nportable"),
            One("atariste", "Atari STE", "68000, 512 KB to 4 MB", "520ste\n1040ste"),
            One("megaste", "Atari Mega STE", "68000, 1 to 4 MB", "")),
        .. Group("IBM PC", "",
            One("ibmpc", "IBM PC", "8088, 640 KB, running PC DOS", "5150\npersonal computer\ncga\nega\nvga\nmda"),
            One("ibmpcxt", "IBM PC XT", "8088, 640 KB and hard disks, running PC DOS", "5160\npersonal computer xt\ncga\nega\nvga\nmda"),
            One("ibmpcat", "IBM PC AT", "80286, 640 KB, running PC DOS", "5170\npersonal computer at\ncga\nega\nvga\nmda"),
            One("clone286", "286 clone", "80286 at up to 25 MHz, 640 KB, running PC DOS", "at clone\npc compatible\npersonal computer at\n80286\ncga\nega\nvga\nmda"),
            One("pcjr", "IBM PCjr", "8088, 128 KB, running Cassette BASIC or PC DOS", "4860\npc jr\npeanut\npersonal computer")),
        .. Group("IBM PC", "Radio Shack",
            One("tandy1000", "Tandy 1000", "8088, 640 KB, running MS-DOS", "t1000\npc compatible"),
            One("tandy1000sx", "Tandy 1000 SX", "8088, 640 KB, running MS-DOS", "t1000sx\npc compatible\nvga")),
        .. Group("TRS-80", "Radio Shack Tandy",
            Several("TRS-80 Model I", "Z80, 48 KB or 4 KB", "trs-80 model 1", ("Level II", "trs80-model1-level2", "level 2"), ("Level I", "trs80-model1-level1", "level 1")),
            Several("TRS-80 Model III", "Z80, 48 KB", "trs-80 model 3", ("Model III BASIC", "trs80-model3", ""), ("Level I", "trs80-model3-level1", "level 1")),
            One("trs80-model4", "TRS-80 Model 4", "Z80, 128 KB", "model iv"),
            One("trs80-model4p", "TRS-80 Model 4P", "Z80, 128 KB", "portable"),
            One("trs80-model2", "TRS-80 Model II", "Z80, 64 KB and 8-inch disks", "trs-80 model 2"),
            One("trs80-model12", "TRS-80 Model 12", "Z80, 64 KB and 8-inch disks", ""),
            One("trs80-model16", "TRS-80 Model 16 (Z80 side)", "Z80, 64 KB and 8-inch disks", "16b\ntandy 6000"),
            One("trs80-model100", "TRS-80 Model 100", "80C85, 32 KB", "m100\nlaptop\nportable"),
            One("tandy102", "Tandy 102", "80C85, 32 KB", "t102\nmodel 102\nlaptop\nportable")),
        .. Group("Color Computer", "Radio Shack Tandy",
            One("coco1", "TRS-80 Color Computer", "6809, 16 KB", "coco\ncoco 1"),
            One("coco2", "TRS-80 Color Computer 2", "6809, 64 KB", "coco\ncoco 2"),
            One("coco3", "TRS-80 Color Computer 3", "6809, 128 KB", "coco\ncoco 3")),
        .. Group("Color Computer", "CoCo clones",
            One("dragon32", "Dragon 32", "6809, 32 KB", "dragon data"),
            One("dragon64", "Dragon 64", "6809, 64 KB", "dragon data"),
            One("tano64", "Tano Dragon 64", "6809, 64 KB, from the United States", ""),
            One("dragon200", "Dragon 200", "6809, 64 KB, from Spain", "eurohard"),
            One("dragon200e", "Dragon 200-E", "6809, 64 KB, from Spain, with Spanish letters", "eurohard"),
            One("cp400", "CP 400", "6809, 64 KB, from Brazil", "prologica\ncoco"),
            One("mx1600", "MX-1600", "6809, 64 KB, from Brazil", "dynacom\ncoco"),
            One("color64", "Color 64", "6809, 64 KB, from Brazil", "lz\ncoco"),
            One("cd6809", "CD-6809", "6809, 64 KB, from Brazil", "codimex\ncoco"),
            One("microsep1600", "Micro-SEP 1600", "6809, 64 KB, from Mexico", "coco"),
            One("microsep3", "Micro-SEP Model 3", "6809, 128 KB, from Mexico", "coco 3")),
        .. Group("Sinclair", "",
            One("spectrum", "ZX Spectrum 48K", "Z80, 48 KB", "sinclair\nzx\nspeccy\nspectrum+"),
            One("spectrum16", "ZX Spectrum 16K", "Z80, 16 KB", "sinclair\nzx\nspeccy"),
            One("spectrum128", "ZX Spectrum 128", "Z80, 128 KB", "sinclair\nzx\nspeccy\n128k\ntoastrack"),
            One("spectrumplus2", "ZX Spectrum +2", "Z80, 128 KB", "sinclair\namstrad\nzx\nspeccy\nplus 2"),
            One("spectrumplus2a", "ZX Spectrum +2A", "Z80, 128 KB", "sinclair\namstrad\nzx\nspeccy\nplus 2a"),
            One("spectrumplus3", "ZX Spectrum +3", "Z80, 128 KB and disk drives", "sinclair\namstrad\nzx\nspeccy\nplus 3"),
            One("zx81", "Sinclair ZX81", "Z80, 1 or 16 KB", "sinclair\nzx\nzx81"),
            One("zx80", "Sinclair ZX80", "Z80, 1 or 16 KB", "sinclair\nzx\nzx80"),
            One("ts1000", "Timex Sinclair 1000", "Z80, 2 or 16 KB", "sinclair\nzx81\nts1000"),
            One("ts1500", "Timex Sinclair 1500", "Z80, 16 KB", "sinclair\nzx81\nts1500")),
        .. Group("Amstrad", "",
            One("cpc464", "Amstrad CPC 464", "Z80, 64 KB", "schneider\ncpc464\nlocomotive"),
            One("cpc664", "Amstrad CPC 664", "Z80, 64 KB and disk drives", "schneider\ncpc664\nlocomotive"),
            One("cpc6128", "Amstrad CPC 6128", "Z80, 128 KB and disk drives", "schneider\ncpc6128\nlocomotive\ncp/m plus")),
        .. Group("MSX", "",
            One("msx", "Spectravideo SVI-728", "MSX, Z80, 64 KB", "msx\nmsx1\nsvi 728"),
            One("cx5m", "Yamaha CX5M", "MSX, Z80, 32 KB, FM synthesizer", "msx\nmsx1\nyis503f\ncx5mu\nmusic computer\nfm\nmidi"),
            One("nms8250", "Philips NMS 8250", "MSX2, Z80, 128 KB", "msx2\nmsx 2\nnms8250"),
            One("fsa1wx", "Panasonic FS-A1WX", "MSX2+, Z80, 64 KB", "msx2+\nmsx 2+\nfs a1wx\nmatsushita\nnational"),
            One("fsa1st", "Panasonic FS-A1ST", "MSX turbo R, R800 and Z80, 256 KB", "msx turbo r\nturbor\nfs a1st\nr800\nmatsushita\nnational")),
        .. Group(OtherMakers, "",
            One("bbcb", "BBC Micro Model B", "6502, 32 KB", "acorn\nbeeb\nbbc b\nbbc model b"),
            One("bbca", "BBC Micro Model A", "6502, 16 KB", "acorn\nbeeb\nbbc a\nbbc model a"),
            One("colecovision", "ColecoVision", "Z80, 1 KB", "coleco vision"),
            One("adam", "Coleco Adam", "Z80, 64 or 128 KB", "colecovision adam"),
            Several("TI-99/4A", "TMS 9900, 256 bytes", "texas instruments", ("TI-99/4A", "ti99-4a", ""), ("TI-99/4QI", "ti99-4qi", ""), ("TI-99/4", "ti99-4", "")),
            One("kaypro2", "Kaypro II", "Z80, 64 KB, running CP/M", "kaypro 2"),
            One("kaypro4", "Kaypro 4", "Z80, 64 KB, running CP/M", "kaypro iv"),
            One("altair", "MITS Altair 8800", "8080, 64 KB", ""),
            One("imsai", "IMSAI 8080", "8080, 64 KB", ""),
            Several("Sol", "8080A, 1 to 49 KB", "processor technology", ("Sol-20", "sol20", "sol 20"), ("Sol-10", "sol10", "sol 10")),
            Several("OSI Model 400", "6502 or 6800, 1 KB", "ohio scientific", ("6502", "osi400-6502", ""), ("6800", "osi400-6800", "")),
            One("jupiterace", "Jupiter Ace", "Z80, 3 to 51 KB, FORTH", "jupiter cantab\nforth"),
            One("alto", "Xerox Alto II", "Microcoded, 256K words", "alto 2"),
            One("alto1", "Xerox Alto I", "Microcoded, 64K words", "alto 1")),
    ];

    /// <summary>
    ///  Gets the groups, in the order the picker lists them. The extension's <c>machineGroups</c> has the same.
    /// </summary>
    internal static IReadOnlyList<string> Groups { get; } = [.. Machines.Select(machine => machine.Group).Distinct()];

    // Each version's searchable text, by the catalog machine it starts. The summary of a machine with several versions
    // is all of theirs, so each is described by its own detail alone.
    private static readonly Dictionary<CatalogMachine, (SearchableText Names, SearchableText Description)> s_text = Machines
        .SelectMany(machine => machine.Variants.Select(variant => (machine, variant)))
        .ToDictionary(
            pair => pair.variant.Machine,
            pair => (
                new SearchableText($"{pair.machine.Label}\n{pair.machine.Names}\n{pair.variant.Label}\n{pair.variant.Names}\n{pair.variant.Machine.Label}"),
                new SearchableText($"{pair.machine.Group}\n{pair.machine.Makers}\n{(pair.machine.Variants.Count == 1 ? pair.machine.Summary : "")}\n{pair.variant.Machine.Detail}")));

    /// <summary>
    ///  Finds the row and the version of a catalog machine.
    /// </summary>
    /// <param name="machine">The catalog's machine.</param>
    /// <returns>Its row and the version's index in it.</returns>
    internal static (PickerMachine Machine, int Variant) Find(CatalogMachine machine)
    {
        foreach (PickerMachine row in Machines)
        {
            for (int index = 0; index < row.Variants.Count; index++)
            {
                if (row.Variants[index].Machine == machine) { return (row, index); }
            }
        }

        throw new ArgumentException($"The picker does not list {machine.Label}.", nameof(machine));
    }

    /// <summary>
    ///  Gets the family a machine is listed under when a file could be for many: machines that share their software.
    /// </summary>
    /// <param name="machine">The catalog's machine.</param>
    /// <returns>The family's name.</returns>
    internal static string Family(CatalogMachine machine) => machine.Configuration["machine"] switch
    {
        "apple2" => "Apple II",
        "apple2gs" => "Apple IIgs",
        "apple3" => "Apple III",
        "mac128k" or "mac512k" or "macplus" or "macse" => "Macintosh",
        "trs80-model1" or "trs80-model3" => "TRS-80 Model I, III and 4",
        "trs80-model2" => "TRS-80 Model II, 12 and 16",
        "trs80-model100" => "TRS-80 Model 100 and Tandy 102",
        "coco" => "Color Computers and clones",
        "dragon" => "Dragons",
        "pet" => "Commodore PET",
        "atari800" => "Atari 8-bit",
        "atarist" => "Atari ST",
        "bbc" => "BBC Micro",
        "colecovision" or "adam" => "ColecoVision and Adam",
        "ti99-4a" => "TI-99",
        "msx" => "MSX",
        "spectrum" => "ZX Spectrum",
        "zx81" => "ZX80 and ZX81",
        "jupiterace" => "Jupiter Ace",
        "cpc" => "Amstrad CPC",
        "ibmpc" => "IBM PC",
        "pcjr" => "IBM PCjr",
        "tandy1000" => "Tandy 1000",
        "kaypro2" => "Kaypro",
        "altair" or "imsai" => "Altair and IMSAI",
        "sol" => "Processor Technology Sol",
        "osi400" => "OSI Model 400",
        "alto" => "Xerox Alto",
        _ => machine.Label,
    };

    /// <summary>
    ///  Gets the rows of machines used lately: each once, with the version used last.
    /// </summary>
    /// <param name="machines">The catalog's machines, the latest first.</param>
    /// <returns>The rows, in that order.</returns>
    internal static IReadOnlyList<(PickerMachine Machine, int Variant)> Recent(IEnumerable<CatalogMachine> machines) =>
        [.. machines.Select(Find).DistinctBy(row => row.Machine)];

    /// <summary>
    ///  Finds the machines that match every word of a query, in any order, whatever its case, accents and punctuation:
    ///  <c>c64</c>, <c>trs80 model 1</c>, <c>mac plus</c>. A word matches where a word of the machine's starts.
    /// </summary>
    /// <param name="query">What was typed.</param>
    /// <returns>
    ///  The rows and the version of each that matches best, those whose names match before those whose descriptions do.
    /// </returns>
    internal static IReadOnlyList<(PickerMachine Machine, int Variant)> Search(string query)
    {
        // A query that is all punctuation is looked for as it is: "][" and "///" are names too.
        string[] words = [.. query.Split(separator: (char[]?)null, StringSplitOptions.RemoveEmptyEntries)
            .Select(word => SearchableText.Squash(word) is { Length: > 0 } squashed ? squashed : word)];

        if (words.Length == 0) { return []; }
        string phrase = string.Concat(words);
        List<(PickerMachine Machine, int Variant, int Score)> found = [];
        foreach (PickerMachine machine in Machines)
        {
            (int Variant, int Score)? best = null;
            for (int index = 0; index < machine.Variants.Count; index++)
            {
                (SearchableText names, SearchableText description) = s_text[machine.Variants[index].Machine];


                // A whole name comes first, so "apple ii" is the Apple II before the II Plus. Words that stand together
                // in a name count for more, so "trs80 level 1" is Level I before a Model 1 with Level II.
                int total = names.Has(phrase) ? 0 : 1 + words.Zip(words.Skip(1)).Count(pair => names.Match(pair.First + pair.Second) != 0);
                foreach (string word in words)
                {
                    int? score = names.Match(word) ?? (description.Match(word) + Described);
                    if (score is null)
                    {
                        total = -1;
                        break;
                    }

                    total += score.Value;
                }

                if (total >= 0 && (best is null || total < best.Value.Score)) { best = (index, total); }
            }

            if (best is { } match) { found.Add((machine, match.Variant, match.Score)); }
        }

        return [.. found.OrderBy(entry => entry.Score).Select(entry => (entry.Machine, entry.Variant))];
    }

    private static IEnumerable<PickerMachine> Group(string group, string makers, params PickerMachine[] machines) =>
        machines.Select(machine => machine with { Group = group, Makers = makers });

    private static PickerMachine One(string id, string label, string summary, string names) =>
        new("", "", label, summary, names, [new("", Catalog(id))]);

    private static PickerMachine Several(string label, string summary, string names, params (string Label, string Id, string Names)[] variants) =>
        new("", "", label, summary, names, [.. variants.Select(variant => new PickerVariant(variant.Label, Catalog(variant.Id), variant.Names))]);

    private static CatalogMachine Catalog(string id) =>
        MachineCatalog.ById(id) ?? throw new InvalidOperationException($"The catalog has no {id}.");
}