// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Coco;
using Retrocore.Media.Trs80;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  The Color Computer's cassette, joysticks, sound and cartridge port, driven through Color BASIC.
/// </summary>
[TestClass]
public class CocoPeripheralTests
{
    /// <summary>
    ///  CSAVE records a program that CLOAD reads back after NEW, through BASIC's own tape routines.
    /// </summary>
    [TestMethod]
    public void CassetteRoundTripsAProgram()
    {
        CocoMachine machine = Boot();
        CocoMachineTests.Type(machine, "10 print \"taped\"\r");
        CassetteImage tape = new();
        machine.Cassette.Record(tape, "test");
        CocoMachineTests.Type(machine, "csave \"prog\"\r");
        RunSeconds(machine, 8, MediaSpeed.Normal);
        tape.Bytes.Count.Should().BeGreaterThan(128 + 3 + 10, "the leader, header and program reached the tape");
        machine.Cassette.Eject();

        CocoMachineTests.Type(machine, "new\r");
        machine.Cassette.Play(tape, "test");
        CocoMachineTests.Type(machine, "cload\r");
        RunSeconds(machine, 8, MediaSpeed.Normal);
        CocoMachineTests.Type(machine, "run\r");
        CocoMachineTests.Screen(machine).Should().Contain("F PROG").And.Contain("TAPED");
    }

    /// <summary>
    ///  The machine loads what a changed tape has: a program that it saved, renamed, after a machine-language one that
    ///  was added and moved before it, and a listing in text.
    /// </summary>
    [TestMethod]
    public void LoadsAChangedTape()
    {
        CocoMachine machine = Boot();
        CocoMachineTests.Type(machine, "10 print \"taped\"\r");
        CassetteImage tape = new();
        machine.Cassette.Record(tape, "test");
        CocoMachineTests.Type(machine, "csave \"prog\"\r");
        RunSeconds(machine, 8, MediaSpeed.Normal);
        machine.Cassette.Eject();

        ITapeVolume volume = Tape([.. tape.Bytes]);
        volume.List().Select(file => (file.Name, file.Type, file.Problem)).Should().Equal(("PROG", "BASIC", null));
        volume = Tape(volume.Rename("PROG", "OTHER"));
        volume = Tape(volume.Write("CODE", [0, 0, 3, 0x30, 0, 7, 8, 9, 0xFF, 0, 0, 0x30, 0]));
        volume = Tape(volume.Move("CODE", 0));
        byte[] changed = volume.Write("LISTING", "10 PRINT \"LISTED\"\r"u8, new("BASIC ASCII"));
        Tape(changed).List().Select(file => file.Name).Should().Equal("CODE", "OTHER", "LISTING");

        machine.Cassette.Play(new CassetteImage(changed), "test");
        CocoMachineTests.Type(machine, "cloadm\r");
        RunSeconds(machine, 8, MediaSpeed.Normal);
        CocoMachineTests.Screen(machine).Should().Contain("F CODE").And.NotContain("ERROR");
        Enumerable.Range(0x3000, 3).Select(address => machine.Bus.Peek((ushort)address)).Should().Equal(7, 8, 9);

        CocoMachineTests.Type(machine, "cload \"other\"\r");
        RunSeconds(machine, 8, MediaSpeed.Normal);
        CocoMachineTests.Type(machine, "run\r");
        CocoMachineTests.Screen(machine).Should().Contain("F OTHER").And.Contain("TAPED");

        CocoMachineTests.Type(machine, "cload\r");
        RunSeconds(machine, 10, MediaSpeed.Normal);
        CocoMachineTests.Type(machine, "run\r");
        CocoMachineTests.Screen(machine).Should().Contain("F LISTING").And.Contain("LISTED");
    }

    private static ITapeVolume Tape(byte[] tape) =>
        MediaRecognizer.Read(tape, "cas").Single().Volumes.Should().ContainSingle().Which.Should().BeAssignableTo<ITapeVolume>().Subject;

    /// <summary>
    ///  CLOADM reads a tape whose blocks hold <c>$55</c> bytes, alone, in a run of 40 and before a <c>$3C</c>: the
    ///  player puts its silence only before a leader between blocks, never inside one, where it would cut the block's
    ///  bits apart.
    /// </summary>
    [TestMethod]
    public void CloadmReadsBlocksThatHoldLeaderBytes()
    {
        byte[] program = [0x55, 1, 0x55, 0x55, 0x3C, .. Enumerable.Repeat((byte)0x55, 40), 0x3C, 0x55, .. "UNUSUAL"u8];
        CocoMachine machine = Boot();
        machine.Cassette.Play(new CassetteImage(CocoTape.Write("U55", 0x3000, program, 0x3000)), "test");
        CocoMachineTests.Type(machine, "cloadm\r");
        RunSeconds(machine, 8, MediaSpeed.Normal);
        CocoMachineTests.Screen(machine).Should().Contain("F U55").And.NotContain("IO ERROR");
        Enumerable.Range(0, program.Length).Select(offset => machine.Bus.Peek((ushort)(0x3000 + offset))).Should().Equal(program);
    }

    /// <summary>
    ///  CLOADM reads a tape whose leaders were cut short, as many <c>.cas</c> files' are: the player plays whole ones
    ///  where Color BASIC writes them.
    /// </summary>
    /// <param name="first">The <c>$55</c> bytes left before the name block.</param>
    /// <param name="second">
    ///  Those left before the data, with the name block's trailer; with none, the trailer is gone too.
    /// </param>
    [TestMethod]
    [DataRow(15, 1)]
    [DataRow(1, 20)]
    [DataRow(0, 32)]
    [DataRow(128, 33)]
    [DataRow(40, 50)]
    [DataRow(1, 0)]
    public void CloadmReadsATapeWithItsLeadersCutShort(int first, int second)
    {
        byte[] program = [.. Enumerable.Range(0, 300).Select(at => (byte)(at * 7))];
        ReadOnlySpan<byte> whole = CocoTape.Write("CUT", 0x3000, program, 0x3000);

        // The leader, then the name block of 3 bytes, 15 and a checksum, then its trailer and the second leader.
        ReadOnlySpan<byte> name = whole[129..][..19];
        int data = 129 + 19 + 130;
        whole[data].Should().Be(0x3C);
        byte[] leader = [.. Enumerable.Repeat((byte)0x55, 128)];
        CocoMachine machine = Boot();
        machine.Cassette.Play(new CassetteImage([.. leader[..first], .. name, .. leader[..second], .. whole[data..]]), "test");
        CocoMachineTests.Type(machine, "cloadm\r");
        RunSeconds(machine, 8, MediaSpeed.Normal);
        CocoMachineTests.Screen(machine).Should().ContainEquivalentOf("F CUT").And.NotContain("IO ERROR");
        Enumerable.Range(0, program.Length).Select(offset => machine.Bus.Peek((ushort)(0x3000 + offset))).Should().Equal(program);
    }

    /// <summary>
    ///  JOYSTK reads each axis through the DAC and comparator.
    /// </summary>
    [TestMethod]
    public void JoystickReadsThroughTheComparator()
    {
        CocoMachine machine = Boot();
        machine.Bus.Joysticks.Set(left: false, 10, 50);
        machine.Bus.Joysticks.Set(left: true, 63, 0);
        CocoMachineTests.Type(machine, "print joystk(0);joystk(1);joystk(2);joystk(3)\r");
        CocoMachineTests.Screen(machine).Should().Contain(" 10  50  63  0 ");
    }

    /// <summary>
    ///  A joystick button pulls PIA 0's PA0 low, as the keyboard's rows do; a program sees it while it is held.
    /// </summary>
    [TestMethod]
    public void JoystickButtonPullsPortALow()
    {
        CocoMachine machine = Boot();
        CocoMachineTests.Type(machine, "10 poke 1024,peek(65280) and 3:goto 10\rrun\r");
        machine.Bus.Peek(0x0400).Should().Be(3);
        machine.Bus.Joysticks.SetButton(left: false, second: false, pressed: true);
        RunSeconds(machine, 0.2);
        machine.Bus.Peek(0x0400).Should().Be(2);
    }

    /// <summary>
    ///  SOUND plays a tone through the DAC.
    /// </summary>
    [TestMethod]
    public void SoundPlaysThroughTheDac()
    {
        CocoMachine machine = Boot();
        PeakAudioSink sink = new();
        machine.Bus.Audio.Sink = sink;
        CocoMachineTests.Type(machine, "sound 100,10\r");
        machine.Bus.Audio.Flush();
        sink.Peak.Should().BeGreaterThan(0.2f);
    }

    /// <summary>
    ///  A ROM pack ties CART to Q, so Color BASIC's FIRQ handler starts it at <c>$C000</c>.
    /// </summary>
    [TestMethod]
    public void CartridgeStartsItself()
    {
        // $C000: LDA #$2A (an inverse * glyph), STA $0400, BRA *.
        byte[] rom = [0x86, 0x2A, 0xB7, 0x04, 0x00, 0x20, 0xFE];
        CocoMachine machine = CocoMachineTests.Create(CocoModel.Coco2, 12, 11, 64);
        machine.Bus.Cartridge = new(rom);

        // The FIRQ handler waits about a second, then initializes again before it jumps.
        RunSeconds(machine, 4);
        machine.Bus.Peek(0x0400).Should().Be(0x2A);
        machine.Processor.Registers.PC.Should().BeInRange(0xC005, 0xC006);
    }

    private static CocoMachine Boot()
    {
        CocoMachine machine = CocoMachineTests.Create(CocoModel.Coco2, 12, 11, 64);
        RunSeconds(machine, 2);
        return machine;
    }

    private static void RunSeconds(CocoMachine machine, double seconds) =>
        machine.Run((ulong)(seconds * CocoTiming.ClockHertz));

    private static void RunSeconds(CocoMachine machine, double seconds, MediaSpeed tape)
    {
        CocoDebugTarget target = new(machine);
        ulong start = target.CycleCount;
        ulong cycles = (ulong)(seconds * CocoTiming.ClockHertz);
        MediaRun.Until(target, () => target.CycleCount - start >= cycles, cycles, "CoCo cassette fidelity", tape: tape);
    }
}
