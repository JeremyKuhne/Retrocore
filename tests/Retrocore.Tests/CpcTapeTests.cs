// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Cpc;
using Retrocore.Machines.Devices;
using Retrocore.Media;
using Retrocore.Media.Sinclair;

namespace Retrocore.Tests;

/// <summary>
///  The CPC's cassette recorder: the motor, tapes that play and stop, and records heard and written.
/// </summary>
[TestClass]
public class CpcTapeTests
{
    private const ushort PpiControl = 0xF700;
    private const ulong BlankTape = CpcCassette.MillisecondsBefore * 4000;

    /// <summary>
    ///  The tape moves while the computer has the motor on, and is where it was when the motor starts again.
    /// </summary>
    [TestMethod]
    public void MotorMovesTheTape()
    {
        CpcMachine machine = Machine();
        CpcCassetteDrive drive = machine.Bus.CassetteDrive;

        // 3,500 pulses of a millisecond.
        drive.Play(Tape([0x12, 0xAC, 0x0D, 0xAC, 0x0D]), "tone.cdt");
        drive.Media.Should().Be(new MediaState("tone.cdt", "CDT", WriteProtected: true, Changed: false));
        machine.Run(4000);
        drive.Activity.Should().Be(DeviceActivity.Idle);
        SetMotor(machine, on: true);
        machine.Run(BlankTape);
        machine.Bus.Cassette.Input.Should().BeFalse();
        machine.Run(4000 + 100);
        drive.Activity.Should().Be(DeviceActivity.Reading);
        machine.Bus.Cassette.Input.Should().BeTrue("the second pulse plays");
        SetMotor(machine, on: false);
        machine.Run(40_000);
        drive.Activity.Should().Be(DeviceActivity.Idle);
        bool level = machine.Bus.Cassette.Input;
        machine.Run(4000);
        machine.Bus.Cassette.Input.Should().Be(level);
        SetMotor(machine, on: true);
        machine.Run(4000);
        machine.Bus.Cassette.Input.Should().Be(!level);
        drive.Eject().Should().BeOfType<SpectrumTape>();
        drive.Media.Should().BeNull();
        drive.Activity.Should().Be(DeviceActivity.Idle);
    }

    /// <summary>
    ///  A tape plays on through a block that tells the player to stop, and past the moment for which the firmware's
    ///  interrupt lets go of the motor.
    /// </summary>
    [TestMethod]
    public void TapeGoesOn()
    {
        CpcMachine machine = Machine();
        CpcCassette cassette = machine.Bus.Cassette;
        machine.Bus.CassetteDrive.Play(Tape([0x2A, 0, 0, 0, 0], [0x20, 0, 0], [0x12, 0xAC, 0x0D, 4, 0]), "stop.cdt");
        SetMotor(machine, on: true);
        machine.Run(BlankTape + 8000);
        cassette.IsMoving.Should().BeTrue();
        SetMotor(machine, on: false);
        machine.Run(400);
        cassette.IsMoving.Should().BeTrue();
        SetMotor(machine, on: true);
        machine.Run(40_000);
        cassette.AtEnd.Should().BeTrue();
        cassette.IsMoving.Should().BeFalse();
    }

    /// <summary>
    ///  A record is heard as it plays, at the speeds that the firmware can write: its leader, a last byte that isn't
    ///  whole, and the silence before it.
    /// </summary>
    /// <param name="zero">A 0's pulse in microseconds.</param>
    [TestMethod]
    [DataRow(130)]
    [DataRow(167)]
    [DataRow(333)]
    [DataRow(480)]
    public void ListenerHearsRecords(int zero)
    {
        ushort half = (ushort)Math.Round(zero * 3.5);
        ushort one = (ushort)(half * 2);
        SpectrumTapeTiming timing = new(one, half, half, half, one, 4096);
        SpectrumTape tape = new();
        tape.AppendPause(500);
        tape.Append([0x2C, 0x00, 0xFF, 0x55], lastBits: 8, timing);
        tape.AppendPause(20);
        tape.Append([0x16, 0xA0], lastBits: 3, timing);

        SpectrumTape recorded = new();
        CpcTapeListener listener = new(recorded);
        double left = 0;
        foreach ((bool level, int length) in new SpectrumTapeSignal(tape).Play())
        {
            for (left += length * 4.0 / 3.5; left >= 1; left--) { listener.Tick(level); }
        }

        listener.End();
        recorded.Blocks.Select(block => block.Span[0]).Should().Equal([0x20, 0x11, 0x20, 0x11]);
        BitConverter.ToUInt16(recorded.Blocks[0].Span[1..]).Should().BeCloseTo(500, 1);
        BitConverter.ToUInt16(recorded.Blocks[2].Span[1..]).Should().BeCloseTo(20, 1);
        for (int block = 1; block < 4; block += 2)
        {
            ReadOnlySpan<byte> expected = tape.Blocks[block].Span;
            ReadOnlySpan<byte> actual = recorded.Blocks[block].Span;
            for (int word = 1; word < 11; word += 2)
            {
                BitConverter.ToUInt16(actual[word..]).Should().BeCloseTo(BitConverter.ToUInt16(expected[word..]), 1);
            }

            actual[11..].ToArray().Should().Equal(expected[11..].ToArray());
        }

        recorded.IsDirty.Should().BeTrue();
    }

    /// <summary>
    ///  A write-protected tape isn't recorded on, and one with a CSW recording isn't played.
    /// </summary>
    [TestMethod]
    public void TapesThatAreRefused()
    {
        CpcCassetteDrive drive = Machine().Bus.CassetteDrive;
        SpectrumTape tape = new() { IsWriteProtected = true };
        ((Action)(() => drive.Record(tape, "a.cdt"))).Should().Throw<InvalidOperationException>();
        ((Action)(() => tape.AppendPause(1))).Should().Throw<InvalidOperationException>();
        SpectrumTape csw = Tape([0x18, 10, 0, 0, 0, 0, 0, 0x44, 0xAC, 0, 1, 0, 0, 0, 0]);
        ((Action)(() => drive.Play(csw, "a.cdt"))).Should().Throw<InvalidDataException>();
        drive.Media.Should().BeNull();
    }

    /// <summary>
    ///  A <c>.cdt</c> image is a <c>.tzx</c> one by another name, which its codec keeps.
    /// </summary>
    [TestMethod]
    public void CdtIsTzx()
    {
        SpectrumTape tape = Tape([0x20, 1, 0]);
        SpectrumTapeCodec codec = SpectrumTapeCodec.For(".cdt");
        codec.Format.Should().Be(SpectrumTapeCodec.Cdt);
        codec.Encode(tape.Snapshot()).Bytes.Should().Equal(tape.ToTzx());
        SpectrumTapeCodec.For("CDT").Format.Should().Be(SpectrumTapeCodec.Cdt);
        SpectrumTapeCodec.For(".tap").Format.Should().Be(SpectrumTapeCodec.Tap);
        SpectrumTapeCodec.For(".tzx").Format.Should().Be(SpectrumTapeCodec.Tzx);
    }

    /// <summary>
    ///  BASIC saves a program on a tape, at either of its speeds, that it loads and runs from the tape and from its
    ///  sound.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="speed">What <c>SPEED WRITE</c> sets.</param>
    /// <param name="sound">Whether it is loaded from a <c>.wav</c> recording.</param>
    [TestMethod]
    [DataRow(CpcModel.Cpc464, 0, false)]
    [DataRow(CpcModel.Cpc464, 1, true)]
    [DataRow(CpcModel.Cpc6128, 1, false)]
    public void BasicSavesAndRuns(CpcModel model, int speed, bool sound)
    {
        CpcMachine machine = CpcSoftwareTests.Start(model);
        SpectrumTape tape = new();
        machine.Bus.CassetteDrive.Record(tape, "new.cdt");
        string choose = model == CpcModel.Cpc464 ? "" : "|tape\r";
        CpcSoftwareTests.Type(machine, $"{choose}10 print 6*7\rspeed write {speed}\rsave\"t\"\r", seconds: 1);

        // "Press REC and PLAY then any key:".
        CpcSoftwareTests.Type(machine, " ", seconds: 20);
        tape.Blocks.Count(block => block.Span[0] == 0x11).Should().Be(2, "there are a header and the data");

        // Each is the leader, the sync byte, 256 bytes with their CRC, and 32 1 bits.
        foreach (ReadOnlyMemory<byte> block in tape.Blocks.Where(block => block.Span[0] == 0x11))
        {
            block.Length.Should().Be(0x13 + 1 + 256 + 2 + 4);
            block.Span[0x0D].Should().Be(8);
            block.Span[^4..].ToArray().Should().Equal(0xFF, 0xFF, 0xFF, 0xFF);
        }

        machine.Bus.Cassette.IsMoving.Should().BeFalse();

        machine = CpcSoftwareTests.Start(model);
        if (sound) { machine.Bus.CassetteDrive.Play(new WaveTape(SpectrumTapeTests.Sound(tape)), "t.wav"); }
        else { machine.Bus.CassetteDrive.Play(tape, "new.cdt"); }
        CpcSoftwareTests.Type(machine, $"{choose}run\"\"\r", seconds: 1);

        // "Press PLAY then any key:".
        CpcSoftwareTests.Type(machine, " ", seconds: 20);
        CpcSoftwareTests.Screen(machine).Should().ContainInOrder("Loading T block 1", " 42", "Ready");
    }

    private static CpcMachine Machine()
    {
        // JR to itself.
        byte[] system = new byte[2 * CpcRoms.RomSize];
        system[0] = 0x18;
        system[1] = 0xFE;
        return new(CpcModel.Cpc464, new(system));
    }

    // Makes port C an output, and sets or clears its bit 4 by itself.
    private static void SetMotor(CpcMachine machine, bool on)
    {
        if (!machine.Bus.IsTapeMotorOn && on) { machine.Bus.Out(PpiControl, 0x82); }
        machine.Bus.Out(PpiControl, (byte)(on ? 0x09 : 0x08));
    }

    private static SpectrumTape Tape(params byte[][] blocks) => SpectrumTape.FromTzx(
        [.. "ZXTape!"u8, 0x1A, 1, 20, .. blocks.SelectMany(block => block)]);
}
