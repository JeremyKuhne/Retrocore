// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Hosting.Roms;

namespace Retrocore.Tests;

/// <summary>
///  The IBM PC's, the PC XT's and the fixed disk adapter's ROMs from the ROM library (<see cref="PcDebugTarget"/>).
/// </summary>
[TestClass]
public sealed class PcRomLibraryTests
{
    // Cassette BASIC's title is in its third 8K, which has a byte of its own for its sum. An XT of 1986 adds up all 64K.
    private const string Project = """
        { "sdk": "1", "name": "my-pc", "cpu": "8088", "targets": {
          "basic": { "kind": "rom", "fits": ["ibm-pc/basic-fa"], "checksum": "$FABE4", "defines": { "VERSION": 2 },
            "sources": [{ "path": "<Roms/Pc/Basic/CassetteBasic.asm>", "address": "$F6000", "size": 32768 }] },
          "xt": { "kind": "rom", "fits": ["ibm-xt/high"],
            "checksum": [{ "address": "$FABE4", "from": "$FA000", "size": 8192 }, { "address": "$FFFFF", "from": "$FE000", "size": 8192 }],
            "sources": [
              { "path": "<Roms/Pc/Bios/PcBios.asm>", "address": "$FE000", "defines": { "VERSION": 5 } },
              { "path": "<Roms/Pc/Basic/CassetteBasic.asm>", "address": "$F6000", "size": 32768, "defines": { "VERSION": 2 } }] },
          "xt-86": { "kind": "rom", "fits": ["ibm-xt/high"],
            "checksum": [{ "address": "$FFFFF", "from": "$F0000", "size": 65536 }],
            "sources": [
              { "path": "<Roms/Pc/XtBios/XtBios.asm>", "address": "$F0000", "defines": { "VERSION": 2 } },
              { "path": "<Roms/Pc/Basic/CassetteBasic.asm>", "address": "$F6000", "size": 32768, "defines": { "VERSION": 2 } }] } } }
        """;

    private string _folder = "";

    /// <summary>
    ///  Gets each test a folder of its own.
    /// </summary>
    [TestInitialize]
    public void Initialize() => _folder = Directory.CreateTempSubdirectory("retrocore-pc-").FullName;

    /// <summary>
    ///  Removes the test's folder.
    /// </summary>
    [TestCleanup]
    public void Cleanup() => Directory.Delete(_folder, recursive: true);

    /// <summary>
    ///  Each machine has its own usual sets, and a PC XT's fixed disk adapter has one when it is there.
    /// </summary>
    [TestMethod]
    public void AMachineChoosesItsSets()
    {
        JsonObject xt = new() { ["model"] = "5160", ["hardDiskCard"] = true };
        JsonObject xt1986 = new() { ["model"] = "5160", ["hardDiskCard"] = true, ["biosYear"] = 1986 };
        Names([]).Should().Equal("IBM PC ibm-pc-821027", "Color/Graphics Adapter ibm-cga");
        Names(new() { ["displayAdapter"] = "vga" }).Should().Contain("VGA ibm-vga");
        Names(new() { ["model"] = "5160" }).Should().Equal("IBM PC XT ibm-xt-821108", "Color/Graphics Adapter ibm-cga");
        Names(xt).Should().Contain("Fixed Disk Adapter ibm-fixed-disk-1982");
        Names(xt1986)
            .Should().Equal("IBM PC XT ibm-xt-860509", "Color/Graphics Adapter ibm-cga", "Fixed Disk Adapter ibm-fixed-disk-1985");

        Names(new() { ["roms"] = "sdk" }).Should().BeEmpty();
    }

    /// <summary>
    ///  Every set starts the machine it is for, with no ROM whose sum is wrong, and gets to Cassette BASIC.
    /// </summary>
    /// <param name="set">The set.</param>
    /// <param name="row">What the hardware's ROM row says.</param>
    [TestMethod]
    [DataRow("ibm-pc-821027", "BIOS 10/27/82 and Cassette BASIC")]
    [DataRow("ibm-pc-811019", "BIOS 10/19/81 and Cassette BASIC")]
    [DataRow("ibm-pc-810424", "BIOS 04/24/81 and Cassette BASIC")]
    [DataRow("ibm-xt-821108", "BIOS 11/08/82 and Cassette BASIC")]
    [DataRow("ibm-xt-820816", "BIOS 08/16/82 and Cassette BASIC")]
    [DataRow("ibm-xt-860509", "BIOS 05/09/86 and Cassette BASIC")]
    [DataRow("ibm-xt-860110", "BIOS 01/10/86 and Cassette BASIC")]
    public void EverySetStartsItsMachine(string set, string row)
    {
        RomCatalog.BuiltIn.TryGetSet(set, out RomSet? found).Should().BeTrue();
        string hardware = found?.Hardware[0] ?? "";
        JsonObject args = Options(hardware);
        JsonObject sets = new() { [hardware] = set };
        args["roms"] = new JsonObject { ["sets"] = sets };
        using PcDebugTarget target = PcDebugTarget.Launch(args);
        target.Hardware().First(each => each.Id == "rom").Value.Should().Be(row);
        StartsBasic(target).Should().Contain("The IBM Personal Computer Basic").And.NotContain("ROM");
    }

    /// <summary>
    ///  A machine whose chip is live runs what the sources build now, with the sums its BIOS checks, and debugs in the
    ///  folder's source.
    /// </summary>
    /// <param name="socket">The chip, by its hardware and socket.</param>
    /// <param name="build">The target that builds it.</param>
    [TestMethod]
    [DataRow("ibm-pc/basic-fa", "basic")]
    [DataRow("ibm-xt/high", "xt")]
    [DataRow("ibm-xt-86/high", "xt-86")]
    public void ALiveBasicStartsAndDebugsInItsOwnSource(string socket, string build)
    {
        File.WriteAllText(Path.Join(_folder, RomProject.FileName), Project);
        const string Changed = "Roms/Pc/Basic/Start.asm";
        string path = Path.Join(_folder, Changed);
        Directory.CreateDirectory(Path.GetDirectoryName(path) ?? "");
        string source = File.ReadAllText(Path.Join(SdkModules.SdkDirectory, Changed));
        File.WriteAllText(path, source.Replace("The IBM Personal Computer Basic", "My Own  Personal Computer BASIC", StringComparison.Ordinal));

        JsonObject args = Options(socket[..socket.IndexOf('/')]);
        JsonObject chips = new() { [socket] = new JsonObject { ["sdk"] = $"my-pc/{build}" } };
        args["roms"] = new JsonObject { ["chips"] = chips };
        LaunchRoms.WithPlaces(args, [new(_folder), new(Path: null)]);
        using PcDebugTarget target = PcDebugTarget.Launch(args);
        target.RomSelections[0].Missing().Should().BeNull();

        DebugInfo debug = new();
        target.AddSdkModules(debug, directory: null);
        IDebugMemory memory = target;
        byte[] basic = [.. Enumerable.Range(0xF_6000, 0x8000).Select(address => target.Peek((uint)address))];
        uint title = 0xF_6000 + (uint)basic.AsSpan().IndexOf("My Own  Personal"u8);
        (debug.Position(memory, title)?.Chain[^1].Path).Should().Be(Path.GetFullPath(path));

        // Every chip has source, also those beside the live one: BASIC's first 8K, its last, and the BIOS's start.
        foreach (uint beside in (uint[])[0xF_6000, 0xF_C000, 0xF_E000])
        {
            uint code = Enumerable.Range((int)beside, 0x1000).Select(address => (uint)address)
                .FirstOrDefault(address => debug.Position(memory, address) is not null);

            code.Should().NotBe(0, $"${beside:X} has source");
        }

        StartsBasic(target).Should().Contain("My Own  Personal Computer BASIC").And.NotContain("ROM");
    }

    /// <summary>
    ///  A target whose list of sums has one without its byte's address in it says so.
    /// </summary>
    [TestMethod]
    public void AChecksumIsInItsRange()
    {
        File.WriteAllText(
            Path.Join(_folder, RomProject.FileName),
            Project.Replace("\"address\": \"$FFFFF\", \"from\": \"$FE000\"", "\"address\": \"$FDFFF\", \"from\": \"$FE000\"", StringComparison.Ordinal));

        RomProject.In(_folder)?.Problem.Should().Contain("$FDFFF");
    }

    /// <summary>
    ///  A machine none of whose ROMs are found is refused with what is missing, or built for the Desktop to show it.
    /// </summary>
    /// <param name="year">The BIOS's year.</param>
    /// <param name="rom">The fixed disk adapter's ROM.</param>
    [TestMethod]
    [DataRow(1982, "5000059")]
    [DataRow(1986, "62X0822")]
    public void AMachineWithoutItsRomsIsShown(int year, string rom)
    {
        JsonObject args = new() { ["model"] = "5160", ["biosYear"] = year, ["hardDiskCard"] = true };
        LaunchRoms.WithPlaces(args, [new(Path: null, IsOn: false)]);
        Action launch = () => PcDebugTarget.Launch(args).Dispose();
        launch.Should().Throw<MissingRomsException>().WithMessage("The IBM PC XT is missing 2 ROMs*");

        LaunchRoms.AllowMissing(args);
        using PcDebugTarget target = PcDebugTarget.Launch(args);
        target.RomSelections[2].Missing().Should().Contain(rom);
    }

    // Everything that the BIOS and BASIC put on the screen until BASIC's first prompt, or for 40 seconds of the machine's.
    private static string StartsBasic(PcDebugTarget target)
    {
        target.PassMemoryTest();
        string screen = "";
        string seen = "";
        for (int tenth = 0; tenth < 400 && !screen.Contains("Ok", StringComparison.Ordinal); tenth++)
        {
            target.RunCycles(477_000);
            screen = string.Concat(Enumerable.Range(0, 2000).Select(index => (char)Math.Max((byte)' ', target.Peek((uint)(0xB_8000 + (index * 2))))));
            if (!seen.Contains(screen, StringComparison.Ordinal)) { seen += screen; }
        }

        return seen;
    }

    private static JsonObject Options(string hardware) => hardware switch
    {
        "ibm-pc" => new() { ["ramKilobytes"] = 64 },
        "ibm-xt" => new() { ["model"] = "5160", ["ramKilobytes"] = 128 },
        _ => new() { ["model"] = "5160", ["ramKilobytes"] = 128, ["biosYear"] = 1986 },
    };

    private static IEnumerable<string> Names(JsonObject options)
    {
        using PcDebugTarget target = PcDebugTarget.Launch(options);
        return [.. target.RomSelections.Select(roms => $"{roms.Name} {roms.Set.Id}")];
    }
}
