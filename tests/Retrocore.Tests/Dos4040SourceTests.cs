// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using System.Text.Json.Nodes;
using Retrocore.Assembler;
using Retrocore.Debug;
using Retrocore.Documentation;
using Retrocore.Machines.Commodore;
using Retrocore.Media.Commodore;

namespace Retrocore.Tests;

/// <summary>
///  Verifies the SDK's sources for the Commodore 4040's ROMs, in <c>Ieee488</c>: DOS 2.0 in both its revisions
///  (<c>Dos4040.asm</c>), the controller's 901466-04 (<c>Controller4040.asm</c>) and the GCR PROM, 901467
///  (<c>GcrProm.asm</c>).
/// </summary>
/// <remarks>
///  <para>
///   Digests pin each build, so no ROM is needed. With MAME's <c>c4040</c> set in
///   <see cref="PetMachineTests.RomRoot"/>, a build that differs names its first different byte.
///  </para>
/// </remarks>
[TestClass]
public sealed class Dos4040SourceTests
{
    // Fewer old names than this means the check found almost none: the DOS keeps about 1,100.
    private const int MinimumOldNames = 1000;

    private static string Sources => Path.Join(BasicNames.Inputs, "Pet", "Ieee488");

    private static string Chips => Path.Join(PetMachineTests.RomRoot, "c4040");

    /// <summary>
    ///  Each DOS build is byte-identical to its three chips, <c>$D000-$FFFF</c>.
    /// </summary>
    /// <param name="revision">The build's <c>REVISION</c>.</param>
    /// <param name="first">The first chip's number: 11 for 901468-11 to -13, 14 for -14 to -16.</param>
    /// <param name="expected">The build's SHA-256.</param>
    [TestMethod]
    [DataRow(1, 11, "168A3044E4BAE738DEE90D1648D6F601B1B7F04315799F3325A409206B12E8AF")]
    [DataRow(2, 14, "7B5C98F884012173E2C4450B7DD5BDE45CF5A63920119F1FFC98E6B29371C2E4")]
    public void DosBuildsMatchTheChips(int revision, int first, string expected)
    {
        ReadOnlySpan<byte> image = Cbm4040SdkModules.AssembleDos(Sources, revision).Sections[0].Bytes.Span;
        image.Length.Should().Be(Cbm4040SdkModules.DosSize);
        string[] chips = [$"901468-{first}.uj1", $"901468-{first + 1}.ul1", $"901468-{first + 2}.uh1"];
        Check(image, chips, Cbm4040SdkModules.DosOrigin, expected);
    }

    /// <summary>
    ///  The controller's ROM is byte-identical to 901466-04.
    /// </summary>
    [TestMethod]
    public void ControllerBuildMatchesTheChip()
    {
        ReadOnlySpan<byte> image = Cbm4040SdkModules.AssembleController(Sources).Sections[0].Bytes.Span;
        image.Length.Should().Be(Cbm4040SdkModules.ControllerSize);
        Check(
            image,
            ["901466-04.uk3"],
            Cbm4040SdkModules.ControllerOrigin,
            "9403129C2F33652B9E444E15D95F20EFA762EB9871C93F208D584C7484EAACCF");
    }

    /// <summary>
    ///  The GCR PROM's source is byte-identical to 901467.
    /// </summary>
    [TestMethod]
    public void GcrBuildMatchesTheChip()
    {
        ReadOnlySpan<byte> image = Cbm4040SdkModules.AssembleGcr(Sources).Sections[0].Bytes.Span;
        image.Length.Should().Be(Cbm4040SdkModules.GcrSize);
        Check(image, ["901467.uk6"], 0, "49E85CE68C8BD22F4A793326066FD3E5BD8F4ABE6341B3AF6B7E378127315F64");
    }

    /// <summary>
    ///  Every old name in the DOS cites only Commodore's listing of DOS 2.0's first revision (D4040), which is in the
    ///  bibliography, and each build resolves the listing's names; the controller and the PROM, which have no listing,
    ///  give none.
    /// </summary>
    /// <param name="revision">The build's <c>REVISION</c>.</param>
    [TestMethod]
    [DataRow(1)]
    [DataRow(2)]
    public void OldNamesCiteTheListing(int revision)
    {
        AssemblyResult result = Cbm4040SdkModules.AssembleDos(Sources, revision);
        List<string> wrong = [];
        int count = 0;
        foreach (string path in Directory.EnumerateFiles(Sources, "*.asm"))
        {
            string name = Path.GetFileName(path);
            bool dos = name.StartsWith("Dos4040", StringComparison.Ordinal);
            foreach (DocumentationAlso also in DocumentationParser.Parse(File.ReadAllText(path), path).Comments
                .SelectMany(comment => DocumentationAlso.Of(comment.Sections)))
            {
                count++;
                if (!dos) { wrong.Add($"{name}: {also.Name} is an old name, but no listing of this ROM survives"); }
                if (also.Sources.Count == 0) { wrong.Add($"{name}: {also.Name} cites no document"); }
                foreach (string key in also.Sources)
                {
                    if (key != "D4040") { wrong.Add($"{name}: {also.Name} cites {key}, not the DOS's listing"); }
                    if (BasicAttribution.Bibliography.Find(key) is null)
                    {
                        wrong.Add($"{name}: {also.Name} cites {key}, not in the bibliography");
                    }
                }
            }
        }

        // Old names reach their definitions in the build, as code typed in from the listing uses them.
        foreach (string old in new[] { "JOBS", "SETJOB", "DSKINT", "ERRTAB", "ATNIRQ", "LISTEN", "TALK" })
        {
            result.HistoricalNames.ContainsKey(old).Should().BeTrue($"{old} is an old name in every build");
        }

        string found = string.Join(Environment.NewLine, wrong);
        wrong.Should().BeEmpty($"the DOS's old names cite its listing:{Environment.NewLine}{found}");
        count.Should().BeGreaterThan(MinimumOldNames, "the DOS keeps the listing's names");
    }

    /// <summary>
    ///  Each build has its own revision's code: revision 2 waits for a buffer's job before taking the buffer, and
    ///  revision 1's <c>Relative::LoadBlocks</c> has a return of its own.
    /// </summary>
    [TestMethod]
    public void EachBuildHasItsOwnCode()
    {
        IReadOnlyDictionary<string, long> first = Cbm4040SdkModules.AssembleDos(Sources, 1).Symbols;
        IReadOnlyDictionary<string, long> second = Cbm4040SdkModules.AssembleDos(Sources, 2).Symbols;
        second.Should().ContainKey("Files::GetBuffer::WaitForJob");
        first.Should().NotContainKey("Files::GetBuffer::WaitForJob");
        first.Should().ContainKey("Relative::LoadBlocks::Done");
        second.Should().NotContainKey("Relative::LoadBlocks::Done");
    }

    /// <summary>
    ///  A PET and its 4040, both from the SDK's builds with no dumps, format a disk, save a program on it and load it
    ///  back, in each of DOS 2.0's revisions.
    /// </summary>
    /// <param name="revision">DOS 2.0's revision.</param>
    [TestMethod]
    [DataRow(1)]
    [DataRow(2)]
    public void DriveRunsFromTheSdkBuilds(int revision)
    {
        PetModel model = PetModel.Pet2001Basic2;
        PetMachine machine = new(
            PetSdkModules.BuildRoms(model, Path.Join(BasicNames.Inputs, "Pet")),
            model,
            32,
            Cbm4040SdkModules.BuildRoms(revision, Sources));

        CommodoreDisk disk = CommodoreDisk.Blank();
        machine.Disks[0].Drive0.Insert(disk, "blank", "D64", changed: true);
        PetMachineTests.RunToReady(machine);

        PetDiskTests.DiskCommand(machine, "N0:RETROCORE,RC", seconds: 120).Should().Be(" 0 OK 0  0");
        PetDiskTests.Command(machine, "NEW");
        PetDiskTests.Command(machine, "10 PRINT\"DISK\";6*7");
        PetDiskTests.Command(machine, "SAVE\"0:PROG\",8");
        PetDiskTests.Command(machine, "NEW");
        PetDiskTests.Command(machine, "LOAD\"0:PROG\",8");
        string[] screen = PetDiskTests.Command(machine, "RUN");
        screen.Should().Contain(line => line.TrimEnd() == "DISK 42", "the program came back from the disk");

        CbmDosDisk.FromD64(D64Format.Write(disk).Image).ReadFile("PROG")
            .Should().NotBeEmpty("the disk holds the program");
    }

    /// <summary>
    ///  Without MAME's sets, the debugger runs a 4040 from the SDK's build: a 4032 comes with one as device 8, Add Card
    ///  offers a 4040 and connects one, and a 2040, which has no SDK sources yet, is refused.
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
                ["model"] = "pet4032",
                ["romDirectory"] = empty,
                ["roms"] = "sdk",
                ["controllers"] = false
            };

            using PetDebugTarget target = PetDebugTarget.Launch(args);
            Dictionary<string, HardwareRow> rows = target.Hardware().ToDictionary(row => row.Id);
            rows["ieee8"].Value.Should().Be("4040 dual disk drive", "a 4032 comes with a 4040");
            rows["ieee9"].Actions.Should().Contain("addCard");
            rows["ieee9"].Description.Should().Contain("4040").And.NotContain("2040");

            target.HardwareAction("ieee9", "add4040", []);
            target.Hardware().Single(row => row.Id == "ieee9").Value.Should().Be("4040 dual disk drive");
            FluentActions.Invoking(() => target.HardwareAction("ieee10", "add2040", []))
                .Should().Throw<ArgumentException>().WithMessage("*c2040*");
        }
        finally
        {
            Directory.Delete(empty);
        }
    }

    /// <summary>
    ///  With the dumps, the SDK's builds are MAME's chips, in both revisions.
    /// </summary>
    [TestMethod]
    public void SdkBuildsAreTheChips()
    {
        if (!File.Exists(Path.Join(Chips, "901468-11.uj1")) || !File.Exists(Path.Join(Chips, "901468-14.uj1")))
        {
            Assert.Inconclusive("Set RETROCORE_PET_ROMS to a folder with MAME's c4040 set unzipped.");
        }

        foreach (int revision in Cbm4040SdkModules.Revisions)
        {
            Cbm4040Roms chips = Cbm4040Roms.LoadFromDirectory(Chips, revision1: revision == 1);
            Cbm4040Roms built = Cbm4040SdkModules.BuildRoms(revision, Sources);
            built.Model.Should().Be(chips.Model);
            built.Dos.SequenceEqual(chips.Dos).Should().BeTrue($"revision {revision}'s DOS is the chips");
            built.Controller.SequenceEqual(chips.Controller).Should().BeTrue("the controller's ROM is 901466-04");
            built.Gcr.SequenceEqual(chips.Gcr).Should().BeTrue("the PROM is 901467");
        }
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
