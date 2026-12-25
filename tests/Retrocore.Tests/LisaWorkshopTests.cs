// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.IO.Compression;
using Retrocore.Machines.Lisa;
using Retrocore.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  Apple's Lisa Workshop 3.0 using disks that Retrocore made and changed.
/// </summary>
/// <remarks>
///  <para>
///   The tests are inconclusive without <c>RETROCORE_LISA_DISKS</c>, and an installed Workshop in a <c>workshop</c> folder
///   beside it.
///  </para>
/// </remarks>
[TestClass]
public sealed class LisaWorkshopTests
{
    /// <summary>
    ///  The Workshop starts from a hard disk with a file added. Its File Manager then repairs a floppy, copies files on it
    ///  and between the two, and deletes all but a locked one, and what it leaves is whole.
    /// </summary>
    [TestMethod]
    [Timeout(300_000, CooperativeCancellation = true)]
    public void TheWorkshopUsesOurDisks()
    {
        string folder = Path.Join(LisaDiskController.DiskDirectory(), "..", "workshop");
        string profile = Path.Join(folder, "workshop30.image.gz");
        if (!File.Exists(profile))
        {
            Assert.Inconclusive("Put the installed Workshop in a workshop folder beside RETROCORE_LISA_DISKS.");
        }

        byte[] text = PascalTextFile.Write("Hello from outside.\n    An indented line.\n", trim: false);
        LisaFiles hard = Open(Unpacked(profile), ".image");
        hard = Open(hard.MakeDirectory("Ours"), ".image");
        byte[] started = hard.Write("Ours/first.text", text);

        LisaFiles floppy = Open(NewImage.Create(NewImage.Kinds.First(kind => kind.Id == "lisa"), ".dc42", "Work"), ".dc42");
        floppy = Open(floppy.MakeDirectory("Sub"), ".dc42");
        for (int number = 10; number < 50; number++)
        {
            floppy = Open(floppy.Write($"Sub/f{number}.text", text), ".dc42");
        }

        DiskCopyImage disk = DiskCopyImage.Load(floppy.SetLocked("Sub/f15.text", locked: true));

        LisaMachine lisa = LisaRoms.CreateMachine();
        File.ReadAllBytes(Path.Join(folder, "workshop30.pram")).CopyTo(lisa.Bus.Floppy.Ram);
        TaggedBlockDevice drive = ProFileImage.LoadRaw(started);
        lisa.Bus.ProFile.Drive.Insert(drive, "workshop", "raw");

        // The COP sets its RAM as it starts, so the clock waits for that.
        Run(1);
        lisa.Bus.Cops.SetClock(year: 4, day: 200, hour: 12, minute: 0, second: 0, tenths: 0);
        Run(90);
        Type("F", 6);
        lisa.Bus.Floppy.Drive.Insert(disk, "work", "image");
        Run(3);
        Type("S", 3);
        Type("lower\r", 90);
        Type("C", 3);
        Type("-paraport-ours-first.text,-lower-first.text\r", 15);
        Type("C", 3);
        Type("-lower-sub-f49.text,-lower-second.text\r", 15);
        Type("C", 3);
        Type("-lower-sub-f49.text,-paraport-ours-second.text\r", 15);
        Type("D", 3);
        Type("-lower-sub-f1=\r", 8);
        Type("Y", 25);

        // It stops at the locked file until a space.
        Type(" ", 15);
        Type("U", 3);
        Type("lower\r", 15);
        lisa.Bus.Floppy.Drive.Disk.Should().BeNull("the Workshop ejects a disk that it is done with");

        floppy = Open(disk.ToImage(), ".dc42");
        VolumeCheck.Check(floppy).Should().BeEmpty();
        floppy.List().Select(file => file.Name).Should().Equal("first.text", "second.text", "Sub");
        floppy.Read("first.text").Should().Equal(text);
        floppy.Read("second.text").Should().Equal(text);
        floppy.List("Sub")[0].Name.Should().Be("f15.text");
        floppy.Deleted().Should().NotBeEmpty();

        hard = Open(ProFileImage.ToRawImage(drive), ".image");
        hard.Read("Ours/second.text").Should().Equal(text);

        void Run(double seconds) => lisa.RunTo(lisa.Clock + (ulong)(seconds * LisaMachine.ClocksPerSecond));

        void Type(string keys, double seconds)
        {
            foreach (char key in keys) { lisa.Keyboard.Type(key); }
            while (lisa.Keyboard.Pending > 0) { Run(0.05); }
            Run(seconds);
        }
    }

    private static byte[] Unpacked(string path)
    {
        using MemoryStream unpacked = new();
        using GZipStream packed = new(File.OpenRead(path), CompressionMode.Decompress);
        packed.CopyTo(unpacked);
        return unpacked.ToArray();
    }

    private static LisaFiles Open(byte[] image, string extension) =>
        MediaRecognizer.Read(image, extension)[0].Volumes.Should().ContainSingle().Which.Should().BeOfType<LisaFiles>().Subject;
}
