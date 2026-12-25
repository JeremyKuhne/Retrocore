// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.M6809;
using Retrocore.Hosting;
using Retrocore.Machines.Coco;
using System.Security.Cryptography;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Verifies the SDK's native sources for the Dragons' BASIC, <c>DragonBasic.asm</c>, and DragonDOS 1.0,
///  <c>DragonDos.asm</c>, and that a Dragon runs on them and debugs against them.
/// </summary>
/// <remarks>
///  <para>
///   Digests pin each build, so no ROM is needed. With the dumps in <c>RETROCORE_DRAGON_ROMS</c> or the cache's
///   <c>dragon-roms/extract</c>, each also compares byte for byte, which names the first difference.
///  </para>
/// </remarks>
[TestClass]
public sealed class DragonRomSourceTests
{
    /// <summary>
    ///  Each Dragon's BASIC, and each 64K mode's, builds byte-identically.
    /// </summary>
    /// <param name="dragon">The Dragon, as the source's <c>DRAGON</c> says it.</param>
    /// <param name="ram64K">Whether it is the 64K mode's ROM.</param>
    /// <param name="spanish">Whether it is the Dragon 200-E's.</param>
    /// <param name="dump">The dump.</param>
    /// <param name="expectedHash">The ROM's SHA-256.</param>
    [TestMethod]
    [DataRow(32, false, false, "dragon32/d32.rom", "FC0E900BFEC6B52F0F80BA1E65A4712808D2A411B5B00496639EF1A2152351F1")]
    [DataRow(64, false, false, "dragon64/d64_1.rom", "706D3865234494332AFEBD83EC78E8736B072B5E9FA503F977D5A343218F4347")]
    [DataRow(64, true, false, "dragon64/d64_2.rom", "C3D0B8FD92020C939EC97388402D10B3890E6E26455963D50CC00B5F9CD68FA5")]
    [DataRow(200, false, false, "dragon200/ic18.rom", "0486C51D3B6F7B6B4BCDDE661D54F076278FD6A4EE92CBF9D1BC791554E16BD7")]
    [DataRow(200, true, false, "dragon200/ic17.rom", "C3D0B8FD92020C939EC97388402D10B3890E6E26455963D50CC00B5F9CD68FA5")]
    [DataRow(200, false, true, "dragon200e/ic18_v1.4e.ic34", "790F79FC4347B146E39BEC48038B4EED082B1B04034536BD638F7FD222C14E82")]
    [DataRow(200, true, true, "dragon200e/ic17_v1.4e.ic37", "6596444B7E50CDB50A67887D9FB35F64F8BCF56336098D592B827DCE700F014A")]
    public void BasicMatchesTheRom(int dragon, bool ram64K, bool spanish, string dump, string expectedHash)
    {
        string path = Source("DragonBasic.asm");
        int origin = ram64K ? CocoSdkModules.DragonBasic64Origin : CocoSdkModules.DragonBasicOrigin;
        AssemblyOptions options = new(M6809Isa.Name, origin, CocoRoms.DragonBasicSize)
        {
            SourceResolver = new FileAssemblySourceResolver(),
            PredefinedSymbols = new Dictionary<string, long>
            {
                ["DRAGON"] = dragon,
                ["RAM64K"] = ram64K ? 1 : 0,
                ["SPANISH"] = spanish ? 1 : 0
            }
        };

        AssemblyResult result = SourceBuild.AssembleForMachine(new AssemblySource(File.ReadAllText(path), path), options);
        result.Diagnostics.Should().BeEmpty();
        Matches(result.Sections[0].Bytes.Span, origin, dump, expectedHash);
    }

    /// <summary>
    ///  DragonDOS 1.0 and SuperDOS E7T build byte-identically.
    /// </summary>
    /// <param name="superDos">Whether it is SuperDOS.</param>
    /// <param name="dump">Its dump, under MAME's name.</param>
    /// <param name="expectedHash">The SHA-256 of the 8K ROM.</param>
    [TestMethod]
    [DataRow(false, "dragon_fdc/ddos10.rom", "6DFC01C48E325032A025DBBA7539796E0E56452A98FA6EECE87F259CB9E4284F")]
    [DataRow(true, "sdtandy_fdc/sdtandy.rom", "561BCCF5EB57F9C9706103FC4D0150BCC1F30515349D42A061E089C2DDC1199F")]
    public void DragonDosMatchesTheRom(bool superDos, string dump, string expectedHash)
    {
        AssemblyResult result = CocoSdkModules.AssembleDragonDos(Source("DragonDos.asm"), superDos);
        result.Diagnostics.Should().BeEmpty();
        Matches(result.Sections[0].Bytes.Span, CocoSdkModules.DragonDosOrigin, dump, expectedHash);
    }

    /// <summary>
    ///  The Dragon 200-E's character ROM builds byte-identically.
    /// </summary>
    [TestMethod]
    public void CharactersMatchTheRom()
    {
        AssemblyResult result = CocoSdkModules.AssembleDragonCharacters(Source("CharacterGenerator.asm"));
        result.Diagnostics.Should().BeEmpty();
        Matches(result.Sections[0].Bytes.Span, origin: 0, "dragon200e/rom26.ic1", "AA3EA353B019F0CE4CA2AE1BAA1E0A9E8B2FE701079958D9D9B7622CD3455697");
    }

    /// <summary>
    ///  Each model's launch with <c>roms</c> as <c>sdk</c> has the ROMs its own set has.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="name">Its name, as its hardware row has it.</param>
    /// <param name="basic">The SHA-256 of its BASIC.</param>
    [TestMethod]
    [DataRow("dragon32", "Dragon 32 BASIC", "FC0E900BFEC6B52F0F80BA1E65A4712808D2A411B5B00496639EF1A2152351F1")]
    [DataRow("dragon64", "Dragon 64 BASIC and its 64K mode's", "706D3865234494332AFEBD83EC78E8736B072B5E9FA503F977D5A343218F4347")]
    [DataRow("tano64", "Tano Dragon 64 BASIC and its 64K mode's", "0486C51D3B6F7B6B4BCDDE661D54F076278FD6A4EE92CBF9D1BC791554E16BD7")]
    [DataRow("dragon200", "Dragon 200 BASIC and its 64K mode's", "0486C51D3B6F7B6B4BCDDE661D54F076278FD6A4EE92CBF9D1BC791554E16BD7")]
    [DataRow("dragon200e", "Dragon 200-E BASIC and its 64K mode's", "790F79FC4347B146E39BEC48038B4EED082B1B04034536BD638F7FD222C14E82")]
    public void EachModelLaunchesOnItsBuild(string model, string name, string basic)
    {
        using CocoDebugTarget target = Launch(model);
        target.Hardware().Single(row => row.Id == "rom").Value.Should().Be($"{name}, from the SDK's sources");
        byte[] rom = [.. Enumerable.Range(0x8000, CocoRoms.DragonBasicSize).Select(address => target.Machine.Bus.Peek((ushort)address))];
        Convert.ToHexString(SHA256.HashData(rom)).Should().Be(basic);
    }

    /// <summary>
    ///  A Dragon with a disk controller runs on the build alone, with no dumps, and what runs shows its source: BASIC,
    ///  DragonDOS, and in the 64K mode the copy of BASIC in RAM.
    /// </summary>
    [TestMethod]
    public void RunsAndDebugsOnTheBuild()
    {
        string empty = Directory.CreateTempSubdirectory("retrocore-dragon-").FullName;
        try
        {
            using CocoDebugTarget target = Launch("dragon64", ("diskController", true), ("romDirectory", empty));
            DebugInfo debug = new();
            target.AddSdkModules(debug, directory: null);
            debug.Modules.Select(module => module.Area).Should().Equal(CocoMemoryArea.DragonBasic, null, CocoMemoryArea.Cartridge);

            CocoMachine machine = target.Machine;
            Seconds(machine, 3);
            CocoMachineTests.Screen(machine).Should().Contain("DRAGONDOS 1.0").And.Contain("OK");
            At(0x84DC).Should().EndWith("DragonBasic.asm");
            At(0xC100).Should().EndWith("DragonDos.asm");
            At(0xC4DC).Should().EndWith("DragonDos.asm");

            CocoMachineTests.Type(machine, "EXEC48000\r");
            Seconds(machine, 3);
            CocoMachineTests.Type(machine, "PRINT MEM\r");
            Seconds(machine, 1);
            CocoMachineTests.Screen(machine).Should().Contain("39705", "DragonDOS's RAM is kept from it");
            At(0xC4DC).Should().EndWith("DragonBasic.asm");
            At(0xC100).Should().EndWith("DragonBasic.asm");

            string At(int address) => debug.Position(target, (uint)address)?.Chain[^1].Path ?? "";
        }
        finally
        {
            Directory.Delete(empty);
        }
    }

    /// <summary>
    ///  A Tano's SuperDOS is built when there is no dump of it, signs on, and shows its source.
    /// </summary>
    [TestMethod]
    public void SuperDosRunsOnItsBuild()
    {
        string empty = Directory.CreateTempSubdirectory("retrocore-dragon-").FullName;
        try
        {
            using CocoDebugTarget target = Launch("tano64", ("diskController", true), ("romDirectory", empty));
            DebugInfo debug = new();
            target.AddSdkModules(debug, directory: null);
            Seconds(target.Machine, 4);
            CocoMachineTests.Screen(target.Machine).Should().Contain("SUPERDOS E7T").And.Contain("OK");
            (debug.Position(target, 0xC100)?.Chain[^1].Path ?? "").Should().EndWith("DragonDos.asm");
        }
        finally
        {
            Directory.Delete(empty);
        }
    }

    private static CocoDebugTarget Launch(string model, params (string Name, JsonNode? Value)[] options)
    {
        JsonObject args = new() { ["machine"] = "dragon", ["model"] = model, ["roms"] = "sdk" };
        foreach ((string name, JsonNode? value) in options) { args[name] = value; }
        return CocoDebugTarget.Launch(args);
    }

    // Compares a build with its dump, when there is one, and with its digest.
    private static void Matches(ReadOnlySpan<byte> rom, int origin, string dump, string expectedHash)
    {
        if (Path.Join(CocoTestRoms.DragonDumps, dump) is { } path && File.Exists(path))
        {
            byte[] expected = File.ReadAllBytes(path);
            int first = rom.CommonPrefixLength(expected);
            first.Should().Be(expected.Length, $"the first difference is at ${origin + first:X4}");
        }

        Convert.ToHexString(SHA256.HashData(rom)).Should().Be(expectedHash);
    }

    private static void Seconds(CocoMachine machine, double seconds) =>
        machine.Run((ulong)(seconds * machine.Configuration.Board.ClockHertz));

    private static string Source(string name) => Path.Join(AppContext.BaseDirectory, "Inputs", "Coco", "Dragon", name);
}
