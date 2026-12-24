// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Media;

namespace Retrocore.Tests;

// The drives with a disk of recorded tracks in them, as a WOZ or MOOF image has.
public partial class SonyDriveTests
{
    private const int MotorOn = 0x2;

    private static SonyDrive HighDensityDrive() => new(ClockRate.FromHertz(ClocksPerMillisecond * 1000), SonyDriveKind.SuperDrive);

    private static DiskCopyImage Sectors(int sides = 2)
    {
        byte[] data = new byte[sides * 800 * 512];
        byte[] tags = new byte[sides * 800 * 12];
        new Random(4).NextBytes(data);
        new Random(5).NextBytes(tags);
        return DiskCopyImage.Create("", data, tags, DiskCopyImage.MacintoshFormat(sides));
    }

    /// <summary>
    ///  The head gives the disk's own bits, at its own length, over and over: here marks that no sector has, on a track
    ///  shorter than a drive's.
    /// </summary>
    [TestMethod]
    public void TheHeadGivesTheTracksOwnBits()
    {
        const int Count = 70_001;
        byte[] own = new byte[(Count + 7) / 8];
        new Random(8).NextBytes(own);

        // No more than two 0s come between two 1s, as in any code, and the bits after the last are 0.
        for (int i = 0; i < own.Length; i++) { own[i] |= 0x92; }
        own[^1] = 0x80;
        RecordedDisk35 disk = RecordedDisk35.Blank(Disk35Format.Gcr800, isMoof: false);
        disk.SetTrack(track: 0, side: 1, own, Count);
        SonyDrive drive = Drive();
        drive.Insert(disk);
        Command(drive, MotorOn);
        for (int turn = 0; turn < 2; turn++) { Bits(drive, side: 1, Count).Should().Equal(own); }
    }

    /// <summary>
    ///  The bits' own time is how fast they pass, and a revolution's is all of theirs together, which the tachometer
    ///  has 60 pulses in.
    /// </summary>
    [TestMethod]
    public void BitsTakeTheTimeTheImageSays()
    {
        // Bits of 1.875 microseconds, of a track of 180 milliseconds.
        const int Count = 96_000;
        byte[] image = RecordedDisk35.Blank(Disk35Format.Gcr800, isMoof: false).ToImage();
        image[20 + 39] = 15;
        image.AsSpan(8, 4).Clear();
        RecordedDisk35 disk = RecordedDisk35.Load(image, writable: true);
        disk.CellTicks.Should().Be(15);
        byte[] ones = new byte[Count / 8];
        ones.AsSpan().Fill(0xFF);
        for (int side = 0; side < 2; side++) { disk.SetTrack(track: 0, side, ones, Count); }
        SonyDrive drive = Drive();
        drive.Insert(disk);
        Command(drive, MotorOn);
        drive.SetLines(phases: 4, select: false, enabled: true);
        int pulses = 0;
        for (int clocks = 0; clocks < 1_800_000;)
        {
            clocks += drive.Read(1_800_000 - clocks, out bool pulse);
            if (pulse) { pulses++; }
        }

        pulses.Should().BeInRange(Count - 1, Count);
        int changes = 0;
        bool last = Sense(drive, Tachometer);
        for (int i = 0; i < 1800; i++)
        {
            Turn(drive, 1000);
            bool now = Sense(drive, Tachometer);
            if (now != last) { changes++; }
            last = now;
        }

        changes.Should().BeInRange(119, 121);
    }

    /// <summary>
    ///  A track kept as the times between transitions gives them at those times, to 125 nanoseconds.
    /// </summary>
    [TestMethod]
    public void FluxComesAtItsOwnTimes()
    {
        // 3.75, 4.25 and 31.875 + 0.625 microseconds, then a longer gap than a byte holds.
        RecordedDisk35 disk = WithFlux([30, 34, 255, 5, .. Enumerable.Repeat((byte)32, 1000)], isMoof: true);
        SonyDrive drive = HighDensityDrive();
        drive.Insert(disk);
        Command(drive, MotorOn);
        drive.SetLines(phases: 4, select: false, enabled: true);
        List<double> times = [];
        int time = 0;
        const int Revolution = ((30 + 34 + 260) * 10 / 8) + (1000 * 40);
        while (time < 2 * Revolution)
        {
            time += drive.Read(100_000, out bool pulse);
            if (pulse) { times.Add(time / 10.0); }
        }

        times[0].Should().BeApproximately(3.75, 0.11);
        times[1].Should().BeApproximately(8, 0.11);
        times[2].Should().BeGreaterThan(15.9, "noise starts after 8 microseconds");
        times.Should().Contain(at => Math.Abs(at - 40.5) < 0.11);
        times.Should().Contain(at => Math.Abs(at - 44.5) < 0.11);
        times.Should().Contain(at => Math.Abs(at - 4044.25) < 0.21, "the first comes again after a revolution");
    }

    /// <summary>
    ///  Flux takes its own time on the 400K drive too, whose own bits are a little longer than 2 microseconds.
    /// </summary>
    [TestMethod]
    public void FluxComesAtItsOwnTimesInTheSingleSidedDrive()
    {
        SonyDrive drive = new(ClockRate.FromHertz(ClocksPerMillisecond * 1000), SonyDriveKind.SingleSided);
        drive.Insert(WithFlux([.. Enumerable.Repeat((byte)32, 1000)], isMoof: true));
        drive.Speed = 394;
        Command(drive, MotorOn);
        drive.SetLines(phases: 4, select: false, enabled: true);
        int time = 0;
        int pulses = 0;
        while (pulses < 501)
        {
            time += drive.Read(100_000, out bool pulse);
            if (pulse && pulses++ == 0) { time = 0; }
        }

        (time / 10.0).Should().BeApproximately(500 * 4, 0.3);
    }

    /// <summary>
    ///  A track with nothing on it gives noise, which no two turns have the same, and so does a gap in a track, where
    ///  its bits do not change; a disk of sectors has none.
    /// </summary>
    [TestMethod]
    public void NothingRecordedReadsAsNoise()
    {
        SonyDrive drive = Drive();
        drive.Insert(RecordedDisk35.Blank(Disk35Format.Gcr800, isMoof: true));
        Command(drive, MotorOn);
        const int Count = 30_000_000 / 394;
        byte[] first = Bits(drive, side: 0, Count);
        byte[] second = Bits(drive, side: 0, Count);
        first.Should().NotEqual(second);
        (Ones(first) / (double)Count).Should().BeInRange(0.25, 0.35);

        // Ones, but for a gap of 100 bits.
        byte[] own = new byte[1000];
        own.AsSpan().Fill(0xFF);
        own.AsSpan(500, 12).Clear();
        RecordedDisk35 disk = RecordedDisk35.Blank(Disk35Format.Gcr800, isMoof: true);
        disk.SetTrack(track: 0, side: 0, own, own.Length * 8);
        drive.Insert(disk);
        Command(drive, MotorOn);
        byte[][] turns = [.. Enumerable.Range(0, 8).Select(_ => Bits(drive, side: 0, own.Length * 8))];
        foreach (byte[] turn in turns)
        {
            turn.AsSpan(0, 500).SequenceEqual(own.AsSpan(0, 500)).Should().BeTrue();
            turn.AsSpan(512).SequenceEqual(own.AsSpan(512)).Should().BeTrue();
            (turn[500] & 0xE0).Should().Be(0, "noise starts after 8 microseconds");
        }

        turns.Select(turn => Convert.ToHexString(turn.AsSpan(500, 12))).Distinct().Should().HaveCountGreaterThan(6);

        static int Ones(byte[] bits) => bits.Sum(value => int.PopCount(value));
    }

    /// <summary>
    ///  What is written goes in the disk's bits as it is, where the head is, and nothing else changes; a protected
    ///  disk, and the side a 400K one lacks, stay as they were.
    /// </summary>
    [TestMethod]
    public void WritesGoInTheBits()
    {
        const int Count = 30_000_000 / 394;
        RecordedDisk35 disk = RecordedSectors35.Record(Sectors(), isMoof: true);
        byte[] before = disk.ToImage();
        SonyDrive drive = Drive();
        drive.Insert(disk);
        Command(drive, MotorOn);
        drive.SetLines(phases: 4, select: true, enabled: true);
        byte[] marks = [0xD5, 0xAA, 0xB5, 0xFF, 0x96, 0x9A];
        disk.IsWriteProtected = true;
        Write(drive, marks, 48, Cell);
        disk.IsWriteProtected = false;
        disk.ToImage().Should().Equal(before);
        disk.IsDirty.Should().BeFalse();

        Write(drive, marks, 48, Cell);
        disk.IsDirty.Should().BeTrue();
        DiskTrack track = Track(disk, track: 0, side: 1);
        track.BitCount.Should().Be(Count);
        int changed = 0;
        byte[] old = Track(RecordedDisk35.Load(before), track: 0, side: 1).Bits.ToArray();
        for (int i = 0; i < old.Length; i++) { changed += old[i] == track.Bits[i] ? 0 : 1; }
        changed.Should().BeInRange(1, 7);
        track.Bits.ToArray().Should().NotEqual(old);
        for (int place = 0; place < 160; place++)
        {
            if (place == 1) { continue; }
            RecordedTrack35? same = RecordedDisk35.Load(before).Track(place / 2, place % 2);
            (disk.Track(place / 2, place % 2)?.Matches(same)).Should().BeTrue();
        }

        // The other head's side, and back: the write is still there.
        Bits(drive, side: 0, count: 100);
        Bits(drive, side: 1, Count);
        Track(disk, track: 0, side: 1).Bits.SequenceEqual(track.Bits).Should().BeTrue();

        RecordedDisk35 single = RecordedDisk35.Blank(Disk35Format.Gcr400, isMoof: true);
        drive.Insert(single);
        Command(drive, MotorOn);
        drive.SetLines(phases: 4, select: true, enabled: true);
        Write(drive, marks, 48, Cell);
        single.IsDirty.Should().BeFalse();
    }

    /// <summary>
    ///  Formatting a disk with nothing on it, or a track of times, gives it a track of bits that the sectors read from.
    /// </summary>
    /// <param name="isFlux">Whether the track has times first.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void AFormattedTrackHasItsSectors(bool isFlux)
    {
        const int Count = 30_000_000 / 394;
        DiskCopyImage sectors = Sectors();
        byte[] bits = SonyGcrTrack.Build(sectors, track: 0, side: 0, Count);
        RecordedDisk35 disk = isFlux
            ? WithFlux([.. Enumerable.Repeat((byte)48, 25_381)], isMoof: false)
            : RecordedDisk35.Blank(Disk35Format.Gcr800, isMoof: false);

        SonyDrive drive = Drive();
        drive.Insert(disk);
        Command(drive, MotorOn);
        drive.SetLines(phases: 4, select: false, enabled: true);
        Write(drive, bits, Count, Cell);
        DiskTrack track = Track(disk, track: 0, side: 0);
        track.BitCount.Should().BeCloseTo(Count, 5);
        RecordedSectors35 read = RecordedSectors35.Read(disk);
        read.Count.Should().BeInRange(11, 12);
        read.Data.AsSpan(512, 512).SequenceEqual(sectors.SectorData(0, 0, 1)).Should().BeTrue();
        read.Tags.AsSpan(12, 12).SequenceEqual(sectors.SectorTags(0, 0, 1)).Should().BeTrue();
        disk.Track(0, 1).Should().BeNull();
    }

    /// <summary>
    ///  Two sides that share a track in the image part when one is written.
    /// </summary>
    [TestMethod]
    public void SharedTracksPartWhenWritten()
    {
        byte[] image = RecordedSectors35.Record(Sectors(), isMoof: true).ToImage();
        image[88 + 1] = image[88];
        image.AsSpan(8, 4).Clear();
        RecordedDisk35 disk = RecordedDisk35.Load(image, writable: true);
        disk.Track(0, 1).Should().BeSameAs(disk.Track(0, 0));
        byte[] before = Track(disk, 0, 0).Bits.ToArray();
        SonyDrive drive = Drive();
        drive.Insert(disk);
        Command(drive, MotorOn);
        drive.SetLines(phases: 4, select: true, enabled: true);
        Write(drive, [0xFF, 0xFF, 0xFF], 24, Cell);
        Track(disk, 0, 0).Bits.ToArray().Should().Equal(before);
        Track(disk, 0, 1).Bits.ToArray().Should().NotEqual(before);
        RecordedDisk35.Load(disk.ToImage()).Track(0, 1).Should().NotBeSameAs(disk.Track(0, 0));
    }

    /// <summary>
    ///  Only a SuperDrive takes a 1440K disk, which it says is high-density, and gives its bits in MFM mode; in the
    ///  other mode it gives transitions, and what is written in that one stays out of the image.
    /// </summary>
    [TestMethod]
    public void ASuperDriveReadsAnMfmDisk()
    {
        byte[] data = new byte[2880 * 512];
        new Random(9).NextBytes(data);
        RecordedDisk35 disk = RecordedSectors35.Record(Disk35Disk.Load(data), isMoof: true);
        Action insert = () => Drive().Insert(disk);
        insert.Should().Throw<ArgumentException>();
        SonyDrive drive = HighDensityDrive();
        drive.Insert(disk);
        Sense(drive, NotHighDensity).Should().BeFalse();
        Command(drive, MotorOn);
        drive.SetLines(phases: 4, select: false, enabled: true);
        byte[] before = disk.ToImage();
        Write(drive, [0xFF, 0xFF, 0xFF], 24, Cell);
        disk.ToImage().Should().Equal(before);

        Command(drive, SetMfm);
        drive.SetLines(phases: 4, select: true, enabled: true);
        int pulses = 0;
        for (int clocks = 0; clocks < 2_000_000;)
        {
            clocks += drive.Read(2_000_000 - clocks, out bool pulse);
            if (pulse) { pulses++; }
        }

        DiskTrack track = Track(disk, 0, 1);
        int ones = 0;
        foreach (byte value in track.Bits) { ones += int.PopCount(value); }
        pulses.Should().BeInRange(ones - 1, ones + 1);
    }

    private static DiskTrack Track(RecordedDisk35 disk, int track, int side)
    {
        RecordedTrack35 recorded = disk.Track(track, side) ?? throw new AssertFailedException("Nothing is recorded.");
        recorded.IsFlux.Should().BeFalse();
        return recorded.Cells;
    }

    /// <summary>
    ///  Makes a disk whose first side of its first track is times, by hand from the two references: the FLUX chunk on a
    ///  block of its own after the track.
    /// </summary>
    /// <param name="flux">The times.</param>
    /// <param name="isMoof">Whether the image is a MOOF.</param>
    /// <returns>The disk.</returns>
    internal static RecordedDisk35 WithFlux(byte[] flux, bool isMoof)
    {
        int blocks = (flux.Length + 511) / 512;
        byte[] image = new byte[1536 + (blocks * 512) + 168];
        RecordedDisk35.Blank(Disk35Format.Gcr800, isMoof).ToImage().AsSpan(0, 1536).CopyTo(image);
        if (!isMoof) { image[20] = 3; }
        image.AsSpan(8, 4).Clear();
        BitConverter.TryWriteBytes(image.AsSpan(252), 1536 - 256 + (blocks * 512));
        image[256] = 3;
        image[258] = (byte)blocks;
        BitConverter.TryWriteBytes(image.AsSpan(260), flux.Length);
        flux.CopyTo(image, 1536);
        int chunk = 1536 + (blocks * 512);
        "FLUX"u8.CopyTo(image.AsSpan(chunk));
        image[20 + (isMoof ? 40 : 46)] = (byte)(chunk / 512);
        image[20 + (isMoof ? 42 : 48)] = (byte)blocks;
        image[chunk + 4] = 160;
        image.AsSpan(chunk + 8, 160).Fill(0xFF);
        image[chunk + 8] = 0;
        image[20 + (isMoof ? 40 : 46)] = (byte)(chunk / 512);
        image[20 + (isMoof ? 42 : 48)] = (byte)blocks;
        return RecordedDisk35.Load(image, writable: true);
    }
}
