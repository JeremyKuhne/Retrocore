// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore.C128;
using Retrocore.Machines.Msx;
using Retrocore.Machines.Spectrum;
using Retrocore.Media;
using Retrocore.Media.Floppy;
using Retrocore.Media.NorthStar;
using Retrocore.Media.Sinclair;
using Retrocore.Media.Volumes;
using System.IO.Compression;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting.Catalog;

/// <summary>
///  Chooses the machine a disk, tape, cartridge or program is for when it is opened on its own: by its contents where they
///  say, then by its extension.
/// </summary>
/// <remarks>
///  <para>
///   The contents are a disk's file system, as <see cref="MediaRecognizer"/> reads it, and where a Commodore disk's
///   first program loads, which is where each Commodore's BASIC starts (docs/C64.md, docs/C128.md, docs/Vic20.md and
///   docs/Pet.md). An extension several makers' machines share, such as <c>.rom</c>, with contents that do not say, is
///   for the person to choose.
///  </para>
/// </remarks>
internal static class StartFile
{
    // A larger file's contents are not read to choose a machine: the largest hard disk made here is far smaller.
    private const long Longest = 64 * 1024 * 1024;

    // A 5.25-inch Apple disk of 35 tracks of 16 sectors.
    private const int AppleFloppy = 35 * 16 * 256;

    private static readonly string[] s_archives = ["7z", "rar", "lha", "lzh", "tar", "tgz"];

    /// <summary>
    ///  Gets the machines that take a file by its extension, in the catalog's order.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <returns>Each machine and what the file is to it; none when no machine takes it.</returns>
    internal static IReadOnlyList<StartFileChoice> Choices(string path)
    {
        string extension = KindOf(path);
        return [.. MachineCatalog.Machines.SelectMany(machine => MachineCatalog.StartChoices(machine)
            .Where(choice => choice.Formats.Contains(extension, StringComparer.OrdinalIgnoreCase))
            .Select(choice => new StartFileChoice(machine, choice.Kind)))];
    }

    /// <summary>
    ///  Gets the machine a file is most likely for.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <returns>The machine and what the file is to it, or null when it could as well be another's.</returns>
    /// <exception cref="IOException">The file cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal static StartFileChoice? Best(string path)
    {
        IReadOnlyList<StartFileChoice> choices = Choices(path);
        if (choices.Count <= 1) { return choices.FirstOrDefault(); }
        string? machine = MachineFor(KindOf(path), KindOf(path) == "hda" ? Start(path) : Contents(path));
        return ChoiceOf(choices, machine, path);
    }

    /// <summary>
    ///  Gets what a file is to a machine that was named for it, whatever its contents say.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <param name="machine">The machine.</param>
    /// <returns>The machine and what the file is to it, or null when it does not start with such a file.</returns>
    internal static StartFileChoice? On(string path, CatalogMachine machine) => ChoiceOf(Choices(path), machine.Id, path);

    /// <summary>
    ///  Gets which of several machines a file is for: the one its contents say, when it is one of these, or else the first
    ///  that starts with such a file.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <param name="machines">The machines, the likeliest first.</param>
    /// <returns>The machine and what the file is to it, or null when none starts with such a file.</returns>
    /// <exception cref="IOException">The file cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal static StartFileChoice? On(string path, IReadOnlyList<CatalogMachine> machines) =>
        machines.Count > 1 && Best(path) is { } best && machines.Contains(best.Machine)
            ? best
            : machines.Select(machine => On(path, machine)).FirstOrDefault(choice => choice is not null);

    // A program is a tape's before it is a cartridge's, which only its address could tell.
    private static StartFileChoice? ChoiceOf(IReadOnlyList<StartFileChoice> choices, string? machine, string path) =>
        choices.Where(choice => choice.Machine.Id == machine)
            .OrderBy(choice => choice.Kind == StartKind.Cartridge && KindOf(path) == "prg")
            .FirstOrDefault();

    /// <summary>
    ///  Gets why no machine starts with a file.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <returns>The reason, or null when one does.</returns>
    internal static string? Refusal(string path)
    {
        string file = Path.GetFileName(path);
        string extension = KindOf(path);
        if (s_archives.Contains(extension) || file.EndsWith(".tar.gz", StringComparison.OrdinalIgnoreCase))
        {
            return $"{file} is an archive. Extract it, then open the disk, tape or cartridge image inside it.";
        }

        return Choices(path).Count != 0
            ? null
            : extension.Length == 0
                ? $"{file} has no extension, such as .d64 or .woz, to say what kind of image it is."
                : $"No machine here starts with a .{extension} file, so {file} cannot be opened.";
    }

    /// <summary>
    ///  Gets the launch configuration that starts a machine with a file.
    /// </summary>
    /// <param name="choice">The machine, and what the file is to it.</param>
    /// <param name="path">The file.</param>
    /// <returns>The configuration.</returns>
    /// <exception cref="IOException">The file cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    /// <remarks>
    ///  <para>
    ///   An Atari starts a disk or a program without BASIC, as holding OPTION does, since a game that boots needs its
    ///   memory; the machine's BASIC setting puts it back. A tape it boots from is started without BASIC too. A VIC-20 gets the
    ///   memory its first program loads into. An Altair's tape types capitals, and has the terminal on the board that its
    ///   software looks for one on.
    ///  </para>
    /// </remarks>
    internal static JsonObject Configuration(StartFileChoice choice, string path)
    {
        JsonObject configuration = MachineCatalog.Configuration(choice.Machine, choice.Kind, path);
        if (choice.Machine.Configuration["machine"] == "atari800" && choice.Kind is StartKind.Disk or StartKind.Executable)
        {
            configuration["basicCartridge"] = "none";
        }

        // A tape an Atari boots from does so with START held as the power comes on, and has the memory BASIC would take.
        bool atariTape = choice.Kind == StartKind.Tape && choice.Machine.Configuration["machine"] == "atari800";
        if (atariTape && LoadScript.AtariTapeKind(path) == true)
        {
            configuration["basicCartridge"] = "none";
            configuration["boot"] = true;
        }

        // MITS's software takes only capitals, and before BASIC 4.0 its terminal was on the 88-SIO with the switches that
        // MBL loads a cassette by.
        if (choice is { Kind: StartKind.Tape, Machine.Id: "altair" })
        {
            configuration["upperCase"] = true;
            if (AltairDebugTarget.IsBefore4(Contents(path))) { configuration["console"] = "sio"; }
        }

        // The disk interface takes memory that most tapes' programs need, and makes the disk the filing system.
        if (choice is { Kind: StartKind.Tape, Machine.Id: "bbcb" }) { configuration["diskInterface"] = false; }

        // Likewise on a CPC 464, whose BASIC then loads from the tape without being told to.
        if (choice is { Kind: StartKind.Tape, Machine.Id: "cpc464" }) { configuration["diskInterface"] = false; }

        // With 8 KB or more added, a VIC-20's BASIC starts at $1201 instead of $1001.
        if (choice.Machine.Id == "vic20"
            && choice.Kind is StartKind.Disk or StartKind.Tape
            && KindOf(path) is "d64" or "g64" or "nib" or "nbz" or "prg" or "a2r" or "scp" or "raw"
            && FirstAddress(KindOf(path), Contents(path)) == 0x1201)
        {
            configuration["ramExpansion"] = "8k";
        }

        return configuration;
    }

    /// <summary>
    ///  Gets the files in an image, on its first volume that reads.
    /// </summary>
    /// <param name="path">The image.</param>
    /// <returns>The files, none when it has no file system Retrocore reads.</returns>
    /// <exception cref="IOException">The file cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal static IReadOnlyList<MediaFile> Files(string path) => Volume(path)?.List() ?? [];

    /// <summary>
    ///  Gets an image's first volume that reads.
    /// </summary>
    /// <param name="path">The image.</param>
    /// <returns>The volume, or null when it has no file system Retrocore reads.</returns>
    /// <exception cref="IOException">The file cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal static IMediaVolume? Volume(string path) => Volumes(KindOf(path), Contents(path)).FirstOrDefault();

    /// <summary>
    ///  Gets whether an Amstrad CPC's disk has something for <c>|CPM</c> to start: its first sector, <c>$41</c>, isn't one
    ///  byte throughout, as a disk in the system format without a system has it.
    /// </summary>
    /// <param name="path">The disk's image.</param>
    /// <returns>Whether it has.</returns>
    /// <exception cref="IOException">The file cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal static bool HasCpcBoot(string path)
    {
        try
        {
            RawDisk disk = RawDisk.Open(Contents(path), KindOf(path));
            for (int index = 0; index < disk.Sectors.Count; index++)
            {
                if (disk.Sectors[index] is { Track: 0, Side: null or 0, Number: 0x41 })
                {
                    byte[] boot = disk.ReadSector(index);
                    return boot.AsSpan().ContainsAnyExcept(boot[0]);
                }
            }

            return false;
        }
        catch (InvalidDataException)
        {
            return false;
        }
    }

    // A hard disk's first blocks, which say whose it is however large it is.
    private static byte[] Start(string path)
    {
        byte[] start = new byte[2048];
        using FileStream file = File.OpenRead(path);
        if (PackedImage.IsCompressed(path))
        {
            using GZipStream image = new(file, CompressionMode.Decompress);
            return start[..image.ReadAtLeast(start, start.Length, throwOnEndOfStream: false)];
        }

        return start[..file.ReadAtLeast(start, start.Length, throwOnEndOfStream: false)];
    }

    private static byte[] Contents(string path) => (PackedImage.LengthOf(path) ?? new FileInfo(path).Length) <= Longest ? Read(path) : [];

    /// <summary>
    ///  Reads an image whole, unpacked when it is compressed.
    /// </summary>
    /// <param name="path">The image.</param>
    /// <returns>Its bytes.</returns>
    /// <exception cref="IOException">It cannot be read, or unpacked.</exception>
    /// <exception cref="UnauthorizedAccessException">It cannot be read.</exception>
    internal static byte[] Read(string path)
    {
        if (!PackedImage.IsCompressed(path)) { return KryoFluxImage.ReadFile(path); }
        try
        {
            return PackedImage.ReadFile(path).Bytes;
        }
        catch (InvalidDataException exception)
        {
            throw new IOException(exception.Message, exception);
        }
    }

    /// <summary>
    ///  Gets an image's extension, in lowercase and without its dot: of a compressed one that of the image in it.
    /// </summary>
    /// <param name="path">The image.</param>
    /// <returns>The extension, empty for none.</returns>
    internal static string KindOf(string path) => Extension(PackedImage.PlainPath(path));

    /// <summary>
    ///  Gets a file's extension, in lowercase and without its dot.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <returns>The extension, empty for none.</returns>
    internal static string Extension(string path) => Path.GetExtension(path).TrimStart('.').ToLowerInvariant();

    // How a Spectrum's .tap starts: the length of a block with a header, 19 bytes, and the header's flag, 0.
    private static readonly byte[] s_spectrumHeader = [19, 0, 0];

    // How a Jupiter Ace's .tap starts: the length of a header and its checksum.
    private static readonly byte[] s_aceHeader = [26, 0];

    private static string? MachineFor(string extension, byte[] image)
    {
        switch (extension)
        {
            case "prg" when StProgram.IsProgram(image):
                return "atarist";
            case "d64" or "g64" or "nib" or "nbz" or "d81" when Volumes(extension, image).FirstOrDefault()?.FileSystem == "CP/M (C128)":
                return "c128";
            case "d64" or "g64" or "nbz" or "d81" or "prg":
            case "nib" when image.Length != NibImage.Length:
                return Commodore(extension, image);
            case "tap" when image.AsSpan().StartsWith(s_spectrumHeader):
                return "spectrum";
            case "tap" when image.AsSpan().StartsWith(s_aceHeader):
            case "ace":
                return "jupiterace";
            case "sna" or "z80":
                return SpectrumSnapshot.ModelOf(image) switch
                {
                    SpectrumModel.Plus3 => "spectrumplus3",
                    SpectrumModel.Spectrum128 => "spectrum128",
                    _ => "spectrum"
                };

            case "tzx":
                return Zx81Tape.MachineOf(image) ?? (JupiterAceTape.Files(image).Count > 0 ? "jupiterace" : "spectrum");
            case "p" or "p81" when Zx81Tape.IsProgram(image, extension):
                return "zx81";
            case "o" when Zx81Tape.IsProgram(image, extension):
                return "zx80";
            case "mdr" when MicrodriveCartridge.IsImageLength(image.Length):
                return "spectrum";
            case "cdt":
                return "cpc464";
            case "tap" when TapeVolume(image) is { } tape:
                // MBL loads only a tape in MITS's loaders' format, not BASIC's CSAVE.
                return tape.List().Any(file => file.ExecutionAddress is not null) ? "altair" : null;
            case "t64" or "tap":
                return "c64";
            case "crt":
                return image.AsSpan().StartsWith("VIC20"u8) ? "vic20" : C128Cartridge.IsCartridge(image) ? "c128" : "c64";
            case "d71" or "g71":
                return "c128";
            case "d67":
                return "pet4032";
            case "a0" or "b0" or "20" or "40" or "60" or "70":
                return "vic20";
            case "d13":
                return "apple2-iie-enhanced";
            case "woz" when image is { Length: > 21 } && image[21] == 2:
                // The INFO chunk's disk type, its second byte: 1 for 5.25 inches, 2 for 3.5 (the WOZ specification).
                return "apple2gs";
            case "moof":
                // Its INFO chunk's disk type: 3 for a 1.4 MB disk, which a Macintosh Plus's drives do not read.
                return image is { Length: > 21 } && image[21] == 3 ? "macsefdhd" : "macplus";
            case "2mg" or "hdv":
                // ProDOS's larger disks start an Apple IIe from slot 7.
                return StartsGsOs(extension, image) ? "apple2gs" : "apple2-iie-enhanced";
            case "hda":
                return IsMacDisk(image) ? "macplus" : null;
            case "chd":
                return HardDisk(extension, image);
            case "jv1":
                return "trs80-model1-level2";
            case "atr" or "xfd" or "atx" or "xex" or "car":
                return "atari800xl";
            case "cas" when MsxTapeFiles.IsTape(image):
                return "msx";
            case "cas":
                return image.AsSpan().StartsWith("FUJI"u8) ? "atari800xl" : null;
            case "rom" when image.AsSpan().StartsWith("AB"u8)
                || (image.Length > 0x4000 && image.AsSpan(0x4000).StartsWith("AB"u8)):
                // The two bytes the MSX's BIOS looks for at $4000 and $8000: a cartridge that starts at $0000 or $4000
                // may have them 16K in.
                return "msx";
            case "ssd" or "dsd" or "uef":
                return "bbcb";
            case "ccc":
                return "coco2";
            case "dgn" or "vdk":
                return "dragon64";
            case "dsk" when IsPlus3Disk(image):
            case "ipf" when IpfFormat.IsForSpectrum(image):
                return "spectrumplus3";
            case "dsk" when CpcDskFormat.IsImage(image):
            case "ipf" when IpfFormat.IsForCpc(image):
                return "cpc6128";
            case "st" or "msa" or "stx" or "ipf" or "app" or "tos" or "ttp":
                return "atarist";
            case "col":
                return "colecovision";
            case "ddp":
                return "adam";
            case "rpk":
                return "ti99-4a";
            case "pdd1" or "ba" or "co":
                return "trs80-model100";
            case "pdd2":
                return "tandy102";
            case "nsi":
                return image.Length == NorthStarDisk.DoubleDensityImageBytes ? "sol20" : "altair";
            case "ent" or "svt":
                return "sol20";
            case "raw" when Retrocore.Machines.Sol.HeliosDiskCodec.IsHeliosRaw(image):
                return "sol20";
            case "do" when image.Length != AppleFloppy:
                return "trs80-model100";
        }

        // The sector images many makers' machines share, by the file system on them.
        IMediaVolume? volume = Volumes(extension, image).FirstOrDefault();
        string system = volume?.FileSystem ?? "";
        return system switch
        {
            "ProDOS" when StartsGsOs(extension, image) || Captured(extension, image) >= 400 * 1024 => "apple2gs",
            "SOS" => "apple3",
            "Lisa" => "lisa",
            "DOS 3.3" or "DOS 3.2" or "ProDOS" or "Apple Pascal" or "CP/M (SoftCard)" => "apple2-iie-enhanced",
            "HFS" when Is720KOrMore(image) => "macsefdhd",

            // A capture's 720K or 1.4 MB disk, of 80 tracks or the 77 that it seems to have when its last ones do not read.
            // A 400K or 800K disk is always 409,600 or 819,200 bytes here.
            "HFS" when Captured(extension, image) is 709_632 or 737_280 or > 1_000_000 => "macsefdhd",
            "MFS" or "HFS" => "macplus",
            "FAT12" when extension is "dmk" or "imd" or "hfe" => "atarist",

            // An IBM PC's drives read disks up to 360K, a Tandy 1000's up to 720K, an AT's of 1.2 MB and the
            // 286 clone's of 1.44 MB. A Teledisk image's own length does not say, as it can be packed.
            "FAT12" when extension is "img" or "ima" or "td0" && volume?.Space is { } space =>
                (space.Total * space.UnitBytes) switch
                {
                    <= 368_640 => "ibmpc",
                    <= 737_280 => "tandy1000",
                    <= 1_228_800 => "ibmpcat",
                    <= 1_474_560 => "clone286",
                    _ => null
                },
            "MSX-DOS" => "msx",

            // One whose boot sector is its own, as a game's can be: other machines' such images have other names.
            "FAT12" when extension == "dsk" => "msx",
            "RS-DOS" => "coco2",

            // Level Two needs a Color Computer 3, which runs Level One too.
            "OS-9" => "coco3",
            "DragonDOS" => "dragon64",
            "CP/M (Altair)" or "CP/M (Altair Minidisk)" => "altair",
            _ when system == "CP/M (8-inch)" => "imsai",
            "CP/M (Adam)" => "adam",
            "CP/M (Amstrad CPC system)" or "CP/M (Amstrad CPC data)" => "cpc6128",
            "CP/M (C128)" => "c128",
            "CP/M (Kaypro II)" => "kaypro2",
            "CP/M (Kaypro 4)" => "kaypro4",
            _ when system.StartsWith("CP/M (TRS-80 Model 4", StringComparison.Ordinal) => "trs80-model4",
            _ when system.StartsWith("TRSDOS 6", StringComparison.Ordinal) || system.StartsWith("LS-DOS", StringComparison.Ordinal) => "trs80-model4",
            _ when system.StartsWith("LDOS", StringComparison.Ordinal) => "trs80-model3",
            _ when system.EndsWith("(Model II)", StringComparison.Ordinal) => "trs80-model2",
            "TRSDOS 1.3" => "trs80-model3",

            // Most of these have an extension of their own, above, but not in a flux capture or HFE image.
            _ when system.StartsWith("Commodore DOS", StringComparison.Ordinal) => Commodore(extension, image),
            "Atari DOS" or "MyDOS" => "atari800xl",
            "Acorn DFS" => "bbcb",
            "TI-99/4A disk" or "UCSD p-System" => "ti99-4a",
            "Adam EOS" => "adam",
            "TRSDOS 2 or NEWDOS/80" => "trs80-model1-level2",
            _ => (extension, image.Length) switch
            {
                // A game's disk often has no file system, but only Apple's 5.25-inch disks are this size.
                ("po" or "woz", _) or ("dsk" or "do", AppleFloppy) or ("nib", NibImage.Length) => "apple2-iie-enhanced",
                ("dsk", 337_568 or 337_664 or 76_720 or 76_800) => "altair",
                ("dsk", 256_256) => "imsai",

                // MS-DOS 1's disks say nothing of themselves, and a game's may not either.
                ("img" or "ima", 163_840 or 184_320 or 327_680 or 368_640) => "ibmpc",
                ("img" or "ima", 1_228_800) => "ibmpcat",
                ("img" or "ima", 1_474_560) => "clone286",
                _ => null,
            },
        };
    }

    // An Altair's tape, whose extension is a Commodore's tape's too.
    private static IMediaVolume? TapeVolume(byte[] image) =>
        Volumes("tap", image).FirstOrDefault(volume => volume.FileSystem == "Altair tape");

    // Whether a disk starts GS/OS, which needs an Apple IIgs: its boot program loads START.GS.OS from the SYSTEM
    // directory (Apple II Technical Note GS/OS #1, which lists a system disk's files).
    private static bool StartsGsOs(string extension, byte[] image)
    {
        try
        {
            return Volumes(extension, image).Any(volume => volume.List()
                .Where(file => file.IsDirectory && file.Name.Equals("SYSTEM", StringComparison.OrdinalIgnoreCase))
                .SelectMany(system => volume.List(system.Path))
                .Any(file => file.Name.Equals("START.GS.OS", StringComparison.OrdinalIgnoreCase)));
        }
        catch (Exception exception) when (exception is IOException or InvalidDataException or NotSupportedException)
        {
            return false;
        }
    }

    // The machine that starts from the hard disk in a CHD, by its file system.
    private static string? HardDisk(string extension, byte[] image)
    {
        return Volumes(extension, image).FirstOrDefault()?.FileSystem switch
        {
            "ProDOS" => StartsGsOs(extension, image) ? "apple2gs" : "apple2-iie-enhanced",
            "HFS" => "macplus",
            "FAT12" or "FAT16" => "atarist",
            _ => null
        };
    }

    // Whether a CPC emulator's .dsk is a Spectrum +3's disk: its first track has a sector 1, which the +3's Loader reads to
    // start it. The sectors of the CPC's system and data formats have higher numbers, from $41 and $C1, and its IBM format has
    // just 1 to 8 (SOFT 968, 9.4), where the +3's ROM formats a disk with 1 to 9.
    private static bool IsPlus3Disk(byte[] image)
    {
        if (!CpcDskFormat.IsImage(image)) { return false; }
        try
        {
            int[] sectors = [.. CpcDskFormat.Read(image).Track(0, 0).Select(sector => (int)sector.Sector).Order()];
            return sectors.Contains(1) && !sectors.SequenceEqual(Enumerable.Range(1, 8));
        }
        catch (InvalidDataException)
        {
            return false;
        }
    }

    // Whether a hard disk is a Macintosh's: block 0 begins with the driver descriptor's signature, ER (Inside Macintosh,
    // Volume V), or it is one HFS volume, whose master directory block, block 2, begins with BD (Volume IV).
    private static bool IsMacDisk(ReadOnlySpan<byte> image) =>
        image.StartsWith("ER"u8) || (image.Length > 1026 && image[1024..].StartsWith("BD"u8));

    // Whether it is a 720K or 1.4 MB disk's image, raw or DiskCopy's, which only a 1.4 MB drive of a Macintosh takes.
    private static bool Is720KOrMore(byte[] image) => image.Length is 737_280
        or 1_474_560
        or 737_280 + DiskCopyImage.HeaderSize
        or 1_474_560 + DiskCopyImage.HeaderSize;

    // How many bytes a flux capture's disk holds, with those of tracks that do not read, or 0 for another image. The
    // capture's own length does not say.
    private static long Captured(string extension, byte[] image)
    {
        if (extension is not ("a2r" or "scp" or "raw")) { return 0; }
        try
        {
            return RawDisk.Open(image, extension).FullCapacity;
        }
        catch (Exception exception) when (exception is IOException or InvalidDataException or NotSupportedException)
        {
            return 0;
        }
    }

    // Where the first program loads: BASIC's start on each Commodore, else a 64's, which has most of the software.
    // A 1581 joins only the 64 and the 128, so its disks go to one of them.
    private static string Commodore(string extension, byte[] image)
    {
        return FirstAddress(extension, image) switch
        {
            not 0x1C01 when extension == "d81" => "c64",
            0x0401 => extension == "prg" ? "pet2001-basic2" : "pet4032",
            0x1001 or 0x1201 => "vic20",
            0x1C01 => "c128",
            _ => "c64",
        };
    }

    // Where a program, or the first on a disk, loads, or null when the file does not say.
    private static long? FirstAddress(string extension, byte[] image) => extension == "prg"
        ? image is [byte low, byte high, ..] ? low | (high << 8) : null
        : Volumes(extension, image).SelectMany(volume => volume.List()).FirstOrDefault(file => file.Address is not null)?.Address;

    // A damaged image is refused by the machine it is put in, which says why.
    private static IReadOnlyList<IMediaVolume> Volumes(string extension, byte[] image)
    {
        try
        {
            return [.. MediaRecognizer.Read(image, extension).SelectMany(reading => reading.Volumes)];
        }
        catch (Exception exception) when (exception is InvalidDataException or IOException or ArgumentException or NotSupportedException)
        {
            return [];
        }
    }
}
