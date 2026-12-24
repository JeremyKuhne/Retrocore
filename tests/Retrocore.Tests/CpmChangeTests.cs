// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Hosting;
using Retrocore.Machines.Apple2;
using Retrocore.Media;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  Tests of changing the files on CP/M disks.
/// </summary>
[TestClass]
public sealed class CpmChangeTests
{
    /// <summary>
    ///  Each change reads back from each machine's images, and the original stays as it was.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="extension">The image's extension.</param>
    [TestMethod]
    [DataRow("SoftCard", ".dsk")]
    [DataRow("SoftCard", ".po")]
    [DataRow("SoftCard", ".woz")]
    [DataRow("SoftCard", ".2mg")]
    [DataRow("Altair", ".dsk")]
    [DataRow("8-inch", ".dsk")]
    [DataRow("8-inch", ".imd")]
    [DataRow("8-inch", ".dmk")]
    [DataRow("Kaypro II", ".img")]
    [DataRow("Kaypro II", ".imd")]
    [DataRow("Kaypro 4", ".img")]
    [DataRow("Kaypro 4", ".dmk")]
    [DataRow("Model 4", ".dmk")]
    [DataRow("Model 4", ".jv3")]
    [DataRow("Model 4", ".imd")]
    public void ChangesReadBack(string machine, string extension)
    {
        byte[] image = Blank(machine, extension);
        byte[] before = [.. image];
        IEditableVolume volume = Open(image, extension);
        volume.FileSystem.Should().Be($"CP/M ({machine})");
        byte[] data = [.. Enumerable.Range(0, 300 * 128).Select(index => (byte)(index * 7))];

        IEditableVolume changed = Open(volume.Write("maze.com", data), extension);
        changed.List().Should().Equal(new MediaFile("MAZE.COM", "MAZE.COM", "COM", data.Length, Sectors: changed.List()[0].Sectors));
        changed.Read("MAZE.COM").Should().Equal(data);
        changed.Invoking(there => there.Write("MAZE.COM", [1])).Should().Throw<IOException>().WithMessage("*--overwrite*");

        changed = Open(changed.SetLocked("MAZE.COM", locked: true), extension);
        changed.List()[0].Locked.Should().BeTrue();
        changed.Invoking(there => there.Write("maze.com", [1], overwrite: true)).Should().Throw<IOException>().WithMessage("*is locked*");
        changed.Invoking(there => there.Rename("MAZE.COM", "A")).Should().Throw<IOException>().WithMessage("*read-only*");
        changed.Invoking(there => there.Delete("MAZE.COM")).Should().Throw<IOException>().WithMessage("*read-only*");

        // Every entry of a long file is unlocked, renamed and given to another user.
        changed = Open(changed.SetLocked("MAZE.COM", locked: false), extension);
        changed = Open(changed.Rename("MAZE.COM", "play"), extension);
        changed = Open(changed.Rename("PLAY", "3:play.txt"), extension);
        changed.List().Select(file => (file.Path, file.Length)).Should().Equal(("3:PLAY.TXT", data.Length));
        changed.Read("3:PLAY.TXT").Should().Equal(data);
        changed.Invoking(there => there.Delete("PLAY.TXT")).Should().Throw<FileNotFoundException>();

        // A shorter file gives its blocks back, and one user's file is not another's.
        changed = Open(changed.Write("3:play.txt", [1, 2, 3], overwrite: true), extension);
        changed = Open(changed.Write("PLAY.TXT", [], new(Locked: true)), extension);
        changed.List().Select(file => (file.Path, file.Length, file.Locked)).Should().BeEquivalentTo(
            [("3:PLAY.TXT", 128, false), ("PLAY.TXT", 0, true)]);

        changed = Open(changed.SetLocked("PLAY.TXT", locked: false), extension);
        changed = Open(Open(changed.Delete("PLAY.TXT"), extension).Delete("3:PLAY.TXT"), extension);
        changed.List().Should().BeEmpty();
        changed.Space.Should().Be(volume.Space);
        image.Should().Equal(before);
    }

    /// <summary>
    ///  What CP/M would not take is refused, and nothing is written when a file does not fit.
    /// </summary>
    [TestMethod]
    public void RefusesWhatCpmCannotHold()
    {
        IEditableVolume volume = Open(Open(CpmVolumeTests.Blank("Kaypro II", ".img"), ".img").Write("A.B", [1]), ".img");
        volume = Open(volume.Write("C", [1]), ".img");
        foreach (string name in (string[])["", ".COM", "NINELETTR", "A.LONG", "A B", "A*", "A_B", "A.B.C", "16:A", "X:A", ":A", "\u00C9"])
        {
            volume.Invoking(there => there.Write(name, [1])).Should().Throw<ArgumentException>(name).WithMessage("*not a CP/M file*");
            volume.Invoking(there => there.Rename("C", name)).Should().Throw<ArgumentException>(name).WithMessage("*not a CP/M file*");
        }

        volume.Invoking(there => there.Rename("C", "a.b")).Should().Throw<IOException>().WithMessage("*already has 'A.B'*");
        volume.Invoking(there => there.Rename("C", "c")).Should().NotThrow();

        // Other ways to write a name are the same file's.
        volume.Invoking(there => there.Write("0:c.", [1])).Should().Throw<IOException>().WithMessage("*already has 'C'*");
        Open(volume.Write("0:C", [7], overwrite: true), ".img").Read("00:c.")[0].Should().Be(7);

        // MBASIC keeps the case a name is typed in, so a disk can have two that differ only in case.
        byte[] cases = Open(volume.Write("B.B", [1]), ".img").Write("Z.B", [2]);
        cases[cases.AsSpan().IndexOf("B       B  "u8)] = (byte)'z';
        Open(cases, ".img").Invoking(there => there.Rename("z.B", "Z.B")).Should().Throw<IOException>().WithMessage("*already has 'Z.B'*");
        volume.Invoking(there => there.Rename("D", "E")).Should().Throw<FileNotFoundException>();
        volume.Invoking(there => there.SetLocked("D", locked: true)).Should().Throw<FileNotFoundException>();
        volume.Invoking(there => there.Write("D", [1], new("TXT"))).Should().Throw<ArgumentException>().WithMessage("*no type*");
        volume.Invoking(there => there.Write("D", [1], new(Address: 0x100))).Should().Throw<ArgumentException>().WithMessage("*no address*");
        volume.Invoking(there => there.Write("D", new byte[190 * 1024])).Should().Throw<IOException>().WithMessage("*does not fit*");
        volume.Invoking(there => there.Write("C", new byte[191 * 1024], overwrite: true)).Should().Throw<IOException>();

        // C's own block is free again for what replaces it.
        volume.Invoking(there => there.Write("C", new byte[190 * 1024], overwrite: true)).Should().NotThrow();
        for (int file = 0; file < 62; file++) { volume = Open(volume.Write($"F{file}", []), ".img"); }
        volume.Invoking(there => there.Write("MORE", [])).Should().Throw<IOException>().WithMessage("*directory has no room*");
    }

    /// <summary>
    ///  A name's attributes, and characters CP/M does not type, stay when its file changes; a user's file past the last
    ///  that CP/M reaches is the system's.
    /// </summary>
    [TestMethod]
    public void KeepsTheNamesAttributes()
    {
        byte[] image = Open(CpmVolumeTests.Blank("Kaypro II", ".img"), ".img").Write("NAME.TYP", [1]);
        int entry = image.AsSpan().IndexOf("NAME    TYP"u8) - 1;
        image[entry + 1] |= 0x80;
        image[entry + 2] = (byte)'a';
        image[entry + 10] |= 0x80;
        byte[] name = image[(entry + 1)..(entry + 12)];
        image = Open(image, ".img").Write("NAME.TYP", [2], overwrite: true);
        image[(entry + 1)..(entry + 12)].Should().Equal(name);
        Open(image, ".img").List().Should().ContainSingle().Which.Should().Match<MediaFile>(file => file.Hidden && file.Name == "NaME.TYP");
        image = Open(image, ".img").Rename("NAME.TYP", "B");
        image[(entry + 1)..(entry + 12)].Should().Equal([(byte)('B' | 0x80), .. "       "u8, (byte)' ', (byte)(' ' | 0x80), (byte)' ']);

        image[entry] = 31;
        IEditableVolume system = Open(image, ".img");
        foreach (Action<IEditableVolume> change in (Action<IEditableVolume>[])
        [
            there => there.Delete("31:B"),
            there => there.Rename("31:B", "C"),
            there => there.SetLocked("31:B", locked: true),
            there => there.Write("31:B", [1], overwrite: true)
        ])
        {
            system.Invoking(change).Should().Throw<IOException>().WithMessage("*is the system's*");
        }
    }

    /// <summary>
    ///  A locked image is not changed, nor a sector with a bad checksum; a flux or Teledisk image is only read.
    /// </summary>
    [TestMethod]
    public void AnImageThatCannotTakeAChangeRefusesIt()
    {
        foreach (string extension in (string[])[".dmk", ".jv3"])
        {
            FloppyDisk disk = Trs80(CpmVolumeTests.Blank("Model 4", extension), extension);
            disk.IsWriteProtected = true;
            byte[] locked = extension == ".jv3" ? Jv3Format.Write(disk) : DmkFormat.Write(disk);
            Open(locked, extension).Invoking(there => there.Write("A", [1])).Should().Throw<IOException>().WithMessage("*is locked*");

            disk.IsWriteProtected = false;
            FloppySector directory = disk.Track(2, 0)[0];
            disk.Write(directory, directory.Data, directory.DataAddressMark, crcError: true);
            byte[] damaged = extension == ".jv3" ? Jv3Format.Write(disk) : DmkFormat.Write(disk);
            Open(damaged, extension).Invoking(there => there.Write("A", [1])).Should().Throw<InvalidDataException>();
        }

        FloppyChanges.Takes("TD0").Should().BeFalse();
        FloppyChanges.Takes("A2R").Should().BeFalse();
        FloppyChanges.Takes("SCP").Should().BeFalse();
    }

    /// <summary>
    ///  A long run of random changes leaves every file as a copy of the disk's files has it, no block with two files,
    ///  and all of the disk free at the end.
    /// </summary>
    /// <param name="machine">The machine, whose disk's blocks and extents differ.</param>
    [TestMethod]
    [DataRow("SoftCard")]
    [DataRow("Altair")]
    [DataRow("Kaypro 4")]
    public void RandomChangesKeepEveryFile(string machine)
    {
        Random random = new(1974);
        IEditableVolume volume = Open(CpmVolumeTests.Blank(machine, ".dsk"), ".dsk");
        int free = volume.Space?.Free ?? 0;
        Dictionary<string, byte[]> files = [];
        for (int change = 0; change < 150; change++)
        {
            string path = $"{(random.Next(4) == 0 ? "5:" : "")}F{random.Next(12)}.DAT";
            byte[] image;
            if (!files.ContainsKey(path) || random.Next(3) == 0)
            {
                byte[] data = new byte[random.Next(40 * 1024) / 128 * 128];
                random.NextBytes(data);
                try
                {
                    image = volume.Write(path, data, overwrite: true);
                }
                catch (IOException)
                {
                    continue;
                }

                files[path] = data;
            }
            else if (random.Next(2) == 0)
            {
                image = volume.Delete(path);
                files.Remove(path);
            }
            else
            {
                string next = $"N{change}";
                image = volume.Rename(path, $"0:{next}");
                files[next] = files[path];
                files.Remove(path);
            }

            volume = Open(image, ".dsk");
            volume.List().Select(file => file.Path).Should().BeEquivalentTo(files.Keys);
            volume.Space?.Free.Should().Be(free - volume.List().Sum(file => file.Sectors));
            foreach ((string name, byte[] data) in files)
            {
                volume.Read(name).AsSpan().SequenceEqual(data).Should().BeTrue();
            }
        }

        foreach (string path in files.Keys) { volume = Open(volume.Delete(path), ".dsk"); }
        volume.Space?.Free.Should().Be(free);
    }

    /// <summary>
    ///  The SoftCard's CP/M lists and types what was put on its disk, sees its locks, and changes it in turn.
    /// </summary>
    [TestMethod]
    public void CpmTakesAChangedDisk()
    {
        const string Disk = "CPM2.2(56k).dsk";
        IEditableVolume volume = Open(Apple2CpmTests.Image(Disk), ".dsk");
        volume = Open(volume.Delete("GBASIC.COM"), ".dsk");
        volume = Open(volume.Write("HELLO.TXT", Encoding.ASCII.GetBytes("PUT HERE BY RETROCORE\r\n\x1A")), ".dsk");
        volume = Open(volume.Write("LOCKED.TXT", [0x1A], new(Locked: true)), ".dsk");
        volume = Open(volume.Write("OLD.TXT", [0x1A]), ".dsk");
        volume = Open(volume.Rename("OLD.TXT", "NEW.TXT"), ".dsk");
        byte[] image = volume.Write("GONE.TXT", [0x1A]);

        Apple2Machine machine = Apple2CpmTests.Boot(image, Disk, Apple2Model.IIPlus);
        Apple2CpmTests.RunUntil(machine, "A>", seconds: 20);
        Command("TYPE HELLO.TXT", "PUT HERE BY RETROCORE");
        Command("ERA GONE.TXT", "A>");
        Command("REN NEWER.TXT=NEW.TXT", "A>");
        Command("PIP COPY.TXT=HELLO.TXT", "A>");
        Command("ERA LOCKED.TXT", "R/O");

        WozDisk disk = machine.Drives[0].Eject() ?? throw new InvalidOperationException("The disk left the drive.");
        IEditableVolume after = Open(disk.Export(), ".woz");
        after.List().Select(file => file.Path).Should().Contain(["HELLO.TXT", "LOCKED.TXT", "NEWER.TXT", "COPY.TXT"]);
        after.List().Select(file => file.Path).Should().NotContain(["NEW.TXT", "GONE.TXT"]);
        after.Read("COPY.TXT").Should().Equal(after.Read("HELLO.TXT"));

        void Command(string text, string output)
        {
            Apple2CpmTests.Type(machine, text + "\r");
            MediaRun.Until(
                new Apple2DebugTarget(machine, machine.Bus.Model),
                () => Apple2CpmTests.Screen(machine).Split(text) is [_, string after] && after.Contains(output, StringComparison.Ordinal),
                20UL * BasicMachines.IIeClock,
                $"'{output}' after {text}",
                checkInterval: BasicMachines.IIeClock / 10);
        }
    }

    private static FloppyDisk Trs80(byte[] image, string extension) =>
        extension == ".jv3" ? Jv3Format.Read(image) : DmkFormat.Read(image);

    private static IEditableVolume Open(byte[] image, string extension) =>
        MediaRecognizer.Read(image, extension)[0].Volumes[0].Should().BeAssignableTo<IEditableVolume>().Subject;

    /// <summary>
    ///  Makes a disk with no files, in any of the formats its machine's disk is changed in.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="extension">The format's extension.</param>
    /// <returns>The image.</returns>
    internal static byte[] Blank(string machine, string extension)
    {
        byte[] image = CpmVolumeTests.Blank(machine, machine == "Model 4" && extension == ".imd" ? ".dmk" : extension);
        switch (machine, extension)
        {
            case ("SoftCard", ".woz"):
            {
                WozDisk disk = SectorDiskConverter.Convert(image, proDosOrder: false);
                disk.IsWriteProtected = false;
                return disk.Export();
            }

            case ("SoftCard", ".2mg"):
                return ProDosChangeTests.TwoImg(DosDisk.ToProDosOrder(image));
            case ("Model 4", ".imd"):
                return ImdFormat.Encode(DmkFormat.Read(image)).Bytes;
            case ("8-inch", ".imd"):
                return ImdFormat.Encode(Ibm3740Format.Read(image)).Bytes;
            case ("8-inch", ".dmk"):
                return DmkFormat.Write(Ibm3740Format.Read(image));
            case (_, ".imd"):
                return ImdFormat.Encode(KayproFormat.Read(image)).Bytes;
            case ("Kaypro 4", ".dmk"):
                return DmkFormat.Write(KayproFormat.Read(image));
            default:
                return image;
        }
    }
}
