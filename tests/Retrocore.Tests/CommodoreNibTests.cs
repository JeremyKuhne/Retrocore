// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Commodore.Serial;
using Retrocore.Media;
using Retrocore.Media.Commodore;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  NIB and NBZ images of a 1541's disk, read from captures made here of disks whose tracks are known: more than a turn
///  of each track, from after a sync.
/// </summary>
[TestClass]
public sealed class CommodoreNibTests
{
    private const int TrackSize = 8192;

    /// <summary>
    ///  Each track comes back as one turn, of the length it has, wherever the capture starts.
    /// </summary>
    /// <param name="skipped">The syncs that go by before the capture starts.</param>
    [TestMethod]
    [DataRow(0)]
    [DataRow(7)]
    [DataRow(33)]
    public void CapturedTracksAreOneTurn(int skipped)
    {
        byte[] sectors = Sectors(seed: 1);
        CommodoreDisk disk = D64Format.Read(sectors);
        CommodoreDisk read = NibFormat.Read(Capture(disk, skipped), out IReadOnlyList<string> notes);

        notes.Should().BeEmpty();
        read.IsDirty.Should().BeFalse();
        for (int position = 0; position < CommodoreDisk.Positions; position++)
        {
            read.BitCount(position).Should().Be(position <= 68 ? disk.BitCount(position) : 0, $"of position {position}");
            if (read.BitCount(position) != 0) { read.Zone(position).Should().Be(disk.Zone(position)); }
        }

        (byte[] back, IReadOnlyList<string> unreadable) = D64Format.Write(read);
        unreadable.Should().BeEmpty();
        back.Should().Equal(sectors);
    }

    /// <summary>
    ///  A disk whose sectors are all alike repeats after a sector too, which is not taken for a turn.
    /// </summary>
    [TestMethod]
    public void SectorsThatAreAlikeAreNotATurn()
    {
        CommodoreDisk disk = D64Format.Read(new byte[D64Format.Size]);
        CommodoreDisk read = NibFormat.Read(Capture(disk, skipped: 3), out _);
        for (int position = 0; position <= 68; position += 2)
        {
            read.BitCount(position).Should().Be(disk.BitCount(position), $"of position {position}");
        }

        D64Format.Write(read).Unreadable.Should().BeEmpty();
    }

    /// <summary>
    ///  A drive that is a little fast or slow gives a track a length of its own.
    /// </summary>
    /// <param name="change">The bytes more than usual that a track has.</param>
    /// <param name="alike">Whether its sectors all have the same data, and so repeat after a sector.</param>
    [TestMethod]
    [DataRow(-60, false)]
    [DataRow(90, false)]
    [DataRow(-60, true)]
    [DataRow(77, true)]
    [DataRow(200, true)]
    public void ALongerOrShorterTrackKeepsItsLength(int change, bool alike)
    {
        CommodoreDisk disk = D64Format.Read(alike ? new byte[D64Format.Size] : Sectors(seed: 2));
        CommodoreDisk other = new();
        for (int position = 0; position <= 68; position += 2)
        {
            // The end of a track is the gap that the format left.
            byte[] track = disk.Track(position)[..(disk.BitCount(position) / 8)].ToArray();
            track = change < 0 ? track[..^-change] : [.. track, .. Enumerable.Repeat((byte)0x55, change)];
            other.SetTrack(position, track, track.Length * 8, disk.Zone(position));
        }

        CommodoreDisk read = NibFormat.Read(Capture(other, skipped: 5), out _);
        for (int position = 0; position <= 68; position += 2)
        {
            read.BitCount(position).Should().Be(other.BitCount(position), $"of position {position}");
        }
    }

    /// <summary>
    ///  A track's length does not depend on where the capture ends in it, such as just after a header starts.
    /// </summary>
    [TestMethod]
    public void AnyEndGivesTheLength()
    {
        // The gap after the last sector, the track's end, is the same byte throughout, and so in step at any distance.
        const int Gap = 30;
        ReadOnlySpan<byte> cells = D64Format.Read(Sectors(seed: 9)).Track(0)[..((GcrLayout.TrackBits(3) / 8) - Gap)];
        for (int longer = 0; longer < 150; longer += 2)
        {
            CommodoreDisk disk = new();
            byte[] track = [.. cells, .. Enumerable.Repeat((byte)0x55, Gap + longer)];
            disk.SetTrack(0, track, track.Length * 8, zone: 3);
            foreach (int skipped in (int[])[36, 37, 38, 39, 40, 41])
            {
                byte[] image = new byte[256 + TrackSize];
                NibFormat.Signature.CopyTo(image);
                image[0x10] = 2;
                image[0x11] = 3;
                Capture(disk, position: 0, skipped).CopyTo(image, 256);
                NibFormat.Read(image, out _).BitCount(0).Should().Be(track.Length * 8, $"with {longer} more, after {skipped} syncs");
            }
        }
    }

    /// <summary>
    ///  A sync that has a byte less the second time puts the turns out of step after it, and the sectors still read.
    /// </summary>
    [TestMethod]
    public void TurnsCanGoOutOfStep()
    {
        byte[] sectors = Sectors(seed: 3);
        byte[] image = Capture(D64Format.Read(sectors), skipped: 0);
        for (int track = 0; track < 35; track++)
        {
            Span<byte> bytes = image.AsSpan(256 + (track * TrackSize), TrackSize);
            int sync = GcrLayout.TrackBits(GcrLayout.Zone(track + 1)) / 8;
            sync += bytes[(sync + 100)..].IndexOf((ReadOnlySpan<byte>)[0xFF, 0xFF, 0xFF, 0xFF, 0xFF]) + 100;
            bytes[(sync + 1)..].CopyTo(bytes[sync..]);
        }

        D64Format.Write(NibFormat.Read(image, out _)).Image.Should().Equal(sectors);
    }

    /// <summary>
    ///  A track of zeros was never written, one with no sync is kept as it was read, a half-track has its own place, and
    ///  a track that does not repeat gets the usual length and a note.
    /// </summary>
    [TestMethod]
    public void OtherTracksAreKept()
    {
        byte[] image = new byte[256 + (4 * TrackSize)];
        NibFormat.Signature.CopyTo(image);
        ((byte[])[2, 0x43, 3, 0x42, 4, 0x03, 5, 0x01]).CopyTo(image.AsSpan(0x10));
        byte[] noise = new byte[3 * TrackSize];
        new Random(4).NextBytes(noise);
        noise.CopyTo(image.AsSpan(256 + TrackSize));

        CommodoreDisk disk = NibFormat.Read(image, out IReadOnlyList<string> notes);
        int[] lengths = [0, GcrLayout.TrackBits(2), GcrLayout.TrackBits(3), GcrLayout.TrackBits(1), 0];
        Enumerable.Range(0, 5).Select(disk.BitCount).Should().Equal(lengths);
        disk.Zone(1).Should().Be(2);
        notes.Should().Equal(
            "Track 2 does not repeat in the image, so it is given the usual length.",
            "Track 2.5 does not repeat in the image, so it is given the usual length.");
    }

    /// <summary>
    ///  A track that is alike throughout, even if what it has looks like headers, is in step at any length, and gets the
    ///  usual one.
    /// </summary>
    /// <param name="first">Its first byte, and every other.</param>
    /// <param name="second">The byte between.</param>
    [TestMethod]
    [DataRow(0xFF, 0x52)]
    [DataRow(0x55, 0x55)]
    public void ATrackThatIsAlikeHasTheUsualLength(int first, int second)
    {
        byte[] image = new byte[256 + TrackSize];
        NibFormat.Signature.CopyTo(image);
        image[0x10] = 2;
        image[0x11] = 3;
        for (int index = 256; index < image.Length; index += 2)
        {
            image[index] = (byte)first;
            image[index + 1] = (byte)second;
        }

        NibFormat.Read(image, out IReadOnlyList<string> notes).BitCount(0).Should().Be(GcrLayout.TrackBits(3));
        notes.Should().BeEmpty();
    }

    /// <summary>
    ///  An image that is cut short, or puts two tracks in one place, is refused.
    /// </summary>
    [TestMethod]
    public void DamagedImagesAreRefused()
    {
        byte[] image = Capture(D64Format.Read(Sectors(seed: 5)), skipped: 0);
        Action cut = () => NibFormat.Read(image.AsSpan(0, image.Length - 1), out _);
        cut.Should().Throw<InvalidDataException>().WithMessage("*not whole*");

        image[0x12] = image[0x10];
        Action twice = () => NibFormat.Read(image, out _);
        twice.Should().Throw<InvalidDataException>().WithMessage("*track 2 has no place*");
    }

    /// <summary>
    ///  An NBZ unpacks to the NIB it was packed from, and a damaged one is refused.
    /// </summary>
    [TestMethod]
    public void NbzUnpacks()
    {
        byte[] nib = Capture(D64Format.Read(Sectors(seed: 6)), skipped: 2);
        byte[] nbz = Pack(nib);
        nbz.Length.Should().BeLessThan(nib.Length);
        NbzFormat.IsNbz(nbz).Should().BeTrue();
        NibFormat.IsNib(nbz).Should().BeFalse();
        NbzFormat.Read(nbz).Should().Equal(nib);

        // A marker in the data, a copy that runs into what it writes, and lengths of two bytes.
        byte[] start = [0x00, .. NibFormat.Signature];
        NbzFormat.Read([.. start, 0x00, 0x00, 0x41, 0x00, 0x81, 0x01, 0x01, 0x42]).Should().Equal(
            [.. NibFormat.Signature, 0x00, .. Enumerable.Repeat((byte)0x41, 130), 0x42]);

        // A copy from before the start, of no distance, and numbers and markers cut short.
        foreach (byte[] damage in (byte[][])[[0, 5, 100], [0, 5, 0x80, 0], [0, 5, 0x81], [0, 0x85], [0], [0, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 1]])
        {
            Action read = () => NbzFormat.Read([.. start, .. damage]);
            read.Should().Throw<InvalidDataException>();
        }

        // One that unpacks to more than every half-track.
        byte[] large = new byte[NibFormat.MaximumLength + TrackSize];
        NibFormat.Signature.CopyTo(large);
        Action whole = () => NibFormat.Read(Pack(large), out _);
        whole.Should().Throw<InvalidDataException>().WithMessage("*not whole*");

        NbzFormat.IsNbz([]).Should().BeFalse();
        NbzFormat.IsNbz(new byte[D64Format.Size]).Should().BeFalse();
    }

    /// <summary>
    ///  An image's files and sectors read and do not change, and it converts to G64 and D64. An Apple II's <c>.nib</c>
    ///  is not one.
    /// </summary>
    /// <param name="packed">Whether it is an NBZ.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void FilesReadAndConvert(bool packed)
    {
        byte[] d64 = NewImage.Create(NewImage.Kinds.Single(kind => kind.Id == "commodore"), ".d64", "WORK");
        IMediaVolume made = MediaRecognizer.Read(d64, ".d64")[0].Volumes[0];
        made.Should().BeAssignableTo<IEditableVolume>();
        byte[] image = Capture(D64Format.Read(d64), skipped: 1);
        if (packed) { image = Pack(image); }
        string extension = packed ? ".nbz" : ".nib";

        MediaReading reading = MediaRecognizer.Read(image, extension).Should().ContainSingle().Subject;
        reading.Format.Should().Be(packed ? "NBZ" : "1541 NIB");
        reading.Notes.Should().BeEmpty();
        IMediaVolume volume = reading.Volumes.Should().ContainSingle().Subject;
        volume.Name.Should().Be("WORK");
        volume.Should().NotBeAssignableTo<IEditableVolume>();

        RawDisk disk = RawDisk.Open(image, extension);
        disk.CanWrite.Should().BeFalse();
        disk.Sectors.Should().HaveCount(GcrLayout.Sectors);

        ImageConverter.All(image, extension, reading).Select(target => target.Format).Should().Equal("G64", "D64");
        ConvertedImage converted = ImageConverter.Convert(image, extension, reading, "d64");
        converted.Image.IsLossless.Should().BeTrue();
        converted.Image.Bytes.Should().Equal(d64);
        byte[] g64 = ImageConverter.Convert(image, extension, reading, "g64").Image.Bytes;
        D64Format.Write(G64Format.Read(g64)).Image.Should().Equal(d64);

        NibImage.IsNib(image).Should().BeFalse();
        NibFormat.FormatOf(new byte[NibImage.Length]).Should().BeNull();
    }

    /// <summary>
    ///  A 1541 takes one, and the disk saves only as another image, a G64 or D64.
    /// </summary>
    /// <param name="packed">Whether it is an NBZ.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void ADriveTakesOne(bool packed)
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-commodore-nib").FullName;
        try
        {
            byte[] sectors = Sectors(seed: 8);
            byte[] image = Capture(D64Format.Read(sectors), skipped: 0);
            string path = Path.Join(folder, packed ? "game.nbz" : "game.nib");
            File.WriteAllBytes(path, packed ? Pack(image) : image);

            Cbm1541 serial = new(new Cbm1541Roms(new byte[8192], new byte[8192], "1541"), new SerialBus());
            Vic20DebugTarget.Insert(serial.Drive, path);
            CommodoreDisk disk = serial.Drive.Disk ?? throw new InvalidOperationException("The drive is empty.");
            serial.Drive.Media?.Format.Should().Be(packed ? "NBZ" : "NIB");
            D64Format.Write(disk).Image.Should().Equal(sectors);
            (MediaActions.Source(disk) ?? throw new AssertFailedException("The disk has no source.")).Codec.Should().BeNull();
            serial.Drive.Info.SaveFormats.Should().Equal("g64", "d64");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    private static byte[] Sectors(int seed)
    {
        byte[] sectors = new byte[D64Format.Size];
        new Random(seed).NextBytes(sectors);
        return sectors;
    }

    // Reads tracks 1 to 35 as the drive's head gives them, and 36, which was never written. A capture starts after a
    // sync, and goes on into the next turn.
    private static byte[] Capture(CommodoreDisk disk, int skipped)
    {
        byte[] image = new byte[256 + (36 * TrackSize)];
        NibFormat.Signature.CopyTo(image);
        image[13] = 3;
        for (int track = 1; track <= 36; track++)
        {
            image[0x10 + ((track - 1) * 2)] = (byte)(track * 2);
            image[0x11 + ((track - 1) * 2)] = track == 36 ? (byte)0x41 : (byte)GcrLayout.Zone(track);
            if (track == 36) { break; }
            Capture(disk, (track - 1) * 2, skipped).CopyTo(image, 256 + ((track - 1) * TrackSize));
        }

        return image;
    }

    private static byte[] Capture(CommodoreDisk disk, int position, int skipped)
    {
        ReadOnlySpan<byte> cells = disk.Track(position)[..(disk.BitCount(position) / 8)];
        int start = 0;
        for (int sync = 0; sync <= skipped; sync++)
        {
            start += cells[start..].IndexOf((ReadOnlySpan<byte>)[0xFF, 0xFF, 0xFF, 0xFF, 0xFF]);
            start += cells[start..].IndexOfAnyExcept((byte)0xFF);
        }

        byte[] read = new byte[TrackSize];
        for (int index = 0; index < read.Length; index++) { read[index] = cells[(start + index) % cells.Length]; }
        return read;
    }

    // Packs an image: its rarest byte marks a copy, and a run that the same place in an earlier turn or byte has is one.
    private static byte[] Pack(byte[] image)
    {
        byte marker = (byte)Enumerable.Range(0, 256).MinBy(value => image.Count(each => each == value));
        List<byte> packed = [marker];
        for (int at = 0; at < image.Length;)
        {
            (int length, int distance) = ((int[])[1, 6250, 6666, 7142, 7692])
                .Where(distance => distance <= at)
                .Select(distance => (Same(at, distance), distance))
                .DefaultIfEmpty()
                .Max();

            if (length > 8)
            {
                packed.Add(marker);
                packed.AddRange(Number(length));
                packed.AddRange(Number(distance));
                at += length;
                continue;
            }

            packed.Add(image[at]);
            if (image[at] == marker) { packed.Add(0); }
            at++;
        }

        return [.. packed];

        int Same(int at, int distance)
        {
            int length = 0;
            while (at + length < image.Length && image[at + length] == image[at + length - distance]) { length++; }
            return length;
        }

        static IEnumerable<byte> Number(int number)
        {
            for (int shift = 28; shift > 0; shift -= 7)
            {
                if (number >> shift != 0) { yield return (byte)(0x80 | ((number >> shift) & 0x7F)); }
            }

            yield return (byte)(number & 0x7F);
        }
    }
}
