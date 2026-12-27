// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Machines.Msx;
using Retrocore.Media;
using Retrocore.Media.Trs80;

namespace Retrocore.Tests;

/// <summary>
///  The MSX's cassette, without its ROM: the signal a <c>.cas</c> tape plays, and what is made of one recorded.
/// </summary>
[TestClass]
public class MsxCassetteTests
{
    /// <summary>
    ///  A file's name block plays the long header, 16,000 cycles of 2400 Hz, and its first byte's 11 bits.
    /// </summary>
    [TestMethod]
    public void NameBlockHasLongHeader()
    {
        MsxTapeSignal signal = new(new CassetteImage([.. MsxTapeSignal.Marker, .. Name(0xD3)]));
        for (int half = 0; half < 2 * MsxTapeSignal.LongHeader; half++) { signal.Next().Should().Be(1); }

        // 0, then $D3 from its bit 0, then two 1s; a 0 is two long halves and a 1 four short ones.
        foreach (int bit in (int[])[0, 1, 1, 0, 0, 1, 0, 1, 1, 1, 1])
        {
            for (int half = bit == 0 ? 2 : 4; half > 0; half--) { signal.Next().Should().Be(bit == 0 ? 2 : 1); }
        }
    }

    /// <summary>
    ///  Any other block has the short header, and what is before the first marker doesn't play.
    /// </summary>
    [TestMethod]
    public void OtherBlockHasShortHeader()
    {
        MsxTapeSignal signal = new(new CassetteImage([.. new byte[8], .. MsxTapeSignal.Marker, 0x00]));
        for (int half = 0; half < 2 * MsxTapeSignal.ShortHeader; half++) { signal.Next().Should().Be(1); }
        for (int half = 0; half < 18; half++) { signal.Next().Should().Be(2); }
        for (int half = 0; half < 8; half++) { signal.Next().Should().Be(1); }
        signal.Next().Should().Be(0, "the tape is over");
        new MsxTapeSignal(new CassetteImage(new byte[20])).Next().Should().Be(0, "there is no block");
    }

    /// <summary>
    ///  A tape played into another recorder at either rate makes the same tape, its blocks at multiples of eight.
    /// </summary>
    /// <param name="cycle">The T-states of a half cycle of a 1: 1200 or 2400 baud.</param>
    [TestMethod]
    [DataRow(746)]
    [DataRow(373)]
    public void RecordingMakesTheBlocks(int cycle)
    {
        byte[] tape = [.. MsxTapeSignal.Marker, .. Name(0xD0), .. MsxTapeSignal.Marker, 0x00, 0xFF, 0x55, 0xAA, 0x80];
        MsxTapeSignal signal = new(new CassetteImage(tape));
        CassetteImage recorded = new();
        MsxCassette recorder = new();
        recorder.Record(recorded);
        bool high = true;
        for (int half = signal.Next(); half != 0; half = signal.Next())
        {
            high = !high;
            for (int time = 0; time < half * cycle; time++) { recorder.Tick(high); }
        }

        recorded.ToArray().Should().Equal(tape);
        recorded.IsDirty.Should().BeTrue();
    }

    /// <summary>
    ///  A tape starts with a header's cycle, low and then high, half a cycle of 2400 Hz each, and past its end the
    ///  input rests low.
    /// </summary>
    [TestMethod]
    public void TapeStartsLow()
    {
        MsxCassette recorder = new();
        recorder.Play(new CassetteImage([.. MsxTapeSignal.Marker, 0x00]));
        for (int time = 0; time < 745; time++)
        {
            recorder.Tick(output: false);
            recorder.Input.Should().BeFalse();
        }

        for (int time = 0; time < 5; time++) { recorder.Tick(output: false); }
        recorder.Input.Should().BeTrue();
        while (!recorder.AtEnd) { recorder.Tick(output: false); }
        recorder.Input.Should().BeFalse();
    }

    /// <summary>
    ///  The tape moves only while the 8255 runs the motor, and a recording gives its samples' levels.
    /// </summary>
    [TestMethod]
    public void MotorMovesTheTape()
    {
        MsxMachine machine = new(new(new byte[MsxRoms.BiosSize]));
        MsxCassetteDrive drive = machine.Bus.CassetteDrive;
        byte[] wave = WaveFile.Create(44_100, 44_100);
        for (int frame = 0; frame < 44_100; frame++)
        {
            WaveFile.Put(wave, frame, (short)(frame / 10 % 2 == 0 ? 16_000 : -16_000));
        }

        drive.Play(new WaveTape(wave), "tone.wav");
        machine.Run(10_000);
        drive.Transport.Position.Should().Be(0);
        drive.Activity.Should().Be(DeviceActivity.Idle);

        machine.Bus.Out(0xAB, 0x82);
        int edges = 0;
        bool last = machine.Bus.Cassette.Input;
        for (int cycle = 0; cycle < MsxTiming.ClockHertz / 10; cycle++)
        {
            machine.StepCycle();
            if (machine.Bus.Cassette.Input != last) { edges++; }
            last = machine.Bus.Cassette.Input;
        }

        edges.Should().BeInRange(430, 442, "a tenth of a second of 2205 Hz, once the comparator settles");
        drive.Transport.Position.Should().BeInRange(4_409, 4_410);
        drive.Activity.Should().Be(DeviceActivity.Reading);
        (drive.Media?.WriteProtected).Should().BeTrue();
        drive.Eject().Should().BeOfType<WaveTape>();
        drive.Media.Should().BeNull();
    }

    /// <summary>
    ///  Loading a tape after the motor was already switched on starts it on the next clock.
    /// </summary>
    /// <param name="enhanced">Whether to use an MSX2+ instead of a first-generation MSX.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void LoadingATapeStartsAnAlreadyRunningMotor(bool enhanced)
    {
        MsxMachine machine = WakeTestMachine(enhanced);
        machine.Bus.Out(0xAB, 0x82);
        machine.Run(10_000);
        MsxCassette cassette = machine.Bus.Cassette;
        cassette.Play(new CassetteImage([.. MsxTapeSignal.Marker, 0x00]));
        machine.Run(745);
        cassette.Input.Should().BeFalse();
        machine.Run(5);
        cassette.Input.Should().BeTrue();
    }

    /// <summary>
    ///  Loading a sampled tape starts its divider even when the motor was already on.
    /// </summary>
    /// <param name="enhanced">Whether to use an MSX2+ instead of a first-generation MSX.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void LoadingAWaveStartsAnAlreadyRunningMotor(bool enhanced)
    {
        MsxMachine machine = WakeTestMachine(enhanced);
        machine.Bus.Out(0xAB, 0x82);
        machine.Run(100);
        MsxCassette cassette = machine.Bus.Cassette;
        cassette.Play(new WaveTape(WaveFile.Create(4, 44_100)));
        machine.Run(81);
        cassette.Position.Should().Be(0);
        machine.StepCycle();
        cassette.Position.Should().Be(1);
    }

    /// <summary>
    ///  Starting a recording with the motor already on hears the very first cycles.
    /// </summary>
    /// <param name="enhanced">Whether to use an MSX2+ instead of a first-generation MSX.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void RecordingStartsWithTheMotorAlreadyRunning(bool enhanced)
    {
        MsxMachine machine = WakeTestMachine(enhanced);
        machine.Bus.Out(0xAB, 0x82);
        machine.Run(100);
        CassetteImage tape = new();
        machine.Bus.Cassette.Record(tape);
        for (int cycle = 0; cycle < MsxTapeListener.HeaderCycles; cycle++) { Pulse(8); }
        for (int cycle = 0; cycle < 9; cycle++) { Pulse(16); }
        byte[] expected = [.. MsxTapeSignal.Marker, 0];
        tape.ToArray().Should().Equal(expected);

        void Pulse(ulong clocks)
        {
            machine.Bus.Out(0xAA, 0x20);
            machine.Run(clocks - 1);
            machine.Bus.Out(0xAA, 0);
            machine.StepCycle();
        }
    }

    private static MsxMachine WakeTestMachine(bool enhanced) =>
        enhanced ? MsxMachine.CreateFsA1wx(FsA1wxMachineTests.Roms()) : new(new(new byte[MsxRoms.BiosSize]));

    private static byte[] Name(byte type) => [.. Enumerable.Repeat(type, 10), .. "TEST  "u8];
}
