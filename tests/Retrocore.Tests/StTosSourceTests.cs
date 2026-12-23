// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using System.Text.Json.Nodes;
using Retrocore.Assembler;
using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  What the SDK's source of TOS 1.04, <c>Tos.asm</c>, has of it so far, which is its BIOS, GEMDOS, VDI,
///  the AES's start and drawing, and the Desktop, assembles to the start of the ROM.
/// </summary>
[TestClass]
public sealed class StTosSourceTests
{
    private const string SourceHash = "F5A3BF2C33360D67D6F53EF4CEB34C31D8CFC578976372D8CFE68E9044A375DE";

    /// <summary>
    ///  The source assembles to the ROM's first bytes at $FC0000.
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
    ///  With the dump present, the source is byte for byte its start.
    /// </summary>
    [TestMethod]
    public void SourceMatchesTheDump()
    {
        byte[] rom = StRoms.LoadOrSkip("st/tos104.bin");
        rom.Length.Should().Be(0x3_0000);
        Assemble().Sections[0].Bytes.ToArray().Should().Equal(rom[..StSdkModules.TosSize]);
    }

    /// <summary>
    ///  An ST with TOS 1.04's dump shows the source where the 68000 starts, and knows the system's variables. With TOS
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

    private static AssemblyResult Assemble() =>
        StSdkModules.AssembleTos(StSdkModules.SourcePath(directory: null, StSdkModules.TosSource));
}
