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
///  The SDK's source of TOS 1.04, <c>Tos.asm</c>, assembles to the ROM, and an ST, a Mega ST and a STacy start with it
///  without any dump.
/// </summary>
[TestClass]
public sealed class StTosSourceTests
{
    private const string SourceHash = "1D08153C15F3E9C010CE9FDD172E082854F31BC5F35D558843F3ED409E9C52F1";

    /// <summary>
    ///  The source assembles to the ROM's 192K at $FC0000.
    /// </summary>
    [TestMethod]
    public void SourceMatchesTheRom()
    {
        AssemblyResult result = Assemble();
        result.Sections[0].Origin.Should().Be(StSdkModules.TosOrigin);
        result.Sections[0].Bytes.Length.Should().Be(StSdkModules.TosSize);
        Convert.ToHexString(SHA256.HashData(result.Sections[0].Bytes.Span)).Should().Be(SourceHash);
    }

    /// <summary>
    ///  With the dump present, the source is byte for byte the ROM.
    /// </summary>
    [TestMethod]
    public void SourceMatchesTheDump() =>
        StSdkModules.BuildTos(directory: null).Should().Equal(StRoms.LoadDumpOrSkip("st/tos104.bin"));

    /// <summary>
    ///  With <c>roms</c> <c>sdk</c>, the models that TOS 1.04 is for start with the build and set themselves up.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow(data: "st")]
    [DataRow(data: "megast")]
    [DataRow(data: "stacy")]
    public void StartsWithoutDumps(string model)
    {
        StDebugTarget target = StDebugTarget.Launch(Arguments("model", model));
        target.Hardware().Single(row => row.Id == "rom").Value.Should().Be("TOS 1.04");
        StMachine machine = target.Machine;
        Convert.ToHexString(SHA256.HashData(ReadRom(machine))).Should().Be(SourceHash);
        machine.RunTo(3 * StMachine.ClocksPerSecond);
        StMemoryController memory = machine.Bus.MemoryController;
        memory.VideoBase.Should().Be((uint)memory.Ram.Length - 0x8000);
        machine.Processor.IsHalted.Should().BeFalse();
    }

    /// <summary>
    ///  The SDK has no other version of TOS, and none for the STE and the Mega STE.
    /// </summary>
    [TestMethod]
    public void OtherVersionsNeedTheirDumps()
    {
        Refuses("tos", "1.02", "The Atari ST's TOS 1.02 needs its ROM, which the SDK can't build*");
        Refuses("model", "ste", "The Atari STE's TOS 1.62 needs its ROM, which the SDK can't build*");
        Refuses("model", "megaste", "The Atari Mega STE's TOS 2.06 needs its ROM, which the SDK can't build*");

        static void Refuses(string option, string value, string message) =>
            ((Action)(() => StDebugTarget.Launch(Arguments(option, value)))).Should().Throw<ArgumentException>()
                .WithMessage(message);
    }

    /// <summary>
    ///  An ST with TOS 1.04 shows the source where the 68000 starts, and knows the system's variables. With TOS
    ///  1.02 there are only those.
    /// </summary>
    /// <param name="tos">The TOS.</param>
    /// <param name="source">The source's file name, or null without one.</param>
    [TestMethod]
    [DataRow("1.04", "Tos.Start.asm")]
    [DataRow("1.02", null)]
    public void TheDebuggerShowsTheSource(string tos, string? source)
    {
        StRoms.LoadOrSkip($"st/tos{tos.Replace(".", "", StringComparison.Ordinal)}.bin");
        using DapTestClient client = new();
        client.Request("initialize", []);
        JsonObject launch = [];
        launch["machine"] = "atarist";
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
        byte[] rom = new byte[StSdkModules.TosSize];
        for (int i = 0; i < rom.Length; i++) { rom[i] = machine.Bus.Peek((uint)(StSdkModules.TosOrigin + i)); }
        return rom;
    }

    private static AssemblyResult Assemble() =>
        StSdkModules.AssembleTos(StSdkModules.SourcePath(directory: null, StSdkModules.TosSource));
}
