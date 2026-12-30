// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using System.Text.Json.Nodes;
using Retrocore.Documentation;
using Retrocore.Hosting;
using Retrocore.Machines.Commodore;
using Retrocore.Media.Commodore;

namespace Retrocore.Tests;

/// <summary>
///  Verifies the SDK's sources for the Commodore 2040's ROMs, in <c>Ieee488</c>: DOS 1.2 (<c>Dos2040.asm</c>) and the
///  controller's 901466-01 (<c>Controller.asm</c>'s <c>MODEL</c> 2040). The GCR PROM is the 4040's, which
///  <see cref="Dos4040SourceTests"/> checks.
/// </summary>
/// <remarks>
///  <para>
///   Digests pin each build, so no ROM is needed. With MAME's <c>c2040</c> set in
///   <see cref="PetMachineTests.RomRoot"/>, a build that differs names its first different byte.
///  </para>
/// </remarks>
[TestClass]
public sealed class Dos2040SourceTests
{
    private static string Sources => Path.Join(BasicNames.Inputs, "Commodore", "Ieee488");

    private static string Chips => Pet2040DiskTests.RomDirectory;

    /// <summary>
    ///  DOS 1.2's build is byte-identical to its two chips, <c>$E000-$FFFF</c>.
    /// </summary>
    [TestMethod]
    public void DosBuildMatchesTheChips()
    {
        ReadOnlySpan<byte> image = Cbm4040SdkModules.AssembleDos12(Sources).Sections[0].Bytes.Span;
        image.Length.Should().Be(Cbm4040SdkModules.Dos12Size);
        Check(
            image,
            ["901468-06.ul1", "901468-07.uh1"],
            Cbm4040SdkModules.Dos12Origin,
            "B6A05B015B2E9BAD4784A148F11B5BF00818DBB6509CAB366E3663852E8BC753");
    }

    /// <summary>
    ///  The controller's ROM, built as the 2040's, is byte-identical to 901466-01.
    /// </summary>
    [TestMethod]
    public void ControllerBuildMatchesTheChip()
    {
        ReadOnlySpan<byte> image = Cbm4040SdkModules.AssembleController(Sources, 2040).Sections[0].Bytes.Span;
        image.Length.Should().Be(Cbm4040SdkModules.ControllerSize);
        Check(
            image,
            ["901466-01.uk3"],
            Cbm4040SdkModules.ControllerOrigin,
            "27C56427B7FBCCC36403D3172002B4D787DB6F2376F1E70EA46E7D6EC53A32E4");
    }

    /// <summary>
    ///  DOS 1.2 has no listing, so its sources give no old names.
    /// </summary>
    [TestMethod]
    public void DosHasNoOldNames()
    {
        foreach (string path in Directory.EnumerateFiles(Sources, "Dos2040*.asm"))
        {
            DocumentationParser.Parse(File.ReadAllText(path), path).Comments
                .SelectMany(comment => DocumentationAlso.Of(comment.Sections))
                .Should().BeEmpty($"no listing of DOS 1.2 survives ({Path.GetFileName(path)})");
        }

        Cbm4040SdkModules.AssembleDos12(Sources).HistoricalNames.Should().BeEmpty();
    }

    /// <summary>
    ///  A PET and its 2040, both from the SDK's builds with no dumps, format a disk, save a program on it and load it
    ///  back.
    /// </summary>
    [TestMethod]
    public void DriveRunsFromTheSdkBuilds()
    {
        PetModel model = PetModel.Pet2001Basic2;
        PetMachine machine = new(
            PetSdkModules.BuildRoms(model, Path.Join(BasicNames.Inputs, "Commodore")),
            model,
            32,
            Cbm4040SdkModules.Build2040Roms(Sources));

        CommodoreDisk disk = CommodoreDisk.Blank();
        machine.Disks[0].Drive0.Insert(disk, "blank", "D67", changed: true);
        PetMachineTests.RunToReady(machine);

        PetDiskTests.DiskCommand(machine, "N0:RETROCORE,RC", seconds: 120).Should().Be(" 0 OK 0  0");
        PetDiskTests.Command(machine, "NEW");
        PetDiskTests.Command(machine, "10 PRINT\"DISK\";6*7");
        PetDiskTests.Command(machine, "SAVE\"0:PROG\",8");
        PetDiskTests.Command(machine, "NEW");
        PetDiskTests.Command(machine, "LOAD\"0:PROG\",8");
        string[] screen = PetDiskTests.Command(machine, "RUN");
        screen.Should().Contain(line => line.TrimEnd() == "DISK 42", "the program came back from the disk");

        (byte[] image, IReadOnlyList<string> unreadable) = D67Format.Write(disk);
        unreadable.Should().BeEmpty("the DOS wrote DOS 1's sectors");
        image.Should().NotBeEmpty();
    }

    /// <summary>
    ///  Without MAME's sets, the debugger runs a 2040 from the SDK's builds: Add Card offers one and connects it.
    /// </summary>
    [TestMethod]
    public void DebuggerRunsTheSdkBuildWithoutDumps()
    {
        string empty = Path.Join(Path.GetTempPath(), $"retrocore-roms-{Guid.NewGuid():N}");
        Directory.CreateDirectory(empty);
        try
        {
            JsonObject args = new()
            {
                ["model"] = "pet2001-basic2",
                ["romDirectory"] = empty,
                ["roms"] = "sdk",
                ["diskUnits"] = new JsonArray(8),
                ["diskModel"] = "2040"
            };

            using PetDebugTarget target = PetDebugTarget.Launch(args);
            Dictionary<string, HardwareRow> rows = target.Hardware().ToDictionary(row => row.Id);
            rows["ieee8"].Value.Should().Be("2040 dual disk drive");
            rows["ieee9"].Description.Should().Contain("4040 or 2040");

            target.HardwareAction("ieee9", "add2040", []);
            target.Hardware().Single(row => row.Id == "ieee9").Value.Should().Be("2040 dual disk drive");
        }
        finally
        {
            Directory.Delete(empty);
        }
    }

    /// <summary>
    ///  With the dumps, the SDK's builds are MAME's chips.
    /// </summary>
    [TestMethod]
    public void SdkBuildsAreTheChips()
    {
        if (!File.Exists(Path.Join(Chips, "901468-06.ul1")))
        {
            Assert.Inconclusive("Set RETROCORE_PET_ROMS to a folder with MAME's c2040 set unzipped.");
        }

        Cbm4040Roms chips = Cbm4040Roms.Load2040FromDirectory(Chips);
        Cbm4040Roms built = Cbm4040SdkModules.Build2040Roms(Sources);
        built.Model.Should().Be(chips.Model);
        built.Dos.SequenceEqual(chips.Dos).Should().BeTrue("DOS 1.2 is the chips, with the empty socket as zeros");
        built.Controller.SequenceEqual(chips.Controller).Should().BeTrue("the controller's ROM is 901466-01");
        built.Gcr.SequenceEqual(chips.Gcr).Should().BeTrue("the PROM is 901467");
    }

    // Checks a build's digest; without a match, names the first byte that differs from the chips when they are present.
    private static void Check(ReadOnlySpan<byte> image, string[] chips, int origin, string expected)
    {
        string hash = Convert.ToHexString(SHA256.HashData(image));
        if (hash == expected) { return; }

        string because = "the digest pins the chips (without their dumps the first different byte can't be named)";
        string[] paths = [.. chips.Select(chip => Path.Join(Chips, chip))];
        if (paths.All(File.Exists))
        {
            byte[] bytes = [.. paths.SelectMany(File.ReadAllBytes)];
            because = $"the first difference is at ${origin + image.CommonPrefixLength(bytes):X4}";
        }

        hash.Should().Be(expected, because);
    }
}
