// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using System.Text.Json.Nodes;
using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.AtariST;

namespace Retrocore.Tests;

/// <summary>
///  The SDK's source of TOS, <c>Tos.asm</c>, assembles to the ROM of each version that it has, and an ST, a Mega ST, a
///  STacy and an STE start with it without any dump.
/// </summary>
[TestClass]
public sealed class StTosSourceTests
{
    private const string Hash104 = "1D08153C15F3E9C010CE9FDD172E082854F31BC5F35D558843F3ED409E9C52F1";
    private const string Hash106 = "D6739EB320C1862A813418BE95403E9166645C4AF74B3176A5483CA8B48E4231";
    private const string Hash162 = "C0C2CF6668F08F0DDFE8558D33A68896363322E4530062C584EA2C64067D5FFB";

    /// <summary>
    ///  The source assembles to the ROM of each version: 192K at $FC0000, or from 1.06 on 256K at $E00000.
    /// </summary>
    /// <param name="version">The version.</param>
    /// <param name="origin">Where the ROM is.</param>
    /// <param name="size">The ROM's size.</param>
    /// <param name="hash">The ROM's SHA-256.</param>
    [TestMethod]
    [DataRow("1.04", 0xFC_0000, 0x3_0000, Hash104)]
    [DataRow("1.06", 0xE0_0000, 0x4_0000, Hash106)]
    [DataRow("1.62", 0xE0_0000, 0x4_0000, Hash162)]
    public void SourceMatchesTheRom(string version, int origin, int size, string hash)
    {
        AssemblyResult result =
            StSdkModules.AssembleTos(StSdkModules.SourcePath(directory: null, StSdkModules.TosSource), version);

        result.Sections[0].Origin.Should().Be(origin);
        result.Sections[0].Bytes.Length.Should().Be(size);
        Convert.ToHexString(SHA256.HashData(result.Sections[0].Bytes.Span)).Should().Be(hash);
    }

    /// <summary>
    ///  With the dump present, the source is byte for byte the ROM.
    /// </summary>
    /// <param name="version">The version.</param>
    /// <param name="dump">The dump's name, with its set's folder.</param>
    [TestMethod]
    [DataRow("1.04", "st/tos104.bin")]
    [DataRow("1.06", "ste/tos106.bin")]
    [DataRow("1.62", "ste/tos162.bin")]
    public void SourceMatchesTheDump(string version, string dump) =>
        StSdkModules.BuildTos(directory: null, version).Should().Equal(StRoms.LoadDumpOrSkip(dump));

    /// <summary>
    ///  With <c>roms</c> <c>sdk</c>, the models start with the builds of their versions and set themselves up.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="tos">The TOS, the model's default or another one.</param>
    /// <param name="hash">The ROM's SHA-256.</param>
    [TestMethod]
    [DataRow("st", "1.04", Hash104)]
    [DataRow("megast", "1.04", Hash104)]
    [DataRow("stacy", "1.04", Hash104)]
    [DataRow("ste", "1.62", Hash162)]
    [DataRow("ste", "1.06", Hash106)]
    public void StartsWithoutDumps(string model, string tos, string hash)
    {
        JsonObject args = Arguments("model", model);
        if (tos == "1.06") { args["tos"] = tos; }
        StDebugTarget target = StDebugTarget.Launch(args);
        target.Hardware().Single(row => row.Id == "rom").Value.Should().Be($"TOS {tos}");
        StMachine machine = target.Machine;
        Convert.ToHexString(SHA256.HashData(ReadRom(machine))).Should().Be(hash);
        machine.RunTo(3 * StMachine.ClocksPerSecond);
        StMemoryController memory = machine.Bus.MemoryController;
        memory.VideoBase.Should().Be((uint)memory.Ram.Length - 0x8000);
        machine.Processor.IsHalted.Should().BeFalse();
    }

    /// <summary>
    ///  The SDK has no other version of TOS, and none for the Mega STE.
    /// </summary>
    [TestMethod]
    public void OtherVersionsNeedTheirDumps()
    {
        Refuses("tos", "1.02", "The Atari ST's TOS 1.02 needs its ROM, which the SDK can't build*");
        Refuses("model", "megaste", "The Atari Mega STE's TOS 2.06 needs its ROM, which the SDK can't build*");

        static void Refuses(string option, string value, string message) =>
            ((Action)(() => StDebugTarget.Launch(Arguments(option, value)))).Should().Throw<ArgumentException>()
                .WithMessage(message);
    }

    /// <summary>
    ///  A machine with a TOS that the SDK has shows the source where the 68000 starts, and knows the system's variables.
    ///  With TOS 1.02 there are only those.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="tos">The TOS.</param>
    /// <param name="source">The source's file name, or null without one.</param>
    [TestMethod]
    [DataRow("st", "1.04", "Tos.Start.asm")]
    [DataRow("ste", "1.06", "Tos.Start.asm")]
    [DataRow("ste", "1.62", "Tos.Start.asm")]
    [DataRow("st", "1.02", null)]
    public void TheDebuggerShowsTheSource(string model, string tos, string? source)
    {
        StRoms.LoadOrSkip($"{model}/tos{tos.Replace(".", "", StringComparison.Ordinal)}.bin");
        using DapTestClient client = new();
        client.Request("initialize", []);
        JsonObject launch = [];
        launch["machine"] = "atarist";
        launch["model"] = model;
        launch["tos"] = tos;
        launch["romDirectory"] = StRoms.Directory;
        launch["sound"] = "off";
        launch["controllers"] = false;
        launch["stopOnEntry"] = true;
        client.Request("launch", launch);
        client.Request("configurationDone", []);
        client.Event("stopped");
        JsonNode? frame = client.Request("stackTrace", new() { ["threadId"] = 1 })["stackFrames"]?[0];
        Path.GetFileName(frame?["source"]?["path"]?.GetValue<string>()).Should().Be(source);
        JsonNode? clock = client.Request("evaluate", new() { ["expression"] = "_frclock", ["context"] = "watch" });
        clock?["result"]?.GetValue<string>().Should().StartWith("$");
    }

    private static JsonObject Arguments(string option, string value) => new()
    {
        ["roms"] = "sdk",
        ["sound"] = "off",
        ["controllers"] = false,
        [option] = value
    };

    private static byte[] ReadRom(StMachine machine)
    {
        byte[] rom = new byte[machine.Model.TosSize];
        uint origin = machine.Model.IsEnhanced ? 0xE0_0000u : 0xFC_0000u;
        for (int i = 0; i < rom.Length; i++) { rom[i] = machine.Bus.Peek(origin + (uint)i); }
        return rom;
    }
}
