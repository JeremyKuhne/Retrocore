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
///  STacy, an STE and a Mega STE start with it without any dump.
/// </summary>
[TestClass]
public sealed class StTosSourceTests
{
    private const string Hash100 = "5003BA9CB0FF1AF57163A1A2FBE78E61FA6A8781D9721917778EB1B608828B80";
    private const string Hash102 = "8A5914BB8559EBFD71FA075302A1D7335E0AC594BC3EA75E54FC666176141E9D";
    private const string Hash104 = "1D08153C15F3E9C010CE9FDD172E082854F31BC5F35D558843F3ED409E9C52F1";
    private const string Hash106 = "D6739EB320C1862A813418BE95403E9166645C4AF74B3176A5483CA8B48E4231";
    private const string Hash162 = "C0C2CF6668F08F0DDFE8558D33A68896363322E4530062C584EA2C64067D5FFB";
    private const string Hash205 = "009130CC307FDB1D5635B837CB5EC3DE286B144C6107E98835947DD01A368438";
    private const string Hash206 = "AD2F9CED7D972679B2549C9E2977630ECF4A542D1BAB0AF941DFAA99907C73B4";

    /// <summary>
    ///  The source assembles to the ROM of each version: 192K at $FC0000, or from 1.06 on 256K at $E00000.
    /// </summary>
    /// <param name="version">The version.</param>
    /// <param name="origin">Where the ROM is.</param>
    /// <param name="size">The ROM's size.</param>
    /// <param name="hash">The ROM's SHA-256.</param>
    [TestMethod]
    [DataRow("1.00", 0xFC_0000, 0x3_0000, Hash100)]
    [DataRow("1.02", 0xFC_0000, 0x3_0000, Hash102)]
    [DataRow("1.04", 0xFC_0000, 0x3_0000, Hash104)]
    [DataRow("1.06", 0xE0_0000, 0x4_0000, Hash106)]
    [DataRow("1.62", 0xE0_0000, 0x4_0000, Hash162)]
    [DataRow("2.05", 0xE0_0000, 0x4_0000, Hash205)]
    [DataRow("2.06", 0xE0_0000, 0x4_0000, Hash206)]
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
    /// <param name="dump">The dump's name, with its set's folder, or null for TOS 2.05's, in two chips.</param>
    [TestMethod]
    [DataRow("1.00", "st/tos100.bin")]
    [DataRow("1.02", "st/tos102.bin")]
    [DataRow("1.04", "st/tos104.bin")]
    [DataRow("1.06", "ste/tos106.bin")]
    [DataRow("1.62", "ste/tos162.bin")]
    [DataRow("2.05", null)]
    [DataRow("2.06", "megaste/tos206.bin")]
    public void SourceMatchesTheDump(string version, string? dump) =>
        StSdkModules.BuildTos(directory: null, version).Should()
            .Equal(dump is null ? StRoms.LoadTos205DumpOrSkip() : StRoms.LoadDumpOrSkip(dump));

    /// <summary>
    ///  With <c>roms</c> <c>sdk</c>, the models start with the builds of their versions and set themselves up.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="tos">The TOS, the model's default or another one.</param>
    /// <param name="hash">The ROM's SHA-256.</param>
    [TestMethod]
    [DataRow("st", "1.00", Hash100)]
    [DataRow("st", "1.02", Hash102)]
    [DataRow("st", "1.04", Hash104)]
    [DataRow("megast", "1.02", Hash102)]
    [DataRow("megast", "1.04", Hash104)]
    [DataRow("stacy", "1.04", Hash104)]
    [DataRow("ste", "1.62", Hash162)]
    [DataRow("ste", "1.06", Hash106)]
    [DataRow("megaste", "2.06", Hash206)]
    [DataRow("megaste", "2.05", Hash205)]
    public void StartsWithoutDumps(string model, string tos, string hash)
    {
        JsonObject args = Arguments("model", model);
        if (tos is not ("1.04" or "1.62" or "2.06")) { args["tos"] = tos; }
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
    ///  A machine with a TOS that the SDK has shows the source where the 68000 starts, and knows the system's variables.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="tos">The TOS.</param>
    /// <param name="source">The source's file name.</param>
    [TestMethod]
    [DataRow("st", "1.00", "Tos.Start.asm")]
    [DataRow("st", "1.02", "Tos.Start.asm")]
    [DataRow("st", "1.04", "Tos.Start.asm")]
    [DataRow("ste", "1.06", "Tos.Start.asm")]
    [DataRow("ste", "1.62", "Tos.Start.asm")]
    [DataRow("megaste", "2.05", "Tos.MegaSteStart.asm")]
    [DataRow("megaste", "2.06", "Tos.MegaSteStart.asm")]
    public void TheDebuggerShowsTheSource(string model, string tos, string source)
    {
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
