// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Coco;
using Retrocore.Machines.Devices;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

// The Dragon 32: its launch, and what its hardware rows say in place of the Color Computer's.
internal sealed partial class CocoDebugTarget
{
    private const string DragonRomVariable = "RETROCORE_DRAGON_ROMS";
    private const string DragonRomFolder = "dragon-roms/extract";

    // The launch options that fit the Color Computer alone.
    private static readonly string[] s_cocoOptions =
    [
        "colorBasic", "extendedBasic", "diskBasic", "lowercase", "artifacts", "monitor", "gime", "diskController", "rs232Pak",
        "multiPak", "serialCable", "serialBaud"
    ];

    /// <summary>
    ///  Launches a Dragon from a launch request's arguments.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Its BASIC is MAME's dump, <c>d32.rom</c>, in <c>romDirectory</c>, <c>RETROCORE_DRAGON_ROMS</c> or the cache's
    ///   <c>dragon-roms/extract</c>, or the <c>dragon32</c> folder in one of them. The SDK has no source for it yet, so
    ///   there is no build to fall back to.
    ///  </para>
    /// </remarks>
    /// <param name="args">The arguments.</param>
    /// <returns>The target, reset.</returns>
    /// <exception cref="ArgumentException">An argument is invalid, or the ROM is missing.</exception>
    private static CocoDebugTarget LaunchDragon(JsonObject args)
    {
        if (args.String("model") is { } model and not "dragon32")
        {
            throw new ArgumentException($"model must be dragon32, not {model}.");
        }

        // A setting at false is one left out.
        if (s_cocoOptions.FirstOrDefault(option => args[option] is { } value
            && !(value is JsonValue given && given.TryGetValue(out bool fitted) && !fitted)) is { } coco)
        {
            throw new ArgumentException($"{coco} is a Color Computer option; the Dragon has none.");
        }

        if (args.ImagePaths("disks", "game.vdk").Any(path => path is not null))
        {
            throw new ArgumentException("The Dragon has no disk controller here yet.");
        }

        CocoConfiguration configuration = new()
        {
            Model = CocoModel.Dragon32,
            RamKilobytes = args.Int("ramKilobytes"),
            Cpu = CpuVariant(args)
        };

        return Finish(args, configuration, DragonRoms(args), disk: null, disks: [], rs232Rom: null, layout: null);
    }

    /// <summary>
    ///  Says why a Dragon's launch would find no ROM. Another fault, such as one of the wrong size, is still an exception.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The reason, without its full stop, or null when the ROM is there.</returns>
    /// <exception cref="ArgumentException">An argument is wrong or the dump cannot be read.</exception>
    internal static string? MissingDragonRoms(JsonObject args)
    {
        try
        {
            DragonRoms(args);
            return null;
        }
        catch (MissingRomsException exception)
        {
            return exception.Message.TrimEnd('.');
        }
    }

    private static CocoRoms DragonRoms(JsonObject args) => LaunchRoms.Choose(
        args,
        DragonRomVariable,
        DragonRomFolder,
        dumps => LaunchRoms.Load(() => CocoRoms.Load(CocoModel.Dragon32, dumps), "MAME's dragon32 set"),
        () => throw new MissingRomsException(
            $"The Dragon's BASIC has no SDK build yet: set romDirectory or {DragonRomVariable} to the folder of MAME's "
                + $"dragon32 set, or put it in the cache's {DragonRomFolder}.")).Roms;

    // The ROM in a cartridge image: all of it, or what follows a .dgn file's header.
    private static ReadOnlySpan<byte> PackRom(ReadOnlySpan<byte> image, string format) =>
        format == DragonCartridgeFile.Format ? DragonCartridgeFile.Rom(image) : image;

    private List<HardwareRow> DragonHardware()
    {
        CocoConfiguration configuration = _machine.Configuration;
        OutputDevice printer = (_machine.Bus.Printer ?? throw new InvalidOperationException("A Dragon has a printer port.")).Device;
        return
        [
            new("model", "Dragon", ModelName, "The launch's model: dragon32."),
            new(
                "cpu",
                "Processor",
                $"{CpuNumber}E at 0.889 MHz",
                "The launch's cpu option: 6809 or 6309. The rate is doubled by the SAM's fast rate."),
            new(
                "rom",
                "ROM",
                "Dragon 32 BASIC",
                "MAME's dump, d32.rom, from romDirectory, RETROCORE_DRAGON_ROMS or the cache's dragon-roms/extract."),
            new("memory", "Memory", $"{configuration.RamBytes / 1024} KB", "The launch's ramKilobytes option: 32 or 64 KB."),
            new("video", "Video", "MC6847 VDG, PAL", "50 fields a second of 312 lines, with no artifact colors."),
            new("cassette", "Cassette", "Cassette recorder", "The cassette port, at 1500 baud.", [_machine.Cassette.Id]),
            new(
                "cartridge",
                "Cartridge",
                CartridgeText(disk: null),
                "The launch's cartridge: a ROM image, or a .dgn file.",
                [CartridgeSlotIds.Cartridge]),
            new(
                "printer",
                "Printer",
                "Parallel printer",
                "The Centronics port. It sends to a file named with Record, and holds what it gets until there is one.",
                [printer.Id])
        ];
    }
}
