// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.IO.Compression;
using Retrocore.Machines;
using Retrocore.Machines.Commodore;
using Retrocore.Machines.Commodore.C64;
using Retrocore.Machines.Devices;
using Retrocore.Media;
using Retrocore.Media.Commodore;

namespace Retrocore.Tests;

/// <summary>
///  The 64's Datasette, through the kernal's tape routines: the 6510's port senses the keys, runs the motor and writes,
///  and CIA 1's FLAG reads.
/// </summary>
/// <remarks>
///  <para>
///   The ROMs are MAME's <c>c64</c> set (<see cref="C64MachineTests.RomRoot"/>); the tapes are its <c>c64_cass</c>
///   list, under <c>%USERPROFILE%\Retrocore\c64-media\extract</c>. The tests that need them are inconclusive without
///   them.
///  </para>
/// </remarks>
[TestClass]
public class C64TapeTests
{
    private const string Program = "10 PRINT \"TAPE\";6*7\r";

    /// <summary>
    ///  A program saved to tape loads back, runs, and VERIFY finds it the same, at both standards' clocks.
    /// </summary>
    /// <param name="model">The VIC-II, which sets the clock.</param>
    [TestMethod]
    [DataRow(VicIIModel.Mos6567R8)]
    [DataRow(VicIIModel.Mos6569)]
    public void SavedProgramLoadsAndVerifies(VicIIModel model)
    {
        C64Machine machine = C64MachineTests.Machine(model);
        C64MachineTests.RunToReady(machine);
        CommodoreTape tape = Save(machine);

        C64MachineTests.Type(machine, "NEW\r");
        machine.Cassette.Rewind();
        machine.Cassette.Play();
        C64MachineTests.Type(machine, "LOAD \"PROG\"\r");
        WaitForReady(machine);
        Shows(machine, "FOUND PROG");
        C64MachineTests.Type(machine, "RUN\r");
        Shows(machine, "TAPE 42");

        machine.Cassette.Rewind();
        C64MachineTests.Type(machine, "VERIFY \"PROG\"\r");
        WaitForReady(machine);
        machine.ReadTextScreen().Should().Contain(line => line.TrimEnd() == "OK", Screen(machine));
        tape.Pulses.Count.Should().BeGreaterThan(20_000, "a file is a header and a program, each written twice");
    }

    /// <summary>
    ///  A tape the NTSC 64 saves loads on the PAL one, 4% slower, and the other way, as the kernal's reader allows.
    /// </summary>
    /// <param name="from">The VIC-II that saves.</param>
    /// <param name="to">The VIC-II that loads.</param>
    [TestMethod]
    [DataRow(VicIIModel.Mos6567R8, VicIIModel.Mos6569)]
    [DataRow(VicIIModel.Mos6569, VicIIModel.Mos6567R8)]
    public void TapeLoadsOnTheOtherStandard(VicIIModel from, VicIIModel to)
    {
        C64Machine source = C64MachineTests.Machine(from);
        C64MachineTests.RunToReady(source);
        CommodoreTape tape = Save(source);

        C64Machine machine = C64MachineTests.Machine(to);
        C64MachineTests.RunToReady(machine);
        machine.Cassette.Insert(tape, "prog.tap", "TAP");
        machine.Cassette.Play();
        C64MachineTests.Type(machine, "LOAD\r");
        WaitForReady(machine);
        C64MachineTests.Type(machine, "RUN\r");
        Shows(machine, "TAPE 42");
    }

    /// <summary>
    ///  The Datasette's keys reach the 6510's port: bit 4 reads low while PLAY is down, and the kernal's motor control,
    ///  bit 5 driven low, runs the motor only then.
    /// </summary>
    [TestMethod]
    public void PortSensesTheKeysAndRunsTheMotor()
    {
        C64Machine machine = C64MachineTests.Machine();
        C64MachineTests.RunToReady(machine);
        machine.Cassette.Insert(new CommodoreTape(), "blank", "TAP");
        (machine.Bus.Peek(1) & 0x10).Should().Be(0x10, "no key is down");
        machine.Cassette.Motor.Should().BeFalse("the kernal leaves the motor off");

        machine.Cassette.Play();
        (machine.Bus.Peek(1) & 0x10).Should().Be(0, "PLAY is down");

        // The kernal's interrupt runs the motor while a key is down, by clearing bit 5.
        machine.RunFor(TimeSpan.FromSeconds(0.1));
        (machine.Bus.Peek(1) & 0x20).Should().Be(0);
        machine.Cassette.Motor.Should().BeTrue("the kernal turns the motor on while a key is down");

        machine.Cassette.Stop();
        machine.RunFor(TimeSpan.FromSeconds(0.1));
        machine.Cassette.Motor.Should().BeFalse("the kernal turns it off once the keys are up");
    }

    /// <summary>
    ///  A TAP image the 64 writes names it and its standard, and the Datasette is the machine's first device.
    /// </summary>
    /// <param name="model">The VIC-II.</param>
    /// <param name="video">The header's video byte.</param>
    [TestMethod]
    [DataRow(VicIIModel.Mos6567R8, TapFormat.Ntsc)]
    [DataRow(VicIIModel.Mos6569, TapFormat.Pal)]
    public void TapImageNamesThe64(VicIIModel model, byte video)
    {
        C64Machine machine = C64MachineTests.Machine(model);
        machine.Devices.Should().Equal(machine.Cassette);
        CommodoreDatasette deck = machine.Cassette;
        deck.TapMachine.Should().Be(TapFormat.C64Machine);
        deck.TapVideo.Should().Be(video);

        C64MachineTests.RunToReady(machine);
        CommodoreTape tape = Save(machine);
        CommodoreTapeCodec codec = new("TAP", deck.TapMachine, deck.TapVideo);
        EncodedImage image = codec.Encode(tape.Snapshot());
        image.Bytes[13].Should().Be(TapFormat.C64Machine);
        image.Bytes[14].Should().Be(video);
        machine.Cassette.Media.Should().Be(new MediaState("blank", "TAP", WriteProtected: false, Changed: true));
    }

    /// <summary>
    ///  Tapes from MAME's <c>c64_cass</c> list load their first program with the kernal's LOAD.
    /// </summary>
    /// <param name="software">The list's name for the tape.</param>
    /// <param name="found">The name LOAD finds.</param>
    [TestMethod]
    [DataRow("mono64", "FOUND")]
    public void MameTapeLoads(string software, string found)
    {
        (string name, byte[] image) = Unzip(software);
        (CommodoreTape tape, CommodoreTapeCodec codec) = CommodoreTapeCodec.Load(image);
        C64Machine machine = C64MachineTests.Machine();
        C64MachineTests.RunToReady(machine);
        machine.Cassette.Insert(tape, name, codec.Format);
        machine.Cassette.Play();
        C64MachineTests.Type(machine, "LOAD\r");
        WaitForReady(machine);
        Shows(machine, found);
        machine.ReadTextScreen().Should().NotContain(line => line.Contains("ERROR", StringComparison.Ordinal));
    }

    /// <summary>
    ///  Runs until the cursor waits at a fresh <c>READY.</c>, the last thing on the screen, failing after five
    ///  emulated minutes.
    /// </summary>
    /// <param name="machine">The machine.</param>
    internal static void WaitForReady(C64Machine machine)
    {
        for (int tenth = 0; tenth < 3000; tenth++)
        {
            machine.RunFor(TimeSpan.FromSeconds(0.1));
            if (machine.Keyboard.IsTyping)
            {
                continue;
            }

            string[] screen = machine.ReadTextScreen();
            int last = Array.FindLastIndex(screen, line => line.Trim().Length != 0);
            if (last >= 0 && screen[last].StartsWith("READY.", StringComparison.Ordinal))
            {
                return;
            }
        }

        Assert.Fail($"Never READY:\n{Screen(machine)}");
    }

    /// <summary>
    ///  Reads a tape image from MAME's <c>c64_cass</c> list.
    /// </summary>
    /// <param name="software">The list's name for the tape.</param>
    /// <returns>The file's name in its zip, and its bytes.</returns>
    internal static (string Name, byte[] Image) Unzip(string software)
    {
        string list = Path.Join(ExternalTestData.Root, "c64-media", "extract", "c64_cass", "c64_cass");
        string zip = Path.Join(list, software + ".zip");
        if (!File.Exists(zip))
        {
            Assert.Inconclusive("MAME's c64_cass list is missing; see c64-media's README.");
        }

        using ZipArchive archive = ZipFile.OpenRead(zip);
        using MemoryStream stream = new();
        using (Stream entry = archive.Entries[0].Open())
        {
            entry.CopyTo(stream);
        }

        return (archive.Entries[0].Name, stream.ToArray());
    }

    // Types the program and saves it as PROG onto a blank tape.
    private static CommodoreTape Save(C64Machine machine)
    {
        CommodoreTape tape = new();
        machine.Cassette.Insert(tape, "blank", "TAP", changed: true);
        C64MachineTests.Type(machine, Program);
        machine.Cassette.Record();
        C64MachineTests.Type(machine, "SAVE \"PROG\"\r");
        WaitForReady(machine);
        machine.Cassette.Stop();
        return tape;
    }

    private static void Shows(C64Machine machine, string text)
    {
        if (!Screen(machine).Contains(text, StringComparison.Ordinal))
        {
            Assert.Fail($"No {text}:\n{Screen(machine)}");
        }
    }

    private static string Screen(C64Machine machine) => string.Join('\n', machine.ReadTextScreen());
}
