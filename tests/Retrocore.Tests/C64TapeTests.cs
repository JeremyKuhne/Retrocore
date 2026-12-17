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
///   The ROMs are MAME's <c>c64</c> set (<see cref="C64MachineTests.RomRoot"/>), or the SDK's builds without it; the
///   tapes are its <c>c64_cass</c> list, under <c>%USERPROFILE%\Retrocore\c64-media\extract</c>. The tests that need
///   the tapes are inconclusive without them.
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
    ///  A tape the NTSC 64 saves loads on the PAL one, whose clock is 4% slower, and the other way, as the kernal's
    ///  reader allows.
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
    ///  bit 5 driven low, runs the motor only then; bit 5 made an input runs it too.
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

        // Bit 5 as an input: the motor's driver holds the pin low, so the motor runs, as from power-on until the
        // kernal sets the port's direction.
        machine.Bus.Write(0x00, 0x0F);
        machine.Run(4);
        machine.Cassette.Motor.Should().BeTrue("an input bit 5 reads low and runs the motor");
        machine.Bus.Write(0x00, 0x2F);
        machine.Run(4);
        machine.Cassette.Motor.Should().BeFalse("bit 5 drives high again");
    }

    /// <summary>
    ///  The Datasette is the machine's device, a recording changes its tape, and the TAP header it gives the codec
    ///  names the 64 and its standard.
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
        CommodoreTape tape = Save(machine, changed: false);
        CommodoreTapeCodec codec = new("TAP", deck.TapMachine, deck.TapVideo);
        EncodedImage image = codec.Encode(tape.Snapshot());
        image.Bytes[13].Should().Be(TapFormat.C64Machine);
        image.Bytes[14].Should().Be(video);
        machine.Cassette.Media.Should().Be(new MediaState("blank", "TAP", WriteProtected: false, Changed: true));
    }

    /// <summary>
    ///  Tapes from MAME's <c>c64_cass</c> list load with the kernal's LOAD, are RUN unless they start themselves, and
    ///  reach their programs' screens: TAP images and WAV recordings.
    /// </summary>
    /// <param name="software">The list's name for the tape.</param>
    /// <param name="text">Text the program shows once it runs.</param>
    [TestMethod]
    [DataRow("mono64", "RESONANCE")]
    [DataRow("getrdyrd", "ARE YOU USING")]
    [DataRow("smoothtk", "EXCEPTION DICTIONARY")]
    public void MameTapeLoads(string software, string text)
    {
        C64Machine machine = Play(software);
        bool typedRun = false;
        for (int tenth = 0; tenth < 6000 && !Screen(machine).Contains(text, StringComparison.Ordinal); tenth++)
        {
            machine.RunFor(TimeSpan.FromSeconds(0.1));
            if (!typedRun && AtReady(machine))
            {
                C64MachineTests.Type(machine, "RUN\r");
                typedRun = true;
            }
        }

        Shows(machine, text);
        machine.ReadTextScreen().Should().NotContain(line => line.Contains("ERROR", StringComparison.Ordinal));
    }

    /// <summary>
    ///  Jack the Nipper II's tape is a turbo tape: the kernal loads its loader, which reads the rest of the tape
    ///  itself from RAM in pages 2 and 3, timing the pulses at CIA 1's FLAG, to the tape's end, and then the game's own
    ///  code runs. Its screens use its own characters, so the test reads where the processor is rather than the screen.
    /// </summary>
    [TestMethod]
    public void TurboTapeLoads()
    {
        C64Machine machine = Play("jacknip2");
        if (machine.Cassette.Tape is not { } tape)
        {
            Assert.Fail("The tape went in.");
            return;
        }

        bool typedRun = false;
        int turbo = 0;
        for (int tenth = 0; tenth < 4000 && machine.Cassette.Position < tape.Pulses.Count; tenth++)
        {
            machine.RunFor(TimeSpan.FromSeconds(0.1));
            if (!typedRun && AtReady(machine))
            {
                C64MachineTests.Type(machine, "RUN\r");
                typedRun = true;
            }

            if (machine.Processor.Registers.ProgramCounter is >= 0x0200 and < 0x0400)
            {
                turbo++;
            }
        }

        machine.Cassette.Position.Should().Be(tape.Pulses.Count, "the loader read the whole tape within 400 seconds");

        // The loader reads for about three minutes; a minute of its samples is well within that.
        turbo.Should().BeGreaterThan(600, "the processor spent over a minute of the load in the loader, pages 2 and 3");

        // The game's own code runs, often in RAM under the ROMs it banks out: over five seconds the processor is never
        // in the loader's pages and mostly in RAM, now and then in the kernal's interrupt handler.
        int inRam = 0;
        for (int sample = 0; sample < 50; sample++)
        {
            machine.RunFor(TimeSpan.FromSeconds(0.1));
            ushort counter = machine.Processor.Registers.ProgramCounter;
            counter.Should().NotBeInRange(0x0200, 0x03FF, "the loader is done");
            if (machine.Bus.Area(counter) == C64MemoryArea.Ram)
            {
                inRam++;
            }
        }

        inRam.Should().BeGreaterThan(40, "the game's own code runs");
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

    // Puts a tape from MAME's list in a machine at READY., presses PLAY and types LOAD.
    private static C64Machine Play(string software)
    {
        (string name, byte[] image) = Unzip(software);
        (CommodoreTape tape, CommodoreTapeCodec codec) = CommodoreTapeCodec.Load(image);
        C64Machine machine = C64MachineTests.Machine();
        C64MachineTests.RunToReady(machine);
        machine.Cassette.Insert(tape, name, codec.Format);
        machine.Cassette.Play();
        C64MachineTests.Type(machine, "LOAD\r");
        return machine;
    }

    // Whether the load is done and BASIC waits: READY. the last thing on the screen, after LOADING.
    private static bool AtReady(C64Machine machine)
    {
        string[] screen = machine.ReadTextScreen();
        int last = Array.FindLastIndex(screen, line => line.Trim().Length != 0);
        return !machine.Keyboard.IsTyping
            && last >= 0
            && screen[last].StartsWith("READY.", StringComparison.Ordinal)
            && screen.Any(line => line.StartsWith("LOADING", StringComparison.Ordinal));
    }

    // Types the program and saves it as PROG onto a blank tape, put in marked changed or not.
    private static CommodoreTape Save(C64Machine machine, bool changed = true)
    {
        CommodoreTape tape = new();
        machine.Cassette.Insert(tape, "blank", "TAP", changed);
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
