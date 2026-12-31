// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Sol;
using Retrocore.Media;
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

    private static readonly string[] s_subfolders = ["sol20"];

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

        (SolRoms roms, string personalityLabel) = LoadRoms(args, characterSet);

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

        SolMachine machine = new(configuration, roms);
        LaunchPrinter.Connect(args, machine.Parallel.Cable);

        if (cassette1 is not null)
        {
            (LevelTape tape, string full) = TapeMedia.LoadLevels(cassette1);
            machine.Cassette1.Play(tape, full);
        }

        if (cassette2 is not null)
        {
            (LevelTape tape, string full) = TapeMedia.LoadLevels(cassette2);
            machine.Cassette2.Play(tape, full);
        }

        SolDebugTarget target = new(machine, personalityLabel)
        {
            FastCassette = args.Bool("fastCassette") ?? true
        };

        if (args.String("screen") is { } screen)
        {
            target.Screen = screen;
        }

        return target;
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

    private static (SolRoms Roms, string Label) LoadRoms(JsonObject args, SolCharacterSet characterSet)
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
                return (directRoms, explicitLabel);
            }

            string namedLabel = Path.GetFileNameWithoutExtension(explicitRom).ToUpperInvariant();
            string[] explicitNames = [explicitRom];
            (SolRoms chosenRoms, _) = LaunchRoms.Choose(
                args,
                RomVariable,
                RomFolder,
                dumps => LaunchRoms.Load(
                    () => CreateRoms(
                        ReadPersonalityDump(dumps, explicitNames, namedLabel),
                        LoadCharacterGenerator(args, characterSet, dumps)),
                    $"the personality ROM {explicitRom}"),
                () => throw MissingPersonality(explicitNames, namedLabel));

            return (chosenRoms, namedLabel);
        }

        (string[] names, string label) = PersonalityOf(args);
        bool isSolos = label == "SOLOS";
        if (!isSolos && args.String("roms") == "sdk")
        {
            throw new ArgumentException(
                $"roms is sdk, and only SOLOS has an SDK source ({label} needs a dump).");
        }

        (SolRoms roms, _) = LaunchRoms.Choose(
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

        return (roms, label);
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
            "" or "solos" => (["solos.bin", "4.1_s3.bin"], "SOLOS"),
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
