// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Ti99;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  The cassette interface on the 9901's P6-P9 and P11 [3 A.5] [5 p. 409] [8, sheet 3].
/// </summary>
[TestClass]
public class Ti99CassetteTests
{
    // A CRU bit's select for a port: P0 is bit 16.
    private const int PortBit = 16;

    /// <summary>
    ///  A motor runs while its port is an output driven high; a port that is still an input stops it. The audio gate
    ///  and the motors follow bits 22-24.
    /// </summary>
    [TestMethod]
    public void FollowsTheMotorAndGateBits()
    {
        Tms9901 psi = new();
        Ti99Cassette cassette = new();
        cassette.Sample(psi);
        cassette.Cs1Motor.Should().BeFalse("after a reset every port is an input");

        psi.WriteBit(PortBit + Ti99Cassette.Cs1MotorPort, value: true);
        psi.WriteBit(PortBit + Ti99Cassette.Cs2MotorPort, value: false);
        psi.WriteBit(PortBit + Ti99Cassette.AudioGatePort, value: true);
        cassette.Sample(psi);
        cassette.Cs1Motor.Should().BeTrue();
        cassette.Cs2Motor.Should().BeFalse();
        cassette.AudioGate.Should().BeTrue();
        cassette.Heard.Should().Be(0, "no recording plays");
    }

    /// <summary>
    ///  What CS1 records of the tape output plays back through the comparator onto bit 27 at the same times, and the
    ///  tape moves only while its motor runs.
    /// </summary>
    [TestMethod]
    public void RecordsAndPlaysTheTapeSignal()
    {
        Tms9901 psi = new();
        Ti99Cassette cassette = new();
        LevelTape recording = new();
        cassette.Cs1.Record(recording);
        psi.WriteBit(PortBit + Ti99Cassette.Cs1MotorPort, value: true);

        // A square wave of 1 ms high, 1 ms low, for 20 ms, in steps of 30 clocks.
        const int Step = 30;
        const int HalfCycle = 3_000;
        for (long clocks = 0; clocks < 60_000; clocks += Step)
        {
            psi.WriteBit(PortBit + Ti99Cassette.OutputPort, clocks / HalfCycle % 2 == 0);
            cassette.Advance(Step, psi);
        }

        // With the motor stopped, nothing more is recorded.
        psi.WriteBit(PortBit + Ti99Cassette.Cs1MotorPort, value: false);
        cassette.Advance(Step, psi);
        cassette.Advance(30_000, psi);
        long recorded = cassette.Cs1.Position;
        recorded.Should().BeInRange(881, 883, "20 ms at 44.1 kHz");

        recording.Frames.Should().Be(recorded);
        recording.IsDirty.Should().BeTrue();

        // Played back from the .wav file it saves as, through the comparator.
        LevelTape tape = LevelTape.FromWave(recording.ToWave());
        tape.SampleRate.Should().Be(LevelTape.RecordingRate);
        tape.Frames.Should().Be(recorded);
        cassette.Cs2.Play(tape);
        cassette.Cs2.Mode.Should().Be(TapeMode.Playing);

        psi.WriteBit(PortBit + Ti99Cassette.Cs2MotorPort, value: true);
        psi.WriteBit(PortBit + Ti99Cassette.AudioGatePort, value: true);
        cassette.Sample(psi);

        // The tape waits with PLAY up, still at its start, until the console reads the input with the motor running.
        cassette.Advance(30_000, psi);
        cassette.Cs2.PlayDown.Should().BeFalse();
        cassette.Cs2.Position.Should().Be(0);
        cassette.Heard.Should().Be(0, "nothing plays yet");
        cassette.InputRead(psi);
        cassette.Cs2.PlayDown.Should().BeTrue();
        List<bool> levels = [];
        for (long clocks = 0; clocks < 54_000; clocks += Step)
        {
            cassette.Advance(Step, psi);
            levels.Add(psi.ReadBit(PortBit + Ti99Cassette.InputPort));
            cassette.Heard.Should().Be(cassette.Input ? 0.25f : -0.25f);
        }

        // The comparator passes the edges, a millisecond (100 steps) apart, to within a sample (68 clocks) and the
        // step it lands in either way. The comparator starts low, so the recording's first high half cycle makes no
        // edge: about 16 come, at 2-17 ms. At the first the hysteresis is still rising to follow the signal's peak, so
        // spacing is checked from the second.
        List<int> edges = [.. Enumerable.Range(1, levels.Count - 1).Where(i => levels[i] != levels[i - 1])];
        edges.Count.Should().BeInRange(15, 17, "about 16 edges come, at 2-17 ms");
        for (int i = 2; i < edges.Count; i++)
        {
            (edges[i] - edges[i - 1]).Should().BeInRange(97, 103);
        }

        // Stopping CS2's motor stops the tape where it is; the input then rests high.
        long position = cassette.Cs2.Position;
        psi.WriteBit(PortBit + Ti99Cassette.Cs2MotorPort, value: false);
        cassette.Advance(Step, psi);
        cassette.Advance(30_000, psi);
        cassette.Cs2.Position.Should().BeInRange(position, position + 1);
        cassette.Input.Should().BeTrue();
        cassette.Heard.Should().Be(0);

        // Past its end the tape rests high.
        psi.WriteBit(PortBit + Ti99Cassette.Cs2MotorPort, value: true);
        cassette.Advance(Step, psi);
        cassette.Advance(300_000, psi);
        cassette.Cs2.AtEnd.Should().BeTrue();
        cassette.Input.Should().BeTrue();
    }

    /// <summary>
    ///  A tape's snapshot keeps its rate, samples, levels and whether it is exact; bits past its end are dropped, and an
    ///  image that does not hold a tape is refused.
    /// </summary>
    [TestMethod]
    public void TapesComeBackFromTheirSnapshots()
    {
        LevelTape recorded = new();
        recorded.Append(70, high: true);
        recorded.Append(3, high: false);
        recorded.IsExact.Should().BeTrue();
        byte[] image = recorded.Snapshot().Image.ToArray();
        image.Length.Should().Be(16 + 16, "a 16-byte header, then two words for 73 samples");

        LevelTape back = LevelTape.FromSnapshot(image);
        back.Frames.Should().Be(73);
        back.SampleRate.Should().Be(LevelTape.RecordingRate);
        back.IsExact.Should().BeTrue();
        Enumerable.Range(0, 73).Select(frame => back.Level(frame)).Should().Equal(
            Enumerable.Range(0, 73).Select(frame => frame < 70));

        // A stray bit past the end is dropped, so recording on adds only its own samples.
        image[16 + 8 + 1] |= 0xFE;
        LevelTape stray = LevelTape.FromSnapshot(image);
        stray.Append(1, high: false);
        stray.Level(73).Should().BeFalse();

        LevelTape played = LevelTape.FromWave(WaveFile.Create(samples: 10, rate: 22_050));
        played.IsExact.Should().BeFalse("its levels stand for the recording's samples");
        LevelTape.FromSnapshot(played.Snapshot().Image.Span).IsExact.Should().BeFalse();
        new LevelTapeCodec().Encode(played.Snapshot()).IsLossless.Should().BeFalse();
        new LevelTapeCodec().Encode(recorded.Snapshot()).IsLossless.Should().BeTrue();

        Action shortImage = () => LevelTape.FromSnapshot(image.AsSpan(0, 20));
        shortImage.Should().Throw<InvalidDataException>();
        Action header = () => LevelTape.FromSnapshot(image.AsSpan(0, 10));
        header.Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  On the console, a tape put in to play waits until a CRU read of bit 27, or a mirror of it, with its motor
    ///  running presses PLAY; a read with the motor stopped, or past the 9901's bits, presses nothing.
    /// </summary>
    [TestMethod]
    public void TheConsolesReadOfTheInputPressesPlay()
    {
        // A ROM whose RESET vector loops: WP >8300, PC >0004, where JMP $ waits.
        byte[] rom = new byte[0x2000];
        rom[0] = 0x83;
        rom[3] = 0x04;
        rom[4] = 0x10;
        rom[5] = 0xFF;
        Ti99Console console = new(rom, []);
        console.Cassette.Cs1.Play(LevelTape.FromWave(WaveFile.Create(samples: 10, rate: 44_100)));
        console.Step();

        console.Bus.ReadCru(Ti99Cassette.InputBit);
        console.Cassette.Cs1.PlayDown.Should().BeFalse("CS1's motor is stopped");

        console.Bus.WriteCru(PortBit + Ti99Cassette.Cs1MotorPort, value: true);
        console.Step();
        console.Cassette.Cs1Motor.Should().BeTrue();
        console.Cassette.Cs1.PlayDown.Should().BeFalse("nothing has read the input yet");
        console.Bus.ReadCru(Ti99Cassette.InputBit + 0x200);
        console.Cassette.Cs1.PlayDown.Should().BeFalse("bit >200 + 27 is past the 9901's mirrors, on the I/O port");
        console.Bus.ReadCru(Ti99Cassette.InputBit + 32);
        console.Cassette.Cs1.PlayDown.Should().BeTrue("the 9901's 32 bits repeat through >0000->03FE");
    }
}
