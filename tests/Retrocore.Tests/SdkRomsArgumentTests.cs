// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using Retrocore.Machines.Tandy1000;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  A launch's <c>sdkRoms</c> takes the SDK's folder of every machine's sources or a machine's own folder there. Left
///  empty, it means the sources beside the debug host, as leaving it out does.
/// </summary>
[TestClass]
public sealed class SdkRomsArgumentTests
{
    /// <summary>
    ///  A path argument that is missing, null, empty or blank reads as no path; any other is made full.
    /// </summary>
    [TestMethod]
    public void BlankPathsReadAsNone()
    {
        JsonObject args = new()
        {
            ["empty"] = "",
            ["blank"] = "  ",
            ["none"] = null,
            ["relative"] = "roms"
        };

        args.FullPath("missing").Should().BeNull();
        args.FullPath("none").Should().BeNull();
        args.FullPath("empty").Should().BeNull();
        args.FullPath("blank").Should().BeNull();
        args.FullPath("relative").Should().Be(Path.GetFullPath("roms"));
    }

    /// <summary>
    ///  A machine launched with an empty <c>sdkRoms</c> launches, where it used to fail, and stops on entry.
    /// </summary>
    /// <param name="machine">The machine's id.</param>
    /// <param name="model">The model, or null for the machine's default.</param>
    [TestMethod]
    [DataRow("apple1", null)]
    [DataRow("trs80-model1", null)]
    [DataRow("pet", "pet2001-basic2")]
    public void EmptySdkRomsLaunches(string machine, string? model)
    {
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", new JsonObject
        {
            ["machine"] = machine,
            ["model"] = model,
            ["sdkRoms"] = "",
            ["roms"] = "sdk",
            ["textOnly"] = true,
            ["stopOnEntry"] = true
        });

        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("entry");
    }

    /// <summary>
    ///  Gets the first catalog machine of each kind that builds its ROMs from sources. The Alto's are in its processor.
    /// </summary>
    public static IEnumerable<object[]> Machines => MachineCatalog.Machines
        .DistinctBy(machine => machine.Configuration["machine"])
        .Where(machine => machine.Configuration["machine"] != "alto")
        .Select(machine => new object[] { machine.Id });

    /// <summary>
    ///  Each kind of machine builds its ROMs from an <c>sdkRoms</c> that is its own folder of the SDK's. That the folder
    ///  of them all does too is <see cref="SdkArchiveTests.MachinesBuildFromTheArchive"/>'s.
    /// </summary>
    /// <param name="id">The machine's catalog id.</param>
    [TestMethod]
    [DynamicData(nameof(Machines))]
    public void TakesTheMachinesOwnFolder(string id)
    {
        CatalogMachine machine = MachineCatalog.ById(id) ?? throw new AssertFailedException(id);
        string kind = machine.Configuration["machine"];
        string own = kind switch
        {
            "altair" => "Altair",
            "apple1" => "Apple1",
            "apple2" or "apple2gs" => "Apple2",
            "apple3" => "Apple3",
            "atari800" => "Atari",
            "atarist" => "AtariST",
            "bbc" => "Acorn",
            "c128" => "Commodore/C128",
            "c64" => "Commodore/C64",
            "coco" or "dragon" => "Coco",
            "colecovision" or "adam" => "Coleco",
            "cpc" => "Cpc",
            "ibmpc" or "pcjr" => "Pc",
            "imsai" => "Imsai",
            "jupiterace" => "JupiterAce",
            "kaypro2" => "Kaypro",
            "lisa" => "Lisa",
            "mac128k" or "mac512k" or "macplus" or "macse" => "Macintosh",
            "msx" => "Msx",
            "osi400" => "Osi",
            "pet" => "Commodore",
            "sol" => "Sol",
            "spectrum" => "Spectrum",
            "tandy1000" => "Tandy1000",
            "ti99-4a" => "Ti99",
            "trs80-model1" or "trs80-model2" or "trs80-model3" => "Trs80",
            "trs80-model100" => "Trs80Model100",
            "vic20" => "Commodore/Vic20",
            "zx81" => "Zx81",
            _ => throw new AssertFailedException($"Give {kind}'s folder of sources.")
        };

        JsonObject configuration = MachineCatalog.Configuration(machine);
        configuration["roms"] = "sdk";
        configuration["sdkRoms"] = Path.Join(SdkModules.RomDirectory, own);

        // These have no ROM without a disk controller.
        if (kind is "altair" or "imsai") { configuration["diskController"] = true; }
        Action build = () => (OffMachine.Build(configuration) as IDisposable)?.Dispose();
        build.Should().NotThrow();
    }

    /// <summary>
    ///  A machine whose sources are in more than one folder, or that has ROMs only with some options, takes every kind of
    ///  folder with all of them, and the debugger shows that folder's sources rather than those beside the host.
    /// </summary>
    /// <param name="launch">The launch.</param>
    /// <param name="folder">The folder given, in one that is laid out as the SDK's.</param>
    /// <param name="files">Sources that the debugger shows, in the same one.</param>
    [TestMethod]
    [DataRow(Imsai, "", "Imsai/Fifware.asm Imsai/Viorom.asm Imsai/Scs1.asm")]
    [DataRow(Imsai, "Imsai", "Imsai/Fifware.asm Imsai/Viorom.asm Imsai/Scs1.asm")]
    [DataRow(C128, "", "Commodore/C128/Kernal.asm Commodore/C64/Kernal.Editor.asm")]
    [DataRow(C128, "Commodore", "Commodore/C128/Kernal.asm Commodore/C64/Kernal.Editor.asm")]
    [DataRow(C128, "Commodore/C128", "Commodore/C128/Kernal.asm Commodore/C64/Kernal.Editor.asm")]
    [DataRow(TandyVga, "", "Tandy1000/Bios/System.asm Pc/Vga/VgaServices.asm Pc/HardDisk/Services.asm")]
    [DataRow(TandyVga, "Tandy1000", "Tandy1000/Bios/System.asm Pc/Vga/VgaServices.asm Pc/HardDisk/Services.asm")]
    public void TakesEveryKindOfFolder(string launch, string folder, string files)
    {
        string inputs = Path.Join(AppContext.BaseDirectory, "Inputs");
        string sources = Path.TrimEndingDirectorySeparator(Path.GetFullPath(Path.Join(inputs, folder)));
        JsonObject configuration = JsonNode.Parse(launch)?.AsObject() ?? throw new AssertFailedException(launch);
        configuration["roms"] = "sdk";
        configuration["sdkRoms"] = sources;
        IDebugTarget target = OffMachine.Build(configuration);
        using IDisposable? disposable = target as IDisposable;

        DebugInfo debug = new();
        target.Program.AddSdkModules(debug, sources);
        foreach (string file in files.Split(' '))
        {
            string path = Path.GetFullPath(Path.Join(inputs, file));
            int lines = File.ReadLines(path).Count();
            debug.Modules.Any(module => Enumerable.Range(1, lines).Any(line => module.Entries(path, line).Any()))
                .Should().BeTrue($"the debugger shows {file}");
        }
    }

    private const string Imsai = """{ "machine": "imsai", "diskController": true, "vio": true, "software": "scs1" }""";

    private const string C128 = """{ "machine": "c128" }""";

    private const string TandyVga =
        """{ "machine": "tandy1000", "model": "1000sx", "displayAdapter": "vga", "hardDiskCard": true }""";

    /// <summary>
    ///  A copy of the Tandy 1000's folder alone builds the SX with its cards, whose sources are then the host's.
    /// </summary>
    [TestMethod]
    public void ATandyFolderAloneTakesTheHostsCards()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-tandy-").FullName;
        try
        {
            string from = Path.Join(AppContext.BaseDirectory, "Inputs", "Tandy1000");
            string own = Path.Join(folder, "Tandy1000");
            foreach (string file in Directory.EnumerateFiles(from, "*", SearchOption.AllDirectories))
            {
                string to = Path.Join(own, Path.GetRelativePath(from, file));
                Directory.CreateDirectory(Path.GetDirectoryName(to) ?? own);
                File.Copy(file, to);
            }

            PcSdkModules.CardDirectory(own, PcSdkModules.VgaSource).Should().Be(PcSdkModules.RomDirectory);
            Action build = () => Tandy1000SdkModules.Build(own, Tandy1000Model.Tandy1000Sx, hasCard: true, hasVga: true);
            build.Should().NotThrow();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }
}
