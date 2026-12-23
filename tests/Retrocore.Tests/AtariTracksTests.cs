// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Atari;
using Retrocore.Machines.Chips;
using Retrocore.Media;
using Retrocore.Media.Atari;
using Retrocore.Media.Floppy;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  ATX images: a disk's tracks as a controller finds them, with the errors and places that copy protection depends on,
///  read by the 810, the 1050 and the command-level drive.
/// </summary>
[TestClass]
public class AtariTracksTests
{
    private const ushort Buffer = 0x4000;

    /// <summary>
    ///  Makes an ATX with the layout of those found, without the writer: each track's record is a header, the sector
    ///  list, the data and the chunks after it.
    /// </summary>
    /// <param name="density">The density: 0 single, 1 enhanced, 2 double.</param>
    /// <param name="flags">Each track's flags.</param>
    /// <param name="tracks">The tracks, with their sectors.</param>
    /// <returns>The image.</returns>
    internal static byte[] Image(byte density, uint flags, params (int Track, AtxTestSector[] Sectors)[] tracks)
    {
        List<byte> image = [.. "AT8X"u8, 1, 0, 1, 0, .. new byte[10], density, .. new byte[9], 48, 0, 0, 0, .. new byte[16]];
        int size = density == 2 ? 256 : 128;
        foreach ((int track, AtxTestSector[] sectors) in tracks)
        {
            List<byte> list = [];
            List<byte> data = [];
            List<byte> extra = [];
            foreach (AtxTestSector sector in sectors)
            {
                int index = list.Count / 8;
                list.AddRange([sector.Number, sector.Status, .. Word(sector.Place)]);
                list.AddRange(Long(32 + 8 + (sectors.Length * 8) + 8 + data.Count));
                if ((sector.Status & 0x10) == 0) { data.AddRange(Enumerable.Repeat(sector.Fill, size)); }
                if (sector.Weak is { } weak) { extra.AddRange([8, 0, 0, 0, 0x10, (byte)index, .. Word(weak)]); }
                if (sector.Size is { } code) { extra.AddRange([8, 0, 0, 0, 0x11, (byte)index, .. Word(code)]); }
            }

            int length = 32 + 8 + list.Count + 8 + data.Count + extra.Count + 8;
            image.AddRange([.. Long(length), 0, 0, 0, 0, (byte)track, 0, .. Word(sectors.Length), 0, 0, 0, 0]);
            image.AddRange([.. Long((int)flags), 32, 0, 0, 0, .. new byte[8]]);
            image.AddRange([.. Long(8 + list.Count), 1, 0, 0, 0, .. list]);
            image.AddRange([.. Long(8 + data.Count), 0, 0, 0, 0, .. data, .. extra, .. new byte[8]]);
        }

        byte[] bytes = [.. image];
        BinaryPrimitives.WriteInt32LittleEndian(bytes.AsSpan(32), bytes.Length);
        return bytes;
    }

    private static byte[] Word(int value) => [(byte)value, (byte)(value >> 8)];

    private static byte[] Long(int value) => [.. Word(value), .. Word(value >> 16)];

    // A track of the density's usual sectors, evenly spread, each full of its number.
    private static AtxTestSector[] Usual(int sectors = 18) =>
        [.. Enumerable.Range(1, sectors).Select(number => new AtxTestSector((byte)number, 0, number * 26042 / (sectors + 1), (byte)number))];

    // Track 1 has a sector of each kind: 1 is a copy that reads well after one that doesn't, 2 weak from byte 64, 3 without
    // data, 4 with a bad ID field, 5 deleted, 6 of 256 bytes, 7 missing and 8 there twice.
    private static byte[] Protected() => Image(
        density: 0,
        flags: 0,
        (0, Usual()),
        (1,
        [
            new(1, 0x08, 1000, 0x11), new(2, 0x08, 3000, 0x22, Weak: 64), new(3, 0x10, 5000, 0), new(4, 0x18, 7000, 0),
            new(5, 0x20, 9000, 0x55), new(6, 0x40, 11000, 0x66, Size: 1), new(8, 0, 14000, 0x88), new(1, 0, 17000, 0x12),
            new(8, 0, 21000, 0x89)
        ]));

    private static FloppySector[] Track(AtariDisk disk, int track) =>
        [.. (disk.Tracks ?? throw new AssertFailedException("The disk has no tracks.")).Track(track, 0)];

    /// <summary>
    ///  An image reads as its sectors: numbers in rotational order, places, marks, errors, weak data and sizes, with the
    ///  numbered sectors the first good copy of each.
    /// </summary>
    [TestMethod]
    public void ReadsEachKindOfSector()
    {
        AtariDisk disk = AtariDisk.Load(Protected());
        (disk.SectorCount, disk.SectorSize, disk.IsDirty).Should().Be((720, 128, false));
        FloppySector[] track = Track(disk, 1);
        track.Select(sector => (int)sector.Sector).Should().Equal(1, 2, 3, 4, 5, 6, 8, 1, 8);
        (track[6].Angle ?? 0).Should().BeApproximately(14000 / 26042.0, 1e-9);
        track.Select(sector => sector.CrcError).Should().Equal(true, true, false, false, false, false, false, false, false);
        track.Select(sector => sector.HasData).Should().Equal(true, true, false, false, true, true, true, true, true);
        track.Select(sector => sector.IdCrcError).Should().Equal(false, false, false, true, false, false, false, false, false);
        track[1].WeakOffset.Should().Be(64);
        track[4].DataAddressMark.Should().Be(0xF8);
        track[5].Data.Length.Should().Be(256);
        track.Should().OnlyContain(sector => sector.Track == 1 && !sector.DoubleDensity);

        First(19).Should().Be(0x12, "the second copy of sector 1 reads");
        First(20).Should().Be(0x22, "there is only the weak one");
        First(21).Should().Be(0);
        First(26).Should().Be(0x88);
        (disk.PhysicalSector(21)?.HasData).Should().Be(expected: false);
        (disk.PhysicalSector(22)?.IdCrcError).Should().Be(expected: true);
        disk.PhysicalSector(25).Should().BeNull();
        disk.PhysicalSector(18).Should().NotBeNull();

        byte First(int sector)
        {
            byte[] data = new byte[128];
            disk.ReadSector(sector, data);
            return data[0];
        }
    }

    /// <summary>
    ///  The density comes from the tracks' flags where any has one, and else from the header.
    /// </summary>
    /// <param name="density">The header's density.</param>
    /// <param name="flags">The tracks' flags.</param>
    /// <param name="perTrack">The sectors on a track.</param>
    /// <param name="count">The disk's sectors.</param>
    /// <param name="size">Their size.</param>
    [TestMethod]
    [DataRow((byte)1, 2u, 26, 1040, 128)]
    [DataRow((byte)1, 0u, 26, 1040, 128)]
    [DataRow((byte)2, 2u, 18, 720, 256)]
    [DataRow((byte)0, 0u, 18, 720, 128)]
    public void TellsTheDensity(byte density, uint flags, int perTrack, int count, int size)
    {
        AtariDisk disk = AtariDisk.Load(Image(density, flags, [.. Enumerable.Range(0, 40).Select(track => (track, Usual(perTrack)))]));
        (disk.SectorCount, disk.SectorSize).Should().Be((count, size));
        Track(disk, 39).Should().OnlyContain(sector => sector.DoubleDensity == (density != 0));
        AtariDisk copy = AtariDisk.Load(disk.Snapshot().Image.Span);
        (copy.SectorCount, copy.SectorSize).Should().Be((count, size));
    }

    /// <summary>
    ///  A snapshot holds every sector as it was, a long one's whole data too, and reads back the same.
    /// </summary>
    [TestMethod]
    public void SnapshotsKeepTheTracks()
    {
        AtariDisk disk = AtariDisk.Load(Protected());
        MediumSnapshot snapshot = disk.Snapshot();
        snapshot.Kind.Should().Be(AtariDisk.SnapshotKind);
        AtariDisk copy = AtariDisk.Load(snapshot.Image.Span);
        copy.Snapshot().Image.ToArray().Should().Equal(snapshot.Image.ToArray());
        for (int track = 0; track < 2; track++)
        {
            FloppySector[] expected = Track(disk, track);
            FloppySector[] actual = Track(copy, track);
            actual.Should().HaveCount(expected.Length);
            actual.Select(Describe).Should().Equal(expected.Select(Describe));
            for (int i = 0; i < expected.Length; i++)
            {
                actual[i].Data.ToArray().Should().Equal(expected[i].Data.ToArray());
            }
        }
    }

    private static (byte, bool, bool, bool, int?, byte, double?) Describe(FloppySector sector) => (
        sector.Sector,
        sector.CrcError,
        sector.IdCrcError,
        sector.HasData,
        sector.WeakOffset,
        sector.DataAddressMark,
        sector.Angle);

    /// <summary>
    ///  Saving as an ATR or XFD keeps the numbered sectors and says what of the tracks goes.
    /// </summary>
    /// <param name="format">The format.</param>
    [TestMethod]
    [DataRow("ATR")]
    [DataRow("XFD")]
    public void SavingAsSectorsSaysWhatIsLost(string format)
    {
        AtariDisk disk = AtariDisk.Load(Protected());
        AtariDiskCodec codec = AtariDiskCodec.For(format) ?? throw new AssertFailedException(format);
        EncodedImage encoded = codec.Encode(disk.Snapshot());
        encoded.Losses.Should().HaveCount(6);
        AtariDisk saved = AtariDisk.Load(encoded.Bytes);
        saved.Tracks.Should().BeNull();
        saved.SectorCount.Should().Be(720);
        byte[] data = new byte[128];
        saved.ReadSector(19, data);
        data.Should().OnlyContain(value => value == 0x12);
        AtariDiskCodec.For("ATX").Should().BeNull();

        AtariDisk unnumbered = AtariDisk.Load(Image(0, 0, (0, [.. Usual(), new(19, 0, 26000, 0x19)])));
        codec.Encode(unnumbered.Snapshot()).Losses.Should().Contain("The sectors whose numbers aren't 1 to 18 (1).");
    }

    /// <summary>
    ///  An image goes in a drive by its contents, isn't a format to save as, and converts to an ATR.
    /// </summary>
    [TestMethod]
    public void InsertsAndConverts()
    {
        string path = Path.Join(Path.GetTempPath(), $"retrocore-{Guid.NewGuid():N}.atx");
        try
        {
            File.WriteAllBytes(path, Protected());
            AtariMachine machine = new(new AtariRoms(new byte[AtariRoms.Size], new byte[Atari810.RomSize]), diskDrives: 1);
            AtariDiskDrive drive = machine.Drives[0];
            new AtariDebugTarget(machine).DeviceAction(drive, "insert", new JsonObject { ["path"] = path });
            drive.Format.Should().Be("ATX");
            (drive.Disk?.Tracks).Should().NotBeNull();
            drive.Info.SaveFormats.Should().NotContain("atx");
        }
        finally
        {
            File.Delete(path);
        }

        MediaReading reading = MediaRecognizer.Read(Protected(), ".atx")[0];
        reading.Format.Should().Be("ATX");
        ConvertedImage converted = ImageConverter.Convert(Protected(), ".atx", reading, "atr");
        AtariDisk.IsAtr(converted.Image.Bytes).Should().BeTrue();
        converted.Image.Losses.Should().HaveCount(6);
    }

    /// <summary>
    ///  A damaged image is refused, or reads as what is left of it, and never fails in another way.
    /// </summary>
    [TestMethod]
    public void DamagedImagesAreRefused()
    {
        byte[] image = Protected();
        for (int length = 4; length < image.Length; length += 7) { Try(image[..length]); }
        Random random = new(810);
        for (int i = 0; i < 4000; i++)
        {
            byte[] changed = [.. image];

            // Mostly the headers and lists, whose bytes are the ones that could mislead.
            int track1 = 48 + BinaryPrimitives.ReadInt32LittleEndian(image.AsSpan(48));
            int[] starts = [0, 48, track1];
            for (int j = 0; j <= i % 3; j++)
            {
                changed[starts[random.Next(3)] + random.Next(130)] = (byte)random.Next(256);
            }

            Try(changed);
        }

        image[6] = 2;
        FluentActions.Invoking(() => AtariDisk.Load(image)).Should().Throw<InvalidDataException>().WithMessage("*later version*");

        static void Try(byte[] bytes)
        {
            try
            {
                AtariDisk.Load(bytes).Snapshot();
            }
            catch (InvalidDataException)
            {
            }
        }
    }

    // Reads a sector with an FD1771 as the 810 wires it, from a place in the turn, and gives its status and data.
    private static (byte Status, byte[] Data) Read(WesternDigitalFloppyDiskController fdc, byte track, byte sector, byte command = 0x88)
    {
        fdc.Write(1, track);
        fdc.Write(2, sector);
        fdc.Write(0, command);
        List<byte> data = [];

        // The 810's RIOT makes the index pulses, one a turn of 208.3 ms at 500 kHz.
        for (int cycle = 0; cycle < 500_000 && fdc.IsBusy; cycle++)
        {
            fdc.IndexPulse = cycle % 104_166 < 2_000;
            fdc.Tick();
            if (fdc.DataRequest) { data.Add(fdc.Read(3)); }
        }

        fdc.IsBusy.Should().BeFalse();
        return (fdc.Read(0), [.. data]);
    }

    private static WesternDigitalFloppyDiskController Controller(FloppyDisk disk)
    {
        WesternDigitalFloppyDiskController fdc = new(500_000, rotationsPerMinute: 288, sensorsWired: false, fd1771At1Megahertz: true);
        fdc.Insert(0, disk);
        fdc.Control(0, side: 0, motor: true, doubleDensity: false);
        fdc.SetCylinder(0, 1);
        return fdc;
    }

    /// <summary>
    ///  The controller gives each kind of sector as the FD1771 does: a CRC error with its data, weak data that differs
    ///  each time, a search that times out for one with no data or a bad ID field, and a deleted mark.
    /// </summary>
    [TestMethod]
    public void TheControllerFindsEachKindOfSector()
    {
        AtariDisk disk = AtariDisk.Load(Protected());
        WesternDigitalFloppyDiskController fdc = Controller(disk.Tracks ?? throw new AssertFailedException("No tracks."));

        (byte status, byte[] first) = Read(fdc, 1, 2);
        status.Should().Be(0x08);
        (_, byte[] second) = Read(fdc, 1, 2);
        first[..64].Should().OnlyContain(value => value == 0x22);
        second[..64].Should().Equal(first[..64]);
        second[64..].Should().NotEqual(first[64..]);

        Read(fdc, 1, 3).Status.Should().Be(0x10, "there is no data");
        Read(fdc, 1, 4).Status.Should().Be(0x18, "its ID field is bad");
        Read(fdc, 1, 7).Status.Should().Be(0x10, "it isn't there");
        Read(fdc, 1, 5).Status.Should().Be(0x60, "the mark is $F8");
        (status, byte[] data) = Read(fdc, 1, 6);
        (status, data.Length).Should().Be(((byte)0, 256));
    }

    /// <summary>
    ///  Of a sector on the track twice, the controller finds the copy that comes next, so the time between two reads
    ///  chooses; and a snapshot of the controller replays the noise of weak data.
    /// </summary>
    [TestMethod]
    public void TheNextCopyIsTheOneFound()
    {
        AtariDisk disk = AtariDisk.Load(Protected());
        WesternDigitalFloppyDiskController fdc = Controller(disk.Tracks ?? throw new AssertFailedException("No tracks."));

        // Sector 5 is before both copies of sector 8, and the second copy is before sector 5 again.
        Read(fdc, 1, 5);
        Read(fdc, 1, 8).Data[0].Should().Be(0x88);
        Read(fdc, 1, 8).Data[0].Should().Be(0x89);
        Read(fdc, 1, 5);

        // A third of a turn on, the first copy has passed.
        fdc.Advance(34_000);
        Read(fdc, 1, 8).Data[0].Should().Be(0x89);

        var state = fdc.CaptureState();
        byte[] noise = Read(fdc, 1, 2).Data;
        fdc.RestoreState(state);
        Read(fdc, 1, 2).Data.Should().Equal(noise);
    }

    /// <summary>
    ///  Writing a sector gives it data, a good CRC and the usual mark where it had none.
    /// </summary>
    [TestMethod]
    public void AWriteRepairsASector()
    {
        AtariDisk disk = AtariDisk.Load(Protected());
        FloppyDisk tracks = disk.Tracks ?? throw new AssertFailedException("No tracks.");
        WesternDigitalFloppyDiskController fdc = Controller(tracks);
        foreach (byte sector in (byte[])[3, 2, 5])
        {
            fdc.Write(1, 1);
            fdc.Write(2, sector);
            fdc.Write(0, 0xA8);
            for (int cycle = 0; cycle < 500_000 && fdc.IsBusy; cycle++)
            {
                fdc.Tick();
                if (fdc.DataRequest) { fdc.Write(3, 0x77); }
            }

            (byte status, byte[] data) = Read(fdc, 1, sector);
            status.Should().Be(0, $"sector {sector}");
            data.Should().HaveCount(128).And.OnlyContain(value => value == 0x77);
        }
    }

    // A machine whose drive has finished with a boot disk, then the disk in its place.
    private static AtariMachine Started(AtariDiskDriveKind kind, AtariDisk disk)
    {
        AtariMachine machine = new(AtariMachineTests.Roms(drive: kind), diskDrives: 1, driveKind: kind);
        AtariDisk boot = AtariDisk.Create();
        byte[] sector = new byte[128];
        ((ReadOnlySpan<byte>)[0x00, 0x01, 0x00, 0x06, 0x00, 0x06, 0x4C, 0x06, 0x06]).CopyTo(sector);
        boot.WriteSector(1, sector);
        machine.Drives[0].Insert(boot);
        machine.RunFor(TimeSpan.FromSeconds(4));
        machine.Processor.Registers.ProgramCounter.Should().BeInRange(0x0606, 0x0608, "the disk booted");
        machine.Drives[0].Insert(disk);
        machine.RunFor(TimeSpan.FromSeconds(2));
        return machine;
    }

    /// <summary>
    ///  Each drive ends a read of each kind of sector with the status the Altirra Hardware Reference Manual gives for it
    ///  (table 54), and with its data where there is some.
    /// </summary>
    /// <param name="kind">The drive.</param>
    /// <param name="deleted">The controller status for a deleted sector.</param>
    /// <param name="longSector">The controller status for a long one, or 0 where it depends on when it's read.</param>
    [TestMethod]
    [DataRow(AtariDiskDriveKind.Atari810, 0x9F, 0)]
    [DataRow(AtariDiskDriveKind.Atari1050, 0xDF, 0xF9)]
    [DataRow(AtariDiskDriveKind.CommandLevel, 0xDF, 0xF9)]
    public void DrivesReportEachKindOfSector(AtariDiskDriveKind kind, int deleted, int longSector)
    {
        AtariMachine machine = Started(kind, AtariDisk.Load(Protected()));
        Status(2).Should().Be((0x90, 0xF7));
        machine.Bus.Peek(Buffer).Should().Be(0x22, "a sector with a CRC error still gives its data");
        Status(3).Should().Be((0x90, 0xEF));
        Status(4).Should().Be((0x90, 0xE7));
        Status(7).Should().Be((0x90, 0xEF));
        Status(5).Should().Be((0x90, deleted));
        machine.Bus.Peek(Buffer).Should().Be(0x55);
        (int result, int status) = Status(6);
        if (longSector == 0)
        {
            status.Should().BeOneOf(0xFC, 0xFE);
        }
        else
        {
            status.Should().Be(longSector);
        }

        result.Should().Be(0x90);
        machine.Bus.Peek(Buffer).Should().Be(0x66);
        Status(8).Should().Be((1, 0xFF));

        (int Result, int Status) Status(int sector)
        {
            byte result = Atari1050Tests.Sio(machine, 0x52, 18 + sector);
            byte first = machine.Bus.Peek(Buffer);
            Atari1050Tests.Sio(machine, 0x53, length: 4);
            byte status = machine.Bus.Peek(Buffer + 1);
            machine.Bus.Write(Buffer, first);
            return (result, status);
        }
    }

    /// <summary>
    ///  What a drive writes goes back to the image's track; formatting the disk makes it one of numbered sectors.
    /// </summary>
    /// <param name="kind">The drive.</param>
    [TestMethod]
    [DataRow(AtariDiskDriveKind.Atari810)]
    [DataRow(AtariDiskDriveKind.Atari1050)]
    [DataRow(AtariDiskDriveKind.CommandLevel)]
    public void WritesGoBackToTheTracks(AtariDiskDriveKind kind)
    {
        AtariDisk disk = AtariDisk.Load(Protected());
        AtariMachine machine = Started(kind, disk);
        for (int i = 0; i < 128; i++) { machine.Bus.Write((ushort)(Buffer + i), (byte)(i ^ 0x35)); }
        disk.IsDirty.Should().BeFalse();
        Atari1050Tests.Sio(machine, 0x57, 20, direction: 0x80).Should().Be(1);
        disk.IsDirty.Should().BeTrue();
        byte[] expected = [.. Enumerable.Range(0, 128).Select(i => (byte)(i ^ 0x35))];
        FloppySector written = Track(disk, 1)[1];
        written.Data.ToArray().Should().Equal(expected);
        (written.CrcError, written.WeakOffset).Should().Be((false, null));
        (written.Angle ?? 0).Should().BeApproximately(3000 / 26042.0, 1e-9);
        byte[] data = new byte[128];
        disk.ReadSector(20, data);
        data.Should().Equal(expected);
        Track(disk, 1).Should().HaveCount(9);
        Atari1050Tests.Sio(machine, 0x57, 21, direction: 0x80).Should().Be(1, "a write gives sector 3 its data");
        Track(disk, 1)[2].Data.ToArray().Should().Equal(expected);
        Atari1050Tests.Sio(machine, 0x52, 21).Should().Be(1);
        Atari1050Tests.Sio(machine, 0x57, 22, direction: 0x80).Should().Be(0x90, "sector 4's ID field is bad");
        Atari1050Tests.Sio(machine, 0x52, 20).Should().Be(1);

        Atari1050Tests.Sio(machine, 0x21, timeout: 0xE0).Should().Be(1);
        disk.Tracks.Should().BeNull();
        disk.SectorCount.Should().Be(720);
        disk.Snapshot().Image.Span[0].Should().Be(0x96, "it is an ATR's now");
        for (int i = 0; i < 128; i++) { machine.Bus.Write((ushort)(Buffer + i), (byte)(i ^ 0x35)); }
        Atari1050Tests.Sio(machine, 0x57, 21, direction: 0x80).Should().Be(1);
        disk.ReadSector(21, data);
        data.Should().Equal(expected);
    }
}
