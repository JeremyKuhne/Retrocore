// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Hosting;
using Retrocore.Machines.Apple2;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  Verifies that disks built from the SDK's DOS sources boot.
/// </summary>
[TestClass]
public sealed class DosDiskTests
{
    private const ushort Marker = 0x07;
    private const byte MarkerValue = 0x5A;

    private static readonly string s_inputs = Path.Join(AppContext.BaseDirectory, "Inputs");

    /// <summary>
    ///  Each DOS 3.3, written as INIT writes it (DOS where it runs) or as a System Master holds it (relocatable),
    ///  boots on a IIe built from the SDK, runs the greeting program, and that BRUNs a binary file.
    /// </summary>
    /// <param name="master">Whether to write the master's relocatable image.</param>
    /// <param name="year">Which DOS 3.3: 1983 or 1980.</param>
    [TestMethod]
    [DataRow(false, 1983)]
    [DataRow(true, 1983)]
    [DataRow(false, 1980)]
    [DataRow(true, 1980)]
    public void BuiltDiskBootsAndRunsHello(bool master, int year)
    {
        byte[] dos = SdkModules.AssembleDos(SdkModules.DosPath("Dos33.asm", s_inputs), master, year)
            .Sections[0]
            .Bytes
            .ToArray();

        // lda #MarkerValue / sta Marker / rts
        byte[] program = [0xA9, MarkerValue, 0x85, (byte)Marker, 0x60];
        byte[] disk = DosDisk.Create(
            DosDisk.Dos33Tracks(dos),
            [Hello("PROGRAM"), DosFile.Binary("PROGRAM", address: 0x0300, program)]);

        Apple2Machine machine = Boot(disk);
        machine.Bus.Peek(Marker).Should().Be(MarkerValue, "HELLO ran and BRUN PROGRAM ran the binary");
    }

    /// <summary>
    ///  DOS 3.2, written as INIT writes it or as its System Master holds it, boots from a 13-sector disk on the
    ///  SDK's 13-sector card, runs the greeting program, and that BRUNs a binary file.
    /// </summary>
    /// <param name="master">Whether to write the master's relocatable image.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void BuiltDos32DiskBootsAndRunsHello(bool master)
    {
        byte[] dos = SdkModules.AssembleDos(SdkModules.DosPath("Dos32.asm", s_inputs), master)
            .Sections[0]
            .Bytes
            .ToArray();

        byte[] program = [0xA9, MarkerValue, 0x85, (byte)Marker, 0x60];
        byte[] disk = DosDisk.Create(
            DosDisk.Dos32Tracks(dos),
            [Hello("PROGRAM"), DosFile.Binary("PROGRAM", address: 0x0300, program)],
            sectorsPerTrack: 13);

        Apple2Machine machine = Boot(disk, thirteen: true);
        machine.Bus.Peek(Marker).Should().Be(MarkerValue, "HELLO ran and BRUN PROGRAM ran the binary");
    }

    /// <summary>
    ///  DOS 3.2 changes a disk read from a <c>.d13</c>, which saves as a <c>.d13</c> that it boots and reads again.
    /// </summary>
    [TestMethod]
    public void Dos32ChangesADiskThatSavesAsD13()
    {
        byte[] image = Dos32Disk();
        LoadedDisk loaded = DiskIIImage.Load(image, "d13", writable: true);
        IImageCodec codec = loaded.Codec ?? throw new AssertFailedException("A .d13 has no codec.");
        codec.Encode(loaded.Disk.Snapshot()).Bytes.Should().Equal(image);

        Apple2Machine machine = Insert(loaded.Disk);
        Apple2CpmTests.RunUntil(machine, "FILE NOT FOUND", seconds: 20);
        Apple2CpmTests.Type(machine, "10 PRINT 111*3\rSAVE COUNT\rCATALOG\r");
        Apple2CpmTests.RunUntil(machine, "A 002 COUNT", seconds: 30);

        EncodedImage saved = codec.Encode(loaded.Disk.Snapshot());
        saved.Losses.Should().BeEmpty();
        saved.Notes.Should().BeEmpty();
        saved.Bytes.Should().HaveCount(image.Length).And.NotEqual(image);
        machine = Insert(DiskIIImage.Load(saved.Bytes, "d13", writable: true).Disk);
        Apple2CpmTests.RunUntil(machine, "FILE NOT FOUND", seconds: 20);
        Apple2CpmTests.Type(machine, "RUN COUNT\r");
        Apple2CpmTests.RunUntil(machine, "\n333 ", seconds: 20);

    }

    /// <summary>
    ///  A disk DOS 3.2 formats saves as a <c>.d13</c> that it boots. The sectors INIT leaves without data fields are no
    ///  loss, but a data field that does not read is.
    /// </summary>
    [TestMethod]
    public void Dos32FormatsADiskThatSavesAsD13()
    {
        Apple2Machine machine = Insert(SectorDiskConverter.ConvertThirteenSector(Dos32Disk()));
        Apple2CpmTests.RunUntil(machine, "FILE NOT FOUND", seconds: 20);

        // INIT saves the program in memory as the new disk's greeting program. It tries ever shorter gaps, from ones too
        // long for a track, so it takes a while.
        WozDisk blank = WozDisk.Load(WozDisk.CreateBlank().Export(), writable: true);
        blank.IsWriteProtected = false;
        machine.Drives[0].Insert(blank, "blank", "D13");
        Apple2CpmTests.Type(machine, "10 PRINT 111*3\rINIT HELLO\rCATALOG\r");
        Apple2CpmTests.RunUntil(machine, "A 002 HELLO", seconds: 300);

        SectorImageCodec codec = new("D13", proDosOrder: false);
        EncodedImage formatted = codec.Encode(blank.Snapshot());
        formatted.Losses.Should().BeEmpty();
        formatted.Notes.Should().ContainSingle().Which.Should().Contain("never written since the disk was formatted");
        machine = Insert(DiskIIImage.Load(formatted.Bytes, "d13", writable: true).Disk);
        Apple2CpmTests.RunUntil(machine, "\n333 ", seconds: 20);

        // Data that no longer reads is still a loss, on a disk with sectors that were never written.
        DiskTrack track = blank.Track(17 * 4) ?? throw new AssertFailedException("Track 17 is not formatted.");
        for (int bit = 0; bit < track.BitCount; bit += 1000) { blank.WriteBit(17 * 4, bit, !track.ReadBit(bit)); }
        codec.Encode(blank.Snapshot()).Losses.Should().Contain(loss => loss.StartsWith("Track 17 has", StringComparison.Ordinal));
    }

    /// <summary>
    ///  A copy of a disk's bits says whether it is the 13-sector card that starts it.
    /// </summary>
    [TestMethod]
    public void ADiskSaysWhichCardStartsIt()
    {
        WozDisk thirteen = SectorDiskConverter.ConvertThirteenSector(Dos32Disk());
        WozDisk sixteen = SectorDiskConverter.Convert(new byte[143360], proDosOrder: false);
        SectorDiskReader.StartsAsThirteenSector(thirteen).Should().BeTrue();
        SectorDiskReader.StartsAsThirteenSector(sixteen).Should().BeFalse();
        SectorDiskReader.StartsAsThirteenSector(WozDisk.Load(WozDisk.CreateBlank().Export())).Should().BeFalse();

        string folder = Directory.CreateTempSubdirectory("retrocore-sectors-").FullName;
        try
        {
            Apple2DebugTarget.NeedsThirteenSectors(Written("a.woz", thirteen.Export())).Should().BeTrue();
            Apple2DebugTarget.NeedsThirteenSectors(Written("b.woz", sixteen.Export())).Should().BeFalse();
            Apple2DebugTarget.NeedsThirteenSectors(Written("c.woz", [1, 2, 3])).Should().BeFalse("the drive says why it can't be read");
            Apple2DebugTarget.NeedsThirteenSectors(Path.Join(folder, "gone.d13")).Should().BeTrue();
            Apple2DebugTarget.NeedsThirteenSectors(diskImage: null).Should().BeFalse();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        string Written(string name, byte[] bytes)
        {
            string path = Path.Join(folder, name);
            File.WriteAllBytes(path, bytes);
            return path;
        }
    }

    /// <summary>
    ///  A name's characters without bit 7 are the screen's codes, for inverse and flashing ones, and are read as the
    ///  characters that show.
    /// </summary>
    [TestMethod]
    public void AnInverseNameIsReadAsItShows()
    {
        byte[] entry = new byte[35];
        entry.AsSpan(3, 30).Fill(0xA0);
        entry[2] = 0x82;

        // H and E inverse, L flashing, L and O plain, and 1 inverse.
        ((byte[])[0x08, 0x05, 0x4C, 0xCC, 0xCF, 0x31]).CopyTo(entry, 3);
        DosCatalogEntry read = DosDisk.Entry(entry, place: 0);
        (read.Name, read.Inverse).Should().Be(("HELLO1", 0b100111u));

        ((byte[])[0xC8, 0xC5, 0xCC, 0xCC, 0xCF, 0xA0]).CopyTo(entry, 3);
        read = DosDisk.Entry(entry, place: 0);
        (read.Name, read.Inverse).Should().Be(("HELLO", 0u));
    }

    /// <summary>
    ///  The tracks of a master build land where the System Master has them: the boot sector, BOOT 2 and RWTS in
    ///  track 0 sectors 0-9, and the relocator and DOS from track 0 sector 10 to track 2 sector 4.
    /// </summary>
    [TestMethod]
    public void MasterTracksMatchTheMaster()
    {
        string path = TestMedia.PathOf("iie-disks", "DOS 3.3 System Master - 680-0210-A (1982).dsk");
        if (!File.Exists(path)) { Assert.Inconclusive($"The DOS 3.3 System Master ({path}) is missing."); }

        byte[] master = File.ReadAllBytes(path);
        byte[] dos = SdkModules.AssembleDos(SdkModules.DosPath("Dos33.asm", s_inputs), master: true)
            .Sections[0]
            .Bytes
            .ToArray();

        // Track 2 sectors 5-15 are not DOS's: the master leaves them as INIT formatted them.
        const int Used = ((2 * 16) + 5) * DosDisk.SectorSize;
        DosDisk.Dos33Tracks(dos).AsSpan(0, Used).SequenceEqual(master.AsSpan(0, Used)).Should().BeTrue();
    }

    /// <summary>
    ///  A built disk's catalog holds each file with its type, length and track/sector list, as DOS reads it.
    /// </summary>
    [TestMethod]
    public void CatalogListsTheFiles()
    {
        byte[] data = new byte[300];
        byte[] disk = DosDisk.Create(new byte[3 * 16 * 256], [DosFile.Binary("DATA", address: 0x2000, data)]);

        Span<byte> vtoc = disk.AsSpan(17 * 16 * 256, 256);
        vtoc[1].Should().Be(17);
        vtoc[2].Should().Be(15);
        vtoc[0x35].Should().Be(16);

        Span<byte> catalog = disk.AsSpan(((17 * 16) + 15) * 256, 256);
        catalog[0x0B + 2].Should().Be((byte)DosFileType.Binary);
        catalog[0x0B + 3].Should().Be((byte)('D' | 0x80));
        catalog[0x0B + 33].Should().Be(3, "one track/sector list and two data sectors hold 304 bytes");

        int listTrack = catalog[0x0B];
        int listSector = catalog[0x0B + 1];
        Span<byte> list = disk.AsSpan(((listTrack * 16) + listSector) * 256, 256);
        int dataTrack = list[0x0C];
        int dataSector = list[0x0D];
        Span<byte> first = disk.AsSpan(((dataTrack * 16) + dataSector) * 256, 4);
        first.ToArray().Should().Equal(0x00, 0x20, 0x2C, 0x01);
    }

    // A greeting program that BRUNs the named binary.
    private static DosFile Hello(string program)
    {
        BasicParseResult parsed = BasicProgram.Parse($"10 PRINT CHR$(4);\"BRUN {program}\"\n", BasicDialect.AppleSoft);
        BasicProgram basic = parsed.Program ?? throw new AssertFailedException("The greeting program doesn't parse.");
        return DosFile.AppleSoft("HELLO", basic.ToImage(address: 0x0801));
    }

    // A 13-sector disk image with DOS 3.2 and no files.
    private static byte[] Dos32Disk()
    {
        byte[] dos = SdkModules.AssembleDos(SdkModules.DosPath("Dos32.asm", s_inputs), master: false)
            .Sections[0]
            .Bytes
            .ToArray();

        return DosDisk.Create(DosDisk.Dos32Tracks(dos), [], sectorsPerTrack: 13);
    }

    // An Enhanced IIe built from the SDK, with a Disk II card.
    private static Apple2Machine Machine(int sectors)
    {
        Apple2Machine machine = new(Apple2Model.IIeEnhanced, SdkModules.BuildRoms(Apple2Model.IIeEnhanced, s_inputs));
        machine.Bus.DiskII.SetFirmware(SdkModules.BuildDiskII(sectors, s_inputs));
        return machine;
    }

    // The same, with a 13-sector card and an unlocked disk to boot.
    private static Apple2Machine Insert(WozDisk disk)
    {
        Apple2Machine machine = Machine(sectors: 13);
        disk.IsWriteProtected = false;
        machine.Drives[0].Insert(disk, "disk", "D13");
        return machine;
    }

    // Boots an image on an Enhanced IIe built from the SDK, until the marker is set or 15 seconds pass.
    private static Apple2Machine Boot(byte[] disk, bool thirteen = false)
    {
        Apple2Machine machine = Machine(thirteen ? 13 : 16);
        machine.Drives[0].Insert(
            thirteen ? SectorDiskConverter.ConvertThirteenSector(disk) : SectorDiskConverter.Convert(disk, proDosOrder: false),
            "built",
            thirteen ? "D13" : "DSK");

        for (int second = 0; second < 15 && machine.Bus.Peek(Marker) != MarkerValue; second++)
        {
            machine.Run(BasicMachines.IIeClock);
        }

        return machine;
    }
}
