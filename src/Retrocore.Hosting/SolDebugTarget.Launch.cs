// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting.Roms;
using Retrocore.Machines.S100;
using Retrocore.Machines.Sol;
using Retrocore.Media.NorthStar;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal sealed partial class SolDebugTarget
{
    /// <summary>
    ///  The environment variable naming the folder of Sol ROM dumps when a launch gives no <c>romDirectory</c>.
    /// </summary>
    internal const string RomVariable = "RETROCORE_SOL_ROMS";

    /// <summary>
    ///  The Sol's folder in the cache where tests and launches look for ROM dumps.
    /// </summary>
    internal const string RomFolder = "sol-roms";

    /// <summary>
    ///  The <c>diskController</c> value that fits North Star's double-density MDS-A-D controller.
    /// </summary>
    internal const string NorthStarDoubleDensity = "northStarDoubleDensity";

    /// <summary>
    ///  The North Star MDS-A controller's combined 256-byte boot PROM dump file name.
    /// </summary>
    internal const string NorthStarDump = AltairDebugTarget.NorthStarDump;

    /// <summary>
    ///  The North Star MDS-A-D controller's 256-byte boot PROM dump file name.
    /// </summary>
    internal const string NorthStarDoubleDensityDump = "mds-a-d-boot.bin";

    /// <summary>
    ///  The launch option name for Processor Technology's Helios II disk controller.
    /// </summary>
    internal const string Helios = "helios";

    private const string NorthStarDoubleDensityPartDump = "dpgm-e8-1.bin";
    private const string MdcA4Folder = "mdc-a4";
    private const string MdcA4HighHalf = "LE8-20-3.BIN";
    private const string MdcA4LowHalf = "RE8-20-3.BIN";

    private static readonly string[] s_subfolders = ["sol20"];
    private static readonly string[] s_northStarSubfolders = ["sol20", MdcA4Folder, Path.Join("sol20", MdcA4Folder)];
    private static readonly string[] s_northStarDoubleDensitySubfolders =
        ["sol20", "mds-a-d", Path.Join("sol20", "mds-a-d")];

    /// <summary>
    ///  Builds a Sol-20 or Sol-10 debug target from a launch configuration.
    /// </summary>
    /// <param name="args">The launch arguments.</param>
    /// <returns>The target, reset with <c>PHANTOM</c> armed at <c>$0000</c>.</returns>
    /// <exception cref="ArgumentException">An option is invalid or a required ROM dump is missing.</exception>
    internal static SolDebugTarget Launch(JsonObject args)
    {
        SolModel model = ModelOf(args);
        SolCharacterSet characterSet = CharacterSetOf(args);
        SolCursorMode cursor = CursorOf(args);
        SolSerialParity parity = ParityOf(args);
        byte senseSwitches = SenseSwitchesOf(args);
        int serialBaudRate = SerialBaudRateOf(args);
        string? cassette1 = Cassette1Of(args);
        string? cassette2 = args.String("cassette2");
        string?[] disks = args.ImagePaths("disks", "disk.nsi");
        string? diskController = DiskControllerOf(args, disks, model);
        bool northStar = diskController == AltairDebugTarget.NorthStar;
        bool doubleDensity = diskController == NorthStarDoubleDensity;
        bool helios = diskController == Helios;

        // The other personality modules, which have no source, are only dumps.
        LibraryRoms? library = LibraryRoms.For(args);
        bool isDump = args.String("rom") is not null || PersonalityOf(args).Label != Solos;
        (SolRoms roms, string personalityLabel, string? dumpFolder, bool sdkRoms) = library is null || isDump
            ? LoadRoms(LaunchRoms.WithoutSets(args), characterSet)
            : FromLibrary(args, library, model, characterSet);

        (byte[] cardProm, bool sdkCardProm) = (doubleDensity, northStar) switch
        {
            (false, false) => ([], false),
            _ when library is not null =>
                (library.Choose(args, doubleDensity ? "north-star-mds-a-d" : "north-star-mds-a").Read("boot"), false),
            (true, _) => LoadNorthStarDoubleDensityProm(args, dumpFolder),
            _ => LoadNorthStarProm(args, dumpFolder)
        };

        NorthStarDoubleDensityController? doubleDensityCard = doubleDensity
            ? new(cardProm, SolTiming.ClockHertz)
            : null;

        NorthStarController? northStarCard = northStar
            ? new(cardProm, SolTiming.ClockHertz)
            : null;

        int heliosUnits = disks.Length <= 2 ? 2 : Math.Min(HeliosController.MaximumUnits, (disks.Length + 1) & ~1);
        HeliosController? heliosCard = helios ? new(heliosUnits) : null;
        IS100Card? card = (IS100Card?)doubleDensityCard ?? (IS100Card?)northStarCard ?? heliosCard;

        SolConfiguration configuration = new()
        {
            Model = model,
            RamKilobytes = args.Int("ramKilobytes"),
            SenseSwitches = senseSwitches,
            BlankControlCharacters = args.Bool("blankControlCharacters") ?? false,
            ReverseVideo = args.Bool("reverseVideo") ?? false,
            Cursor = cursor,
            CharacterSet = characterSet,
            UpperCase = args.Bool("upperCase") ?? false,
            SerialBaudRate = serialBaudRate,
            SerialDataBits = args.Int("serialDataBits") ?? 8,
            SerialParity = parity,
            SerialStopBits = args.Int("serialStopBits") ?? 2,
            SerialHalfDuplex = args.Bool("serialHalfDuplex") ?? false
        };

        SolMachine machine = card is null ? new(configuration, roms) : new(configuration, roms, [card]);
        LaunchPrinter.Connect(args, machine.Parallel.Cable);

        if ((doubleDensityCard?.Drives ?? northStarCard?.Drives) is { } drives)
        {
            for (int drive = 0; drive < disks.Length; drive++)
            {
                if (disks[drive] is { } diskPath)
                {
                    LoadDisk(drives[drive], diskPath);
                }
            }
        }
        else if (heliosCard is not null)
        {
            for (int drive = 0; drive < disks.Length; drive++)
            {
                if (disks[drive] is { } diskPath)
                {
                    LoadHeliosDisk(heliosCard.Drives[drive], diskPath);
                }
            }
        }

        if (cassette1 is not null)
        {
            LoadTape(machine.Cassette1, cassette1);
        }

        if (cassette2 is not null)
        {
            LoadTape(machine.Cassette2, cassette2);
        }

        SolDebugTarget target = new(machine, personalityLabel)
        {
            FastCassette = args.Bool("fastCassette") ?? true,
            FastDisk = args.Bool("fastDisk") ?? true,
            Library = library,
            SdkRoms = sdkRoms,
            SdkCardProm = sdkCardProm
        };

        if (args.String("screen") is { } screen)
        {
            target.Screen = screen;
        }

        return target;
    }

    /// <summary>
    ///  Gets the <c>diskController</c> that a Sol-20 launch's disks imply when <c>diskController</c> is omitted.
    /// </summary>
    /// <param name="disks">The launch's <c>disks</c>.</param>
    /// <returns>
    ///  <see cref="Helios"/> when the first disk image is a Helios II <c>.raw</c> or zipped <c>.raw</c> file;
    ///  <see cref="NorthStarDoubleDensity"/> when any disk image is 179,200 bytes or more than three drives are
    ///  listed; otherwise <see cref="AltairDebugTarget.NorthStar"/> when any disk is named, or <see langword="null"/>
    ///  when empty.
    /// </returns>
    internal static string? ImpliedController(IEnumerable<string?> disks)
    {
        string? first = null;
        bool hasAny = false;
        bool hasDoubleDensity = false;
        int count = 0;
        foreach (string? disk in disks)
        {
            count++;
            if (disk is null) { continue; }
            first ??= disk;
            hasAny = true;
            if (DiskImageLengthOf(disk) == NorthStarDisk.DoubleDensityImageBytes)
            {
                hasDoubleDensity = true;
            }
        }

        if (first is not null && IsHeliosDiskPath(first))
        {
            return Helios;
        }

        if (hasDoubleDensity || count > NorthStarController.MaximumDrives)
        {
            return NorthStarDoubleDensity;
        }

        return hasAny ? AltairDebugTarget.NorthStar : null;
    }

    private static long? DiskImageLengthOf(string path)
    {
        if (PackedImage.LengthOf(path) is { } direct)
        {
            return direct;
        }

        if (!path.EndsWith(".zip", StringComparison.OrdinalIgnoreCase) || !File.Exists(path))
        {
            return null;
        }

        try
        {
            using System.IO.Compression.ZipArchive archive = System.IO.Compression.ZipFile.OpenRead(path);
            foreach (System.IO.Compression.ZipArchiveEntry entry in archive.Entries)
            {
                if (entry.Name.EndsWith(".nsi", StringComparison.OrdinalIgnoreCase))
                {
                    return entry.Length;
                }
            }
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
        {
            // Unreadable or corrupt archive; let launch report it.
        }

        return null;
    }

    /// <summary>
    ///  Gets the <c>diskController</c> that a Sol-20 launch's <c>disks</c> array implies when <c>diskController</c>
    ///  is omitted.
    /// </summary>
    /// <param name="disks">The launch's <c>disks</c> JSON array.</param>
    /// <returns>
    ///  <see cref="Helios"/>, <see cref="NorthStarDoubleDensity"/>, <see cref="AltairDebugTarget.NorthStar"/>, or
    ///  <see langword="null"/>.
    /// </returns>
    internal static string? ImpliedController(JsonArray disks) =>
        ImpliedController(
            disks.Select(disk => disk is JsonValue value && value.TryGetValue(out string? path) ? path : null));

    /// <summary>
    ///  Reports whether a path names a Helios II <c>.raw</c> image (or a <c>.zip</c> containing one <c>.raw</c> entry).
    /// </summary>
    /// <param name="path">The candidate disk image path.</param>
    /// <returns><see langword="true"/> when the path refers to a Helios II diskette image.</returns>
    internal static bool IsHeliosDiskPath(string path)
    {
        string plain = PackedImage.PlainPath(path);
        string extension = Path.GetExtension(plain);
        if (extension.Equals(".raw", StringComparison.OrdinalIgnoreCase))
        {
            if (!File.Exists(path))
            {
                return false;
            }

            try
            {
                using FileStream file = File.OpenRead(path);
                using Stream stream = path.EndsWith(".gz", StringComparison.OrdinalIgnoreCase)
                    ? new System.IO.Compression.GZipStream(file, System.IO.Compression.CompressionMode.Decompress)
                    : file;

                Span<byte> prefix = stackalloc byte[10];
                int read = 0;
                while (read < prefix.Length)
                {
                    int n = stream.Read(prefix[read..]);
                    if (n == 0)
                    {
                        break;
                    }

                    read += n;
                }

                return HeliosDiskCodec.IsHeliosRaw(prefix[..read]);
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
            {
                return false;
            }
        }

        if (!path.EndsWith(".zip", StringComparison.OrdinalIgnoreCase) || !File.Exists(path))
        {
            return false;
        }

        try
        {
            return HeliosDiskCodec.IsZippedHeliosRaw(File.ReadAllBytes(path));
        }
        catch (IOException)
        {
            return false;
        }
    }

    private static string? DiskControllerOf(JsonObject args, string?[] disks, SolModel model)
    {
        bool hasDiskPath = disks.Any(path => path is not null);
        string? controller = args["diskController"] switch
        {
            null => disks.Length > 0
                ? ImpliedController(disks) ?? AltairDebugTarget.NorthStar
                : null,
            JsonValue value when value.TryGetValue(out bool enabled) => enabled ? AltairDebugTarget.NorthStar : null,
            JsonValue value when value.TryGetValue(out string? name) => name switch
            {
                "" or "none" => null,
                AltairDebugTarget.NorthStar => AltairDebugTarget.NorthStar,
                NorthStarDoubleDensity => NorthStarDoubleDensity,
                Helios => Helios,
                _ => throw new ArgumentException(
                    $"diskController must be {AltairDebugTarget.NorthStar}, {NorthStarDoubleDensity}, {Helios} or none.")
            },
            _ => throw new ArgumentException(
                $"diskController must be {AltairDebugTarget.NorthStar}, {NorthStarDoubleDensity}, {Helios} or none.")
        };

        if (controller is null && hasDiskPath)
        {
            throw new ArgumentException(
                $"Disks need a disk controller (diskController: \"{AltairDebugTarget.NorthStar}\", "
                    + $"\"{NorthStarDoubleDensity}\" or \"{Helios}\").");
        }

        if (model == SolModel.Sol10 && controller is not null)
        {
            throw new ArgumentException("The Sol-10 has no S-100 slots for a disk controller.");
        }

        if (controller == NorthStarDoubleDensity && disks.Length > NorthStarDoubleDensityController.MaximumDrives)
        {
            throw new ArgumentException(
                $"The North Star MDS-A-D controller supports at most "
                    + $"{NorthStarDoubleDensityController.MaximumDrives} drives.");
        }

        if (controller == AltairDebugTarget.NorthStar && disks.Length > NorthStarController.MaximumDrives)
        {
            throw new ArgumentException(
                $"The North Star MDS-A controller supports at most {NorthStarController.MaximumDrives} drives.");
        }

        if (controller == Helios && disks.Length > HeliosController.MaximumUnits)
        {
            throw new ArgumentException(
                $"The Helios II controller supports at most {HeliosController.MaximumUnits} units.");
        }

        return controller;
    }

    private static (byte[] Prom, bool Sdk) LoadNorthStarDoubleDensityProm(JsonObject args, string? personalityFolder)
    {
        string mode = args.String("roms") ?? "auto";
        if (mode is not ("auto" or "sdk" or "dumps"))
        {
            throw new ArgumentException("roms must be auto, sdk or dumps.");
        }

        string? sdkRoms = args.FullPath("sdkRoms");
        if (mode == "sdk")
        {
            return (AltairSdkModules.AssembleNorthStarDoubleDensity(sdkRoms).Sections[0].Bytes.ToArray(), true);
        }

        List<string> folders = LaunchRoms.Folders(args, RomVariable, RomFolder, first: personalityFolder);
        foreach (string folder in folders)
        {
            bool named = LaunchRoms.IsNamed(args, RomVariable, folder);
            if (LaunchRoms.LoadFrom(folder, named, TryReadNorthStarDoubleDensityDump) is { } prom)
            {
                return (prom, false);
            }
        }

        if (mode == "dumps")
        {
            throw new MissingRomsException(
                $"roms is dumps, but North Star's MDS-A-D boot PROM ({NorthStarDoubleDensityDump} or "
                    + $"{NorthStarDoubleDensityPartDump}) is missing; set romDirectory or {RomVariable}.");
        }

        return (AltairSdkModules.AssembleNorthStarDoubleDensity(sdkRoms).Sections[0].Bytes.ToArray(), true);
    }

    private static byte[]? TryReadNorthStarDoubleDensityDump(string folder)
    {
        string? found = FindDumpInsensitive(folder, NorthStarDoubleDensityDump, s_northStarDoubleDensitySubfolders)
            ?? FindDumpInsensitive(folder, NorthStarDoubleDensityPartDump, s_northStarDoubleDensitySubfolders);

        if (found is null)
        {
            return null;
        }

        byte[] bytes = ReadBytes(found, "North Star MDS-A-D boot PROM");
        if (bytes.Length != NorthStarDoubleDensityController.PromSize)
        {
            throw new ArgumentException(
                $"The North Star MDS-A-D boot PROM {found} is {bytes.Length} bytes, not "
                    + $"{NorthStarDoubleDensityController.PromSize}.");
        }

        return bytes;
    }

    private static (byte[] Prom, bool Sdk) LoadNorthStarProm(JsonObject args, string? personalityFolder)
    {
        string mode = args.String("roms") ?? "auto";
        if (mode is not ("auto" or "sdk" or "dumps"))
        {
            throw new ArgumentException("roms must be auto, sdk or dumps.");
        }

        string? sdkRoms = args.FullPath("sdkRoms");
        if (mode == "sdk")
        {
            return (AltairSdkModules.AssembleNorthStar(sdkRoms).Sections[0].Bytes.ToArray(), true);
        }

        List<string> folders = LaunchRoms.Folders(args, RomVariable, RomFolder, first: personalityFolder);
        foreach (string folder in folders)
        {
            bool named = LaunchRoms.IsNamed(args, RomVariable, folder);
            if (LaunchRoms.LoadFrom(folder, named, TryReadNorthStarDump) is { } prom)
            {
                return (prom, false);
            }
        }

        if (mode == "dumps")
        {
            throw new MissingRomsException(
                $"roms is dumps, but North Star's boot PROM ({NorthStarDump} or {MdcA4Folder}/{MdcA4HighHalf} + "
                    + $"{MdcA4LowHalf}) is missing; set romDirectory or {RomVariable}.");
        }

        return (AltairSdkModules.AssembleNorthStar(sdkRoms).Sections[0].Bytes.ToArray(), true);
    }

    private static byte[]? TryReadNorthStarDump(string folder)
    {
        if (FindDumpInsensitive(folder, NorthStarDump, s_northStarSubfolders) is { } combined)
        {
            byte[] bytes = ReadBytes(combined, "North Star boot PROM");
            if (bytes.Length != NorthStarController.PromSize)
            {
                throw new ArgumentException(
                    $"The North Star boot PROM {combined} is {bytes.Length} bytes, not "
                        + $"{NorthStarController.PromSize}.");
            }

            return bytes;
        }

        string? highPath = FindDumpInsensitive(folder, MdcA4HighHalf, s_northStarSubfolders);
        string? lowPath = FindDumpInsensitive(folder, MdcA4LowHalf, s_northStarSubfolders);
        if (highPath is null && lowPath is null)
        {
            return null;
        }

        if (highPath is null || lowPath is null)
        {
            throw new ArgumentException(
                $"Both {MdcA4HighHalf} and {MdcA4LowHalf} are required to load the MDC-A4 boot PROM from {folder}.");
        }

        byte[] high = ReadBytes(highPath, "MDC-A4 high-nibble boot PROM");
        byte[] low = ReadBytes(lowPath, "MDC-A4 low-nibble boot PROM");
        if (high.Length != NorthStarController.PromSize || low.Length != NorthStarController.PromSize)
        {
            throw new ArgumentException(
                $"Each MDC-A4 boot PROM half must be {NorthStarController.PromSize} bytes "
                    + $"({MdcA4HighHalf}: {high.Length}, {MdcA4LowHalf}: {low.Length}).");
        }

        byte[] prom = new byte[NorthStarController.PromSize];
        for (int index = 0; index < NorthStarController.PromSize; index++)
        {
            // MDC-A4 PROM sockets invert address lines A0-A7 and split each byte across two 4-bit PROMs.
            prom[index] = (byte)(((high[255 - index] & 0x0F) << 4) | (low[255 - index] & 0x0F));
        }

        return prom;
    }

    private static SolModel ModelOf(JsonObject args) => (args.String("model") ?? "").ToLowerInvariant() switch
    {
        "" or "sol20" or "sol-20" or "20" => SolModel.Sol20,
        "sol10" or "sol-10" or "10" => SolModel.Sol10,
        _ => throw new ArgumentException("model must be sol20 or sol10.")
    };

    private static SolCharacterSet CharacterSetOf(JsonObject args) =>
        (args.String("characterSet") ?? "").ToLowerInvariant() switch
        {
            "" or "6574" => SolCharacterSet.Mcm6574,
            "6575" => SolCharacterSet.Mcm6575,
            _ => throw new ArgumentException("characterSet must be 6574 or 6575.")
        };

    private static SolCursorMode CursorOf(JsonObject args) => (args.String("cursor") ?? "").ToLowerInvariant() switch
    {
        "" or "solid" => SolCursorMode.Solid,
        "blinking" => SolCursorMode.Blinking,
        "none" => SolCursorMode.None,
        _ => throw new ArgumentException("cursor must be solid, blinking or none.")
    };

    private static SolSerialParity ParityOf(JsonObject args) =>
        (args.String("serialParity") ?? "").ToLowerInvariant() switch
        {
            "" or "none" => SolSerialParity.None,
            "even" => SolSerialParity.Even,
            "odd" => SolSerialParity.Odd,
            _ => throw new ArgumentException("serialParity must be none, even or odd.")
        };

    private static byte SenseSwitchesOf(JsonObject args)
    {
        int? sense = args.Int("senseSwitches");
        int? switches = args.Int("switches");
        if (sense is not null && switches is not null && sense != switches)
        {
            throw new ArgumentException("senseSwitches and switches cannot specify different values.");
        }

        int value = sense ?? switches ?? 0xFF;
        return value is >= 0 and <= 0xFF
            ? (byte)value
            : throw new ArgumentException("senseSwitches must be 0 to 255.");
    }

    private static int SerialBaudRateOf(JsonObject args)
    {
        int? baud = args.Int("baudRate");
        int? serialBaud = args.Int("serialBaudRate");
        if (baud is not null && serialBaud is not null && baud != serialBaud)
        {
            throw new ArgumentException("baudRate and serialBaudRate cannot specify different values.");
        }

        return serialBaud ?? baud ?? 9600;
    }

    private static string? Cassette1Of(JsonObject args)
    {
        string? cassette = args.String("cassette");
        string? cassette1 = args.String("cassette1");
        if (cassette is not null && cassette1 is not null)
        {
            bool same = string.Equals(
                Path.GetFullPath(cassette),
                Path.GetFullPath(cassette1),
                LaunchMedia.PathComparison);

            if (!same)
            {
                throw new ArgumentException("cassette and cassette1 cannot specify different files.");
            }
        }

        return cassette1 ?? cassette;
    }

    private static (SolRoms Roms, string Label, string? DumpFolder, bool SdkRoms) LoadRoms(
        JsonObject args,
        SolCharacterSet characterSet)
    {
        if (args.String("rom") is { } explicitRom)
        {
            string? mode = args.String("roms");
            if (mode is not (null or "auto" or "sdk" or "dumps"))
            {
                throw new ArgumentException("roms must be auto, sdk or dumps.");
            }

            if (mode == "sdk")
            {
                throw new ArgumentException(
                    "rom names a dump, and roms is sdk: drop rom, or set roms to auto or dumps.");
            }

            bool isDirectPath = File.Exists(explicitRom)
                || Path.IsPathFullyQualified(explicitRom)
                || explicitRom.Contains('/', StringComparison.Ordinal)
                || explicitRom.Contains('\\', StringComparison.Ordinal);

            if (isDirectPath)
            {
                if (!File.Exists(explicitRom))
                {
                    throw new MissingRomsException($"The personality ROM {explicitRom} does not exist.");
                }

                string full = Path.GetFullPath(explicitRom);
                byte[] personality = ReadBytes(full, "personality ROM");
                string? dumpFolder = Path.GetDirectoryName(full);
                string explicitLabel = Path.GetFileNameWithoutExtension(full).ToUpperInvariant();
                SolRoms directRoms = CreateRoms(personality, LoadCharacterGenerator(args, characterSet, dumpFolder));
                return (directRoms, explicitLabel, dumpFolder, false);
            }

            string namedLabel = Path.GetFileNameWithoutExtension(explicitRom).ToUpperInvariant();
            string[] explicitNames = [explicitRom];
            (SolRoms chosenRoms, string? chosenFolder) = LaunchRoms.Choose(
                args,
                RomVariable,
                RomFolder,
                dumps => LaunchRoms.Load(
                    () => CreateRoms(
                        ReadPersonalityDump(dumps, explicitNames, namedLabel),
                        LoadCharacterGenerator(args, characterSet, dumps)),
                    $"the personality ROM {explicitRom}"),
                () => throw MissingPersonality(explicitNames, namedLabel));

            return (chosenRoms, namedLabel, chosenFolder, false);
        }

        (string[] names, string label) = PersonalityOf(args);
        bool isSolos = label == Solos;
        if (!isSolos && args.String("roms") == "sdk")
        {
            throw new ArgumentException(
                $"roms is sdk, and only SOLOS has an SDK source ({label} needs a dump).");
        }

        (SolRoms roms, string? folder) = LaunchRoms.Choose(
            args,
            RomVariable,
            RomFolder,
            dumps => LaunchRoms.Load(
                () => CreateRoms(
                    ReadPersonalityDump(dumps, names, label),
                    LoadCharacterGenerator(args, characterSet, dumps)),
                $"the {label} personality ROM ({string.Join(" or ", names)})"),
            isSolos
                ? () => CreateRoms(
                    SolSdkModules.AssembleSolos(args.FullPath("sdkRoms")).Sections[0].Bytes,
                    LoadCharacterGenerator(args, characterSet, dumpFolder: null))
                : () => throw MissingPersonality(names, label));

        return (roms, label, folder, folder is null);
    }

    private const string Solos = "SOLOS";

    private static (SolRoms Roms, string Label, string? DumpFolder, bool SdkRoms) FromLibrary(
        JsonObject args,
        LibraryRoms library,
        SolModel model,
        SolCharacterSet characterSet)
    {
        RomSelection board = library.Choose(args, model == SolModel.Sol10 ? "sol10" : "sol20");
        string name = board.Chips[0].Rom?.Title ?? board.Chips[0].Name ?? "none";
        string label = name.StartsWith(Solos, StringComparison.Ordinal) ? Solos : name;
        return (
            CreateRoms(board.Read("personality"), LoadCharacterGenerator(args, characterSet, dumpFolder: null)),
            label,
            null,
            false);
    }

    private static SolRoms CreateRoms(ReadOnlyMemory<byte> personality, ReadOnlyMemory<byte> characterGenerator)
    {
        SolRoms roms = new()
        {
            Personality = personality,
            CharacterGenerator = characterGenerator
        };

        roms.Validate();
        return roms;
    }

    private static (string[] Names, string Label) PersonalityOf(JsonObject args) =>
        (args.String("personality") ?? "").ToLowerInvariant() switch
        {
            "" or "solos" => (["solos.bin", "4.1_s3.bin"], Solos),
            "consol" => (["consol.bin"], "CONSOL"),
            "bootload" => (["bootload.bin"], "BOOTLOAD"),
            "dpmon" => (["dpmon.bin"], "DPMON"),
            _ => throw new ArgumentException("personality must be solos, consol, bootload or dpmon.")
        };

    private static byte[] ReadPersonalityDump(string folder, string[] names, string label)
    {
        string path = FindDump(folder, names)
            ?? throw new MissingRomsException(
                $"The {label} personality ROM is missing from {folder}; "
                    + $"romDirectory needs {string.Join(" or ", names)}.");

        return ReadBytes(path, "personality ROM");
    }

    private static MissingRomsException MissingPersonality(string[] names, string label) =>
        new($"The {label} personality ROM ({string.Join(" or ", names)}) is required; "
            + $"set romDirectory or {RomVariable}, or pass rom.");

    private static ReadOnlyMemory<byte> LoadCharacterGenerator(
        JsonObject args,
        SolCharacterSet characterSet,
        string? dumpFolder)
    {
        if (args.FullPath("characterGenerator") is { } explicitPath)
        {
            if (!File.Exists(explicitPath))
            {
                throw new ArgumentException($"The character generator ROM {explicitPath} does not exist.");
            }

            return ReadBytes(explicitPath, "character generator ROM");
        }

        if (dumpFolder is null) { return default; }
        string name = characterSet == SolCharacterSet.Mcm6575 ? "6575.bin" : "6574.bin";
        string? found = FindDump(dumpFolder, [name]);
        return found is null ? default : ReadBytes(found, "character generator ROM");
    }

    private static string? FindDump(string folder, IReadOnlyList<string> names)
    {
        foreach (string name in names)
        {
            string direct = Path.Join(folder, name);
            if (File.Exists(direct)) { return direct; }
            foreach (string subfolder in s_subfolders)
            {
                string nested = Path.Join(folder, subfolder, name);
                if (File.Exists(nested)) { return nested; }
            }
        }

        return null;
    }

    private static string? FindDumpInsensitive(string folder, string name, IReadOnlyList<string> subfolders)
    {
        if (FindFileInsensitive(folder, name) is { } direct)
        {
            return direct;
        }

        foreach (string subfolder in subfolders)
        {
            string nestedFolder = Path.Join(folder, subfolder);
            if (FindFileInsensitive(nestedFolder, name) is { } nested)
            {
                return nested;
            }
        }

        return null;
    }

    private static string? FindFileInsensitive(string folder, string name)
    {
        if (!Directory.Exists(folder))
        {
            return null;
        }

        string exact = Path.Join(folder, name);
        if (File.Exists(exact))
        {
            return exact;
        }

        foreach (string candidate in Directory.EnumerateFiles(folder))
        {
            if (string.Equals(Path.GetFileName(candidate), name, StringComparison.OrdinalIgnoreCase))
            {
                return candidate;
            }
        }

        return null;
    }

    private static byte[] ReadBytes(string path, string what)
    {
        try
        {
            return File.ReadAllBytes(path);
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            throw new ArgumentException($"The {what} {path} cannot be read: {exception.Message}", exception);
        }
    }
}
