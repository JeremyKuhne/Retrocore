// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Apple3;
using Retrocore.Machines.Devices;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  Apple II emulation on the Apple III, from Apple's Apple II Emulation disk: it locks the machine into a 1 MHz,
///  48K II Plus, boots DOS 3.3, and AppleSoft runs, survives CONTROL-RESET, draws in lo-res and hi-res and reads the
///  joysticks; the configuration menu's Integer BASIC and serial cards work too.
/// </summary>
/// <remarks>
///  <para>
///   The Emulation disk is in <c>RETROCORE_APPLE3_DISKS</c> or <c>%USERPROFILE%\Retrocore\apple3-disks</c>, and the
///   DOS 3.3 System Master in <c>iie-disks</c> beside it; the test is inconclusive without them. The ROM
///   is the dump or the SDK's build (<see cref="Apple3MachineTests.Roms"/>).
///  </para>
/// </remarks>
[TestClass]
public class Apple3EmulationTests
{
    private const string Emulation = "Apple3Apple][emulation.dsk";
    private const string Master = "DOS 3.3 System Master - 680-0210-A (1982).dsk";

    private static string Disks => Environment.GetEnvironmentVariable("RETROCORE_APPLE3_DISKS")
        ?? Path.Join(ExternalTestData.Root, "apple3-disks");

    /// <summary>
    ///  The Emulation disk's menu boots DOS 3.3 from the built-in drive, AppleSoft runs a program, and CONTROL-RESET
    ///  is an NMI that returns to AppleSoft with the program kept, still in Apple II mode, where GR and HGR draw.
    /// </summary>
    [TestMethod]
    public void EmulationBootsDos33AndAppleSoftRuns()
    {
        Apple3Machine machine = BootMenu(Image(Emulation, Disks));
        machine.Bus.AppleIIMode.Should().BeFalse("the menu runs before the trap is set");
        BootMaster(machine, prompt: "]");
        machine.Bus.AppleIIMode.Should().BeTrue();
        (machine.Bus.Environment & Apple3Bus.SlowSpeed).Should().NotBe(0, "emulation runs at 1 MHz");
        (machine.Bus.Environment & Apple3Bus.RomEnable).Should().Be(0, "the II's ROMs are write-protected RAM");
        Type(machine, "10 HOME\r20 PRINT 6*7\r30 GOTO 30\rRUN\r");
        RunUntil(machine, "42", seconds: 10);
        Screen(machine).Should().NotContain("]", "the program is still running");

        machine.PressReset(control: true);
        RunUntil(machine, "]", seconds: 5);
        machine.Bus.AppleIIMode.Should().BeTrue("CONTROL-RESET cannot leave Apple II mode");
        Type(machine, "LIST\r");
        RunUntil(machine, "30  GOTO 30", seconds: 5);

        // AppleSoft's graphics: a lo-res block, then a hi-res line, above four rows of text.
        Type(machine, "NEW\rGR:COLOR=9:PLOT 0,0:PRINT \"LORES\"\r");
        RunUntil(machine, "\nLORES ", seconds: 5);
        Pixel(machine, 0, 0).Should().Be(0xFF6600, "COLOR 9 is orange");
        Pixel(machine, 14, 0).Should().Be(0x000000);
        Type(machine, "HGR:HCOLOR=3:HPLOT 0,0 TO 279,0:PRINT \"HIRES\"\r");
        RunUntil(machine, "\nHIRES ", seconds: 5);
        Enumerable.Range(0, 560).Should().AllSatisfy(x => Pixel(machine, x, 0).Should().Be(0xFFFFFF));
        Pixel(machine, 0, 1).Should().Be(0x000000);
    }

    /// <summary>
    ///  AppleSoft's PDL, which the Emulator's ROM times with the III's converter, reads the first controller as the Apple
    ///  II's joystick, and the second as paddles 2 and 3, over the whole range; the buttons are at $C061-$C063. PR#5's
    ///  serial card sends what is printed to the III's serial port, with a line feed after each return.
    /// </summary>
    [TestMethod]
    public void AppleSoftReadsTheJoysticksAndPrintsToTheSerialPort()
    {
        Apple3Machine machine = BootMenu(Image(Emulation, Disks));
        BootMaster(machine, prompt: "]");
        Type(machine, "HOME\r10 PRINT PDL(0)\"/\"PDL(1)\"/\"PDL(2)\"/\"PDL(3)\r");
        string[] Rows() => Screen(machine).Split('\n');
        int[][] positions = [[0, 255, 1, 254], [10, 60, 150, 250], [128, 127, 255, 0]];
        foreach (int[] position in positions)
        {
            machine.Bus.Joysticks.Apply([Stick(position[0], position[1]), Stick(position[2], position[3])]);
            Type(machine, "HOME\r");
            Until(machine, () => !Rows().Any(row => row.Contains('/')), seconds: 5, "HOME");
            Type(machine, "RUN\r");
            // HOME leaves RUN's line, the numbers, and the next prompt.
            Until(machine, () => Rows().Count(row => row.StartsWith(']')) == 2, seconds: 5, "RUN's end");
            string printed = Rows().Single(row => row.Contains('/'));
            int[] read = [.. printed.Split('/').Select(number => int.Parse(number, CultureInfo.InvariantCulture))];

            // The Emulator's PREAD and SOS measure a few microseconds apart, so neither reads the position exactly.
            for (int paddle = 0; paddle < 4; paddle++)
            {
                read[paddle].Should().BeCloseTo(position[paddle], 3, $"PDL({paddle})");
            }
        }

        machine.Bus.Joysticks.Apply([Stick(0, 0, ControllerButtons.South), Stick(0, 0, ControllerButtons.South)]);
        Type(machine, "HOME\rPRINT PEEK(49249)\",\"PEEK(49250)\",\"PEEK(49251)\r");
        RunUntil(machine, "\n128,0,128", seconds: 5);

        List<byte> sent = [];
        machine.Bus.Acia.Transmitted = sent.Add;
        Type(machine, "PR#5\rPRINT 6*7\r");
        Until(machine, () => sent.Count(value => value == 0x8D) >= 4, seconds: 10, "the serial card's output");
        string text = new([.. sent.Select(value => (char)(value & 0x7F))]);
        text.Should().Contain("PRINT 6*7\r\n42\r\n");
    }

    /// <summary>
    ///  The configuration menu's choices, Integer BASIC and the communications card at 2400 baud, are saved to the
    ///  Emulation disk by Closed Apple-RETURN, and a machine booted from that disk has them: Integer BASIC, and a card in
    ///  slot 7 that sends no line feeds and takes BASIC's input from the serial port.
    /// </summary>
    [TestMethod]
    public void ConfigurationMenuSavesItsChoices()
    {
        Apple3Machine machine = BootMenu(Image(Emulation, Disks));
        machine.Drives[0].SetWriteProtected(writeProtected: false);
        Type(machine, "\e");
        RunUntil(machine, "BAUD RATE", seconds: 5);

        // Right picks a line's next choice and down the next line: the language, the card, then the baud rate.
        Type(machine, "\u0015\n\u0015\n\u0015");
        RunUntil(machine, "# BAUD RATE", seconds: 5);
        machine.RunFor(TimeSpan.FromSeconds(1));
        machine.Bus.Modifiers = Apple3Modifiers.SolidApple;
        Type(machine, "\r");

        // The menu starts over when the disk is written.
        RunUntil(machine, "# LANGUAGE", seconds: 20);
        machine.RunFor(TimeSpan.FromSeconds(1));
        WozDisk saved = machine.Drives[0].Eject() ?? throw new AssertFailedException("The disk is gone.");

        machine = BootMenu(saved);
        BootMaster(machine, prompt: ">");
        List<byte> sent = [];
        machine.Bus.Acia.Transmitted = sent.Add;
        Type(machine, "PR#7\rPRINT 6*7\r");
        Until(machine, () => sent.Count(value => value == 0x8D) >= 3, seconds: 10, "the communications card's output");
        (machine.Bus.Acia.Peek(3) & 0x0F).Should().Be(0x0A, "the control register's rate is 2400 baud");
        string text = new([.. sent.Select(value => (char)(value & 0x7F))]);
        text.Should().Contain("PRINT 6*7\r42\r", "the communications card adds no line feeds");

        Type(machine, "PR#0\rIN#7\r");
        machine.RunFor(TimeSpan.FromSeconds(1));
        foreach (char key in "PRINT 7*7\r")
        {
            machine.Bus.Acia.Receive((byte)key);
            machine.RunFor(TimeSpan.FromMilliseconds(100));
        }

        RunUntil(machine, "\n49 ", seconds: 5);
    }

    private static ControllerState Stick(int x, int y, ControllerButtons buttons = ControllerButtons.None) =>
        new("Pad", (short)((x << 8) - 32768), (short)((y << 8) - 32768), buttons);

    // A disk image from a folder, or the test is inconclusive.
    private static WozDisk Image(string name, string folder)
    {
        string path = Path.Join(folder, name);
        if (!File.Exists(path)) { Assert.Inconclusive($"{name} is not in {folder}."); }
        return SectorDiskConverter.Convert(File.ReadAllBytes(path), proDosOrder: false);
    }

    // Boots the Emulation disk to its boot menu.
    private static Apple3Machine BootMenu(WozDisk emulation)
    {
        // The menu then boots the DOS 3.3 System Master, so without it there is nothing to run.
        _ = Image(Master, Path.Join(ExternalTestData.Root, "iie-disks"));
        Apple3Machine machine = Apple3MachineTests.Machine();
        machine.Drives[0].Insert(emulation, Emulation, "DSK");
        RunUntil(machine, "CONFIGURATION MENU", seconds: 30);
        return machine;
    }

    // The menu boots whatever is in the built-in drive: DOS 3.3, up to its BASIC's prompt.
    private static void BootMaster(Apple3Machine machine, string prompt)
    {
        machine.Drives[0].Eject();
        machine.Drives[0].Insert(Image(Master, Path.Join(ExternalTestData.Root, "iie-disks")), Master, "DSK");
        Type(machine, "\r");
        RunUntil(machine, "SYSTEM MASTER", seconds: 60);
        RunUntil(machine, "\n" + prompt, seconds: 30);
        machine.RunFor(TimeSpan.FromSeconds(1));
    }

    private static int Pixel(Apple3Machine machine, int x, int y)
    {
        byte[] frame = machine.Video.RenderBitmap();
        int offset = ((y * 560) + x) * 4;
        return (frame[offset] << 16) | (frame[offset + 1] << 8) | frame[offset + 2];
    }

    private static void Type(Apple3Machine machine, string keys)
    {
        foreach (char key in keys) { machine.Bus.QueueKey((byte)key); }
    }

    private static string Screen(Apple3Machine machine) => string.Join('\n', machine.ReadTextScreen());

    private static void RunUntil(Apple3Machine machine, string text, int seconds) => Until(
        machine,
        () => Screen(machine).Contains(text, StringComparison.Ordinal),
        seconds,
        $"Apple III emulation screen containing '{text}'");

    private static void Until(Apple3Machine machine, Func<bool> done, int seconds, string what)
    {
        Apple3DebugTarget target = new(machine);
        MediaRun.Until(target, done, (ulong)seconds * (ulong)target.ClockHertz, what, checkInterval: target.ClockHertz / 10);
    }
}
