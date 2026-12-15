// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Lisa;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  The 68000's side of the Lisa 2's floppy disk controller, through its shared RAM, for
///  <see cref="LisaFloppyDiskTests"/>.
/// </summary>
internal sealed class LisaDiskController
{
    private const ulong ClocksPerSecond = 5_093_760;
    private ulong _milliseconds;

    private LisaDiskController(LisaBus bus, DiskCopyImage disk)
    {
        Bus = bus;
        Disk = disk;
    }

    /// <summary>
    ///  Gets the board.
    /// </summary>
    public LisaBus Bus { get; }

    /// <summary>
    ///  Gets the disk in the drive.
    /// </summary>
    public DiskCopyImage Disk { get; }

    /// <summary>
    ///  Gets the folder of disk images, or ends the test inconclusive without one.
    /// </summary>
    /// <returns>The folder.</returns>
    public static string DiskDirectory()
    {
        string? directory = Environment.GetEnvironmentVariable("RETROCORE_LISA_DISKS");
        if (string.IsNullOrEmpty(directory) || !Directory.Exists(directory))
        {
            Assert.Inconclusive("Set RETROCORE_LISA_DISKS to a folder with the TOSEC Apple Lisa images.");
        }

        return directory;
    }

    /// <summary>
    ///  Starts the controller with a disk in its drive and waits for it to be ready, its interrupts enabled.
    /// </summary>
    /// <param name="image">The image's file name in <see cref="DiskDirectory"/>.</param>
    /// <returns>The controller.</returns>
    public static LisaDiskController Start(string image) =>
        Start(DiskCopyImage.Load(File.ReadAllBytes(Path.Join(DiskDirectory(), image))), doubleSided: false);

    /// <summary>
    ///  Starts the controller with a disk in its drive and waits for it to be ready, its interrupts enabled.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="doubleSided">
    ///  Whether the drive is Sun Remarketing's 800K drive, with its program, 341-8003-B, from the ROM folder's
    ///  <c>sun800k</c> folder, in place of the Lisa 2's.
    /// </param>
    /// <returns>The controller.</returns>
    public static LisaDiskController Start(DiskCopyImage disk, bool doubleSided)
    {
        string rom = Path.Join(LisaVideoProms.Directory, doubleSided ? "sun800k/341-8003-b" : "lisa2fdc/341-0290-b");
        string prom = Path.Join(LisaVideoProms.Directory, "lisa2", "341-0172-a");
        if (!File.Exists(rom) || !File.Exists(prom))
        {
            const string Needed = "MAME's lisa2 and lisa2fdc sets unzipped (and sun800k for 800K)";
            Assert.Inconclusive($"Set RETROCORE_LISA_ROMS to a folder with {Needed}.");
        }

        byte[] bootRom = new byte[LisaBus.BootRomSize];
        LisaBus bus = new(bootRom, LisaVideoProms.Synthetic, LisaVideoProms.IdleCop, File.ReadAllBytes(rom), File.ReadAllBytes(prom));
        bus.Floppy.Drive.IsDoubleSided = doubleSided;
        bus.Floppy.Drive.Insert(disk);
        LisaDiskController controller = new(bus, disk);

        // The RAM starts as $FF; the program clears it when it is ready, about 2.6 seconds in.
        controller.RunUntil(() => controller.Read(0) == 0, seconds: 5);
        controller.Command(0x86, 0x80);
        return controller;
    }

    /// <summary>
    ///  Reads a sector and checks its tags and data against the image.
    /// </summary>
    /// <param name="track">The track.</param>
    /// <param name="sector">The sector.</param>
    /// <param name="side">The side.</param>
    public void ShouldRead(int track, int sector, int side = 0)
    {
        Command(0x85, 0xFF);
        Command(0x81, 0x00, 0x80, (byte)side, (byte)sector, (byte)track, 0x00, 0xFF);
        RunUntil(() => Bus.Floppy.InterruptRequest, seconds: 3);
        string where = $"track {track}, side {side}, sector {sector}";
        Read(8).Should().Be(0, $"{where} reads");
        byte[] tags = new byte[DiskCopyImage.TagSize];
        byte[] data = new byte[DiskCopyImage.SectorSize];
        for (int i = 0; i < tags.Length; i++)
        {
            tags[i] = Read(0x1F4 + i);
        }

        for (int i = 0; i < data.Length; i++)
        {
            data[i] = Read(0x200 + i);
        }

        tags.Should().Equal(Disk.SectorTags(track, side, sector).ToArray(), where);
        data.Should().Equal(Disk.SectorData(track, side, sector).ToArray(), where);
    }

    /// <summary>
    ///  Writes a sector through the controller's write command and checks that the write succeeds.
    /// </summary>
    /// <param name="track">The track.</param>
    /// <param name="sector">The sector.</param>
    /// <param name="tags">The 12 tag bytes.</param>
    /// <param name="data">The 512 data bytes.</param>
    /// <param name="side">The side.</param>
    public void ShouldWrite(int track, int sector, ReadOnlySpan<byte> tags, ReadOnlySpan<byte> data, int side = 0)
    {
        RunUntil(() => !Bus.Floppy.IsDisabled, seconds: 1);
        for (int i = 0; i < tags.Length; i++)
        {
            Bus.Floppy.TryWrite(0x1F4 + i, tags[i]).Should().BeTrue();
        }

        for (int i = 0; i < data.Length; i++)
        {
            Bus.Floppy.TryWrite(0x200 + i, data[i]).Should().BeTrue();
        }

        Command(0x85, 0xFF);
        Command(0x81, 0x01, 0x80, (byte)side, (byte)sector, (byte)track, 0x00, 0xFF);
        WaitForInterrupt();
        Read(8).Should().Be(0, $"track {track}, side {side}, sector {sector} writes");
    }

    /// <summary>
    ///  Writes a byte of the shared RAM, once the 6504 lets the 68000 in.
    /// </summary>
    /// <param name="index">The byte.</param>
    /// <param name="value">Its value.</param>
    public void Write(int index, byte value)
    {
        RunUntil(() => !Bus.Floppy.IsDisabled, seconds: 1);
        Bus.Floppy.TryWrite(index, value).Should().BeTrue();
    }

    /// <summary>
    ///  Waits for the program to request an interrupt, as it does when a command finishes.
    /// </summary>
    public void WaitForInterrupt() => RunUntil(() => Bus.Floppy.InterruptRequest, seconds: 3);

    /// <summary>
    ///  Writes a command's parameters, then its command byte, and waits for the program to take it.
    /// </summary>
    /// <param name="bytes">The command byte, then the parameters from <c>$0001</c>.</param>
    public void Command(params byte[] bytes)
    {
        RunUntil(() => !Bus.Floppy.IsDisabled, seconds: 1);
        for (int i = 1; i < bytes.Length; i++)
        {
            Bus.Floppy.TryWrite(i, bytes[i]).Should().BeTrue();
        }

        Bus.Floppy.TryWrite(0, bytes[0]).Should().BeTrue();
        RunUntil(() => Read(0) == 0, seconds: 3);
    }

    /// <summary>
    ///  Reads a byte of the shared RAM, or <c>$FF</c> while the 6504 shuts the 68000 out.
    /// </summary>
    /// <param name="index">The byte.</param>
    /// <returns>Its value.</returns>
    public byte Read(int index) => Bus.Floppy.TryRead(index, out byte value) ? value : (byte)0xFF;

    private void RunUntil(Func<bool> done, int seconds)
    {
        for (int i = 0; i < seconds * 1000; i++)
        {
            if (done())
            {
                return;
            }

            _milliseconds++;
            Bus.RunTo(_milliseconds * ClocksPerSecond / 1000);
        }

        done().Should().BeTrue($"the controller finished within {seconds} seconds");
    }
}
