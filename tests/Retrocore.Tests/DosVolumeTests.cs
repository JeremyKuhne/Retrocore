// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Basic;
using Retrocore.Hosting;
using Retrocore.Machines.Apple2;
using Retrocore.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  Files are written, deleted, renamed and locked on DOS 3.3 and 3.2 images as DOS does it.
/// </summary>
[TestClass]
public class DosVolumeTests
{
    private const int Vtoc = 17 * 16 * 256;
    private const int FirstEntry = (((17 * 16) + 15) * 256) + 11;

    private static readonly string s_inputs = Path.Join(AppContext.BaseDirectory, "Inputs");

    /// <summary>
    ///  Each change reads back from an image in each format that takes them, and the original stays as it was.
    /// </summary>
    /// <param name="format">The format.</param>
    [TestMethod]
    [DataRow("DOS order")]
    [DataRow("ProDOS order")]
    [DataRow("2MG")]
    [DataRow("D13")]
    [DataRow("WOZ")]
    public void ChangesReadBack(string format)
    {
        byte[] sectors = format == "D13"
            ? DosDisk.Create(new byte[3 * 13 * 256], [DosFile.Binary("MAZE", 0x2000, new byte[300])], 13)
            : MediaVolumeTests.Dos();

        byte[] image = format switch
        {
            "ProDOS order" => DosDisk.ToProDosOrder(sectors),
            "2MG" => TwoImg(sectors),
            "WOZ" => Woz(sectors),
            _ => sectors
        };

        byte[] before = [.. image];
        IEditableVolume volume = Open(image, format);
        int free = Free(volume);
        byte[] data = [.. Enumerable.Range(0, 1000).Select(index => (byte)(index * 7))];

        byte[] added = volume.Write("NEW", data, new("B", 0x4000));
        IEditableVolume changed = Open(added, format);
        changed.Read("NEW").Should().Equal(data);
        changed.List()[^1].Should().Be(new MediaFile("NEW", "NEW", "B", 1000, Address: 0x4000, Sectors: 5, TypeCode: 4));
        Free(changed).Should().Be(free - 5);
        changed.Read("MAZE").Should().Equal(volume.Read("MAZE"));

        // A replaced file keeps its type and address, and its sectors are free for the new one.
        changed = Open(changed.Write("new", [1, 2, 3], overwrite: true), format);
        changed.List()[^1].Should().Be(new MediaFile("NEW", "NEW", "B", 3, Address: 0x4000, Sectors: 2, TypeCode: 4));
        Free(changed).Should().Be(free - 2);

        changed = Open(changed.Rename("NEW", "NEWER"), format);
        changed = Open(changed.SetLocked("NEWER", locked: true), format);
        changed.List()[^1].Should().Be(new MediaFile("NEWER", "NEWER", "B", 3, Locked: true, Address: 0x4000, Sectors: 2, TypeCode: 4));
        changed.Invoking(locked => locked.Delete("NEWER")).Should().Throw<IOException>().WithMessage("*locked*");
        changed.Invoking(locked => locked.Rename("NEWER", "X")).Should().Throw<IOException>().WithMessage("*locked*");
        changed.Invoking(locked => locked.Write("NEWER", [1], overwrite: true)).Should().Throw<IOException>().WithMessage("*locked*");

        changed = Open(changed.SetLocked("NEWER", locked: false), format);
        changed = Open(changed.Delete("NEWER"), format);
        changed.List().Should().Equal(volume.List());
        Free(changed).Should().Be(free);
        image.Should().Equal(before);
        if (format == "2MG") { added.AsSpan(added.Length - 7).ToArray().Should().Equal("COMMENT"u8.ToArray()); }
        if (format != "2MG") { return; }
        image[19] = 0x80;
        Open(image, format).Invoking(locked => locked.Delete("MAZE")).Should().Throw<IOException>().WithMessage("*2MG image is locked*");
    }

    /// <summary>
    ///  A deleted file's entry keeps its first track in the name's last byte, and the next file takes the entry.
    /// </summary>
    [TestMethod]
    public void DeletesAsDosDoes()
    {
        byte[] image = MediaVolumeTests.Dos();
        byte track = image[FirstEntry];
        byte[] deleted = Open(image).Delete("MAZE");
        deleted[FirstEntry].Should().Be(0xFF);
        deleted[FirstEntry + 0x20].Should().Be(track);
        deleted[FirstEntry + 3].Should().Be('M' | 0x80);

        // Only the VTOC's map and the entry change.
        for (int index = 0; index < image.Length; index++)
        {
            bool expected = index is >= Vtoc + 0x38 and < Vtoc + 256 || index == FirstEntry || index == FirstEntry + 0x20;
            if (!expected) { deleted[index].Should().Be(image[index]); }
        }

        byte[] added = Open(deleted).Write("NEXT", [1], new("T"));
        Open(added).List().Select(file => file.Name).Should().Equal("NEXT", "NOTES", "A/B");
    }

    /// <summary>
    ///  A 13-sector disk's map has its highest sector in the top bit, as DOS 3.2's INIT makes it.
    /// </summary>
    [TestMethod]
    public void ThirteenSectorMapIsDos32s()
    {
        byte[] image = DosDisk.Create(new byte[3 * 13 * 256], [DosFile.Text("A", "B")], 13);
        int map = (17 * 13 * 256) + 0x38;
        image.AsSpan(map + (3 * 4), 4).ToArray().Should().Equal(0xFF, 0xF8, 0, 0);
        image.AsSpan(map + (17 * 4), 4).ToArray().Should().Equal(0, 0, 0, 0);

        // The file has sectors 12 and 11 of track 18.
        image.AsSpan(map + (18 * 4), 4).ToArray().Should().Equal(0x3F, 0xF8, 0, 0);
        Free(Open(image, "D13")).Should().Be((31 * 13) - 2);
    }

    /// <summary>
    ///  Files of several track/sector lists, empty ones, and text with unwritten records keep their contents.
    /// </summary>
    [TestMethod]
    public void KeepsContentsOfEveryShape()
    {
        byte[] large = [.. Enumerable.Range(0, 300 * 256).Select(index => (byte)((index * 31) + 1))];
        IEditableVolume volume = Open(MediaVolumeTests.Dos());
        volume = Open(volume.Write("LARGE", large, new("S")));
        volume.Read("LARGE").Should().Equal(large);
        volume.List()[^1].Sectors.Should().Be(303);
        volume = Open(volume.Write("EMPTY", [], new("T")));
        volume.Read("EMPTY").Should().BeEmpty();
        volume.List()[^1].Sectors.Should().Be(1);

        byte[] records = new byte[(130 * 256) + 1];
        records[0] = 0xC1;
        records[^1] = 0xC2;
        volume = Open(volume.Write("RECORDS", records, new("T")));
        volume.Read("RECORDS").Should().Equal(records);
        volume.List()[^1].Sectors.Should().Be(133, "two lists and 131 sectors hold it");
        volume = Open(volume.Write("HIDDEN\b", [1], new("T")));
        volume.List()[^1].Name.Should().Be("HIDDEN\b");
        volume = Open(volume.Write("PROGRAM", [1, 2, 3, 0], new("A", 0x801)));
        volume.Read("PROGRAM").Should().Equal(1, 2, 3, 0);
    }

    /// <summary>
    ///  A change that does not fit, or that DOS could not name or store, is refused.
    /// </summary>
    [TestMethod]
    public void RefusesWhatDosCannotHold()
    {
        IEditableVolume volume = Open(MediaVolumeTests.Dos());
        volume.Invoking(disk => disk.Write("MAZE", [1])).Should().Throw<IOException>().WithMessage("*--overwrite*");
        volume.Invoking(disk => disk.Write("BIG", new byte[489 * 256], new("S"))).Should().Throw<IOException>().WithMessage("*full*489*");
        volume.Invoking(disk => disk.Write("BIG", new byte[65536], new("B"))).Should().Throw<ArgumentException>();
        volume.Invoking(disk => disk.Write("AT", [1], new("B", 65536))).Should().Throw<ArgumentException>();
        volume.Invoking(disk => disk.Write("A,B", [1])).Should().Throw<ArgumentException>();
        volume.Invoking(disk => disk.Write(new string('A', 31), [1])).Should().Throw<ArgumentException>();
        volume.Invoking(disk => disk.Write("", [1])).Should().Throw<ArgumentException>();
        volume.Invoking(disk => disk.Write("SYS", [1], new("$FF"))).Should().Throw<ArgumentException>().WithMessage("*$FF*");
        volume.Invoking(disk => disk.Rename("MAZE", "notes")).Should().Throw<IOException>().WithMessage("*NOTES*");
        volume.Invoking(disk => disk.Delete("NONE")).Should().Throw<FileNotFoundException>();

        for (int file = 3; file < 105; file++) { volume = Open(volume.Write($"F{file}", [], new("T"))); }
        volume.Invoking(disk => disk.Write("LAST", [], new("T"))).Should().Throw<IOException>().WithMessage("*catalog is full*");
    }

    /// <summary>
    ///  Damage does not spread: a broken catalog refuses changes, a file with broken lists deletes without freeing what
    ///  they name, and a sector in use is not taken or freed, whatever the map says.
    /// </summary>
    [TestMethod]
    public void DamageDoesNotSpread()
    {
        byte[] image = MediaVolumeTests.Dos();
        image[(((17 * 16) + 15) * 256) + 1] = 50;
        Open(image).Invoking(disk => disk.Delete("MAZE")).Should().Throw<InvalidDataException>().WithMessage("*damaged*track 50*");

        image = MediaVolumeTests.Dos();
        int free = Free(Open(image));
        int list = ((image[FirstEntry] * 16) + image[FirstEntry + 1]) * 256;
        image[list + 14] = 40;
        IEditableVolume volume = Open(Open(image).Delete("MAZE"));
        volume.List().Should().HaveCount(2);
        Free(volume).Should().Be(free);

        // A map that says every sector is free.
        image = MediaVolumeTests.Dos();
        image.AsSpan(Vtoc + 0x38, 35 * 4).Fill(0xFF);
        volume = Open(image);
        IEditableVolume changed = Open(volume.Write("NEW", new byte[5000], new("S")));
        foreach (MediaFile file in volume.List()) { changed.Read(file.Path).Should().Equal(volume.Read(file.Path)); }

        // A binary file whose length does not fit its sectors, so its address does not read.
        image = MediaVolumeTests.Dos();
        list = ((image[FirstEntry] * 16) + image[FirstEntry + 1]) * 256;
        image[(((image[list + 12] * 16) + image[list + 13]) * 256) + 3] = 0x7F;
        volume = Open(image);
        volume.Invoking(disk => disk.Write("MAZE", [1], overwrite: true)).Should().Throw<ArgumentException>().WithMessage("*address*");
        Open(volume.Write("MAZE", [1], new(Address: 0x2000), overwrite: true)).List()[0].Address.Should().Be(0x2000);

        // Two files with one list.
        image = MediaVolumeTests.Dos();
        image.AsSpan(FirstEntry, 2).CopyTo(image.AsSpan(FirstEntry + 70));
        volume = Open(image);
        changed = Open(volume.Delete("MAZE"));
        Free(changed).Should().Be(Free(volume));
    }

    /// <summary>
    ///  Any run of changes leaves each file as it was last written, and no sector in two files or both used and free.
    /// </summary>
    /// <param name="format">The format.</param>
    [TestMethod]
    [DataRow("DOS order")]
    [DataRow("D13")]
    public void RandomChangesKeepTheVolumeWhole(string format)
    {
        Random random = new(17);
        int sectors = format == "D13" ? 13 : 16;
        IEditableVolume volume = Open(DosDisk.Create(new byte[3 * sectors * 256], [], sectors), format);
        int free = Free(volume);
        Dictionary<string, byte[]> expected = [];
        for (int step = 0; step < 300; step++)
        {
            string name = $"FILE{random.Next(20)}";
            int choice = random.Next(4);
            if (choice == 0 && expected.ContainsKey(name))
            {
                volume = Open(volume.Delete(name), format);
                expected.Remove(name);
            }
            else if (choice == 1 && expected.TryGetValue(name, out byte[]? moved) && !expected.ContainsKey($"{name}X"))
            {
                volume = Open(volume.Rename(name, $"{name}X"), format);
                expected.Remove(name);
                expected[$"{name}X"] = moved;
            }
            else
            {
                byte[] contents = new byte[random.Next(6000)];
                random.NextBytes(contents);
                if ((contents.Length + 255 + 4) / 256 >= Free(volume)) { continue; }
                volume = Open(volume.Write(name, contents, new("B", step), overwrite: true), format);
                expected[name] = contents;
            }
        }

        volume.List().Select(file => file.Name).Should().BeEquivalentTo(expected.Keys);
        foreach ((string name, byte[] contents) in expected) { volume.Read(name).Should().Equal(contents); }
        Free(volume).Should().Be(free - volume.List().Sum(file => file.Sectors ?? 0));
        foreach (string name in expected.Keys) { volume = Open(volume.Delete(name), format); }
        Free(volume).Should().Be(free);
    }

    /// <summary>
    ///  The emulated DOS runs a program written to the image, loads and deletes the files beside it, and saves its own;
    ///  what it saved loads, and on DOS 3.3 reads back with the space agreeing.
    /// </summary>
    /// <param name="format">The image's format: a D13 is DOS 3.2, and the others DOS 3.3.</param>
    [TestMethod]
    [DataRow("DOS order")]
    [DataRow("D13")]
    [DataRow("WOZ")]
    public void DosUsesWhatIsWritten(string format)
    {
        bool thirteen = format == "D13";
        const ushort Marker = 0x06;
        const byte Value = 0x5A;
        string source = SdkModules.DosPath(thirteen ? "Dos32.asm" : "Dos33.asm", s_inputs);
        byte[] dos = SdkModules.AssembleDos(source, master: false).Sections[0].Bytes.ToArray();
        byte[] disk = DosDisk.Create(
            thirteen ? DosDisk.Dos32Tracks(dos) : DosDisk.Dos33Tracks(dos),
            [DosFile.Text("OLD", "OLD\n"), DosFile.Binary("GONE", 0x2000, new byte[2000])],
            thirteen ? 13 : 16);

        if (format == "WOZ") { disk = Woz(disk); }
        byte[] data = [.. Enumerable.Range(0, 600).Select(index => (byte)(index ^ 0x35))];
        string text = """
            10 D$ = CHR$(4)
            20 PRINT D$;"BLOAD DATA"
            30 PRINT D$;"BSAVE SAVED,A$4000,L$258"
            40 PRINT D$;"DELETE UNWANTED"
            50 PRINT D$;"RENAME OLD,OLDER"
            60 PRINT D$;"LOCK SAVED"
            65 PRINT D$;"BLOAD SAVED,A$5000"
            70 PRINT D$;"BRUN PROGRAM"

            """;

        BasicProgram hello = BasicProgram.Parse(text, BasicDialect.AppleSoft).Program ?? throw new AssertFailedException("HELLO does not parse.");
        IEditableVolume volume = Open(Open(disk, format).Delete("GONE"), format);
        volume = Open(volume.Write("HELLO", hello.ToImage(address: 0x0801), new("A")), format);
        volume = Open(volume.Write("DATA", data, new("B", 0x4000)), format);
        volume = Open(volume.Write("UNWANTED", new byte[3000], new("B", 0x4000)), format);
        disk = volume.Write("PROGRAM", [0xA9, Value, 0x85, (byte)Marker, 0x60], new("B", 0x300));

        Apple2Machine machine = new(Apple2Model.IIeEnhanced, SdkModules.BuildRoms(Apple2Model.IIeEnhanced, s_inputs));
        machine.Bus.DiskII.SetFirmware(SdkModules.BuildDiskII(thirteen ? 13 : 16, s_inputs));
        WozDisk woz = format switch
        {
            "D13" => SectorDiskConverter.ConvertThirteenSector(disk),
            "WOZ" => WozDisk.Load(disk, writable: true),
            _ => SectorDiskConverter.Convert(disk, proDosOrder: false)
        };

        woz.IsWriteProtected = false;
        machine.Drives[0].Insert(woz, "edited", thirteen ? "D13" : "DSK");
        for (int second = 0; second < 40 && machine.Bus.Peek(Marker) != Value; second++)
        {
            machine.Run(BasicMachines.IIeClock);
        }

        machine.Bus.Peek(Marker).Should().Be(Value, "HELLO ran to its end");

        Enumerable.Range(0, data.Length).Select(index => machine.Bus.Peek((ushort)(0x5000 + index))).Should().Equal(data);

        // Nothing here decodes a 13-sector disk's tracks.
        if (thirteen) { return; }
        volume = Open(SectorDiskReader.Read(woz, proDosOrder: false));
        volume.List().Select(file => file.Name).Should().BeEquivalentTo("OLDER", "HELLO", "DATA", "PROGRAM", "SAVED");
        volume.Read("SAVED").Should().Equal(data);
        volume.List().Single(file => file.Name == "SAVED").Locked.Should().BeTrue();
        Free(volume).Should().Be((31 * 16) - volume.List().Sum(file => file.Sectors ?? 0));
    }

    /// <summary>
    ///  A WOZ image's change is in the changed sectors' data alone, wherever its tracks start, in a WOZ 1 file as in a
    ///  WOZ 2, and in every copy of a sector; a write-protected image, or one whose sector does not read, is not changed.
    /// </summary>
    [TestMethod]
    public void WozChangesOnlyTheSectors()
    {
        byte[] sectors = MediaVolumeTests.Dos();
        byte[] woz = Woz(sectors);
        byte[] old = Woz1(woz);
        foreach (byte[] image in new[] { woz, old })
        {
            byte[] changed = Open(image, "WOZ").SetLocked("MAZE", locked: true);
            changed.Should().HaveCount(image.Length);
            int[] different = [.. Enumerable.Range(12, image.Length - 12).Where(index => image[index] != changed[index])];
            different.Should().NotBeEmpty();
            (different[^1] - different[0]).Should().BeLessThan(345, "one sector's data holds the entry");
            changed.AsSpan(0, 4).ToArray().Should().Equal(image[..4]);
            Open(changed, "WOZ").List()[0].Locked.Should().BeTrue();

            // Every track is written, wherever its bits start.
            byte[] full = Open(image, "WOZ").Write("FULL", new byte[480 * 256], new("S"));
            Open(full, "WOZ").Read("FULL").Should().OnlyContain(value => value == 0);
            Open(full, "WOZ").Read("MAZE").Should().Equal(Open(image, "WOZ").Read("MAZE"));
        }

        // The INFO chunk's write-protect flag, in a file with no checksum.
        byte[] locked = [.. woz];
        locked.AsSpan(8, 4).Clear();
        byte[] unsigned = Open(locked, "WOZ").Delete("MAZE");
        unsigned.AsSpan(8, 4).ToArray().Should().Equal(0, 0, 0, 0);
        locked[22] = 1;
        Open(locked, "WOZ").Invoking(disk => disk.Delete("MAZE")).Should().Throw<IOException>().WithMessage("*write-protected*");

        // One bit of a sector's data is wrong, so its checksum is, and what it held is not known.
        byte[] flipped = [.. locked];
        flipped[22] = 0;
        byte[] other = Open(woz, "WOZ").Write("MAZE", new byte[300], overwrite: true);
        flipped[Enumerable.Range(1536, woz.Length - 1536).Last(at => woz[at] != other[at])] ^= 0x04;
        MediaRecognizer.Read(flipped)[0].Notes.Should().ContainSingle();
        Open(flipped, "WOZ").Invoking(disk => disk.Write("NEW", [1])).Should().Throw<InvalidDataException>().WithMessage("Not all of the WOZ*");

        // A zero bit between two nibbles of the data reads, but leaves no room to write over it.
        WozDisk loose = WozDisk.Load(woz, writable: true);
        DiskTrack bits = loose.Track(18 * 4) ?? throw new AssertFailedException("The track is gone.");
        byte[] wider = new byte[(bits.BitCount + 8) / 8];
        int inserted = DataStart(bits) + (100 * 8);
        for (int bit = 0; bit <= bits.BitCount; bit++)
        {
            int from = bit < inserted ? bit : bit - 1;
            bool one = bit != inserted && (bits.Bits[from >> 3] & (0x80 >> (from & 7))) != 0;
            if (one) { wider[bit >> 3] |= (byte)(0x80 >> (bit & 7)); }
        }

        loose.SetTrack(18 * 4, wider, bits.BitCount + 1);
        IEditableVolume gapped = Open(loose.Export(), "WOZ");
        gapped.Invoking(disk => disk.Write("FULL", [.. Enumerable.Repeat((byte)0xA5, 480 * 256)], new("S")))
            .Should()
            .Throw<InvalidDataException>()
            .WithMessage("The data of track 18, sector * has bits between its nibbles*");

        // Track 18's address marks are gone, so its sectors are not there to write.
        WozDisk damaged = WozDisk.Load(woz, writable: true);
        damaged.SetTrack(18 * 4, new byte[6400], bitCount: 51024);
        Open(damaged.Export(), "WOZ").Invoking(disk => disk.Write("NEW", [1])).Should().Throw<InvalidDataException>().WithMessage("Not all of the WOZ*Track 18*");
    }

    // The bit after a track's first data mark, D5 AA AD.
    private static int DataStart(DiskTrack track)
    {
        int last = 0;
        for (int bit = 0; bit < track.BitCount; bit++)
        {
            last = ((last << 1) | ((track.Bits[bit >> 3] >> (7 - (bit & 7))) & 1)) & 0xFFFFFF;
            if (last == 0xD5AAAD) { return bit + 1; }
        }

        throw new AssertFailedException("The track has no data.");
    }

    // A WOZ that is not write-protected.
    private static byte[] Woz(byte[] sectors)
    {
        WozDisk disk = SectorDiskConverter.Convert(sectors, proDosOrder: false);
        disk.IsWriteProtected = false;
        return disk.Export();
    }

    // A WOZ 1 file of a WOZ 2's whole tracks, each turned so that it starts somewhere else.
    private static byte[] Woz1(byte[] image)
    {
        const int Tracks = 35;
        const int Record = 6656;
        WozDisk disk = WozDisk.Load(image);
        byte[] file = new byte[12 + 68 + 168 + 8 + (Tracks * Record)];
        "WOZ1"u8.CopyTo(file);
        new byte[] { 0xFF, 0x0A, 0x0D, 0x0A }.CopyTo(file, 4);
        "INFO"u8.CopyTo(file.AsSpan(12));
        file[16] = 60;
        (file[20], file[21]) = (1, 1);
        "TMAP"u8.CopyTo(file.AsSpan(80));
        file[84] = 160;
        file.AsSpan(88, 160).Fill(0xFF);
        "TRKS"u8.CopyTo(file.AsSpan(248));
        BinaryPrimitives.WriteInt32LittleEndian(file.AsSpan(252), Tracks * Record);
        for (int track = 0; track < Tracks; track++)
        {
            file[88 + (track * 4)] = (byte)track;
            DiskTrack bits = disk.Track(track * 4) ?? throw new AssertFailedException("The track is gone.");
            Span<byte> record = file.AsSpan(256 + (track * Record), Record);
            for (int bit = 0; bit < bits.BitCount; bit++)
            {
                int from = (bit + (track * 1499)) % bits.BitCount;
                bool one = (bits.Bits[from >> 3] & (0x80 >> (from & 7))) != 0;
                if (one) { record[bit >> 3] |= (byte)(0x80 >> (bit & 7)); }
            }

            BinaryPrimitives.WriteUInt16LittleEndian(record[6646..], (ushort)((bits.BitCount + 7) / 8));
            BinaryPrimitives.WriteUInt16LittleEndian(record[6648..], (ushort)bits.BitCount);
        }

        return file;
    }

    private static IEditableVolume Open(byte[] image, string format = "DOS order")
    {
        MediaReading reading = MediaRecognizer.Read(image).First(reading => reading.Format == format);
        return reading.Volumes.Should().ContainSingle().Which.Should().BeAssignableTo<IEditableVolume>().Subject;
    }

    private static int Free(IMediaVolume volume) => volume.Space?.Free ?? throw new AssertFailedException("The volume has no space.");

    // A 2MG in DOS's order, with a comment after its data.
    private static byte[] TwoImg(byte[] data)
    {
        byte[] image = [.. new byte[64], .. data, .. "COMMENT"u8];
        "2IMG"u8.CopyTo(image);
        BinaryPrimitives.WriteUInt16LittleEndian(image.AsSpan(8), 64);
        BinaryPrimitives.WriteUInt32LittleEndian(image.AsSpan(24), 64);
        BinaryPrimitives.WriteUInt32LittleEndian(image.AsSpan(28), (uint)data.Length);
        return image;
    }
}
