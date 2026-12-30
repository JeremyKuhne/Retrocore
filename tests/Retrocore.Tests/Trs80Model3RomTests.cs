// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Hosting;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Trs80;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;
using Retrocore.Media.Volumes;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The Model III, 4, 4P and Model II running the SDK's builds of their ROMs, which are byte-identical to the real
///  ones.
/// </summary>
[TestClass]
public class Trs80Model3RomTests
{
    // TRSDOS 6's and LS-DOS's command that saves 256 bytes of memory as a program.
    private const string Dump = "DUMP SAVED/CMD (START=X'7000',END=X'70FF',TRA=X'7000')";

    // TRSDOS 1.3's: its addresses are hexadecimal without the X'' notation, and it takes X'7000' as an illegal
    // command parameter, ERROR 11 (Model III Disk System Owner's Manual, DUMP and the error codes), as MAME's trs80m3
    // does, checked by hand.
    private const string Dump13 = "DUMP SAVED/CMD (START=7000,END=70FF,TRA=7000)";

    /// <summary>
    ///  The Model III and Model 4 boot without a disk controller to BASIC, through Cass? and Memory Size?, and run a
    ///  statement.
    /// </summary>
    /// <param name="variant">The model.</param>
    [TestMethod]
    [DataRow(Trs80Model3Variant.Model3)]
    [DataRow(Trs80Model3Variant.Model4)]
    public void BootsToBasic(Trs80Model3Variant variant)
    {
        Trs80Model3Machine machine = Model3(variant);
        machine.Run(Trs80Model3Timing.ClockHertz);
        Screen(machine).Should().Contain("Cass");
        Type(machine, "\r");
        Screen(machine).Should().Contain("Memory Size?");
        Type(machine, "\r");
        machine.Run(Trs80Model3Timing.ClockHertz * 2UL);
        Screen(machine).Should().Contain("Radio Shack Model III Basic");
        Type(machine, "PRINT 6*7\r");
        Screen(machine).Should().Contain(" 42 ");

        // No RS-232 board is fitted: its UART's status reads $FF, which the ROM's RS-232 set-up takes as none.
        machine.Bus.In(0xEA).Should().Be(0xFF);
    }

    /// <summary>
    ///  The Model 4 ROM's clock (<c>CLOCKZ</c>) counts 30 interrupts to a second at <c>TICKIT</c> and acknowledges
    ///  each by reading port <c>$EC</c>. At 2 MHz the interrupts come 30 times a second, so its time keeps up; at 4 MHz
    ///  they come 60 times, as the Model 4's technical reference says, and the ROM, written for the Model III's rate,
    ///  counts two seconds to each. An interrupt left unacknowledged would run again at once and count far faster.
    /// </summary>
    /// <param name="fast">
    ///  Whether BASIC sets port <c>$EC</c> bit 6 first. The ROM's video driver rewrites the port from its copy at
    ///  <c>IOSTAT</c> (16912), so the program sets both.
    /// </param>
    /// <param name="seconds">The seconds the ROM counts in ten seconds.</param>
    [TestMethod]
    [DataRow(false, 10)]
    [DataRow(true, 20)]
    public void Model4RomClockCountsTheInterrupts(bool fast, int seconds)
    {
        Trs80Model3Machine machine = Model3(Trs80Model3Variant.Model4);
        machine.Run(Trs80Model3Timing.ClockHertz);
        Type(machine, "\r");
        Type(machine, "\r");
        machine.Run(Trs80Model3Timing.ClockHertz * 2UL);

        Type(machine, fast ? "POKE 16912,PEEK(16912) OR 64:OUT 236,PEEK(16912)\r" : "PRINT\r");
        machine.Bus.Fast.Should().Be(fast);
        int start = ClockTicks(machine);

        // Ten seconds of device time: twice the T-states at 4 MHz.
        machine.Run((ulong)Trs80Model3Timing.ClockHertz * 10 * (fast ? 2UL : 1UL));
        (ClockTicks(machine) - start).Should().BeInRange((seconds * 30) - 1, (seconds * 30) + 1);
    }

    /// <summary>
    ///  On a Model 4 the ROM's keyboard driver (<c>KEYBD</c>) returns the codes at <c>FKEY1</c>, <c>FKEY2</c> and
    ///  <c>FKEY3</c> for F1, F2 and F3, which its start-up sets to <c>$60</c> (<c>`</c>), <c>$1B</c> (escape) and
    ///  <c>$08</c> (backspace). It masks row 7 with <c>$7C</c>, leaving out both shift keys, so shift changes nothing.
    ///  BASIC's <c>INKEY$</c> shows each code; but <c>$60</c> is also shift-@'s code, which pauses a running program
    ///  (<c>CNTCCN</c>) until the next key, which it keeps for <c>INKEY$</c>. So of two F1 presses one pauses
    ///  and the other shows 96; which one pauses depends on whether the statement loop's scan or <c>INKEY$</c> sees
    ///  the press first, and the line is the same either way.
    /// </summary>
    [TestMethod]
    public void Model4FunctionKeysReturnTheirCodes()
    {
        Trs80Model3Machine machine = Model3(Trs80Model3Variant.Model4);
        machine.Run(Trs80Model3Timing.ClockHertz);
        Type(machine, "\r");
        Type(machine, "\r");
        machine.Run(Trs80Model3Timing.ClockHertz * 2UL);
        Type(machine, "CLS:PRINT\r");
        Type(machine, "10 A$=INKEY$:IF A$=\"\" THEN 10\r");
        Type(machine, "20 PRINT ASC(A$);:GOTO 10\r");
        Type(machine, "RUN\r");

        Trs80Key[] keys = [Trs80Key.F1, Trs80Key.F1, Trs80Key.F2, Trs80Key.F3];
        Trs80Key?[] shifts = [null, Trs80Key.Shift, Trs80Key.RightShift];
        foreach (Trs80Key? shift in shifts)
        {
            foreach (Trs80Key key in keys)
            {
                if (shift is { } held) { machine.Bus.Keyboard.Set(held, pressed: true); }
                machine.Run(Trs80Model3Timing.ClockHertz / 10);
                machine.Bus.Keyboard.Set(key, pressed: true);
                machine.Run(Trs80Model3Timing.ClockHertz / 10);
                machine.Bus.Keyboard.Set(key, pressed: false);
                machine.Run(Trs80Model3Timing.ClockHertz / 10);
                if (shift is { } released) { machine.Bus.Keyboard.Set(released, pressed: false); }
            }
        }

        machine.Run(Trs80Model3Timing.ClockHertz / 10);
        // The line under RUN: unshifted, with the left shift, then with the right; one code for each press.
        Screen(machine).Substring(5 * 64, 64).TrimEnd().Should().Be(" 96  27  8  96  27  8  96  27  8");
    }

    /// <summary>
    ///  CSAVE records at the speed Cass? chose, H for 1500 baud and L for 500, and CLOAD reads the tape back. Each tape
    ///  is in the usual CAS layout for its speed: the leader ($55 bytes at 1500 baud, zeros at 500), the sync byte
    ///  ($7F or $A5), then the file.
    /// </summary>
    /// <param name="variant">The model.</param>
    /// <param name="speed">The answer to Cass?.</param>
    /// <param name="leader">The tape's first byte.</param>
    [TestMethod]
    [DataRow(Trs80Model3Variant.Model3, "H", 0x55)]
    [DataRow(Trs80Model3Variant.Model3, "L", 0x00)]
    [DataRow(Trs80Model3Variant.Model4, "H", 0x55)]
    public void SavesAndLoadsAtEachSpeed(Trs80Model3Variant variant, string speed, int leader)
    {
        Trs80Model3Machine machine = Model3(variant);
        machine.Run(Trs80Model3Timing.ClockHertz);
        Type(machine, speed + "\r");
        Type(machine, "\r");
        machine.Run(Trs80Model3Timing.ClockHertz * 2UL);
        Type(machine, "10 PRINT \"HI\";6*7\r");

        CassetteImage tape = new();
        machine.Bus.Cassette.Record(tape);
        Type(machine, "CSAVE \"A\"\r");
        RunUntil(machine, () => !machine.Bus.Cassette.MotorOn, seconds: 60, tape: MediaSpeed.Normal);
        machine.Bus.Cassette.Stop();
        tape.Bytes.Should().NotBeEmpty();
        tape.Bytes[0].Should().Be((byte)leader);

        // The leader, 256 bytes at 1500 baud as the ROM writes it, and the sync byte ($7F at 1500 baud, $A5 at 500),
        // then the file: three $D3 and its name.
        byte syncByte = leader == 0x55 ? (byte)0x7F : (byte)0xA5;
        int sync = tape.Bytes.ToList().IndexOf(syncByte);
        if (leader == 0x55) { sync.Should().Be(256); }
        tape.Bytes.Take(sync).Should().AllSatisfy(value => value.Should().Be((byte)leader));
        tape.Bytes.Skip(sync + 1).Take(4).Should().Equal(0xD3, 0xD3, 0xD3, (byte)'A');

        Type(machine, "NEW\r");
        machine.Bus.Cassette.Play(tape);
        Type(machine, "CLOAD \"A\"\r");
        RunUntil(machine, () => !machine.Bus.Cassette.MotorOn, seconds: 60, tape: MediaSpeed.Normal);
        machine.Bus.Cassette.AtEnd.Should().BeTrue("CLOAD read the whole tape");
        machine.Run(Trs80Model3Timing.ClockHertz);
        Type(machine, "RUN\r");
        Screen(machine).Should().Contain("HI 42");
    }

    /// <summary>
    ///  What CSAVE sends to the recorder reads as the bytes that it saved, at each speed.
    /// </summary>
    /// <param name="speed">The answer to Cass?.</param>
    [TestMethod]
    [DataRow("H")]
    [DataRow("L")]
    public void ItsSoundReads(string speed)
    {
        Trs80Model3Machine machine = Model3(Trs80Model3Variant.Model3);
        machine.Run(Trs80Model3Timing.ClockHertz);
        Type(machine, speed + "\r");
        Type(machine, "\r");
        machine.Run(Trs80Model3Timing.ClockHertz * 2UL);
        Type(machine, "10 PRINT \"HI\";6*7\r");
        CassetteImage tape = new();
        machine.Bus.Cassette.Record(tape);
        foreach (char character in "CSAVE \"A\"\r") { machine.Bus.Keyboard.Type((byte)character); }
        while (!machine.Bus.Cassette.MotorOn) { machine.Run(8); }
        byte[] wave = Trs80WaveVolumeTests.Written(machine.Bus.Cassette, machine.Run, Trs80Model3Timing.ClockHertz);

        machine.Bus.Cassette.Stop();
        Trs80WaveVolumeTests.Check(wave, tape.Bytes);
    }

    /// <summary>
    ///  A 1500 baud CAS image written by hand in the usual layout loads: 256 leader bytes, the sync byte, then the file,
    ///  10 PRINT "HI";6*7 named A.
    /// </summary>
    [TestMethod]
    public void LoadsAHighSpeedCasImage()
    {
        byte[] file =
        [
            0xD3, 0xD3, 0xD3, (byte)'A',
            0xF8, 0x43, 0x0A, 0x00, 0xB2, 0x20, 0x22, 0x48, 0x49, 0x22, 0x3B, 0x36, 0xCF, 0x37, 0x00,
            0x00, 0x00
        ];

        CassetteImage tape = new([.. Enumerable.Repeat((byte)0x55, 256), 0x7F, .. file]);
        Trs80Model3Machine machine = Model3(Trs80Model3Variant.Model3);
        machine.Run(Trs80Model3Timing.ClockHertz);
        Type(machine, "H\r");
        Type(machine, "\r");
        machine.Run(Trs80Model3Timing.ClockHertz * 2UL);
        machine.Bus.Cassette.Play(tape);
        Type(machine, "CLOAD \"A\"\r");
        RunUntil(machine, () => !machine.Bus.Cassette.MotorOn, seconds: 30, tape: MediaSpeed.Normal);
        machine.Run(Trs80Model3Timing.ClockHertz);
        Type(machine, "RUN\r");
        Screen(machine).Should().Contain("HI 42");
    }

    /// <summary>
    ///  Two programs saved one after the other at 1500 baud share a tape, each with its own leader and sync byte, and
    ///  CLOAD finds the second by its name, past the first.
    /// </summary>
    [TestMethod]
    public void LoadsTheSecondProgramOnAHighSpeedTape()
    {
        Trs80Model3Machine machine = Model3(Trs80Model3Variant.Model3);
        machine.Run(Trs80Model3Timing.ClockHertz);
        Type(machine, "H\r");
        Type(machine, "\r");
        machine.Run(Trs80Model3Timing.ClockHertz * 2UL);

        CassetteImage tape = new();
        machine.Bus.Cassette.Record(tape);
        Type(machine, "10 PRINT \"FIRST\"\r");
        Type(machine, "CSAVE \"A\"\r");
        RunUntil(machine, () => !machine.Bus.Cassette.MotorOn, seconds: 60, tape: MediaSpeed.Normal);
        Type(machine, "NEW\r");
        Type(machine, "10 PRINT \"HI\";6*7\r");
        Type(machine, "CSAVE \"B\"\r");
        RunUntil(machine, () => !machine.Bus.Cassette.MotorOn, seconds: 60, tape: MediaSpeed.Normal);
        machine.Bus.Cassette.Stop();

        // The second recording's leader and sync byte follow the first's file.
        List<byte> bytes = [.. tape.Bytes];
        int second = bytes.FindIndex(257, value => value == 0x55);
        second.Should().BePositive();
        bytes.Skip(second).Take(256).Should().AllSatisfy(value => value.Should().Be(0x55));
        bytes[second + 256].Should().Be(0x7F);

        Type(machine, "NEW\r");
        machine.Bus.Cassette.Play(tape);
        Type(machine, "CLOAD \"B\"\r");
        RunUntil(machine, () => machine.Bus.Cassette.AtEnd, seconds: 60, tape: MediaSpeed.Normal);
        machine.Run(Trs80Model3Timing.ClockHertz);
        Type(machine, "RUN\r");
        Screen(machine).Should().Contain("HI 42");
    }

    /// <summary>
    ///  The machine loads what a changed tape has, at each speed: of two programs that it saved, one renamed and moved
    ///  before the other, which is replaced, and a SYSTEM program added after them.
    /// </summary>
    /// <param name="speed">The speed that Cass? is given.</param>
    [TestMethod]
    [DataRow("H")]
    [DataRow("L")]
    public void LoadsAChangedTape(string speed)
    {
        Trs80Model3Machine machine = Model3(Trs80Model3Variant.Model3);
        machine.Run(Trs80Model3Timing.ClockHertz);
        Type(machine, speed + "\r");
        Type(machine, "\r");
        machine.Run(Trs80Model3Timing.ClockHertz * 2UL);

        CassetteImage tape = new();
        machine.Bus.Cassette.Record(tape);
        foreach ((string name, string line) in (ReadOnlySpan<(string, string)>)[("A", "10 PRINT \"FIRST\""), ("B", "10 PRINT \"HI\";6*7")])
        {
            Type(machine, $"NEW\r");
            Type(machine, $"{line}\r");
            Type(machine, $"CSAVE \"{name}\"\r");
            RunUntil(machine, () => !machine.Bus.Cassette.MotorOn, seconds: 60, tape: MediaSpeed.Normal);
        }

        machine.Bus.Cassette.Stop();
        ITapeVolume volume = Tape([.. tape.Bytes]);
        volume.List().Select(file => (file.Name, file.Type, file.Problem)).Should().Equal(("A", "BASIC", null), ("B", "BASIC", null));

        // LD A,"*" and LD ($3C3F),A, then a loop.
        byte[] code = LoadModule.Write(0x7000, [0x3E, 0x2A, 0x32, 0x3F, 0x3C, 0x18, 0xFE], 0x7000);
        BasicProgram other = BasicProgram.Parse("10 PRINT \"CHANGED\";2+3\n", BasicDialect.Level2).Program ?? throw new InvalidOperationException();
        volume = Tape(volume.Write("A", [0xFF, .. other.ToImage()], overwrite: true));
        volume = Tape(volume.Rename("B", "Z"));
        volume = Tape(volume.Move("Z", 0));
        byte[] changed = volume.Write("STAR", code);
        Tape(changed).List().Select(file => file.Name).Should().Equal("Z", "A", "STAR");

        machine.Bus.Cassette.Play(new CassetteImage(changed));
        foreach ((string name, string shown) in (ReadOnlySpan<(string, string)>)[("Z", "HI 42"), ("A", "CHANGED 5")])
        {
            Type(machine, "NEW\r");
            Type(machine, $"CLOAD \"{name}\"\r");
            RunUntil(machine, () => !machine.Bus.Cassette.MotorOn, seconds: 60, tape: MediaSpeed.Normal);
            machine.Run(Trs80Model3Timing.ClockHertz);
            Type(machine, "RUN\r");
            Screen(machine).Should().Contain(shown);
        }

        Type(machine, "SYSTEM\r");
        Type(machine, "STAR\r");
        RunUntil(machine, () => !machine.Bus.Cassette.MotorOn, seconds: 60, tape: MediaSpeed.Normal);
        machine.Run(Trs80Model3Timing.ClockHertz);
        Type(machine, "/\r");
        Text(machine).Split('\n')[0].Should().HaveLength(64).And.EndWith("*");
    }

    private static ITapeVolume Tape(byte[] tape) =>
        MediaRecognizer.Read(tape, "cas").Single().Volumes.Should().ContainSingle().Which.Should().BeAssignableTo<ITapeVolume>().Subject;

    /// <summary>
    ///  The Model III with Level I BASIC boots to READY, runs a statement, typed in either case, saves and loads a
    ///  program on tape at 250 baud, the leader zeros and the sync byte $A5, and the reset button stops a running
    ///  program every time.
    /// </summary>
    [TestMethod]
    public void Level1BootsAndUsesTheTape()
    {
        string roms = Path.Join(AppContext.BaseDirectory, "Inputs", "Trs80");
        byte[] system = Trs80SdkModules.AssembleLevel1(Path.Join(roms, "Level1.asm"), model: 3).Sections[0].Bytes.ToArray();
        byte[] characters = Trs80SdkModules
            .AssembleModel3CharacterGenerator(Path.Join(roms, "Model3CharacterGenerator.asm"), model4P: false)
            .Sections[0].Bytes.ToArray();

        Trs80Model3Machine machine = new(
            new Trs80Model3Configuration { Rom = Trs80Rom.Level1, DiskController = false },
            new Trs80Model3Roms(system, characters));

        machine.Run(Trs80Model3Timing.ClockHertz);
        Screen(machine).Should().Contain("READY");
        Type(machine, "PRINT 6*7\r");
        Screen(machine).Should().Contain("42");

        // Level I reads shift and a letter as its control code, so lowercase is typed unshifted, in uppercase.
        Type(machine, "print 7*8\r");
        Screen(machine).Should().Contain("PRINT 7*8").And.Contain("56");

        // SHIFT and the arrows.
        Type(machine, "print \"[\\]^\";5*5\r");
        Screen(machine).Should().Contain("PRINT \"[\\]^\";5*5").And.MatchRegex(@"\[\\\]\^ *25");

        Type(machine, "10 PRINT \"HI\";6*7\r");

        CassetteImage tape = new();
        machine.Bus.Cassette.Record(tape);
        Type(machine, "CSAVE\r");
        RunUntil(machine, () => !machine.Bus.Cassette.MotorOn, seconds: 60, tape: MediaSpeed.Normal);
        machine.Bus.Cassette.Stop();
        int sync = tape.Bytes.ToList().IndexOf(0xA5);
        sync.Should().BePositive();
        tape.Bytes.Take(sync).Should().AllSatisfy(value => value.Should().Be(0));

        Type(machine, "NEW\r");
        machine.Run(Trs80Model3Timing.ClockHertz);
        machine.Bus.Cassette.Play(tape);
        Type(machine, "CLOAD\r");
        RunUntil(machine, () => !machine.Bus.Cassette.MotorOn, seconds: 60, tape: MediaSpeed.Normal);
        machine.Run(Trs80Model3Timing.ClockHertz);
        Type(machine, "RUN\r");
        Screen(machine).Should().Contain("HI 42");

        // The reset button stops a running program each time it is pressed, though Level I's NMI handler does not
        // read port $E4.
        Type(machine, "NEW\r");
        Type(machine, "10 GOTO 10\r");
        for (int press = 1; press <= 2; press++)
        {
            Type(machine, "RUN\r");
            Screen(machine).Should().Contain("RUN");
            machine.Reset();
            machine.Run(Trs80Model3Timing.ClockHertz);

            // The handler clears the screen and BASIC prints READY afresh.
            Screen(machine).Should().NotContain("RUN", $"press {press} reached the NMI handler");
            Screen(machine).Should().Contain("READY");
        }
    }

    /// <summary>
    ///  Each DOS boots from its disk image in drive 0, takes the date and lists its directory. The images are in
    ///  <c>trs80-disks</c> (<see cref="TestMedia"/>); the test is inconclusive without one.
    /// </summary>
    /// <param name="variant">The model.</param>
    /// <param name="image">The image's file name.</param>
    /// <param name="ready">The DOS's prompt.</param>
    /// <param name="listed">A file its directory lists.</param>
    [TestMethod]
    [DataRow(Trs80Model3Variant.Model3, "TRSDOS13.dmk", "TRSDOS Ready", "MEMTEST/CMD")]
    [DataRow(Trs80Model3Variant.Model3, "LDOS513.dsk", "LDOS Ready", "ALEDIT/CMD")]
    [DataRow(Trs80Model3Variant.Model4, "TRSDOS60.dmk", "TRSDOS Ready", "REPAIR/CMD")]
    [DataRow(Trs80Model3Variant.Model4, "TRSDOS62.imd", "TRSDOS Ready", "REPAIR/CMD")]
    [DataRow(Trs80Model3Variant.Model4, "LSDOS63J.dsk", "LS-DOS Ready", "REPAIR/CMD")]
    [DataRow(Trs80Model3Variant.Model4P, "LSDOS63J.dsk", "LS-DOS Ready", "REPAIR/CMD")]
    [DataRow(Trs80Model3Variant.Model4P, "TRSDOS62.imd", "TRSDOS Ready", "REPAIR/CMD")]
    public void BootsItsDos(Trs80Model3Variant variant, string image, string ready, string listed)
    {
        string path = TestMedia.PathOf("trs80-disks", image);
        if (!File.Exists(path)) { Assert.Inconclusive($"{path} is missing."); }

        Trs80Model3Machine machine = Model3(variant, diskController: true);
        (FloppyDisk disk, string format) = Trs80DiskImage.Read(File.ReadAllBytes(path), Path.GetExtension(path));
        machine.Drives[0].Insert(disk, image, format);

        ShowsWithin(machine, "Date", seconds: 20);
        Type(machine, "11/14/86\r");
        Type(machine, "\r");
        ShowsWithin(machine, ready, seconds: 20);
        Type(machine, "DIR\r");
        ShowsWithin(machine, listed, seconds: 20);
    }

    /// <summary>
    ///  TRSDOS 6.0's disk, as DMK and as IMD, booted on the 4P as <see cref="BootsItsDos"/> boots the others, does not
    ///  show its date prompt within 20 seconds of the machine's time, so a <c>trsdos</c> target on the 4P takes TRSDOS
    ///  6.2's or LS-DOS 6.3's. No document the plans repository has says whether a real 4P boots it; if this fails
    ///  because it now boots, add its disks to the 4P's in <c>TrsdosEnvironment</c>. The test is inconclusive without
    ///  the image.
    /// </summary>
    /// <param name="image">The image's file name.</param>
    [TestMethod]
    [DataRow("TRSDOS60.dmk")]
    [DataRow("TRSDOS60.imd")]
    public void Model4PDoesNotBootTrsdos60(string image)
    {
        string path = TestMedia.PathOf("trs80-disks", image);
        if (!File.Exists(path)) { Assert.Inconclusive($"{path} is missing."); }

        Trs80Model3Machine machine = Model3(Trs80Model3Variant.Model4P, diskController: true);
        (FloppyDisk disk, string format) = Trs80DiskImage.Read(File.ReadAllBytes(path), Path.GetExtension(path));
        machine.Drives[0].Insert(disk, image, format);

        // The machine runs on to the end of its budget without the prompt, not stalled, which fails otherwise.
        Action boot = () => ShowsWithin(machine, "Date", seconds: 20);
        boot.Should().Throw<AssertFailedException>().WithMessage("*containing 'Date' was not reached within *");
    }

    /// <summary>
    ///  Each DOS writes a new file, <c>SAVED/CMD</c>: TRSDOS 1.3 and 6 and LS-DOS dump memory to it, and
    ///  SMAL-LDOS, which has no <c>DUMP</c>, copies a file to it. The host saves the disk to its image in its own
    ///  format, and the image boots in a new machine and lists the file. The images are in <c>trs80-disks</c>
    ///  (<see cref="TestMedia"/>), copied before they change; the test is inconclusive without one.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   TRSDOS 1.3's <c>DUMP</c> takes its addresses without TRSDOS 6's <c>X'...'</c>
    ///   (<see cref="Trsdos13DumpRejectsHexNotation"/>).
    ///  </para>
    /// </remarks>
    /// <param name="variant">The model.</param>
    /// <param name="image">The image's file name.</param>
    /// <param name="ready">The DOS's prompt.</param>
    /// <param name="command">The command that writes the file.</param>
    [TestMethod]
    [DataRow(Trs80Model3Variant.Model3, "TRSDOS13.dmk", "TRSDOS Ready", Dump13)]
    [DataRow(Trs80Model3Variant.Model3, "TRSDOS13.imd", "TRSDOS Ready", Dump13)]
    [DataRow(Trs80Model3Variant.Model3, "LDOS513.dsk", "LDOS Ready", "COPY ALEDIT/CMD TO SAVED/CMD")]
    [DataRow(Trs80Model3Variant.Model4, "TRSDOS60.dmk", "TRSDOS Ready", Dump)]
    [DataRow(Trs80Model3Variant.Model4, "TRSDOS60.imd", "TRSDOS Ready", Dump)]
    [DataRow(Trs80Model3Variant.Model4, "TRSDOS62.imd", "TRSDOS Ready", Dump)]
    [DataRow(Trs80Model3Variant.Model4, "LSDOS63J.dsk", "LS-DOS Ready", Dump)]
    public void DosSavesAFile(Trs80Model3Variant variant, string image, string ready, string command)
    {
        string source = TestMedia.PathOf("trs80-disks", image);
        if (!File.Exists(source)) { Assert.Inconclusive($"{source} is missing."); }

        string path = Path.Join(Path.GetTempPath(), $"retrocore-dos-{Guid.NewGuid():N}{Path.GetExtension(image)}");
        File.Copy(source, path);
        try
        {
            Trs80Model3Machine machine = Model3(variant, diskController: true);
            FloppyDrive drive = machine.Drives[0];
            FloppyMedia.Insert(drive, path, FloppyFamily.Trs80);
            string format = drive.Media?.Format ?? throw new InvalidOperationException("The drive is empty.");
            Boot(machine, ready, disk: MediaSpeed.Normal);
            Type(machine, command + "\r");
            machine.Run(Trs80Model3Timing.ClockHertz * 20UL);
            Type(machine, "DIR\r");
            string verb = command.Split(' ')[0];
            RunUntil(machine, () => Listed(machine, "SAVED", verb), seconds: 20, disk: MediaSpeed.Normal);
            drive.Media?.Changed.Should().BeTrue();

            JsonObject answer = MediaActions.Save(drive, []);
            answer.String("outcome").Should().Be("saved");
            Trs80DiskImage.Read(File.ReadAllBytes(path), Path.GetExtension(path)).Format.Should().Be(format);
            byte[] before = File.ReadAllBytes(source);
            byte[] after = File.ReadAllBytes(path);
            if (format == "DMK") { after.Length.Should().Be(before.Length, "the image keeps its tracks"); }
            if (format == "IMD")
            {
                int comment = Array.IndexOf(before, (byte)0x1A) + 1;
                after.AsSpan(0, comment).SequenceEqual(before.AsSpan(0, comment)).Should().BeTrue("the image keeps its comment");
            }

            Trs80Model3Machine again = Model3(variant, diskController: true);
            FloppyMedia.Insert(again.Drives[0], path, FloppyFamily.Trs80);
            Boot(again, ready, disk: MediaSpeed.Normal);
            Type(again, "DIR\r");
            ShowsWithin(again, "SAVED", seconds: 20, disk: MediaSpeed.Normal);
        }
        finally
        {
            File.Delete(path);
        }
    }

    /// <summary>
    ///  TRSDOS 1.3's <c>DUMP</c> takes its addresses as bare hexadecimal. Given TRSDOS 6's <c>X'7000'</c> it stops
    ///  with <c>ERROR 11</c>, which its manual lists as an illegal command parameter, and writes nothing. The image is
    ///  in <c>trs80-disks</c> (<see cref="TestMedia"/>); the test is inconclusive without it.
    /// </summary>
    [TestMethod]
    public void Trsdos13DumpRejectsHexNotation()
    {
        string path = TestMedia.PathOf("trs80-disks", "TRSDOS13.dmk");
        if (!File.Exists(path)) { Assert.Inconclusive($"{path} is missing."); }

        Trs80Model3Machine machine = Model3(Trs80Model3Variant.Model3, diskController: true);
        (FloppyDisk disk, string format) = Trs80DiskImage.Read(File.ReadAllBytes(path), Path.GetExtension(path));
        machine.Drives[0].Insert(disk, "TRSDOS13.dmk", format);
        Boot(machine, "TRSDOS Ready", disk: MediaSpeed.Normal);
        Type(machine, Dump + "\r");
        bool DumpRefused() => Text(machine).Contains("ERROR 11", StringComparison.Ordinal);
        RunUntil(machine, DumpRefused, seconds: 20, disk: MediaSpeed.Normal);
        (machine.Drives[0].Media?.Changed).Should().Be(expected: false, "nothing is written");
    }

    /// <summary>
    ///  Typed text comes out as written on the Model 4's DOSes, which start with caps lock off: an uppercase letter
    ///  with shift, a lowercase one without.
    /// </summary>
    /// <param name="variant">The model.</param>
    /// <param name="image">The image's file name.</param>
    /// <param name="ready">The DOS's prompt.</param>
    [TestMethod]
    [DataRow(Trs80Model3Variant.Model4, "TRSDOS60.dmk", "TRSDOS Ready")]
    [DataRow(Trs80Model3Variant.Model4, "TRSDOS62.imd", "TRSDOS Ready")]
    [DataRow(Trs80Model3Variant.Model4, "LSDOS63J.dsk", "LS-DOS Ready")]
    [DataRow(Trs80Model3Variant.Model4P, "LSDOS63J.dsk", "LS-DOS Ready")]
    public void DosShowsTypedCase(Trs80Model3Variant variant, string image, string ready)
    {
        string path = TestMedia.PathOf("trs80-disks", image);
        if (!File.Exists(path)) { Assert.Inconclusive($"{path} is missing."); }

        Trs80Model3Machine machine = Model3(variant, diskController: true);
        (FloppyDisk disk, string format) = Trs80DiskImage.Read(File.ReadAllBytes(path), Path.GetExtension(path));
        machine.Drives[0].Insert(disk, image, format);

        ShowsWithin(machine, "Date", seconds: 20);
        Type(machine, "11/14/86\r");
        Type(machine, "\r");
        ShowsWithin(machine, ready, seconds: 20);
        Type(machine, "Dir MixedCase");
        Text(machine).Should().Contain("Dir MixedCase");
    }

    /// <summary>
    ///  On Level II, whose exponent sign is the up arrow's code, a typed or pasted ^ raises to a power, as [ does.
    /// </summary>
    /// <param name="variant">The model.</param>
    [TestMethod]
    [DataRow(Trs80Model3Variant.Model3)]
    [DataRow(Trs80Model3Variant.Model4)]
    public void LevelTwoTakesTypedExponents(Trs80Model3Variant variant)
    {
        Trs80Model3Machine machine = Model3(variant);
        machine.Run(Trs80Model3Timing.ClockHertz);
        Type(machine, "\r");
        Type(machine, "\r");
        machine.Run(Trs80Model3Timing.ClockHertz * 2UL);
        Type(machine, "PRINT 2^3+1;2[4+1\r");
        Screen(machine).Should().Contain(" 9  17 ");
    }

    /// <summary>
    ///  On the Model 4's DOSes, which read the up arrow as a cursor key, ^ and the other characters that take CLEAR
    ///  reach BASIC as typed.
    /// </summary>
    /// <param name="variant">The model.</param>
    /// <param name="image">The image's file name.</param>
    /// <param name="ready">The DOS's prompt.</param>
    [TestMethod]
    [DataRow(Trs80Model3Variant.Model4, "TRSDOS60.dmk", "TRSDOS Ready")]
    [DataRow(Trs80Model3Variant.Model4, "TRSDOS62.imd", "TRSDOS Ready")]
    [DataRow(Trs80Model3Variant.Model4, "LSDOS63J.dsk", "LS-DOS Ready")]
    [DataRow(Trs80Model3Variant.Model4P, "LSDOS63J.dsk", "LS-DOS Ready")]
    public void DosBasicTakesTypedExponents(Trs80Model3Variant variant, string image, string ready)
    {
        string path = TestMedia.PathOf("trs80-disks", image);
        if (!File.Exists(path)) { Assert.Inconclusive($"{path} is missing."); }

        Trs80Model3Machine machine = Model3(variant, diskController: true);
        (FloppyDisk disk, string format) = Trs80DiskImage.Read(File.ReadAllBytes(path), Path.GetExtension(path));
        machine.Drives[0].Insert(disk, image, format);
        Boot(machine, ready);
        Type(machine, "BASIC\r");
        ShowsWithin(machine, "All rights reserved", seconds: 20);
        machine.Run(Trs80Model3Timing.ClockHertz * 4UL);
        Type(machine, "PRINT 2^3+1;\"[\\]^_{|}~\"\r");
        Text(machine).Should().Contain(" 9 [\\]^_{|}~");
    }

    /// <summary>
    ///  The 4P's boot ROM, with no disk in the drive, says so in English, German and French.
    /// </summary>
    [TestMethod]
    public void Model4PAsksForADisk()
    {
        Trs80Model3Machine machine = Model3(Trs80Model3Variant.Model4P);
        machine.Run(Trs80Model3Timing.ClockHertz * 8UL);
        Screen(machine).Should().Contain("The Floppy Disk Drive Is Not Ready");
    }

    /// <summary>
    ///  Each Model II boot ROM passes its tests, finds no hard disk and asks for a diskette. Versions 2 and 3 take
    ///  the hard disk board's port <c>$C2</c> reading zero as no board, as it does with none fitted.
    /// </summary>
    /// <param name="version">The boot ROM's version.</param>
    [TestMethod]
    [DataRow(1)]
    [DataRow(2)]
    [DataRow(3)]
    [DataRow(5)]
    public void Model2AsksForADiskette(int version)
    {
        string roms = Path.Join(AppContext.BaseDirectory, "Inputs", "Trs80");
        byte[] boot = Trs80SdkModules.AssembleModel2Boot(Path.Join(roms, "Model2Boot.asm"), version).Sections[0].Bytes.ToArray();
        byte[] characters = Trs80SdkModules.AssembleModel2CharacterGenerator(Path.Join(roms, "Model2CharacterGenerator.asm"))
            .Sections[0].Bytes.ToArray();

        Trs80Model2Machine machine = new(new Trs80Model2Configuration(), new Trs80Model2Roms(boot, characters));
        machine.Run(Trs80Model2Timing.ClockHertz * 3UL);
        string screen = new([.. Enumerable.Range(0, 80 * 24).Select(index => (char)(machine.Bus.Video.Read(index) & 0x7F))]);
        screen.Should().Contain("INSERT DISKETTE", $"version {version} boots from the floppy");
    }

    /// <summary>
    ///  TRSDOS 1.3 lists, runs and deletes files that Retrocore wrote on its disk, and Retrocore reads those it made.
    /// </summary>
    [TestMethod]
    public void Trsdos13UsesWhatIsWritten()
    {
        string path = TestMedia.PathOf("trs80-disks", "TRSDOS13.dmk");
        if (!File.Exists(path)) { Assert.Inconclusive($"{path} is missing."); }
        IEditableVolume volume = Open(File.ReadAllBytes(path));
        volume.List().Select(file => (file.Path, file.Length, file.Hidden)).Should().Equal(
            ("BASIC/CMD", 5120, true),
            ("CONVERT/CMD", 2560, true),
            ("XFERSYS/CMD", 1024, true),
            ("LPC/CMD", 256, false),
            ("MEMTEST/CMD", 2048, false),
            ("HERZ50/BLD", 40, false));

        volume.Space?.Free.Should().Be(166);
        VolumeCheck.Check(volume).Should().BeEmpty();

        // A program that shows a line, and data that takes more than one extent.
        byte[] program =
        [
            0x01, 0x18, 0x00, 0x70,                             // At $7000:
            0x21, 0x07, 0x70, 0xCD, 0x1B, 0x02, 0xC9,           // ld hl,text; call the ROM's $VDLINE; ret
            .. "WRITTEN HERE.."u8, 0x0D,
            0x02, 0x02, 0x00, 0x70                              // It starts at $7000.
        ];

        byte[] big = [.. Enumerable.Range(0, 30_000).Select(index => (byte)(index * 7 / 5))];
        volume = Open(volume.Write("SHOW/CMD", program));
        volume = Open(volume.Write("BIG/DAT", big));
        FloppyDisk disk = DmkFormat.Read(volume.Write("SMALL/DAT", new byte[300]));
        volume = Open(DmkFormat.Write(disk));

        Trs80Model3Machine machine = Model3(Trs80Model3Variant.Model3, diskController: true);
        machine.Drives[0].Insert(disk, "TRSDOS13.dmk", "DMK");
        Boot(machine, "TRSDOS Ready");
        Type(machine, "DIR\r");
        ShowsWithin(machine, "Free Granules", seconds: 10);
        Text(machine).Should().MatchRegex(@"SHOW/CMD +N\*X0 +256 +1 +1 +1 +30 ")
            .And.MatchRegex(@"BIG/DAT +N\*X0 +256 +118 +40 +2 +48 ")
            .And.MatchRegex(@"SMALL/DAT +N\*X0 +256 +2 +1 +1 +44 ")
            .And.Contain($"{volume.Space?.Free} Free Granules");

        Type(machine, "SHOW\r");
        ShowsWithin(machine, "WRITTEN HERE", seconds: 10);
        machine.Run(Trs80Model3Timing.ClockHertz * 4UL);
        Type(machine, "KILL BIG/DAT\r");
        ShowsWithin(machine, "Killing BIG/DAT", seconds: 10);
        machine.Run(Trs80Model3Timing.ClockHertz * 4UL);
        Type(machine, "CREATE MADE/DAT (REC=100,LRL=0)\r");
        machine.Run(Trs80Model3Timing.ClockHertz * 12UL);
        Type(machine, "DUMP ROM/CMD (START=7000,END=8234,TRA=7000)\r");
        machine.Run(Trs80Model3Timing.ClockHertz * 30UL);

        volume = Open(DmkFormat.Write(disk));
        VolumeCheck.Check(volume).Should().BeEmpty();
        volume.List().Select(file => file.Path).Should().NotContain("BIG/DAT");
        volume.List().Single(file => file.Path == "MADE/DAT").Length.Should().Be(25_600);
        volume.Read("SHOW/CMD").Should().Equal(program);
        byte[] dump = volume.Read("ROM/CMD");

        // The date, then 4,661 bytes in blocks of 254, and where they start, in two extents about SMALL/DAT. DUMP has the
        // directory count more than it writes, which DIR shows too.
        dump[..5].Should().Equal(0x05, 0x10, (byte)'R', (byte)'O', (byte)'M');
        dump.AsSpan().LastIndexOf((ReadOnlySpan<byte>)[0x02, 0x02, 0x00, 0x70]).Should().Be(18 + (18 * 258) + 4 + 89);
        volume.Read("SMALL/DAT").Should().Equal(new byte[300]);

        static IEditableVolume Open(byte[] image) => (IEditableVolume)MediaRecognizer.Read(image, ".dmk")[0].Volumes[0];
    }

    private static Trs80Model3Machine Model3(Trs80Model3Variant variant, bool? diskController = null)
    {
        string roms = Path.Join(AppContext.BaseDirectory, "Inputs", "Trs80");
        bool model4P = variant == Trs80Model3Variant.Model4P;
        byte[] system = (variant switch
        {
            Trs80Model3Variant.Model4P => Trs80SdkModules.AssembleModel4PBoot(Path.Join(roms, "Model4PBoot.asm")),
            Trs80Model3Variant.Model4 => Trs80SdkModules.AssembleModel3(Path.Join(roms, "Model3.asm"), 4),
            _ => Trs80SdkModules.AssembleModel3(Path.Join(roms, "Model3.asm"), 3)
        }).Sections[0].Bytes.ToArray();

        byte[] characters = Trs80SdkModules
            .AssembleModel3CharacterGenerator(Path.Join(roms, "Model3CharacterGenerator.asm"), model4P)
            .Sections[0].Bytes.ToArray();

        Trs80Model3Configuration configuration = new()
        {
            Variant = variant,
            RamKilobytes = Trs80Model3Configuration.DefaultRam(variant),
            DiskController = diskController ?? model4P
        };

        return new(configuration, new Trs80Model3Roms(system, characters));
    }

    // Whether a line other than the command's, which starts with its verb, shows the text.
    private static bool Listed(Trs80Model3Machine machine, string text, string verb) =>
        Text(machine).Split('\n').Any(line => line.Contains(text, StringComparison.Ordinal) && !line.Contains(verb, StringComparison.OrdinalIgnoreCase));

    // Boots a DOS from drive 0 to its prompt, giving it a date.
    private static void Boot(Trs80Model3Machine machine, string ready, MediaSpeed disk = MediaSpeed.Skip)
    {
        ShowsWithin(machine, "Date", seconds: 20, disk);
        Type(machine, "11/14/86\r");
        Type(machine, "\r");
        ShowsWithin(machine, ready, seconds: 20, disk);
    }

    // Types the keys, waits until the keyboard has pressed them all, then lets the ROM act on the last.
    private static void Type(Trs80Model3Machine machine, string text)
    {
        foreach (char character in text) { machine.Bus.Keyboard.Type((byte)character).Should().BeTrue(); }
        for (int ticks = 0; machine.Bus.Keyboard.IsTyping && ticks < 3000; ticks++)
        {
            machine.Run(Trs80Model3Timing.CyclesPerTick);
        }

        machine.Run(Trs80Model3Timing.ClockHertz);
    }

    // Runs in media batches until a condition holds, for at most some seconds of the machine's time.
    private static void RunUntil(
        Trs80Model3Machine machine,
        Func<bool> done,
        int seconds,
        MediaSpeed tape = MediaSpeed.Skip,
        MediaSpeed disk = MediaSpeed.Skip)
    {
        machine.Run(Trs80Model3Timing.CyclesPerTick * 3);
        Trs80Model3DebugTarget target = new(machine);
        MediaRun.Until(target, done, (ulong)target.ClockHertz * (ulong)seconds, "Model III media operation", tape, disk);
    }

    // Runs until the screen shows the text, for at most some seconds of the machine's time, then half a second more,
    // as a person reads a prompt before typing. A prompt is shown before its DOS reads the keyboard: TRSDOS 6 and
    // LS-DOS miss keys typed as soon as their date prompt appears.
    private static void ShowsWithin(Trs80Model3Machine machine, string text, int seconds, MediaSpeed disk = MediaSpeed.Skip)
    {
        Trs80Model3DebugTarget target = new(machine);
        MediaRun.Until(target, () => Text(machine).Contains(text, StringComparison.Ordinal),
            (ulong)target.ClockHertz * (ulong)seconds, $"Model III screen containing '{text}'", disk: disk);

        machine.Run((ulong)target.ClockHertz / 2);
    }

    // The screen as shown, 64x16 or 80x24, a line to a row.
    private static string Text(Trs80Model3Machine machine)
    {
        Trs80Model3Video video = machine.Bus.Video;
        int columns = video.Eighty ? 80 : 64;
        return string.Join('\n', Enumerable.Range(0, video.Rows)
            .Select(row => new string([.. Enumerable.Range(0, columns).Select(column => (char)(video.Displayed(row, column) & 0x7F))])));
    }

    // The interrupts the ROM's clock has counted: TICKIT counts down from 30 in each second at SECOND, MINUTE and HOUR.
    private static int ClockTicks(Trs80Model3Machine machine)
    {
        Trs80Model3Bus bus = machine.Bus;
        int seconds = bus.Peek(0x4217) + (60 * (bus.Peek(0x4218) + (60 * bus.Peek(0x4219))));
        return (seconds * 30) + 30 - bus.Peek(0x4216);
    }

    private static string Screen(Trs80Model3Machine machine) =>
        new([.. Enumerable.Range(0, 1024).Select(index => (char)machine.Bus.Video.Read(index))]);
}
