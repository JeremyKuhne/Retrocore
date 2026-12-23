// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using System.Text.Json.Nodes;
using Retrocore.Basic;
using Retrocore.Hosting;
using Retrocore.Machines.Ti99;
using Retrocore.Media.Floppy;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

// What the console does with the files that the media manager writes.
public sealed partial class Ti99RomTests
{
    /// <summary>
    ///  TI BASIC loads, runs, reads, replaces and deletes files on a disk made here, and what it leaves is read back.
    /// </summary>
    [TestMethod]
    public void TiBasicUsesADiskMadeHere()
    {
        const string System = Ti99Volumes.FileSystem;
        Ti99Machine machine = Start(args: new JsonObject { ["diskController"] = true });
        machine.DiskController.Should().NotBeNull();
        ConvertedFile program = TextConversion.FromLocal(System, "sums.bas", "10 PRINT \"SUM \";2+2\n20 PRINT \"END\"\n"u8.ToArray())
            ?? throw new AssertFailedException("No program.");

        ConvertedFile text = TextConversion.FromLocal(System, "lines.txt", "FIRST\nSECOND\n"u8.ToArray())
            ?? throw new AssertFailedException("No text.");

        Ti99Files volume = Volume(NewImage.Create(NewImage.Kinds.First(kind => kind.Id == "ti99"), ".dsk", "MADEHERE"));
        volume = Volume(volume.Write("GONE", new byte[5000]));
        volume = Volume(volume.Write("SUMS", program.Contents, new(program.Type)));
        volume = Volume(volume.Write("LINES", text.Contents, new(text.Type)));
        volume = Volume(volume.Write("KEEP", [1, 2, 3], new(Locked: true)));
        volume = Volume(volume.Delete("GONE"));
        int free = volume.Space?.Free ?? 0;
        FloppyDisk disk = Ti99DiskFormat.Read(volume.WriteSector(0, volume.ReadSector(0)));
        machine.DiskController.Insert(0, disk);

        Type(machine, "OLD DSK1.SUMS\rRUN\r");
        machine.Run(5 * Second);
        Screen(machine).Should().Contain("SUM  4").And.Contain("END");
        Type(machine, "30 PRINT \"MORE\"\rSAVE DSK1.AGAIN\rDELETE \"DSK1.KEEP\"\r");
        machine.Run(5 * Second);
        Screen(machine).Should().Contain("I/O ERROR", "KEEP is protected");
        Type(machine, "NEW\r10 OPEN #1:\"DSK1.LINES\",INPUT ,DISPLAY ,VARIABLE 80\r20 INPUT #1:A$\r30 PRINT A$\r");
        Type(machine, "40 IF EOF(1)=0 THEN 20\r50 CLOSE #1\r60 OPEN #1:\"DSK1.LINES\",APPEND,DISPLAY ,VARIABLE 80\r70 PRINT #1:\"THIRD\"\r");
        Type(machine, "80 CLOSE #1\r90 DELETE \"DSK1.SUMS\"\rRUN\r");
        machine.Run(20 * Second);
        Screen(machine).Should().Contain("FIRST").And.Contain("SECOND").And.Contain("** DONE **");
        Type(machine, "NEW\r10 OPEN #1:\"DSK1.\",INPUT ,INTERNAL,RELATIVE\r20 INPUT #1:A$,B,C,D\r");
        Type(machine, "30 PRINT A$;B;C;D\r40 IF A$<>\"\" THEN 20\rRUN\r");
        machine.Run(10 * Second);

        Ti99Files left = Volume(Ti99DiskFormat.Encode(disk).Bytes);
        left.List().Select(file => (file.Path, file.Type, file.Sectors, file.Locked)).Should().Equal(
            ("AGAIN", "PROGRAM", 2, false),
            ("KEEP", "PROGRAM", 2, true),
            ("LINES", "DIS/VAR 80", 2, false));

        // The catalog counts them as the volume does.
        left.Space?.Free.Should().Be(free);
        Screen(machine).Should().Contain($"MADEHERE 0  358  {free}").And.Contain("AGAIN 5  2  0").And.Contain("KEEP-5  2  0").And.Contain("LINES 2  2  80");
        FilePreview.Of(System, left.List()[0], left.Read("AGAIN")).Text.Should().Be("10 PRINT \"SUM \";2+2\n20 PRINT \"END\"\n30 PRINT \"MORE\"\n");
        FilePreview.Of(System, left.List()[2], left.Read("LINES")).Text.Should().Be("FIRST\nSECOND\nTHIRD\n");

        // What it deleted comes back.
        DeletedFile sums = left.Deleted().Should().Contain(file => file.Name == "SUMS").Which;
        Volume(left.Recover(sums)).Read("SUMS").Should().Equal(program.Contents);
    }

    /// <summary>
    ///  Extended BASIC loads a program too long for video memory and merges another, and its own files of both kinds are
    ///  read back.
    /// </summary>
    [TestMethod]
    public void ExtendedBasicUsesADiskMadeHere()
    {
        const string System = Ti99Volumes.FileSystem;
        Ti99Machine machine = StartExtendedBasic(new JsonObject
        {
            ["diskController"] = true,
            ["memoryExpansion"] = true
        });

        string listing = string.Concat(Enumerable.Range(1, 300).Select(line => $"{line} A$=\"{new string('X', 40)}\" :: A=A+1\n"));
        ConvertedFile program = TextConversion.FromLocal(System, "long.bas", Encoding.UTF8.GetBytes(listing + "301 PRINT \"COUNT\";A\n"))
            ?? throw new AssertFailedException("No program.");

        program.Type.Should().Be(Ti99Programs.LongType);
        BasicProgram more = BasicProgram.Parse("302 PRINT \"MERGED\" ! NEW\n", BasicDialect.TiExtendedBasic).Program
            ?? throw new AssertFailedException("No program.");

        Ti99Files volume = Volume(NewImage.Create(NewImage.Kinds.First(kind => kind.Id == "ti99"), ".dsk"));
        volume = Volume(volume.Write("LONG", program.Contents, new(program.Type)));
        volume = Volume(volume.Write("MORE", Ti99Programs.Write(Ti99Programs.MergeType, more, 0), new(Ti99Programs.MergeType)));
        FloppyDisk disk = Ti99DiskFormat.Read(volume.WriteSector(0, volume.ReadSector(0)));
        machine.DiskController.Should().NotBeNull();
        machine.DiskController.Insert(0, disk);

        // It has looked for a program to start by then.
        machine.Run(5 * Second);
        Type(machine, "OLD DSK1.LONG\r");
        machine.Run(40 * Second);
        Type(machine, "MERGE DSK1.MORE\r");
        machine.Run(10 * Second);
        Type(machine, "RUN\r");
        machine.Run(20 * Second);
        Screen(machine).Should().Contain("COUNT 300").And.Contain("MERGED");
        Type(machine, "SAVE DSK1.AGAIN\r");
        machine.Run(40 * Second);
        Type(machine, "SAVE DSK1.LINES,MERGE\r");
        machine.Run(60 * Second);

        Ti99Files left = Volume(Ti99DiskFormat.Encode(disk).Bytes);
        left.List().Select(file => (file.Path, file.Type)).Should().Equal(
            ("AGAIN", Ti99Programs.LongType),
            ("LINES", Ti99Programs.MergeType),
            ("LONG", Ti99Programs.LongType),
            ("MORE", Ti99Programs.MergeType));

        string whole = $"{listing}301 PRINT \"COUNT\";A\n302 PRINT \"MERGED\" ! NEW\n";
        FilePreview.Of(System, left.List()[0], left.Read("AGAIN")).Text.Should().Be(whole);
        FilePreview.Of(System, left.List()[1], left.Read("LINES")).Text.Should().Be(whole);

        // The same files as are written here.
        BasicProgram again = Ti99Programs.Read(Ti99Programs.LongType, left.Read("AGAIN")) ?? throw new AssertFailedException("No program.");
        left.Read("LINES").Should().Equal(Ti99Programs.Write(Ti99Programs.MergeType, again, 0));
    }

    private static Ti99Files Volume(byte[] image) =>
        MediaRecognizer.Read(image, ".dsk")[0].Volumes[0].Should().BeOfType<Ti99Files>().Subject;
}
