// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.OhioScientific;
using System.Text.Json.Nodes;

namespace Retrocore.Debug;

/// <summary>
///  Creates Model 400 debug targets from launch options.
/// </summary>
internal static class Osi400DebugTargetFactory
{
    /// <summary>
    ///  Creates a Model 400 target for the selected CPU.
    /// </summary>
    /// <param name="args">The launch arguments.</param>
    /// <returns>The selected CPU's target.</returns>
    internal static IOsi400DebugTarget Launch(JsonObject args)
    {
        string model = args.String("model")?.ToLowerInvariant() ?? "412a";
        return model switch
        {
            "412a" or "414a" => Launch6502(args),
            "413a" or "415a" => Launch6800(args),
            _ => throw new ArgumentException("model must be 412A, 414A, 413A or 415A.")
        };
    }

    /// <summary>
    ///  Creates the 6502-based Model 400 target.
    /// </summary>
    /// <param name="args">The launch arguments.</param>
    /// <returns>The 6502 target at its reset handler.</returns>
    internal static Osi400DebugTarget Launch6502(JsonObject args)
    {
        Osi400Configuration configuration = Configuration(args);
        string monitor = args.String("monitor") ?? "65A";
        (string source, string folder) = monitor.ToLowerInvariant() switch
        {
            "65a" => (Osi400SdkModules.Monitor65ASource, "Osi"),
            "replacement" => (Osi400SdkModules.MonitorSource, "OhioScientific"),
            string name => throw new ArgumentException($"6502 monitor must be 65A or replacement, not '{name}'.")
        };

        byte[] image = Monitor(args, "Mos6502", 0xFE00, source, folder, EmptySymbols);
        Osi400Machine machine = new(configuration, new Osi400Roms(image, Upper(args)));
        machine.Run(7);
        return new(machine, source, folder, 0xFE00);
    }

    private static Osi400M6800DebugTarget Launch6800(JsonObject args)
    {
        Osi400Configuration configuration = Configuration(args);
        string monitor = args.String("monitor") ?? "68A2";
        (string source, string folder, int origin, IReadOnlyDictionary<string, long> symbols) = monitor.ToLowerInvariant() switch
        {
            "68a2" => (Osi400SdkModules.Monitor68ASource, "Osi", 0xFF00, EmptySymbols),
            "68a8k" => (Osi400SdkModules.Monitor68ASource, "Osi", 0xFE00, PageFeSymbols),
            string name => throw new ArgumentException($"6800 monitor must be 68A2 or 68A8K, not '{name}'.")
        };

        byte[] image = Monitor(args, "M6800", origin, source, folder, symbols);
        Osi400M6800Machine machine = new(configuration, new Osi400Roms(image, Upper(args)));
        for (int cycle = 0; cycle < 16 && !machine.Processor.IsInstructionBoundary; cycle++) { machine.StepCycle(); }
        if (!machine.Processor.IsInstructionBoundary)
        {
            throw new InvalidOperationException("The MC6800 did not reach an instruction boundary during reset.");
        }

        return new(machine, source, folder, origin, symbols);
    }

    private static Osi400Configuration Configuration(JsonObject args) => new()
    {
        BaudRate = args.Int("baudRate") ?? 9600,
        Pia = args.Bool("pia") ?? false
    };

    private static byte[] Monitor(
        JsonObject args,
        string cpu,
        int origin,
        string sourceName,
        string folder,
        IReadOnlyDictionary<string, long> symbols)
    {
        if (args.String("monitorRom") is { } path)
        {
            byte[] image = File.ReadAllBytes(path);
            if (image.Length != Osi400Roms.PromSize)
            {
                throw new ArgumentException("monitorRom must be a 256-byte PROM.");
            }

            return image;
        }

        string source = SourcePath(args.String("sdkRoms"), folder, sourceName);
        byte[] assembled = Osi400SdkModules.AssembleMonitor(source, cpu, origin, symbols).Sections[0].Bytes.ToArray();
        if (assembled.Length != Osi400Roms.PromSize)
        {
            throw new InvalidDataException($"{sourceName} must assemble to a 256-byte PROM.");
        }

        return assembled;
    }

    private static byte[] Upper(JsonObject args)
    {
        if (args.String("upperRom") is not { } path) { return []; }
        byte[] image = File.ReadAllBytes(path);
        if (image.Length != Osi400Roms.PromSize)
        {
            throw new ArgumentException("upperRom must be a 256-byte PROM.");
        }

        return image;
    }

    private static string SourcePath(string? directory, string folder, string source)
    {
        string root = directory is null ? SdkModules.RomDirectory : Path.GetFullPath(directory);
        string direct = Path.Join(root, source);
        return File.Exists(direct) ? direct : Path.Join(root, folder, source);
    }

    private static IReadOnlyDictionary<string, long> EmptySymbols { get; } = new Dictionary<string, long>();

    private static IReadOnlyDictionary<string, long> PageFeSymbols { get; } = new Dictionary<string, long>
    {
        ["MONITOR_PAGE"] = 0xFE
    };
}
