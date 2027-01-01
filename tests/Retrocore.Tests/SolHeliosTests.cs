// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using Retrocore.Machines.Sol;
using System.IO.Compression;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Tests for Processor Technology's Helios II disk memory system on the Sol-20: <c>HELIOS raw</c> codec, CRC-16,
///  multi-sector spans, primitive track erase, PerSci 270 shared carriages, ports <c>$F0</c>–<c>$F7</c>,
///  1-second head-load and 40 ms settle timers, header-to-data crossover chaining, <c>HOLD</c> DMA bursts, short-read
///  <c>TC</c> semantics, <see cref="SolDebugTarget"/> media lifecycle, and booting PTDOS 1.5 via <c>BOOTLOAD</c>.
/// </summary>
[TestClass]
public sealed partial class SolHeliosTests
{
    private const string MediaVariable = "RETROCORE_SOL_MEDIA";
    private const string B1d1RelativePath = "helios-ii/b1d1.zip";

    private readonly string _folder = Directory.CreateTempSubdirectory("retrocore-sol-helios-").FullName;

    /// <summary>
    ///  Removes temporary files created by the test.
    /// </summary>
    [TestCleanup]
    public void Cleanup() => Directory.Delete(_folder, recursive: true);

    /// <summary>
    ///  CRC-16/CCITT (<c>$1021</c>, preset <c>$FFFF</c>) verifies cleanly and rejects single-bit errors.
    /// </summary>
    [TestMethod]
    public void Crc16ComputesAndVerifies()
    {
        byte[] sample = "123456789"u8.ToArray();
        ushort crc = HeliosDisk.ComputeCrc(sample);
        crc.Should().Be(0x29B1);
        HeliosDisk.VerifyCrc(sample, crc).Should().BeTrue();
        HeliosDisk.VerifyCrc(sample, (ushort)(crc ^ 1)).Should().BeFalse();
    }

    /// <summary>
    ///  <see cref="HeliosDisk.FormatBlank"/> creates 77 tracks × 16 single-sector blocks with valid <c>$FF</c>
    ///  headers and 1-byte <c>$FF</c> data fields; multi-sector writes clear spanned slots and round-trip through
    ///  <see cref="HeliosDiskCodec"/> (both raw and zipped).
    /// </summary>
    [TestMethod]
    public void DiskFormatSpanEraseAndCodecRoundTrip()
    {
        HeliosDisk disk = HeliosDisk.FormatBlank("TEST VOL");
        disk.IntegritySummary().Should().Be((77 * 16, 77 * 16, 77 * 16, 77 * 16));
        disk.IsDirty.Should().BeFalse();
        long initialVersion = disk.Version;

        byte[] header = [0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07, 0x08, 0x09, 0x0A, 0x0B, 0x0C, 0x0D];
        byte[] bigData = new byte[896];
        for (int index = 0; index < bigData.Length; index++)
        {
            bigData[index] = (byte)(index * 37 + 11);
        }

        disk.WriteHeader(0, 0, header);
        disk.WriteData(0, 0, bigData);
        disk.IsDirty.Should().BeTrue();
        disk.Version.Should().BeGreaterThan(initialVersion);

        // 896-byte payload spans 3 sector intervals (0, 1, 2), clearing slots 1 and 2.
        HeliosDisk.SectorSpan(896).Should().Be(3);
        disk.Slot(0, 1).HasHeader.Should().BeFalse();
        disk.Slot(0, 2).HasHeader.Should().BeFalse();
        disk.Slot(0, 3).HasHeader.Should().BeTrue();

        // Store a 4095-byte max-size block on Track 1 Sector 0 (spans 13 sectors).
        byte[] maxData = new byte[HeliosDisk.MaximumDataBytes];
        for (int index = 0; index < maxData.Length; index++)
        {
            maxData[index] = (byte)(index ^ 0xA5);
        }

        disk.WriteHeader(1, 0, header);
        disk.WriteData(1, 0, maxData);
        HeliosDisk.SectorSpan(HeliosDisk.MaximumDataBytes).Should().Be(13);
        disk.Slot(1, 12).HasHeader.Should().BeFalse();
        disk.Slot(1, 13).HasHeader.Should().BeTrue();

        // Deliberately store a bad CRC on Track 2 Sector 5 and confirm round-trip preserves it untouched.
        byte[] badData = [0x11, 0x22, 0x33, 0x44];
        ushort badCrc = (ushort)(HeliosDisk.ComputeCrc(badData) ^ 0x00FF);
        disk.WriteData(2, 5, badData, badCrc);

        // Encode -> Load round-trip.
        byte[] encoded = HeliosDiskCodec.EncodeBytes(disk);
        HeliosDiskCodec.IsHeliosRaw(encoded).Should().BeTrue();
        HeliosDisk reloaded = HeliosDisk.Load(encoded);
        reloaded.Label.Should().Be("TEST VOL");
        reloaded.IsDirty.Should().BeFalse();
        reloaded.Slot(0, 0).Header.Should().Equal(header);
        reloaded.Slot(0, 0).Data.Should().Equal(bigData);
        reloaded.Slot(0, 0).IsHeaderCrcValid.Should().BeTrue();
        reloaded.Slot(0, 0).IsDataCrcValid.Should().BeTrue();
        reloaded.Slot(0, 1).HasHeader.Should().BeFalse();
        reloaded.Slot(0, 2).HasHeader.Should().BeFalse();
        reloaded.Slot(0, 3).HasHeader.Should().BeTrue();
        reloaded.Slot(1, 0).Data.Should().Equal(maxData);
        reloaded.Slot(2, 5).Data.Should().Equal(badData);
        reloaded.Slot(2, 5).DataCrc.Should().Be(badCrc);
        reloaded.Slot(2, 5).IsDataCrcValid.Should().BeFalse();

        // Zipped .raw round-trip.
        byte[] zipped = WrapZip("test.raw", encoded);
        HeliosDiskCodec.IsZippedHeliosRaw(zipped).Should().BeTrue();
        HeliosDisk fromZip = HeliosDisk.Load(zipped);
        fromZip.Slot(0, 0).Data.Should().Equal(bigData);

        // EraseTrack restores primitive 16-block format.
        disk.EraseTrack(0);
        disk.Slot(0, 1).HasHeader.Should().BeTrue();
        disk.Slot(0, 0).Header.Should().Equal(Enumerable.Repeat((byte)0xFF, HeliosDisk.HeaderBytes));
        disk.Slot(0, 0).Data.Should().Equal([0xFF]);

        // Write-protect blocks mutations.
        disk.IsWriteProtected = true;
        Action writeBlocked = () => disk.WriteData(0, 0, [0x01]);
        writeBlocked.Should().Throw<InvalidOperationException>();
        Action eraseBlocked = () => disk.EraseTrack(0);
        eraseBlocked.Should().Throw<InvalidOperationException>();

        // Malformed or truncated HELIOS raw images are rejected instead of loading as blank disks.
        Action headerOnly = () => HeliosDisk.Load("HELIOS raw\n"u8.ToArray());
        headerOnly.Should().Throw<InvalidDataException>();

        Action truncatedTrack = () => HeliosDisk.Load("HELIOS raw\nTRACK 0 0 100\n10 20 30\n"u8.ToArray());
        truncatedTrack.Should().Throw<InvalidDataException>();

        Action missingIndex = () => HeliosDisk.Load("HELIOS raw\nTRACK 0 0 3\n10 20 30\n"u8.ToArray());
        missingIndex.Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  Changing the selected unit cancels any in-flight or pending transfer, latches <c>ABORT</c>, and restores
    ///  <c>SREADY</c> once the newly selected drive is ready.
    /// </summary>
    [TestMethod]
    public void UnitChangeCancelsPendingTransfer()
    {
        SolMachine machine = CreateSol20WithHelios(out HeliosController controller, out _);
        HeliosDisk unit1Disk = HeliosDisk.FormatBlank("UNIT 1");
        controller.Drives[1].Insert(unit1Disk, "unit1.raw");

        // Load head on unit 0 and wait for settle so SREADY is high.
        controller.WritePort(HeliosController.DriveCommandPort, 0xDF);
        _ = controller.ReadPort(HeliosController.StatusPort);
        AdvanceMachine(machine, SolTiming.ClockHertz * 60 / 1000);
        (controller.PeekPort(HeliosController.StatusPort) & 0x02).Should().Be(0x02);

        // Arm a READ HEADER transfer -> SREADY drops while waiting for the next RSECT.
        controller.WritePort(HeliosController.LengthLowPort, 13);
        controller.WritePort(HeliosController.LengthHighPort, 0);
        controller.WritePort(HeliosController.AddressLowPort, 0x00);
        controller.WritePort(HeliosController.AddressHighPort, 0x01);
        controller.WritePort(HeliosController.TransferCommandPort, 0xF7);
        (controller.PeekPort(HeliosController.StatusPort) & 0x02).Should().Be(0x00);

        // Switch to unit 1 -> cancels the pending transfer, latches ABORT, and restores SREADY.
        controller.WritePort(HeliosController.DriveCommandPort, 0x7F); // -SEL_DISK1=0 (unit 1)
        byte status = controller.PeekPort(HeliosController.StatusPort);
        (status & 0x04).Should().Be(0x04, "changing units while a transfer is pending must latch ABORT");
        (status & 0x02).Should().Be(0x02, "canceling the pending transfer must restore SREADY");

        // Changing units while ERASE is active must abort the erase so the newly selected drive is NOT formatted.
        unit1Disk.WriteData(0, 0, [0x5A, 0xA5]);
        controller.WritePort(HeliosController.AddressLowPort, 0x00); // clear ABORT latch
        controller.WritePort(HeliosController.DriveCommandPort, 0xDF); // back to unit 0, load head 0
        _ = controller.ReadPort(HeliosController.StatusPort);
        AdvanceMachine(machine, SolTiming.ClockHertz * 60 / 1000);

        controller.WritePort(HeliosController.TransferCommandPort, 0xFE); // ERASE*=0 on unit 0
        controller.WritePort(HeliosController.DriveCommandPort, 0x3F); // switch to unit 1 (-SEL_DISK1=0, -LOAD_HEAD1=0)
        byte eraseStatus = controller.PeekPort(HeliosController.StatusPort);
        (eraseStatus & 0x04).Should().Be(0x04, "changing units while ERASE is active must latch ABORT");
        AdvanceMachine(machine, SolTiming.ClockHertz / 5);
        controller.WritePort(HeliosController.TransferCommandPort, 0xFF); // release ERASE*
        unit1Disk.Slot(0, 0).Data.Should().Equal([0x5A, 0xA5], "unit 1 must not be erased after switching units");
    }

    /// <summary>
    ///  PerSci 270 even/odd unit pairs share one voice-coil carriage, while separate dual drives move independently.
    /// </summary>
    [TestMethod]
    public void DualDrivesShareCarriagesAndRestore()
    {
        HeliosController controller = new(unitCount: 4);
        HeliosDrive u0 = controller.Drives[0];
        HeliosDrive u1 = controller.Drives[1];
        HeliosDrive u2 = controller.Drives[2];
        HeliosDrive u3 = controller.Drives[3];

        // Step unit 0 inward 3 times -> both unit 0 and unit 1 move to track 3; units 2 & 3 stay at 0.
        for (int step = 0; step < 3; step++)
        {
            controller.WritePort(HeliosController.DriveCommandPort, 0xFC); // -STEP=0, -INWARD=0, unit 0
            AdvanceController(controller, SolTiming.ClockHertz * 5 / 1000);
        }

        u0.Track.Should().Be(3);
        u1.Track.Should().Be(3);
        u2.Track.Should().Be(0);
        u3.Track.Should().Be(0);

        // Step unit 2 inward once -> units 2 and 3 move to track 1; units 0 and 1 stay at 3.
        controller.WritePort(HeliosController.DriveCommandPort, 0xF8); // -DS1=0, -STEP=0, -INWARD=0, unit 2
        AdvanceController(controller, SolTiming.ClockHertz * 5 / 1000);
        u0.Track.Should().Be(3);
        u2.Track.Should().Be(1);
        u3.Track.Should().Be(1);

        // Restore unit 1 -> returns shared carriage 0 (units 0 & 1) to track 0.
        controller.WritePort(HeliosController.DriveCommandPort, 0x6F); // -RESTORE=0, -SEL_DISK1=0 (unit 1)
        AdvanceController(controller, SolTiming.ClockHertz * 10 / 1000);
        u0.Track.Should().Be(0);
        u1.Track.Should().Be(0);
        u2.Track.Should().Be(1);
    }

    /// <summary>
    ///  Reading <c>$F0</c> renews the 1-second head-load one-shot (<c>U15</c>), triggers a 40 ms settle timer when
    ///  loading, and <c>OUT $F5</c> clears the <c>U33</c> status latches.
    /// </summary>
    [TestMethod]
    public void HeadLoadTimersAndStatusLatchesFollowManual()
    {
        SolMachine machine = CreateSol20WithHelios(out HeliosController controller, out HeliosDisk disk);
        disk.WriteHeader(0, 0, [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13]);
        machine.Bus.Write(0x0000, 0x00); // expire nothing; clear RAM

        // Select unit 0 and assert -LOAD_HEAD0 (bit 5 = 0).
        controller.WritePort(HeliosController.DriveCommandPort, 0xDF);
        controller.IsHeadLoaded.Should().BeFalse("U15 one-shot has not fired until IN $F0");

        // Reading $F0 fires U15 and starts the 40 ms head-load settle timer (SREADY bit 1 = 0).
        byte status = controller.ReadPort(HeliosController.StatusPort);
        controller.IsHeadLoaded.Should().BeTrue();
        (status & 0x02).Should().Be(0, "SREADY stays low during the 40 ms head-load settle");
        (status & 0x20).Should().Be(0, "DISK READY* is active-low when disk is mounted");

        // Advance 60 ms so settle expires and an RSECT passes.
        AdvanceController(controller, SolTiming.ClockHertz * 60 / 1000);
        (controller.PeekPort(HeliosController.StatusPort) & 0x02).Should().Be(0x02);

        // Let the 1-second U15 timer expire with no further IN $F0 reads -> head unloads.
        AdvanceController(controller, SolTiming.ClockHertz);
        controller.IsHeadLoaded.Should().BeFalse();

        // ReadDma must NOT consume PHANTOM reads.
        machine.Reset();
        int before = machine.Bus.PhantomReadsRemaining;
        _ = machine.Bus.ReadDma(0x0100);
        machine.Bus.PhantomReadsRemaining.Should().Be(before);
    }

    /// <summary>
    ///  Performs a real 8080A <c>HOLD</c> DMA read-header followed immediately by a short read-data (832 bytes from
    ///  an 896-byte block, matching <c>BOOTLOAD</c>), a full read with valid CRC, a full read with bad CRC, a DMA
    ///  write-data, and a primitive track erase.
    /// </summary>
    [TestMethod]
    public void ControllerTransfersViaHoldDmaAndHandlesShortReadsAndCrc()
    {
        SolMachine machine = CreateSol20WithHelios(out HeliosController controller, out HeliosDisk disk);
        byte[] header = [0x00, 0x00, 0x33, 0x83, 0xFF, 0xFF, 0x06, 0x00, 0x03, 0x80, 0x03, 0x00, 0xFF];
        byte[] block = new byte[896];
        for (int index = 0; index < block.Length; index++)
        {
            block[index] = (byte)((index * 13 + 7) & 0xFF);
        }

        disk.WriteHeader(0, 0, header);
        disk.WriteData(0, 0, block);

        // Write a bad-CRC data block at track 0 sector 4.
        byte[] badBlock = [0xDE, 0xAD, 0xBE, 0xEF];
        byte[] badHeader = [0x04, 0x00, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
        disk.WriteHeader(0, 4, badHeader);
        disk.WriteData(0, 4, badBlock, (ushort)(HeliosDisk.ComputeCrc(badBlock) ^ 0x1234));

        // Load head on unit 0 and wait for settle.
        controller.WritePort(HeliosController.DriveCommandPort, 0xDF);
        _ = controller.ReadPort(HeliosController.StatusPort);
        AdvanceMachine(machine, SolTiming.ClockHertz * 60 / 1000);

        // Spin to Track 0 Sector 0's header (header[0] == 0x00), then chain a SHORT read of 832 bytes ($0340).
        machine.Bus.Poke(0x0200 + 832, 0xCC); // sentinel byte right past short read
        bool foundSector0 = false;
        for (int attempt = 0; attempt < 20 && !foundSector0; attempt++)
        {
            controller.WritePort(HeliosController.LengthLowPort, 13);
            controller.WritePort(HeliosController.LengthHighPort, 0);
            controller.WritePort(HeliosController.AddressLowPort, 0x00);
            controller.WritePort(HeliosController.AddressHighPort, 0x01);
            controller.WritePort(HeliosController.TransferCommandPort, 0xF7); // READ HEADER, EXECUTE*=0
            WaitForStatus(machine, controller, mask: 0x10, expected: 0x10); // wait for header CRC_CHK before OUT $F5
            if (machine.Bus.Peek(0x0100) == 0x00)
            {
                for (int index = 0; index < 13; index++)
                {
                    machine.Bus.Peek((ushort)(0x0100 + index)).Should().Be(header[index]);
                }

                // Issue short READ DATA (832 bytes = $0340) before the ~350 us data crossover!
                controller.WritePort(HeliosController.LengthLowPort, 0x40);
                controller.WritePort(HeliosController.LengthHighPort, 0x03);
                controller.WritePort(HeliosController.AddressLowPort, 0x00);
                controller.WritePort(HeliosController.AddressHighPort, 0x02);
                controller.WritePort(HeliosController.TransferCommandPort, 0xF3); // READ DATA, EXECUTE*=0
                foundSector0 = true;
            }
            else
            {
                WaitForStatus(machine, controller, mask: 0x02, expected: 0x02);
            }
        }

        foundSector0.Should().BeTrue();

        WaitForStatus(machine, controller, mask: 0x01, expected: 0x01);
        byte shortStatus = controller.PeekPort(HeliosController.StatusPort);
        (shortStatus & 0x01).Should().Be(0x01, "TC must be 1 on short-read completion");
        (shortStatus & 0x04).Should().Be(0x00, "ABORT must be 0 on short read");
        (shortStatus & 0x08).Should().Be(0x00, "CRC_ERR must be 0 on short read");
        (shortStatus & 0x10).Should().Be(0x00, "CRC_CHK must be 0 on short read (stopped before RMC)");

        for (int index = 0; index < 832; index++)
        {
            machine.Bus.Peek((ushort)(0x0200 + index)).Should().Be(block[index]);
        }

        machine.Bus.Peek(0x0200 + 832).Should().Be(0xCC, "byte past short-read length must stay untouched");

        // Full read of sector 4 (bad CRC) -> sets TC=1, CRC_CHK=1, CRC_ERR=1.
        AdvanceMachine(machine, SolTiming.ClockHertz * 20 / 1000);
        bool sawBadCrc = false;
        for (int attempt = 0; attempt < 20 && !sawBadCrc; attempt++)
        {
            controller.WritePort(HeliosController.LengthLowPort, 13);
            controller.WritePort(HeliosController.LengthHighPort, 0);
            controller.WritePort(HeliosController.AddressLowPort, 0x00);
            controller.WritePort(HeliosController.AddressHighPort, 0x01);
            controller.WritePort(HeliosController.TransferCommandPort, 0xF7);
            WaitForStatus(machine, controller, mask: 0x10, expected: 0x10); // wait for header CRC_CHK before OUT $F5
            if (machine.Bus.Peek(0x0100) == 0x04)
            {
                controller.WritePort(HeliosController.LengthLowPort, 4);
                controller.WritePort(HeliosController.LengthHighPort, 0);
                controller.WritePort(HeliosController.AddressLowPort, 0x00);
                controller.WritePort(HeliosController.AddressHighPort, 0x06);
                controller.WritePort(HeliosController.TransferCommandPort, 0xF3);
                WaitForStatus(machine, controller, mask: 0x10, expected: 0x10);
                byte badStatus = controller.PeekPort(HeliosController.StatusPort);
                (badStatus & 0x08).Should().Be(0x08, "CRC_ERR must be latched for corrupted data block");
                sawBadCrc = true;
            }
            else
            {
                WaitForStatus(machine, controller, mask: 0x02, expected: 0x02);
            }
        }

        sawBadCrc.Should().BeTrue();

        // OUT $F5 clears U33 latched flags (TC, ABORT, CRC_ERR, CRC_CHK).
        controller.WritePort(HeliosController.AddressLowPort, 0x00);
        (controller.PeekPort(HeliosController.StatusPort) & 0x1D).Should().Be(0);

        // Write Data via DMA to track 0 sector 0.
        byte[] written = new byte[128];
        for (int index = 0; index < written.Length; index++)
        {
            written[index] = (byte)(0x80 ^ index);
            machine.Bus.Poke((ushort)(0x0700 + index), written[index]);
        }

        bool wrote = false;
        for (int attempt = 0; attempt < 20 && !wrote; attempt++)
        {
            controller.WritePort(HeliosController.LengthLowPort, 13);
            controller.WritePort(HeliosController.LengthHighPort, 0);
            controller.WritePort(HeliosController.AddressLowPort, 0x00);
            controller.WritePort(HeliosController.AddressHighPort, 0x01);
            controller.WritePort(HeliosController.TransferCommandPort, 0xF7);
            WaitForStatus(machine, controller, mask: 0x10, expected: 0x10); // wait for header CRC_CHK before OUT $F5
            if (machine.Bus.Peek(0x0100) == 0x00)
            {
                controller.WritePort(HeliosController.LengthLowPort, 128);
                controller.WritePort(HeliosController.LengthHighPort, 0);
                controller.WritePort(HeliosController.AddressLowPort, 0x00);
                controller.WritePort(HeliosController.AddressHighPort, 0x07);
                controller.WritePort(HeliosController.TransferCommandPort, 0xF1); // WRITE DATA, EXECUTE*=0
                WaitForStatus(machine, controller, mask: 0x01, expected: 0x01);
                WaitForStatus(machine, controller, mask: 0x02, expected: 0x02);
                wrote = true;
            }
            else
            {
                WaitForStatus(machine, controller, mask: 0x02, expected: 0x02);
            }
        }

        wrote.Should().BeTrue();
        disk.Slot(0, 0).Data.Should().Equal(written);
        disk.Slot(0, 0).IsDataCrcValid.Should().BeTrue();

        // Erase Track 0 via OUT $F1 with ERASE*=0.
        controller.WritePort(HeliosController.TransferCommandPort, 0xFE);
        AdvanceMachine(machine, SolTiming.ClockHertz / 5);
        controller.WritePort(HeliosController.TransferCommandPort, 0xFF);
        disk.Slot(0, 0).Data.Should().Equal([0xFF]);
        disk.Slot(0, 1).HasHeader.Should().BeTrue();
    }

    /// <summary>
    ///  <see cref="SolDebugTarget"/> supports <c>diskController: "helios"</c>, auto-implies it on <c>.raw</c> images,
    ///  refuses it on Sol-10, exposes <c>Hardware()</c> and <c>retro/media</c> actions, and saves dirty disks cleanly.
    /// </summary>
    [TestMethod]
    public void DebugTargetLaunchAndMediaLifecycleWork()
    {
        string romDir = WriteSolosFolder();
        string rawPath = Path.Join(_folder, "work.raw");
        HeliosDisk initial = HeliosDisk.FormatBlank("WORK");
        File.WriteAllBytes(rawPath, HeliosDiskCodec.EncodeBytes(initial));

        StartFile.Best(rawPath)?.Machine.Id.Should().Be("sol20");

        using SolDebugTarget target = SolDebugTarget.Launch(new JsonObject
        {
            ["romDirectory"] = romDir,
            ["disks"] = new JsonArray(rawPath),
            ["fastDisk"] = true
        });

        target.Machine.Cards.Should().ContainSingle().Which.Should().BeOfType<HeliosController>();
        target.Hardware().Single(row => row.Id == "disk").Value.Should().Be("Helios II at ports $F0-$F7");

        HeliosDrive drive = target.Machine.Cards.OfType<HeliosController>().Single().Drives[0];
        HeliosDisk disk = drive.Disk ?? throw new InvalidOperationException("Disk should be mounted.");
        disk.WriteData(0, 0, [0x42, 0x43]);
        disk.IsDirty.Should().BeTrue();

        // Saving a reconstructed HELIOS raw image reports flux-timing losses until acceptLosses is confirmed.
        JsonObject lossPrompt = target.Requests["retro/media"](new JsonObject
        {
            ["action"] = "save",
            ["device"] = "helios0"
        });

        lossPrompt["outcome"]?.GetValue<string>().Should().Be("losses");
        lossPrompt["losses"]?.AsArray().Should().NotBeEmpty();
        disk.IsDirty.Should().BeTrue();

        // Confirming acceptLosses writes the updated HELIOS raw image back to disk.
        JsonObject saved = target.Requests["retro/media"](new JsonObject
        {
            ["action"] = "save",
            ["device"] = "helios0",
            ["acceptLosses"] = true
        });

        saved["outcome"]?.GetValue<string>().Should().Be("saved");
        disk.IsDirty.Should().BeTrue("a lossy save leaves the disk changed against the file written");
        HeliosDisk.Load(File.ReadAllBytes(rawPath)).Slot(0, 0).Data.Should().Equal([0x42, 0x43]);

        // Write-protect and eject via retro/media.
        target.Requests["retro/media"](new JsonObject
        {
            ["action"] = "writeProtect",
            ["device"] = "helios0",
            ["writeProtected"] = true
        });

        disk.IsWriteProtected.Should().BeTrue();
        target.Requests["retro/media"](new JsonObject
        {
            ["action"] = "eject",
            ["device"] = "helios0",
            ["discard"] = true
        });

        drive.Disk.Should().BeNull();

        // Sol-10 refuses Helios II.
        Action refuseSol10 = () => SolDebugTarget.Launch(new JsonObject
        {
            ["romDirectory"] = romDir,
            ["model"] = "sol10",
            ["diskController"] = "helios"
        });

        refuseSol10.Should().Throw<ArgumentException>().WithMessage("*Sol-10*");
    }

    /// <summary>
    ///  External conformance: verifies <c>helios-ii/b1d1.zip</c> decodes all 518 headers (518 valid) and 518 data
    ///  blocks (515 valid).
    /// </summary>
    [TestMethod]
    public void B1d1DecodesWithExpectedIntegrityCounts()
    {
        string? mediaDir = Environment.GetEnvironmentVariable(MediaVariable);
        string? diskPath = mediaDir is null ? null : Path.Join(mediaDir, B1d1RelativePath);
        if (diskPath is null || !File.Exists(diskPath))
        {
            Assert.Inconclusive($"Set {MediaVariable} to the folder containing {B1d1RelativePath}.");
        }

        HeliosDisk disk = HeliosDisk.Load(File.ReadAllBytes(diskPath));
        (int totalHeaders, int validHeaders, int totalData, int validData) = disk.IntegritySummary();
        totalHeaders.Should().Be(518);
        validHeaders.Should().Be(518);
        totalData.Should().Be(518);
        validData.Should().Be(515);
    }

    /// <summary>
    ///  External conformance: boots PTDOS 1.5 on a 48 KB Sol-20 using <c>bootload.bin</c> and
    ///  <c>helios-ii/b1d1.zip</c>, types <c>FILES</c> at the PTDOS prompt, and asserts real PTDOS files appear on
    ///  screen.
    /// </summary>
    [TestMethod]
    public void PtdosBootsAndListsFilesFromB1d1()
    {
        string? romDir = Environment.GetEnvironmentVariable(SolDebugTarget.RomVariable);
        string? mediaDir = Environment.GetEnvironmentVariable(MediaVariable);
        string? bootloadPath = romDir is null ? null : Path.Join(romDir, "bootload.bin");
        string? diskPath = mediaDir is null ? null : Path.Join(mediaDir, B1d1RelativePath);

        if (bootloadPath is null || !File.Exists(bootloadPath) || diskPath is null || !File.Exists(diskPath))
        {
            Assert.Inconclusive(
                $"Set {SolDebugTarget.RomVariable} (bootload.bin) and {MediaVariable} ({B1d1RelativePath}).");
        }

        using SolDebugTarget target = SolDebugTarget.Launch(new JsonObject
        {
            ["romDirectory"] = romDir,
            ["personality"] = "bootload",
            ["ramKilobytes"] = 48,
            ["disks"] = new JsonArray(diskPath)
        });

        // Boot BOOTLOAD to its '>' prompt.
        target.Boot(0.5);
        string bootPrompt = ScreenText(target);
        Console.WriteLine("=== BOOTLOAD PROMPT ===");
        Console.WriteLine(bootPrompt);

        // Trigger BOOTLOAD's Helios II bootstrap command (BOOT replaces TERM in BOOTLOAD).
        TypeLine(target, "BOOT");
        RunUntilScreenContains(target, "PTDOS 1.5", maxSeconds: 15);
        string afterBoot = ScreenText(target);
        Console.WriteLine("=== AFTER BOOT ===");
        Console.WriteLine(afterBoot);
        afterBoot.Should().Contain("PTDOS 1.5").And.Contain("Processor Technology Corporation");

        // Wait for the '*' prompt, then list directory entries with FILES.
        RunUntilScreenContains(target, "*", maxSeconds: 5);
        TypeLine(target, "FILES");
        target.Boot(5.0);
        string filesOutput = ScreenText(target);
        Console.WriteLine("=== FILES OUTPUT ===");
        Console.WriteLine(filesOutput);

        filesOutput.Should()
            .Contain("GOLDEN")
            .And.Contain("H2CPM:O")
            .And.Contain("SYSGEN")
            .And.Contain("XREF")
            .And.Contain("*");
    }

    /// <summary>
    ///  Rejects malformed <c>HELIOS raw</c> images and ZIP archives whose <c>.raw</c> entry does not start with
    ///  <c>HELIOS raw</c> (or that contain multiple <c>.raw</c> entries).
    /// </summary>
    [TestMethod]
    public void RejectsMalformedRawAndNonHeliosZip()
    {
        Action badHeader = () => HeliosDisk.Load("NOT HELIOS\nTRACK 0 0\n"u8);
        badHeader.Should().Throw<InvalidDataException>();

        Action badTrack = () => HeliosDisk.Load("HELIOS raw\nTRACK 99 0\n"u8);
        badTrack.Should().Throw<InvalidDataException>();

        byte[] fakeZip = WrapZip("other.raw", "not helios flux data"u8.ToArray());
        HeliosDiskCodec.IsZippedHeliosRaw(fakeZip).Should().BeFalse();
        Action loadFakeZip = () => HeliosDisk.Load(fakeZip);
        loadFakeZip.Should().Throw<InvalidDataException>();

        byte[] nonRawZip = WrapZip("notes.txt", "HELIOS raw"u8.ToArray());
        HeliosDiskCodec.IsZippedHeliosRaw(nonRawZip).Should().BeFalse();
    }

    /// <summary>
    ///  <see cref="SolBus"/> refuses S-100 cards that claim onboard ports <c>$F8</c>–<c>$FF</c> or overlap another
    ///  card's ports.
    /// </summary>
    [TestMethod]
    public void SolBusRefusesPortOverlaps()
    {
        SolRoms roms = new() { Personality = SolSdkModules.AssembleSolos().Sections[0].Bytes };
        SolConfiguration config = new() { Model = SolModel.Sol20, RamKilobytes = 48 };

        Action onboardOverlap = () => _ = new SolMachine(config, roms, [new PortClaimCard(0xF8)]);
        onboardOverlap.Should().Throw<ArgumentException>().WithMessage("*$F8-$FF*");

        Action duplicateOverlap = () => _ = new SolMachine(config, roms, [new HeliosController(), new HeliosController()]);
        duplicateOverlap.Should().Throw<ArgumentException>().WithMessage("*$F0*");
    }

    /// <summary>
    ///  Zero-length <c>READ DATA</c> completes cleanly via trailing <c>RMC</c> without wedging <c>SREADY</c>,
    ///  header over-reads (<c>&gt; 13</c> bytes) latch <c>ABORT</c> and <c>TC</c>, switching between two loaded
    ///  units triggers the 40 ms settle timer, and DMA write/erase leave write-protected disks untouched.
    /// </summary>
    [TestMethod]
    public void ZeroLengthReadHeaderOverReadUnitSwitchSettleAndWriteProtect()
    {
        SolMachine machine = CreateSol20WithHelios(out HeliosController controller, out HeliosDisk disk);
        HeliosDisk unit1Disk = HeliosDisk.FormatBlank("U1");
        controller.Drives[1].Insert(unit1Disk, "u1.raw");

        // Load head on unit 0, settle, then switch directly to unit 1 (both head-load bits low -> 0x9F).
        controller.WritePort(HeliosController.DriveCommandPort, 0x9F); // -LOAD_HEAD0=0, -LOAD_HEAD1=0, unit 0
        _ = controller.ReadPort(HeliosController.StatusPort);
        AdvanceMachine(machine, SolTiming.ClockHertz * 60 / 1000);
        (controller.PeekPort(HeliosController.StatusPort) & 0x02).Should().Be(0x02);

        controller.WritePort(HeliosController.DriveCommandPort, 0x1F); // switch to unit 1 (-SEL_DISK1=0)
        (controller.PeekPort(HeliosController.StatusPort) & 0x02).Should().Be(0, "switching loaded units re-settles");
        AdvanceMachine(machine, SolTiming.ClockHertz * 60 / 1000);
        (controller.PeekPort(HeliosController.StatusPort) & 0x02).Should().Be(0x02);

        // Switch back to unit 0 and settle.
        controller.WritePort(HeliosController.DriveCommandPort, 0xDF);
        AdvanceMachine(machine, SolTiming.ClockHertz * 60 / 1000);

        // Header over-read (> 13 bytes) latches ABORT and TC and CRC_CHK.
        controller.WritePort(HeliosController.AddressLowPort, 0x00);
        controller.WritePort(HeliosController.AddressHighPort, 0x01);
        controller.WritePort(HeliosController.LengthLowPort, 16);
        controller.WritePort(HeliosController.LengthHighPort, 0);
        controller.WritePort(HeliosController.TransferCommandPort, 0xF7); // READ HEADER
        WaitForStatus(machine, controller, mask: 0x10, expected: 0x10);
        (controller.PeekPort(HeliosController.StatusPort) & 0x05).Should().Be(0x05, "ABORT and TC set on header over-read");

        // Zero-length READ DATA must finish cleanly with SREADY=1 and not wedge the controller.
        controller.WritePort(HeliosController.AddressLowPort, 0x00);
        controller.WritePort(HeliosController.AddressHighPort, 0x02);
        controller.WritePort(HeliosController.LengthLowPort, 0);
        controller.WritePort(HeliosController.LengthHighPort, 0);
        controller.WritePort(HeliosController.TransferCommandPort, 0xF3); // READ DATA
        WaitForStatus(machine, controller, mask: 0x01, expected: 0x01);
        WaitForStatus(machine, controller, mask: 0x02, expected: 0x02);
        controller.IsBusy.Should().BeFalse();

        // DMA write and erase on a write-protected disk must leave contents untouched.
        byte[] original = [0x5A, 0xA5, 0x12, 0x34];
        disk.WriteData(0, 0, original);
        disk.IsWriteProtected = true;

        machine.Bus.Poke(0x0300, 0xEE);
        machine.Bus.Poke(0x0301, 0xDD);
        controller.WritePort(HeliosController.LengthLowPort, 2);
        controller.WritePort(HeliosController.LengthHighPort, 0);
        controller.WritePort(HeliosController.AddressLowPort, 0x00);
        controller.WritePort(HeliosController.AddressHighPort, 0x03);
        controller.WritePort(HeliosController.TransferCommandPort, 0xF1); // WRITE DATA
        WaitForStatus(machine, controller, mask: 0x01, expected: 0x01);
        WaitForStatus(machine, controller, mask: 0x02, expected: 0x02);

        controller.WritePort(HeliosController.TransferCommandPort, 0xFE); // ERASE
        AdvanceMachine(machine, SolTiming.ClockHertz / 5);
        controller.WritePort(HeliosController.TransferCommandPort, 0xFF);

        disk.Slot(0, 0).Data.Should().Equal(original);
    }

    /// <summary>
    ///  Launching with 6 Helios II <c>.raw</c> images sizes the controller to 6 units (<c>helios0</c>–<c>helios5</c>)
    ///  without throwing <see cref="IndexOutOfRangeException"/>, and loads <c>.raw.gz</c> images read-only.
    /// </summary>
    [TestMethod]
    public void SixDiskLaunchSizesControllerToSixUnitsAndLoadsGzippedRaw()
    {
        string romDir = WriteSolosFolder();
        byte[] rawBytes = HeliosDiskCodec.EncodeBytes(HeliosDisk.FormatBlank("MULTI"));
        JsonArray disks = [];
        for (int index = 0; index < 5; index++)
        {
            string path = Path.Join(_folder, $"disk{index}.raw");
            File.WriteAllBytes(path, rawBytes);
            disks.Add(path);
        }

        string gzPath = Path.Join(_folder, "disk5.raw.gz");
        using (FileStream file = File.Create(gzPath))
        using (GZipStream gzip = new(file, CompressionLevel.Fastest))
        {
            gzip.Write(rawBytes);
        }

        disks.Add(gzPath);

        using SolDebugTarget target = SolDebugTarget.Launch(new JsonObject
        {
            ["romDirectory"] = romDir,
            ["disks"] = disks
        });

        HeliosController controller = target.Machine.Cards.OfType<HeliosController>().Single();
        controller.Drives.Select(drive => drive.Id)
            .Should().Equal("helios0", "helios1", "helios2", "helios3", "helios4", "helios5");

        controller.Drives.Should().AllSatisfy(drive => drive.Disk.Should().NotBeNull());
        controller.Drives[5].Disk?.IsWriteProtected.Should().BeTrue("compressed .raw.gz images mount read-only");
    }

    private static SolMachine CreateSol20WithHelios(out HeliosController controller, out HeliosDisk disk)
    {
        SolRoms roms = new()
        {
            Personality = SolSdkModules.AssembleSolos().Sections[0].Bytes
        };

        SolConfiguration configuration = new() { Model = SolModel.Sol20, RamKilobytes = 48 };
        controller = new HeliosController(unitCount: 2);
        disk = HeliosDisk.FormatBlank();
        controller.Drives[0].Insert(disk, "test.raw");
        SolMachine machine = new(configuration, roms, [controller]);
        return machine;
    }

    private static void AdvanceController(HeliosController controller, int states)
    {
        for (int index = 0; index < states; index++)
        {
            controller.Tick(0, reading: false);
        }
    }

    private static void AdvanceMachine(SolMachine machine, int states)
    {
        machine.Run((ulong)states);
    }

    private static void WaitForStatus(SolMachine machine, HeliosController controller, byte mask, byte expected)
    {
        const int MaxStates = SolTiming.ClockHertz * 2;
        int elapsed = 0;
        while (elapsed < MaxStates)
        {
            if ((controller.PeekPort(HeliosController.StatusPort) & mask) == expected)
            {
                return;
            }

            machine.Run(200);
            elapsed += 200;
        }

        Assert.Fail(
            $"Timed out waiting for Helios status & 0x{mask:X2} == 0x{expected:X2} "
                + $"(got 0x{controller.PeekPort(HeliosController.StatusPort):X2}).");
    }

    private static void TypeLine(SolDebugTarget target, string line)
    {
        foreach (char ch in line)
        {
            target.Machine.Keyboard.Type((byte)ch);
            target.Boot(0.05);
        }

        target.Machine.Keyboard.Type((byte)'\r');
        target.Boot(0.1);
    }

    private static void RunUntilScreenContains(SolDebugTarget target, string needle, double maxSeconds)
    {
        int steps = (int)(maxSeconds / 0.25);
        for (int step = 0; step < steps; step++)
        {
            if (ScreenText(target).Contains(needle, StringComparison.OrdinalIgnoreCase))
            {
                return;
            }

            target.Boot(0.25);
        }
    }

    private static string ScreenText(SolDebugTarget target) =>
        string.Join(
            Environment.NewLine,
            Enumerable.Range(0, SolTiming.ActiveRows).Select(row => target.Machine.Display.Line(row).TrimEnd()));

    private static byte[] WrapZip(string entryName, byte[] contents)
    {
        using MemoryStream stream = new();
        using (ZipArchive archive = new(stream, ZipArchiveMode.Create, leaveOpen: true))
        {
            ZipArchiveEntry entry = archive.CreateEntry(entryName);
            using Stream target = entry.Open();
            target.Write(contents);
        }

        return stream.ToArray();
    }

    /// <summary>
    ///  Ejecting a disk while a transfer is pending (before sector crossover) clears the pending transfer state so a
    ///  subsequently inserted disk is not accessed by the stale command, and <see cref="SolDebugTarget.IsHeliosDiskPath"/>
    ///  requires the <c>HELIOS raw</c> signature on <c>.raw</c> files.
    /// </summary>
    [TestMethod]
    public void EjectClearsPendingTransferAndIsHeliosDiskPathChecksSignature()
    {
        SolMachine machine = CreateSol20WithHelios(out HeliosController controller, out _);

        // Select unit 0, load head, and settle.
        controller.WritePort(HeliosController.DriveCommandPort, 0xDF);
        _ = controller.ReadPort(HeliosController.StatusPort);
        AdvanceMachine(machine, SolTiming.ClockHertz * 60 / 1000);

        // Arm a READ HEADER transfer -> _transferPending is now true until next sector boundary.
        machine.Bus.Poke(0x2000, 0x00);
        controller.WritePort(HeliosController.LengthLowPort, 13);
        controller.WritePort(HeliosController.LengthHighPort, 0);
        controller.WritePort(HeliosController.AddressLowPort, 0x00);
        controller.WritePort(HeliosController.AddressHighPort, 0x20);
        controller.WritePort(HeliosController.TransferCommandPort, 0xF7);

        // Eject before the pending transfer starts, then insert a fresh disk and run a full revolution.
        controller.Drives[0].Eject();
        byte statusAfterEject = controller.PeekPort(HeliosController.StatusPort);
        (statusAfterEject & 0x04).Should().NotBe(0, "ejecting during a pending transfer must signal ABORT");
        (statusAfterEject & 0x02).Should().NotBe(0, "SREADY must be restored once the pending transfer is cleared");

        HeliosDisk disk2 = HeliosDisk.FormatBlank("DISK2");
        controller.Drives[0].Insert(disk2, "disk2.raw", "RAW");
        AdvanceMachine(machine, SolTiming.ClockHertz / 4);
        machine.Bus.Peek(0x2000).Should().Be(0x00, "the stale transfer from disk1 must not run against disk2");

        // Signature check on .raw files.
        string validRaw = Path.Join(_folder, "valid.raw");
        string otherRaw = Path.Join(_folder, "other.raw");
        File.WriteAllText(validRaw, "HELIOS raw\n");
        File.WriteAllText(otherRaw, "KryoFlux stream\n");
        SolDebugTarget.IsHeliosDiskPath(validRaw).Should().BeTrue();
        SolDebugTarget.IsHeliosDiskPath(otherRaw).Should().BeFalse();
        SolDebugTarget.IsHeliosDiskPath(Path.Join(_folder, "missing.raw")).Should().BeFalse();
    }

    private string WriteSolosFolder(string name = "roms")
    {
        string dir = Directory.CreateDirectory(Path.Join(_folder, name)).FullName;
        File.WriteAllBytes(Path.Join(dir, "solos.bin"), SolSdkModules.AssembleSolos().Sections[0].Bytes.ToArray());
        return dir;
    }
}
