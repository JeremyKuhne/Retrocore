// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Imsai;
using Retrocore.Media;
using Retrocore.Media.Floppy;
using System.Text;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  IMSAI's CP/M and IMDOS on the IMSAI 8080, booted from their disks through the FIF's firmware and used from the
///  terminal.
/// </summary>
/// <remarks>
///  <para>
///   The disks are z80pack's, from <c>RETROCORE_IMSAI_DISKS</c> or <c>imsai-disks</c> (<see cref="TestMedia"/>), and the
///   tests are inconclusive without them.
///  </para>
/// </remarks>
[TestClass]
public class ImsaiDiskSoftwareTests
{
    /// <summary>
    ///  Each system boots and finds a file on its disk.
    /// </summary>
    /// <param name="name">The disk.</param>
    /// <param name="signOn">Part of what it prints first.</param>
    [TestMethod]
    [DataRow("imsai-cpm13.dsk", "CP/M")]
    [DataRow("imdos202.dsk", "IMDOS")]
    [DataRow("imdos205r0-1.dsk", "IMDOS")]
    [DataRow("um-cpm13.dsk", "CP/M")]
    [DataRow("cpm22.dsk", "CP/M")]
    public void BootsAndFindsAFile(string name, string signOn)
    {
        ImsaiMachine machine = Boot(Ibm3740Format.Read(ImsaiTestFiles.DiskOrSkip(name)));
        Screen(machine).Should().Contain(signOn);
        Type(machine, "DIR STAT.COM", seconds: 6);
        Screen(machine).Should().Contain("A>DIR STAT.COM\nA: STAT     COM");
    }

    /// <summary>
    ///  A launch types its <c>command</c> at CP/M's prompt, and the program it names stops at its start and steps. CP/M's
    ///  jumps in page zero go where the SDK's memory map for its programs has the BIOS and the BDOS.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void ACommandsProgramSteps()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-imsai-").FullName;
        try
        {
            string disk = Path.Join(folder, "cpm22.dsk");
            File.WriteAllBytes(disk, ImsaiTestFiles.DiskOrSkip("cpm22.dsk"));
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "imsai",
                ["disks"] = new JsonArray(disk),
                ["command"] = "STAT",
                ["speed"] = "max",
                ["stopOnEntry"] = true
            });

            client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = "0x0100" })
            });

            client.Request("configurationDone", []);
            client.Event("stopped");
            client.Request("continue", new() { ["threadId"] = 1 });
            client.Event("stopped").String("reason").Should().Be("instruction breakpoint", "the CCP starts STAT");
            Counter().Should().StartWith("$100");
            JsonObject memory = client.Request("readMemory", new() { ["memoryReference"] = "0x0000", ["count"] = 8 });
            byte[] zero = Convert.FromBase64String(memory.String("data") ?? "");
            zero[..3].Should().Equal(0xC3, 0x03, 0xD2);
            zero[5..].Should().Equal(0xC3, 0x06, 0xC4);
            client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            client.Event("stopped").String("reason").Should().Be("step");
            Counter().Should().NotStartWith("$100");

            string Counter() => client.Request("evaluate", new() { ["expression"] = "PC" }).String("result") ?? "";
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A file that CP/M saves is on the disk's image, which boots again and lists it.
    /// </summary>
    [TestMethod]
    public void ASavedFileIsOnTheImage()
    {
        FloppyDisk disk = Ibm3740Format.Read(ImsaiTestFiles.DiskOrSkip("imsai-cpm13.dsk"));
        ImsaiMachine machine = Boot(disk);
        Type(machine, "SAVE 4 SAVED.COM", seconds: 10);
        disk.IsDirty.Should().BeTrue();
        EncodedImage image = Ibm3740Format.Encode(disk);
        image.Losses.Should().BeEmpty();

        machine = Boot(Ibm3740Format.Read(image.Bytes));
        Type(machine, "DIR SAVED.COM", seconds: 10);
        Screen(machine).Should().Contain("SAVED    COM");
    }

    /// <summary>
    ///  Each system prints what the terminal shows after ^P, through its BIOS and the LIF.
    /// </summary>
    /// <param name="name">The disk.</param>
    [TestMethod]
    [DataRow("imsai-cpm13.dsk")]
    [DataRow("cpm22.dsk")]
    [DataRow("imdos205r0-1.dsk")]
    public void CpmPrintsOnTheLinePrinter(string name)
    {
        ImsaiMachine machine = Boot(Ibm3740Format.Read(ImsaiTestFiles.DiskOrSkip(name)), printer: true);
        OutputDevice device = (machine.Bus.Printer ?? throw new InvalidOperationException("The LIF is missing.")).Device;
        Type(machine, "\u0010DIR STAT.COM", seconds: 10);
        string[] lines = Encoding.ASCII.GetString(device.Held).Split(
            '\n',
            StringSplitOptions.TrimEntries | StringSplitOptions.RemoveEmptyEntries);

        lines.Should().ContainInOrder("DIR STAT.COM", "A: STAT     COM");
    }

    /// <summary>
    ///  Boots a disk until CP/M's prompt has stayed for ten of the machine's seconds, or a minute has passed.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="printer">Whether the machine has the LIF.</param>
    /// <returns>The machine.</returns>
    internal static ImsaiMachine Boot(FloppyDisk disk, bool printer = false)
    {
        ImsaiMachine machine = ImsaiFloppyTests.BootToRun(disk, printer);
        machine.FrontPanel.Run();
        // CP/M 2.2 runs a file of commands first, so the prompt counts once it has stayed.
        for (int second = 0, stays = 0; second < 60 && stays < 10; second++)
        {
            machine.Run(ImsaiTiming.ClockHertz);
            stays = Screen(machine).TrimEnd().EndsWith("\nA>", StringComparison.Ordinal) ? stays + 1 : 0;
        }

        return machine;
    }

    /// <summary>
    ///  Types a line and Return at the terminal, and runs the machine.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="line">The line.</param>
    /// <param name="seconds">How many of the machine's seconds it runs.</param>
    internal static void Type(ImsaiMachine machine, string line, int seconds)
    {
        foreach (char key in line + "\r")
        {
            machine.Terminal.Type((byte)key);
            machine.Run(ImsaiTiming.ClockHertz / 10);
        }

        machine.Run((ulong)seconds * ImsaiTiming.ClockHertz);
    }

    /// <summary>
    ///  Gets the terminal's lines.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <returns>The lines, without the spaces they end in.</returns>
    internal static string Screen(ImsaiMachine machine) =>
        string.Join('\n', Enumerable.Range(0, 24).Select(row => machine.Terminal.Line(row).TrimEnd()));
}
