// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Altair;
using Retrocore.Machines.S100;
using Retrocore.Media;
using Retrocore.Media.NorthStar;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  North Star's double density disk controller (MDS-A-D): its memory map, status multiplexers, timing counters,
///  4-drive order register, 512-byte double density and 256-byte single density sector transfers, its clean-room SDK
///  boot PROM at $E800, and CP/M 2.23DQ booting and writing through it.
/// </summary>
[TestClass]
public sealed class NorthStarDoubleDensityTests
{
    private const ushort StatusA = 0xEB10;
    private const ushort StatusB = 0xEB20;
    private const ushort StatusC = 0xEB30;
    private const ushort ReadByte = 0xEB40;
    private const ushort ResetFlag = 0xEB11;
    private const ushort DisarmInterrupt = 0xEB12;
    private const ushort ArmInterrupt = 0xEB13;
    private const ushort SetBody = 0xEB14;
    private const ushort MotorOn = 0xEB15;
    private const ushort StartWrite = 0xEB16;
    private const ushort ResetCard = 0xEB17;
    private const ushort Idle = 0x0000;

    private static string Inputs => Path.Join(AppContext.BaseDirectory, "Inputs", "S100");

    /// <summary>
    ///  The card answers 1 KB at $E800: the 256-byte boot PROM, the write data page, the order page and the command and
    ///  status multiplexer page.
    /// </summary>
    [TestMethod]
    public void TheCardAnswersItsKilobyte()
    {
        NorthStarDoubleDensityController card = Card();
        card.Answers(0xE7FF).Should().Be(MemoryKind.None);
        card.Answers(0xE800).Should().Be(MemoryKind.Rom);
        card.Answers(0xE900).Should().Be(MemoryKind.Io);
        card.Answers(0xEA00).Should().Be(MemoryKind.Io);
        card.Answers(0xEB00).Should().Be(MemoryKind.Io);
        card.Answers(0xEC00).Should().Be(MemoryKind.None);
        card.Read(0xE842).Should().Be(0x42);
        card.Peek(0xE942).Should().Be(0xFF);
        card.Peek(0xEA42).Should().Be(0xFF);
    }

    /// <summary>
    ///  With a double density disk turning, the index hole sets <c>IX</c> for sector 0 only, <c>WI</c> lasts 96 us,
    ///  <c>RE</c> asserts at 480 us, <c>DD</c> at 512 us and <c>HE</c> at 736 us, and commands arm interrupts or set
    ///  <c>BD</c>.
    /// </summary>
    [TestMethod]
    public void SectorHolesAndTimersDriveStatusBytes()
    {
        NorthStarDoubleDensityController card = Card(NorthStarDisk.BlankDoubleDensity());
        SelectDrive(card, 1);
        Run(card, 200_000);
        ToSector(card, 0);

        // Start of sector 0: SF ($80) | IX ($40) | MO ($10) | WI ($08) = $D8; B-status has T0 ($01) = $D1.
        card.Peek(StatusA).Should().Be(0xD8);
        card.Peek(StatusB).Should().Be(0xD1);
        card.Peek(StatusC).Should().Be(0xD0);

        // Window ends at 192 ticks (96 us).
        Run(card, 191);
        (card.Peek(StatusA) & 0x08).Should().Be(0x08);
        Run(card, 1);
        (card.Peek(StatusA) & 0x08).Should().Be(0);

        // Read Enable asserts at 960 ticks (480 us).
        Run(card, 960 - 192 - 1);
        (card.Peek(StatusA) & 0x04).Should().Be(0);
        Run(card, 1);
        (card.Peek(StatusA) & 0x04).Should().Be(0x04);

        // Double-Density Indicator asserts at 1,024 ticks (512 us, 32 us after RE).
        Run(card, 1024 - 960 - 1);
        (card.Peek(StatusA) & 0x20).Should().Be(0);
        Run(card, 1);
        (card.Peek(StatusA) & 0x20).Should().Be(0x20);
        (card.Peek(StatusB) & 0x20).Should().Be(0x20);
        (card.Peek(StatusC) & 0x20).Should().Be(0x20);

        // Hunt Enable asserts at 1,472 ticks (736 us, sheet 1 14D pin 11).
        Run(card, 1472 - 1024 - 1);
        (card.Peek(StatusA) & 0x02).Should().Be(0);
        Run(card, 1);
        (card.Peek(StatusA) & 0x02).Should().Be(0x02);

        card.Read(ResetFlag);
        (card.Peek(StatusA) & 0x80).Should().Be(0);
        card.InterruptArmed.Should().BeFalse();
        card.Read(ArmInterrupt);
        card.InterruptArmed.Should().BeTrue();
        card.Read(DisarmInterrupt);
        card.InterruptArmed.Should().BeFalse();
        card.Read(SetBody);
        (card.Peek(StatusA) & 0x01).Should().Be(0x01);

        // Advance to sector 1 and through a full revolution: IX ($40) is true on sector 0 and false on sectors 1..9.
        Run(card, NorthStarDoubleDensityController.SectorTicks - 1472);
        for (int step = 1; step <= 12; step++)
        {
            int expectedSector = step % 10;
            byte statusC = card.Peek(StatusC);
            (statusC & 0x0F).Should().Be(expectedSector);
            (statusC & 0x40).Should().Be(expectedSector == 0 ? 0x40 : 0);
            Run(card, NorthStarDoubleDensityController.SectorTicks);
        }
    }

    /// <summary>
    ///  Without a disk the 16-bit counter chain makes 32.736 ms pseudo-sectors (or 16.352 ms on an empty selected
    ///  drive, counting 0..15 with <c>IX</c> clear), and counter 3D turns the motors off after 48 <c>SC03</c> falls
    ///  (48 disk revolutions = 9.6 s with a disk, or 48 * 16 pseudo-sectors = 12.56 s without one).
    /// </summary>
    [TestMethod]
    public void PseudoSectorsAndFortyEightRevolutionAutoOffWork()
    {
        NorthStarDoubleDensityController empty = Card();
        ((int)Ticks(empty, () => (empty.Peek(StatusC) & 0x80) != 0)).Should().Be(65_536 - 64);
        empty.Read(ResetFlag);
        ((int)Ticks(empty, () => (empty.Peek(StatusC) & 0x80) != 0)).Should().Be(65_536 - 64);

        // Selected empty drive: pseudo-sectors every 32,704 ticks, 4-bit counter reaches 15, auto-off after 48 * 16.
        empty.Read(MotorOn);
        empty.Read(0xEA01);
        Ticks(empty, () => (empty.Peek(StatusA) & 0x08) == 0);
        Ticks(empty, () => (empty.Peek(StatusA) & 0x08) != 0);
        empty.Read(ResetFlag);
        ((int)Ticks(empty, () => (empty.Peek(StatusA) & 0x80) != 0)).Should().Be(32_768 - 64);
        (empty.Peek(StatusA) & 0x40).Should().Be(0, "an empty drive never produces an index pulse");

        NorthStarDoubleDensityController spinning = Card(NorthStarDisk.BlankDoubleDensity());
        SelectDrive(spinning, 1);
        ToSector(spinning, 0);
        spinning.Read(MotorOn);
        spinning.Read(0xEAC1);
        spinning.Order.Should().Be(0xC1);
        ulong ticks = Ticks(spinning, () => !spinning.MotorOn, 30_000_000);
        ticks.Should().Be(48UL * 10 * NorthStarDoubleDensityController.SectorTicks);
        spinning.Selected.Should().BeNull();
        spinning.Order.Should().Be(0, "MOTOR-ENB clears order latch 8D when motors stop");

        // Order page reads are ignored while motors are off, and CC = 7 resets motors, selection, order and interrupt.
        spinning.Read(0xEA81);
        spinning.Order.Should().Be(0);
        spinning.Selected.Should().BeNull();

        spinning.Read(MotorOn);
        spinning.Read(ArmInterrupt);
        spinning.Read(0xEAC2);
        spinning.Selected.Should().BeSameAs(spinning.Drives[1]);
        spinning.WriteDoubleDensity.Should().BeTrue();
        spinning.Side.Should().Be(1);
        spinning.InterruptArmed.Should().BeTrue();

        spinning.Read(ResetCard);
        spinning.MotorOn.Should().BeFalse();
        spinning.Selected.Should().BeNull();
        spinning.Order.Should().Be(0);
        spinning.WriteDoubleDensity.Should().BeFalse();
        spinning.Side.Should().Be(0);
        spinning.InterruptArmed.Should().BeFalse();
    }

    /// <summary>
    ///  The order register selects up to four drives one-hot (<c>1, 2, 4, 8</c>) and steps the selected drive on the
    ///  trailing edge of <c>ST</c>.
    /// </summary>
    [TestMethod]
    public void FourDrivesSelectOneHotAndStep()
    {
        NorthStarDoubleDensityController card = Card(NorthStarDisk.BlankDoubleDensity());
        card.Drives.Should().HaveCount(4);
        card.Read(MotorOn);

        int[] masks = [0x01, 0x02, 0x04, 0x08];
        for (int index = 0; index < masks.Length; index++)
        {
            card.Read((ushort)(NorthStarDoubleDensityController.OrderPage | masks[index]));
            card.Selected.Should().BeSameAs(card.Drives[index]);
        }

        // Non-one-hot and zero deselect.
        card.Read(0xEA03);
        card.Selected.Should().BeNull();
        card.Read(0xEA00);
        card.Selected.Should().BeNull();

        // Step drive 4 inward and back outward to track 0.
        card.Read(0xEA28);
        card.Read(0xEA38);
        card.Drives[3].Track.Should().Be(0, "SA-400 steps on the trailing edge of ST");
        card.Read(0xEA28);
        card.Drives[3].Track.Should().Be(1);
        (card.Peek(StatusB) & 0x01).Should().Be(0);

        for (int step = 0; step < 40; step++)
        {
            card.Read(0xEA38);
            card.Read(0xEA28);
        }

        card.Drives[3].Track.Should().Be(34);
        for (int step = 0; step < 40; step++)
        {
            card.Read(0xEA18);
            card.Read(0xEA08);
        }

        card.Drives[3].Track.Should().Be(0);
        (card.Peek(StatusB) & 0x01).Should().Be(1);
        card.Drives[0].Track.Should().Be(0);
    }

    /// <summary>
    ///  Double density sectors (512 bytes) read with <c>SYNC BLANK</c> skipping the second $FB sync character and write
    ///  with 31 software zeros, two $FB sync characters, 512 data bytes and the rotated-XOR check character at 32 us
    ///  per byte.
    /// </summary>
    [TestMethod]
    public void DoubleDensitySectorsReadAndWrite()
    {
        byte[] image = DoubleDensityImage();
        NorthStarDisk disk = NorthStarDisk.LoadAny(image);
        NorthStarDoubleDensityController card = Card(disk);
        SelectDrive(card, 1, doubleDensityWrite: true);
        Ticks(card, () => (card.Peek(StatusA) & 0x01) != 0, 150_000)
            .Should().Be(150_000, "the head takes 75 ms to load");

        ToSector(card, 3);
        byte[] read = ReadDoubleDensitySector(card);
        read[..512].Should().Equal(image[(3 * 512)..(4 * 512)]);
        read[512].Should().Be(NorthStarDisk.Check(read.AsSpan(0, 512)));

        // Write 512 bytes to sector 5 and read them back.
        ToSector(card, 5);
        byte[] written = [.. Enumerable.Range(0, 512).Select(index => (byte)((index * 7) ^ 0xA5))];
        ulong toFirst = WriteDoubleDensitySector(card, written, NorthStarDisk.Check(written));
        toFirst.Should().Be(192 + 64, "96 us window (192 ticks) plus the card's own 8-bit DD zero byte (64 ticks)");
        disk.IsDirty.Should().BeTrue();
        disk.ToImage()[(5 * 512)..(6 * 512)].Should().Equal(written);

        ToSector(card, 5);
        ReadDoubleDensitySector(card)[..512].Should().Equal(written);

        // Writing identical data again leaves the saved disk clean.
        disk.MarkSaved();
        ToSector(card, 5);
        WriteDoubleDensitySector(card, written, NorthStarDisk.Check(written));
        ToSector(card, 6);
        disk.IsDirty.Should().BeFalse();

        // A wrong check character stays irregular until mended, and an ejected disk keeps partial writes.
        ToSector(card, 2);
        WriteDoubleDensitySector(card, written, (byte)(NorthStarDisk.Check(written) ^ 0x55));
        ToSector(card, 2);
        ReadDoubleDensitySector(card)[512].Should().Be((byte)(NorthStarDisk.Check(written) ^ 0x55));

        NorthStarDisk partial = NorthStarDisk.BlankDoubleDensity();
        card.Drives[0].Insert(partial, "partial.nsi", NorthStarDiskCodec.Name);
        SelectDrive(card, 1, doubleDensityWrite: true);
        Run(card, 200_000);
        ToSector(card, 7);
        card.Read(ResetFlag);
        card.Read(StartWrite);
        Ticks(card, () => (card.Peek(StatusA) & 0x08) == 0, 250);
        for (int zero = 0; zero < 31; zero++) { WriteByte(card, 0); }
        WriteByte(card, NorthStarDisk.Sync);
        WriteByte(card, NorthStarDisk.Sync);
        for (int index = 0; index < 120; index++) { WriteByte(card, 0x3C); }
        card.Drives[0].Eject().Should().BeSameAs(partial);
        partial.ToImage()[(7 * 512)..(8 * 512)].Count(value => value == 0x3C).Should().Be(120);
    }

    /// <summary>
    ///  The MDS-A-D controller also reads and writes 256-byte single density sectors (64 us per byte, <c>DD</c> clear)
    ///  and supports mixed single- and double-density sectors on one disk.
    /// </summary>
    [TestMethod]
    public void SingleDensityAndMixedSectorsWorkOnTheDoubleDensityCard()
    {
        byte[] sdImage = SingleDensityImage();
        NorthStarDisk disk = NorthStarDisk.LoadAny(sdImage);
        disk.IsDoubleDensity.Should().BeFalse();

        NorthStarDoubleDensityController card = Card(disk);
        SelectDrive(card, 1, doubleDensityWrite: false);
        Run(card, 200_000);

        // Read single density sector 4 on the DD card: DD indicator ($20) stays 0, 256 bytes + check read cleanly.
        ToSector(card, 4);
        Run(card, 1100);
        (card.Peek(StatusA) & 0x20).Should().Be(0, "sector 4 is recorded in single density");
        byte[] readSd = ReadSingleDensitySector(card);
        readSd[..256].Should().Equal(sdImage[(4 * 256)..(5 * 256)]);
        readSd[256].Should().Be(NorthStarDisk.Check(readSd.AsSpan(0, 256)));

        // Write a new 256-byte single density sector 1; disk stays 89,600 bytes.
        ToSector(card, 1);
        byte[] newSd = [.. Enumerable.Range(0, 256).Select(index => (byte)(index ^ 0x5A))];
        ulong toFirstSd = WriteSingleDensitySector(card, newSd, NorthStarDisk.Check(newSd));
        toFirstSd.Should().Be(192 + 128, "96 us window (192 ticks) plus one 8-bit SD zero byte (128 ticks)");
        disk.IsDoubleDensity.Should().BeFalse();
        ToSector(card, 1);
        ReadSingleDensitySector(card)[..256].Should().Equal(newSd);

        // Formatting sector 6 in double density promotes the image to 179,200 bytes while keeping sector 1 SD.
        card.Read(0xEA81);
        ToSector(card, 6);
        byte[] newDd = [.. Enumerable.Range(0, 512).Select(index => (byte)((index * 3) + 1))];
        WriteDoubleDensitySector(card, newDd, NorthStarDisk.Check(newDd));
        disk.IsDoubleDensity.Should().BeTrue();
        disk.IsSectorDoubleDensity(0, 6).Should().BeTrue();
        disk.IsSectorDoubleDensity(0, 1).Should().BeFalse();

        ToSector(card, 6);
        ReadDoubleDensitySector(card)[..512].Should().Equal(newDd);
        ToSector(card, 1);
        Run(card, 1100);
        (card.Peek(StatusA) & 0x20).Should().Be(0);
        ReadSingleDensitySector(card)[..256].Should().Equal(newSd);
    }

    /// <summary>
    ///  Sheet 4 holds write flip-flop 14C clear while <c>SECTOR FLAG</c> is set, and rejects writes outside the 96 us
    ///  window or onto a write-protected disk.
    /// </summary>
    [TestMethod]
    public void WritesRequireResetSectorFlagTheWindowAndAnUnprotectedDisk()
    {
        NorthStarDisk disk = NorthStarDisk.BlankDoubleDensity();
        NorthStarDoubleDensityController card = Card(disk);
        SelectDrive(card, 1, doubleDensityWrite: true);
        Run(card, 200_000);

        // Without ResetFlag, SF == 1 holds 14C clear so StartWrite does not latch WR.
        ToSector(card, 0);
        card.Read(StartWrite);
        (card.Peek(StatusB) & 0x08).Should().Be(0);

        // After WindowTicks (192 ticks), StartWrite does not latch WR even with SF reset.
        ToSector(card, 1);
        card.Read(ResetFlag);
        Run(card, 192);
        card.Read(StartWrite);
        (card.Peek(StatusB) & 0x08).Should().Be(0);

        // Write-protected disk reports WP ($02 in B-status) and ignores writes.
        disk.IsWriteProtected = true;
        ToSector(card, 2);
        (card.Peek(StatusB) & 0x02).Should().Be(0x02);
        WriteDoubleDensitySector(card, [.. Enumerable.Repeat((byte)0x77, 512)], 0);
        ToSector(card, 3);
        disk.IsDirty.Should().BeFalse();
    }

    /// <summary>
    ///  <see cref="NorthStarDisk.LoadAny"/> accepts 89,600-byte and 179,200-byte images and refuses 358,400-byte
    ///  double-sided images, while the single density controller refuses mounting a double density disk without
    ///  disturbing an already mounted disk.
    /// </summary>
    [TestMethod]
    public void ImagesAndSingleDensityDrivesEnforceDensityRules()
    {
        byte[] ddBytes = DoubleDensityImage();
        (NorthStarDisk ddDisk, NorthStarDiskCodec codec) = NorthStarDiskCodec.LoadAny(ddBytes);
        ddDisk.IsDoubleDensity.Should().BeTrue();
        codec.Encode(ddDisk.Snapshot()).Bytes.Should().Equal(ddBytes);

        Action singleLoad = () => NorthStarDisk.Load(ddBytes);
        singleLoad.Should().Throw<InvalidDataException>().WithMessage("*double density*");

        Action doubleSided = () => NorthStarDisk.LoadAny(new byte[358_400]);
        doubleSided.Should().Throw<InvalidDataException>().WithMessage("*double-sided*");

        Action invalidSize = () => NorthStarDisk.LoadAny(new byte[12_345]);
        invalidSize.Should().Throw<InvalidDataException>();

        // Single density controller drive refuses Insert and Mount of a double density disk, leaving mounted SD intact.
        NorthStarController singleCard = new(Prom(), NorthStarController.ClockHertz);
        NorthStarDrive singleDrive = singleCard.Drives[0];
        singleDrive.AllowsDoubleDensity.Should().BeFalse();
        NorthStarDisk mountedSd = NorthStarDisk.Blank();
        singleDrive.Insert(mountedSd, "sd.nsi", NorthStarDiskCodec.Name);
        int generation = singleDrive.MountGeneration;

        Action insertDd = () => singleDrive.Insert(ddDisk, "dd.nsi", NorthStarDiskCodec.Name, changed: true);
        insertDd.Should().Throw<ArgumentException>().WithMessage("*single density*");
        ddDisk.IsDirty.Should().BeFalse("validation fails before mutating dirty state");
        singleDrive.Disk.Should().BeSameAs(mountedSd);
        singleDrive.MountGeneration.Should().Be(generation);

        Action mountDd = () => ((IMediumSlot)singleDrive).Mount(ddDisk, "dd.nsi", NorthStarDiskCodec.Name);
        mountDd.Should().Throw<ArgumentException>().WithMessage("*single density*");
        singleDrive.Disk.Should().BeSameAs(mountedSd);
    }

    /// <summary>
    ///  A changed 179,200-byte double density disk reports 512-byte sector differences and recovers through the
    ///  recovery journal.
    /// </summary>
    [TestMethod]
    public void DoubleDensityDisksReportFiveHundredTwelveByteSectorDifferencesAndRecover()
    {
        string folder = Path.Join(Path.GetTempPath(), $"retrocore-nsdd-{Guid.NewGuid():N}");
        string id = $"test-nsdd-{Guid.NewGuid():N}";
        Directory.CreateDirectory(folder);
        try
        {
            string path = Path.Join(folder, "work.nsi");
            byte[] baseline = DoubleDensityImage();
            File.WriteAllBytes(path, baseline);

            NorthStarDoubleDensityController card = Card();
            NorthStarDrive drive = card.Drives[0];
            (NorthStarDisk disk, NorthStarDiskCodec codec) = NorthStarDiskCodec.LoadAny(baseline);
            drive.Insert(disk, path, codec.Format);
            MediaActions.Register(disk, path, codec, baseline);

            // Change both halves of track 2, sector 3 (512 bytes) and verify Differences counts 1 512-byte sector.
            byte[] recording = new byte[NorthStarDisk.DoubleDensityRecordedBytes];
            disk.ReadRecording(2, 3, recording);
            recording[33] ^= 0xFF;
            recording[33 + 400] ^= 0xFF;
            recording[33 + 512] = NorthStarDisk.Check(recording.AsSpan(33, 512));
            disk.WriteRecording(2, 3, recording);

            JsonObject differences = MediaActions.Differences(drive)
                ?? throw new AssertFailedException("Expected sector differences.");

            differences["unit"]?.GetValue<string>().Should().Be("sector");
            differences["count"]?.GetValue<int>().Should().Be(1);
            differences["summary"]?.GetValue<string>().Should().Contain("track 2");

            // Promoting an 89,600-byte single-density file to a 179,200-byte double-density image returns null from
            // Differences rather than comparing mismatched sector sizes.
            string promotedPath = Path.Join(folder, "promoted.nsi");
            byte[] singleBaseline = SingleDensityImage();
            File.WriteAllBytes(promotedPath, singleBaseline);
            NorthStarDoubleDensityController promotedCard = Card();
            NorthStarDrive promotedDrive = promotedCard.Drives[0];
            (NorthStarDisk promotedDisk, NorthStarDiskCodec promotedCodec) = NorthStarDiskCodec.LoadAny(singleBaseline);
            promotedDrive.Insert(promotedDisk, promotedPath, promotedCodec.Format);
            MediaActions.Register(promotedDisk, promotedPath, promotedCodec, singleBaseline);
            promotedDisk.WriteRecording(0, 0, recording);
            MediaActions.Differences(promotedDrive).Should().BeNull(
                "sector geometry changed from 89,600-byte single density to 179,200-byte double density");

            RecoveryJournal journal = RecoveryJournal.Open(id, [])
                ?? throw new InvalidOperationException("The test journal is taken.");

            journal.Commit(MediaActions.Journal([drive], journal), close: true);

            NorthStarDoubleDensityController nextCard = Card();
            NorthStarDrive nextDrive = nextCard.Drives[0];
            (NorthStarDisk fresh, NorthStarDiskCodec freshCodec) = NorthStarDiskCodec.LoadAny(baseline);
            nextDrive.Insert(fresh, path, freshCodec.Format);
            MediaActions.Register(fresh, path, freshCodec, baseline);

            RecoveryJournal again = RecoveryJournal.Open(id, [])
                ?? throw new InvalidOperationException("The test journal is taken.");

            MediaActions.Recover([nextDrive], again).Should().BeEmpty();
            nextDrive.Media?.Changed.Should().BeTrue();
            byte[] recovered = (nextDrive.Disk ?? throw new InvalidOperationException("Empty.")).ToImage();
            recovered[(23 * 512)].Should().Be((byte)(baseline[(23 * 512)] ^ 0xFF));
            recovered[(23 * 512) + 400].Should().Be((byte)(baseline[(23 * 512) + 400] ^ 0xFF));
            again.Commit(MediaActions.Journal([nextDrive], again), close: true);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
            string kept = Path.Join(RecoveryJournal.Root, id);
            if (Directory.Exists(kept)) { Directory.Delete(kept, recursive: true); }
        }
    }

    /// <summary>
    ///  On an Altair at 2 MHz, reading a double density byte from $EB40 holds READY for 64 cycles (32 us).
    /// </summary>
    [TestMethod]
    public void TheCpuWaitsThirtyTwoMicrosecondsPerDoubleDensityByte()
    {
        NorthStarDoubleDensityController card = Card(NorthStarDisk.BlankDoubleDensity());
        AltairMachine machine = new(new(), roms: null, card);

        // LDA $EB15 (start motors); LDA $EA01 (select drive 1); wait past 960 ticks (RE); then back-to-back LDA $EB40.
        Load(machine, 0x3A, 0x15, 0xEB, 0x3A, 0x01, 0xEA, 0x3A, 0x40, 0xEB, 0x00, 0x00, 0x3A, 0x40, 0xEB);
        machine.StepInstruction().Cycles.Should().Be(13);
        machine.StepInstruction().Cycles.Should().Be(13);
        card.MotorOn.Should().BeTrue();
        card.Selected.Should().BeSameAs(card.Drives[0]);

        // First LDA $EB40 waits until RE (960 ticks) + 8 DD bit clocks (64 ticks); two NOPs take 8 cycles, and the next
        // LDA $EB40 waits the remaining 64 - 8 = 56 cycles.
        machine.StepInstruction();
        machine.StepInstruction().Cycles.Should().Be(4);
        machine.StepInstruction().Cycles.Should().Be(4);
        machine.StepInstruction().Cycles.Should().Be(64 - 8);
    }

    /// <summary>
    ///  The clean-room SDK boot PROM at $E800 starts with opcode $0E, steps outward to track 0, boots both 512-byte
    ///  double density and 256-byte single density sector-4 records at offset $0A with <c>DE = $EB40</c>, and stops in
    ///  <c>ReadBootSector::GiveUp</c> after 10 check failures so the motors turn off.
    /// </summary>
    [TestMethod]
    public void TheSdkBootPromBootsDoubleAndSingleDensityDisksAndStopsOnErrors()
    {
        string all = Path.Join(AppContext.BaseDirectory, "Inputs");
        string expectedPath = Path.Join(Inputs, AltairSdkModules.NorthStarDoubleDensitySource);
        foreach (string folder in (string[])[Inputs, Path.Join(all, "Altair"), all])
        {
            AltairSdkModules.SourceIn(folder, AltairSdkModules.NorthStarDoubleDensitySource).Should().Be(expectedPath);
        }

        byte[] prom = BootProm();
        prom.Should().HaveCount(NorthStarDoubleDensityController.PromSize);
        prom[0].Should().Be(0x0E, "MDS-A-D manual check-out step I3.D specifies 0EH at $E800");

        // 1. Boot a synthetic 512-byte double density disk whose head starts inward on track 4.
        byte[] ddImage = new byte[NorthStarDisk.DoubleDensityImageBytes];
        byte[] sector4 = [.. Enumerable.Range(0, 512).Select(index => (byte)(index ^ 0x33))];
        sector4[0] = 0x9C;
        // At $9C0A: XCHG (stores DE at $9BF0), MVI A, $5A, STA $9BF2, JMP $9C13.
        byte[] stub = [0xEB, 0x22, 0xF0, 0x9B, 0x3E, 0x5A, 0x32, 0xF2, 0x9B, 0xC3, 0x13, 0x9C];
        stub.CopyTo(sector4.AsSpan(0x0A));
        sector4.CopyTo(ddImage.AsSpan(4 * 512));

        AltairMachine ddMachine = BootMachine(NorthStarDisk.LoadAny(ddImage));
        NorthStarDoubleDensityController ddCard = Fitted(ddMachine);
        SelectDrive(ddCard, 1);
        for (int step = 0; step < 4; step++)
        {
            ddCard.Read(0xEA31);
            ddCard.Read(0xEA21);
        }

        ddCard.Drives[0].Track.Should().Be(4);
        ddCard.Read(ResetCard);

        RunTo(ddMachine, 0x9C13, seconds: 10);
        ddCard.Drives[0].Track.Should().Be(0);
        Memory(ddMachine, 0x9C00, 512).Should().Equal(sector4);
        ddMachine.Bus.Peek(0x9BF0).Should().Be(0x40);
        ddMachine.Bus.Peek(0x9BF1).Should().Be(0xEB);
        ddMachine.Bus.Peek(0x9BF2).Should().Be(0x5A);

        // 2. Boot a synthetic 256-byte single density disk into $2000, leaving $2100-$21FF untouched.
        byte[] sdImage = new byte[NorthStarDisk.ImageBytes];
        byte[] sdSector4 = [.. Enumerable.Range(0, 256).Select(index => (byte)(index + 0x11))];
        sdSector4[0] = 0x20;
        sdSector4[0x0A] = 0xC3;
        sdSector4[0x0B] = 0x0A;
        sdSector4[0x0C] = 0x20;
        sdSector4.CopyTo(sdImage.AsSpan(4 * 256));

        AltairMachine sdMachine = BootMachine(NorthStarDisk.LoadAny(sdImage));
        sdMachine.Bus.Write(0x2100, 0xEE);
        RunTo(sdMachine, 0x200A, seconds: 10);
        sdMachine.Processor.Registers.DE.Should().Be(ReadByte);
        Memory(sdMachine, 0x2000, 256).Should().Equal(sdSector4);
        sdMachine.Bus.Peek(0x2100).Should().Be(0xEE, "a single density boot reads only 256 bytes");

        // 3. A bad check character fails all 10 tries, stops in ReadBootSector::GiveUp, and lets the motors time out.
        NorthStarDisk badDisk = NorthStarDisk.LoadAny(ddImage);
        byte[] badRecording = new byte[NorthStarDisk.DoubleDensityRecordedBytes];
        badDisk.ReadRecording(0, 4, badRecording);
        badRecording[33 + 512] ^= 0x01;
        badDisk.WriteRecording(0, 4, badRecording);

        AltairMachine badMachine = BootMachine(badDisk);
        int giveUp = checked((int)Assembly.Symbols["ReadBootSector::GiveUp"]);
        RunTo(badMachine, giveUp, seconds: 15);
        Fitted(badMachine).MotorOn.Should().BeTrue();
        badMachine.Run((ulong)AltairTiming.ClockHertz * 11);
        Fitted(badMachine).MotorOn.Should().BeFalse("GiveUp stays in the PROM until counter 3D stops the motors");
    }

    /// <summary>
    ///  The staged Sol-20 double density CP/M 2.23DQ disk boots from $E800 through
    ///  <c>NorthStarDoubleDensityBoot.asm</c>, lists its directory and renames a file, writing double density directory
    ///  sectors back to the disk.
    /// </summary>
    [TestMethod]
    public void SolDoubleDensityCpmRuns()
    {
        NorthStarDisk disk = NorthStarDisk.LoadAny(SolDoubleDensityFixture("CPM-223DQ-48K-SSDD.NSI"));
        AltairMachine machine = BootMachine(disk);
        InstallSolosConsoleShim(machine);

        Expect(machine, "A>", 20);
        Type(machine, "DIR\r");
        Expect(machine, "PIP", 20).Should().Contain("COM");
        Settle(machine);
        disk.IsDirty.Should().BeFalse();

        Type(machine, "REN QQ.COM=PIP.COM\r");
        Settle(machine);
        Type(machine, "DIR QQ.*\r");
        Expect(machine, "QQ       COM", 20);
        disk.IsDirty.Should().BeTrue(Screen(machine));
    }

    /// <summary>
    ///  Issuing <c>SET WRITE</c> (<c>CC = 6</c>) after the 96 us window clears flip-flop 14C and immediately drops
    ///  <c>WRITE GATE/</c> (sheet 4, 13B).
    /// </summary>
    [TestMethod]
    public void SetWriteAfterWindowStopsActiveWrite()
    {
        NorthStarDisk disk = NorthStarDisk.BlankDoubleDensity();
        NorthStarDoubleDensityController card = Card(disk);
        SelectDrive(card, 1, doubleDensityWrite: true);
        ToSector(card, 2);

        card.Read(ResetFlag);
        card.Read(StartWrite);
        Run(card, 192);
        card.Writing.Should().BeTrue();

        // Issuing CC = 6 with WINDOW low clocks 0 into 14C and clears WRITE GATE/.
        card.Read(StartWrite);
        card.Writing.Should().BeFalse();
        (card.Peek(StatusB) & 0x08).Should().Be(0);
    }

    /// <summary>
    ///  Writing a valid sector in the opposite density removes any stale irregular recording from the previous density
    ///  so subsequent reads do not throw or return stale bytes.
    /// </summary>
    [TestMethod]
    public void ChangingDensityClearsStaleIrregularRecording()
    {
        NorthStarDisk disk = NorthStarDisk.BlankDoubleDensity();

        // Store an irregular 621-byte DD recording (bad check byte), then overwrite with a valid 310-byte SD sector.
        byte[] badDd = new byte[NorthStarDisk.DoubleDensityRecordedBytes];
        badDd[31] = NorthStarDisk.Sync;
        badDd[32] = NorthStarDisk.Sync;
        badDd[33] = 0xAA;
        badDd[33 + 512] = (byte)(NorthStarDisk.Check(badDd.AsSpan(33, 512)) ^ 0xFF);
        disk.WriteRecording(0, 0, badDd);

        byte[] goodSd = new byte[NorthStarDisk.RecordedBytes];
        goodSd[15] = NorthStarDisk.Sync;
        goodSd[16] = 0x55;
        goodSd[16 + 256] = NorthStarDisk.Check(goodSd.AsSpan(16, 256));
        disk.WriteRecording(0, 0, goodSd);

        disk.IsSectorDoubleDensity(0, 0).Should().BeFalse();
        byte[] sdOut = new byte[NorthStarDisk.RecordedBytes];
        disk.ReadRecording(0, 0, sdOut);
        sdOut[16].Should().Be(0x55);

        // Now store an irregular 310-byte SD recording, then overwrite with a valid 621-byte DD sector.
        goodSd[16 + 256] ^= 0xFF;
        disk.WriteRecording(0, 0, goodSd);

        byte[] goodDd = new byte[NorthStarDisk.DoubleDensityRecordedBytes];
        goodDd[31] = NorthStarDisk.Sync;
        goodDd[32] = NorthStarDisk.Sync;
        goodDd[33] = 0x77;
        goodDd[33 + 512] = NorthStarDisk.Check(goodDd.AsSpan(33, 512));
        disk.WriteRecording(0, 0, goodDd);

        disk.IsSectorDoubleDensity(0, 0).Should().BeTrue();
        byte[] ddOut = new byte[NorthStarDisk.DoubleDensityRecordedBytes];
        disk.ReadRecording(0, 0, ddOut);
        ddOut[33].Should().Be(0x77);
    }

    /// <summary>
    ///  Writing an all-zero recording in the opposite density still commits to the disk and marks it dirty rather than
    ///  dropping zero bytes that match the cleared write buffer.
    /// </summary>
    [TestMethod]
    public void AllZeroWriteInOppositeDensityPersistsAndDirtiesDisk()
    {
        NorthStarDisk disk = NorthStarDisk.LoadAny(DoubleDensityImage());
        NorthStarDoubleDensityController card = Card(disk);
        SelectDrive(card, 1, doubleDensityWrite: false);
        ToSector(card, 1);

        card.Read(ResetFlag);
        card.Read(StartWrite);
        Ticks(card, () => card.Writing, 400);
        WriteByte(card, 0x00);

        disk.IsDirty.Should().BeTrue();
        disk.IsSectorDoubleDensity(0, 1).Should().BeFalse();
    }

    private static AssemblyResult Assembly { get; } = AltairSdkModules.AssembleNorthStarDoubleDensity(Inputs);

    private static byte[] BootProm() => [.. Assembly.Sections[0].Bytes.Span];

    private static byte[] Prom() => [.. Enumerable.Range(0, 256).Select(value => (byte)value)];

    private static byte[] SingleDensityImage()
    {
        byte[] image = new byte[NorthStarDisk.ImageBytes];
        new Random(1977).NextBytes(image);
        return image;
    }

    private static byte[] DoubleDensityImage()
    {
        byte[] image = new byte[NorthStarDisk.DoubleDensityImageBytes];
        new Random(1978).NextBytes(image);
        return image;
    }

    private static NorthStarDoubleDensityController Card(NorthStarDisk? disk = null)
    {
        NorthStarDoubleDensityController card = new(Prom(), NorthStarDoubleDensityController.ClockHertz);
        if (disk is not null) { card.Drives[0].Insert(disk, "disk.nsi", NorthStarDiskCodec.Name); }
        return card;
    }

    private static void Run(NorthStarDoubleDensityController card, int cycles, ushort address = Idle)
    {
        for (int cycle = 0; cycle < cycles; cycle++) { card.Tick(address, reading: address != Idle); }
    }

    private static ulong Ticks(NorthStarDoubleDensityController card, Func<bool> until, int most = 10_000_000)
    {
        ulong start = card.Clock;
        for (int cycle = 0; cycle < most && !until(); cycle++) { Run(card, 1); }
        return card.Clock - start;
    }

    private static void SelectDrive(NorthStarDoubleDensityController card, int number, bool doubleDensityWrite = false)
    {
        card.Read(MotorOn);
        int bit = 1 << (number - 1);
        int order = (doubleDensityWrite ? 0x80 : 0) | bit;
        card.Read((ushort)(NorthStarDoubleDensityController.OrderPage | order));
    }

    private static void ToSector(NorthStarDoubleDensityController card, int sector)
    {
        Run(card, NorthStarDoubleDensityController.SectorTicks * 11);
        card.Read(MotorOn);
        for (int most = 0; (card.Peek(StatusC) & 0x9F) != (0x90 | sector) || (card.Peek(StatusA) & 0x08) == 0; most++)
        {
            if (most >= 1_000_000) { break; }
            Run(card, 1);
        }

        (card.Peek(StatusC) & 0x9F).Should().Be(0x90 | sector);
        (card.Peek(StatusA) & 0x08).Should().Be(0x08);
    }

    private static byte Access(NorthStarDoubleDensityController card, ushort address)
    {
        do
        {
            Run(card, 1, address);
        }
        while (card.Holds);

        return card.Read(address);
    }

    private static void WriteByte(NorthStarDoubleDensityController card, byte value)
    {
        Access(card, (ushort)(NorthStarDoubleDensityController.WritePage | value));
        Run(card, 20);
    }

    private static byte[] ReadDoubleDensitySector(NorthStarDoubleDensityController card)
    {
        Ticks(card, () => (card.Peek(StatusA) & 0x04) != 0, 2000).Should().BeLessThan(2000);
        Ticks(card, () => (card.Peek(StatusA) & 0x01) != 0, 4000).Should().BeLessThan(4000);
        byte[] bytes = new byte[513];
        for (int index = 0; index < bytes.Length; index++)
        {
            bytes[index] = Access(card, ReadByte);
            Run(card, 20);
        }

        return bytes;
    }

    private static byte[] ReadSingleDensitySector(NorthStarDoubleDensityController card)
    {
        Ticks(card, () => (card.Peek(StatusA) & 0x01) != 0, 5000).Should().BeLessThan(5000);
        byte[] bytes = new byte[257];
        for (int index = 0; index < bytes.Length; index++)
        {
            bytes[index] = Access(card, ReadByte);
            Run(card, 20);
        }

        return bytes;
    }

    private static ulong WriteDoubleDensitySector(NorthStarDoubleDensityController card, byte[] data, byte check)
    {
        ulong start = card.Clock;
        card.Read(ResetFlag);
        card.Read(StartWrite);
        Ticks(card, () => (card.Peek(StatusA) & 0x08) == 0, 250);
        Access(card, NorthStarDoubleDensityController.WritePage);
        ulong first = card.Clock - start;
        Run(card, 20);
        for (int zero = 1; zero < 31; zero++) { WriteByte(card, 0); }
        WriteByte(card, NorthStarDisk.Sync);
        WriteByte(card, NorthStarDisk.Sync);
        foreach (byte value in data) { WriteByte(card, value); }
        WriteByte(card, check);
        return first;
    }

    private static ulong WriteSingleDensitySector(NorthStarDoubleDensityController card, byte[] data, byte check)
    {
        ulong start = card.Clock;
        card.Read(ResetFlag);
        card.Read(StartWrite);
        Ticks(card, () => (card.Peek(StatusA) & 0x08) == 0, 250);
        Access(card, NorthStarDoubleDensityController.WritePage);
        ulong first = card.Clock - start;
        Run(card, 20);
        for (int zero = 1; zero < 15; zero++) { WriteByte(card, 0); }
        WriteByte(card, NorthStarDisk.Sync);
        foreach (byte value in data) { WriteByte(card, value); }
        WriteByte(card, check);
        return first;
    }

    private static AltairMachine BootMachine(NorthStarDisk disk)
    {
        NorthStarDoubleDensityController card = new(BootProm(), AltairTiming.ClockHertz);
        card.Drives[0].Insert(disk, "disk.nsi", NorthStarDiskCodec.Name);
        AltairMachine machine = new(new() { RamKilobytes = 64 }, roms: null, card);
        machine.Processor.Registers = machine.Processor.Registers with
        {
            PC = NorthStarDoubleDensityController.BootAddress
        };

        return machine;
    }

    private static NorthStarDoubleDensityController Fitted(AltairMachine machine) =>
        machine.Bus.Card as NorthStarDoubleDensityController
            ?? throw new InvalidOperationException("The double density card is not fitted.");

    private static void Load(AltairMachine machine, params ReadOnlySpan<byte> program)
    {
        for (int index = 0; index < program.Length; index++) { machine.Bus.Write((ushort)index, program[index]); }
    }

    private static byte[] Memory(AltairMachine machine, int address, int count) =>
        [.. Enumerable.Range(address, count).Select(at => machine.Bus.Peek((ushort)at))];

    private static void RunTo(AltairMachine machine, int address, int seconds)
    {
        ulong cycles = 0;
        while (machine.Processor.Registers.PC != address && cycles < (ulong)seconds * AltairTiming.ClockHertz)
        {
            cycles += machine.StepInstruction().Cycles;
        }

        machine.Processor.Registers.PC.Should().Be((ushort)address);
    }

    // Minimal SOLOS AOUT ($C01C) and AINP ($C022) shim routing console I/O to the Altair's 88-2SIO ($10/$11) so the
    // unmodified Sol-20 CP/M 2.23DQ disk runs on the Altair test harness before SolMachine is wired in Phase 6.
    private static void InstallSolosConsoleShim(AltairMachine machine)
    {
        machine.Bus.Out(0x10, 0x03);
        machine.Bus.Out(0x10, 0x15);

        ReadOnlySpan<byte> aoutJump = [0xC3, 0x30, 0xC0];
        for (int i = 0; i < aoutJump.Length; i++) { machine.Bus.Write((ushort)(0xC01C + i), aoutJump[i]); }

        // $C022 AINP: IN $10; ANI 1; RZ; IN $11; PUSH B; MVI B, 1; INR B; POP B; RET
        ReadOnlySpan<byte> ainp = [0xDB, 0x10, 0xE6, 0x01, 0xC8, 0xDB, 0x11, 0xC5, 0x06, 0x01, 0x04, 0xC1, 0xC9];
        for (int i = 0; i < ainp.Length; i++) { machine.Bus.Write((ushort)(0xC022 + i), ainp[i]); }

        // $C030 AOUT: IN $10; ANI 2; JZ $C030; MOV A, B; OUT $11; RET
        ReadOnlySpan<byte> aout = [0xDB, 0x10, 0xE6, 0x02, 0xCA, 0x30, 0xC0, 0x78, 0xD3, 0x11, 0xC9];
        for (int i = 0; i < aout.Length; i++) { machine.Bus.Write((ushort)(0xC030 + i), aout[i]); }
    }

    private static byte[] SolDoubleDensityFixture(string name)
    {
        string direct = TestMedia.PathIn("RETROCORE_SOL_MEDIA", Path.Join("sol-media", "north-star-sol"), name);
        if (File.Exists(direct)) { return File.ReadAllBytes(direct); }

        string nested = TestMedia.PathIn("RETROCORE_SOL_MEDIA", "sol-media", "north-star-sol", name);
        if (File.Exists(nested)) { return File.ReadAllBytes(nested); }

        Assert.Inconclusive($"Set RETROCORE_SOL_MEDIA to the Sol North Star disk files ({name}).");
        return [];
    }

    private static string Screen(AltairMachine machine) =>
        string.Join('\n', Enumerable.Range(0, AltairTerminal.Rows).Select(machine.Terminal.Line)).TrimEnd();

    private static string Expect(AltairMachine machine, string text, int seconds)
    {
        for (int tenth = 0; tenth < seconds * 10 && !Screen(machine).Contains(text, StringComparison.Ordinal); tenth++)
        {
            machine.Run(AltairTiming.ClockHertz / 10);
        }

        string screen = Screen(machine);
        screen.Should().Contain(text);
        return screen;
    }

    private static void Settle(AltairMachine machine) => machine.Run(AltairTiming.ClockHertz * 20);

    private static void Type(AltairMachine machine, string text)
    {
        foreach (char key in text)
        {
            machine.Terminal.Type((byte)key);
            machine.Run(AltairTiming.ClockHertz / 5);
        }
    }
}
