// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Apple3;

namespace Retrocore.Tests;

/// <summary>
///  The Apple III on its own boot ROM: MAME's <c>apple3</c> set, unzipped, in <c>RETROCORE_APPLE3_ROMS</c> or
///  <c>%USERPROFILE%\Retrocore\apple3-roms\mame\apple3</c>, else the SDK's build.
/// </summary>
[TestClass]
public class Apple3MachineTests
{
    /// <summary>
    ///  Gets the directory holding the boot ROM and the disk sequencer PROM.
    /// </summary>
    internal static string RomDirectory => Environment.GetEnvironmentVariable("RETROCORE_APPLE3_ROMS")
        ?? Path.Join(ExternalTestData.Root, "apple3-roms", "mame", "apple3");

    /// <summary>
    ///  Makes a machine at power-on, on the dumps or, without them, the SDK's builds.
    /// </summary>
    /// <param name="plus">Whether it is an Apple III Plus.</param>
    /// <param name="ramKilobytes">128, 256 or 512.</param>
    /// <returns>The machine.</returns>
    internal static Apple3Machine Machine(int ramKilobytes = 256, bool plus = false) => new(Roms(), ramKilobytes, plus);

    /// <summary>
    ///  Gets the boot ROM and the disk sequencer: MAME's <c>apple3</c> set, or without it the SDK's builds of
    ///  <c>BootRom.asm</c> and the Disk II's <c>Sequencer16.asm</c>, as the debug host builds them.
    /// </summary>
    /// <returns>The ROMs, which nothing writes.</returns>
    internal static Apple3Roms Roms() => File.Exists(Path.Join(RomDirectory, Apple3Roms.BootRomFile))
        ? Apple3Roms.LoadFromDirectory(RomDirectory)
        : s_sdkRoms.Value;

    private static readonly Lazy<Apple3Roms> s_sdkRoms = new(() => new Apple3Roms(
        Apple3SdkModules.AssembleBootRom(Path.Join(Apple3SdkModules.Directory(directory: null), "BootRom.asm")).Sections[0].Bytes.Span,
        SdkModules.AssembleDiskII(SdkModules.DiskIIPath("Sequencer16.asm"), origin: 0).Sections[0].Bytes.Span));

    /// <summary>
    ///  The boot ROM tests the RAM, the ROM, the VIAs and the serial port, then, finding no disk to boot, prints
    ///  RETRY at the top of the screen: the tests passed, since a failure stops with its own message.
    /// </summary>
    /// <param name="ramKilobytes">The RAM size.</param>
    [TestMethod]
    [DataRow(128)]
    [DataRow(256)]
    [DataRow(512)]
    public void BootRomPassesItsDiagnosticsAndAsksForADisk(int ramKilobytes)
    {
        Apple3Machine machine = Machine(ramKilobytes);
        RunToRetry(machine);

        string[] screen = machine.ReadTextScreen();
        screen[0].TrimEnd().Should().Be("RETRY", string.Join('\n', screen));

        // The rest is blank, but for the cursor, a $7F block that comes and goes, under RETRY.
        screen[1][0].Should().BeOneOf(' ', '\x7F');
        screen.Skip(1).Should().AllSatisfy(line => line.Replace('\x7F', ' ').Trim().Should().BeEmpty());

        // It leaves the ROM in and I/O on.
        machine.Bus.ReadArea(0xF000).Should().Be(Apple3MemoryArea.Rom);
        machine.Bus.ReadArea(0xC000).Should().Be(Apple3MemoryArea.Io);
    }

    /// <summary>
    ///  A key typed at RETRY reaches the keyboard port with its strobe, and the ROM takes it.
    /// </summary>
    [TestMethod]
    public void KeyAtRetryIsTaken()
    {
        Apple3Machine machine = Machine();
        RunToRetry(machine);

        machine.Bus.QueueKey((byte)'\r');
        machine.Bus.Peek(0xC000).Should().Be(0x8D);
        machine.RunFor(TimeSpan.FromSeconds(0.5));
        machine.Bus.Peek(0xC000).Should().Be(0x0D, "the ROM cleared the strobe");
    }

    /// <summary>
    ///  Runs until RETRY shows, for up to 30 emulated seconds.
    /// </summary>
    /// <param name="machine">The machine.</param>
    internal static void RunToRetry(Apple3Machine machine)
    {
        for (int tenth = 0; tenth < 300; tenth++)
        {
            if (machine.ReadTextScreen()[0].StartsWith("RETRY", StringComparison.Ordinal)) { return; }
            machine.RunFor(TimeSpan.FromSeconds(0.1));
        }
    }
}
