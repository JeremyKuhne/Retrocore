// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Basic;
using Retrocore.Debug;
using Retrocore.Media;
using Retrocore.Media.Commodore;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  Export writes BASIC programs to disk images as each BASIC's <c>SAVE</c> does, and Import reads them back.
/// </summary>
[TestClass]
public class BasicDiskFilesTests
{
    private readonly string _folder = Directory.CreateTempSubdirectory("retrocore-basic-").FullName;

    /// <summary>
    ///  Deletes the test's files.
    /// </summary>
    [TestCleanup]
    public void Cleanup() => Directory.Delete(_folder, recursive: true);

    /// <summary>
    ///  A program goes on its system's disk with its type and address, is listed, and reads back; another is written
    ///  over it only when asked.
    /// </summary>
    /// <param name="fileSystem">The disk's file system.</param>
    /// <param name="dialect">The BASIC.</param>
    /// <param name="type">The file's type there.</param>
    /// <param name="address">Its address or auxiliary type, or -1 for none.</param>
    [TestMethod]
    [DataRow("DOS 3.3", "applesoft", "A", -1)]
    [DataRow("DOS 3.3", "applesoft original", "A", -1)]
    [DataRow("DOS 3.3", "integer", "I", -1)]
    [DataRow("ProDOS", "applesoft", "BAS", 0x0801)]
    [DataRow("ProDOS", "integer", "INT", 0)]
    [DataRow("SOS", "business", "BASIC", 0x0200)]
    [DataRow("SOS data", "business", "$09", 0x0200)]
    public void ProgramsGoBothWays(string fileSystem, string dialect, string type, int address)
    {
        BasicDialect basic = Dialect(dialect);
        string disk = Disk(fileSystem);
        BasicProgram program = Program("10 PRINT \"ONE\"\n20 GOTO 10\n", basic);

        BasicDiskFiles.Write(disk, number: null, "MENU", program, overwrite: false).Should().BeNull();
        IMediaVolume volume = MediaCommand.Open(disk, number: null).Volume;
        MediaFile file = volume.List().Single(file => file.Name == "MENU");
        file.Type.Should().Be(type);
        (file.Address ?? -1).Should().Be(address);
        volume.Read("MENU").Should().Equal(program.ToImage());
        Listed(disk, basic).Should().Equal("MENU");
        BasicDiskFiles.Read(disk, number: 1, "menu", basic).ToText().Should().Be(program.ToText());

        BasicProgram second = Program("10 END\n", basic);
        Action again = () => BasicDiskFiles.Write(disk, number: null, "MENU", second, overwrite: false);
        again.Should().Throw<IOException>().WithMessage("The disk already has MENU.");
        BasicDiskFiles.Write(disk, number: null, "menu", second, overwrite: true).Should().BeNull();
        Listed(disk, basic).Should().Equal("MENU");
        BasicDiskFiles.Read(disk, number: null, "MENU", basic).ToText().Should().Be(second.ToText());
    }

    /// <summary>
    ///  A program in a directory is listed by its path; another BASIC's is not, and says whose it is when it is read; and
    ///  a BASIC does not write to a system it does not run on.
    /// </summary>
    [TestMethod]
    public void OtherBasicsStayApart()
    {
        string disk = Disk("ProDOS");
        MediaCommand.Change(disk, number: null, TextWriter.Null, volume => ((IDirectoryVolume)volume).MakeDirectory("WORK"));
        BasicProgram program = Program("10 END\n", BasicDialect.AppleSoft);
        BasicDiskFiles.Write(disk, number: null, "WORK/MENU", program, overwrite: false);
        Listed(disk, BasicDialect.AppleSoft).Should().Equal("WORK/MENU");
        Listed(disk, BasicDialect.Integer).Should().BeEmpty();

        Action other = () => BasicDiskFiles.Read(disk, number: null, "WORK/MENU", BasicDialect.Integer);
        other.Should().Throw<InvalidOperationException>().WithMessage("WORK/MENU is a program in *, not *.");
        Action directory = () => BasicDiskFiles.Read(disk, number: null, "WORK", BasicDialect.AppleSoft);
        directory.Should().Throw<InvalidOperationException>().WithMessage("WORK is not a BASIC program.");
        disk = Disk("SOS");
        Action write = () => BasicDiskFiles.Write(disk, number: null, "X", program, overwrite: false);
        write.Should().Throw<NotSupportedException>();
        ((bool?)BasicDiskFiles.List(disk, BasicDialect.AppleSoft)["volumes"]?[0]?["writable"]).Should().BeFalse();
    }

    /// <summary>
    ///  A PET's program on a Commodore disk becomes the machine's own BASIC's, which has its program elsewhere.
    /// </summary>
    [TestMethod]
    public void AProgramBecomesTheMachinesOwn()
    {
        CbmDosDisk disk = CbmDosDisk.Format("DISK", "01");
        disk.AddProgram("MENU", [0x01, 0x04, .. Program("10 END\n", BasicDialect.PetBasic4).ToImage()]);
        string path = Path.Join(_folder, "disk.d64");
        File.WriteAllBytes(path, disk.ToD64());
        Listed(path, BasicDialect.C64Basic).Should().Equal("MENU");
        BasicProgram program = BasicDiskFiles.Read(path, number: null, "MENU", BasicDialect.C64Basic);
        program.Dialect.Should().BeSameAs(BasicDialect.C64Basic);
        program.ToText().Should().Be("10 END\n");
    }

    /// <summary>
    ///  A file that is no disk image has no volumes.
    /// </summary>
    [TestMethod]
    public void AProgramFileIsNoDisk()
    {
        string path = Path.Join(_folder, "program.bin");
        File.WriteAllBytes(path, Program("10 END\n", BasicDialect.AppleSoft).ToImage());
        BasicDiskFiles.List(path, BasicDialect.AppleSoft)["volumes"].Should().BeOfType<JsonArray>().Which.Should().BeEmpty();
    }

    private static string[] Listed(string disk, BasicDialect dialect)
    {
        JsonArray files = BasicDiskFiles.List(disk, dialect)["volumes"]?[0]?["files"] as JsonArray
            ?? throw new AssertFailedException("The disk has no volume.");

        return [.. files.Select(file => (string?)file?["path"] ?? "")];
    }

    private static BasicDialect Dialect(string name) => name switch
    {
        "applesoft" => BasicDialect.AppleSoft,
        "applesoft original" => BasicDialect.AppleSoftOriginal,
        "integer" => BasicDialect.Integer,
        _ => BasicDialect.BusinessBasic
    };

    private static BasicProgram Program(string text, BasicDialect dialect) =>
        BasicProgram.Parse(text, dialect).Program ?? throw new AssertFailedException("The program does not parse.");

    private string Disk(string fileSystem)
    {
        // Only the kernel on a disk says that it is SOS's.
        SosVolumeBuilder sos = new("DISK");
        if (fileSystem == "SOS") { sos.Add("SOS.KERNEL", fileType: 12, auxType: 0, new byte[512]); }
        string path = Path.Join(_folder, "disk.dsk");
        File.WriteAllBytes(path, fileSystem switch
        {
            "DOS 3.3" => MediaVolumeTests.Dos(),
            "SOS" or "SOS data" => sos.Build(proDosOrder: false),
            _ => DosDisk.FromProDosOrder(MediaExplorerFixtures.ProDos(280))
        });

        return path;
    }
}
