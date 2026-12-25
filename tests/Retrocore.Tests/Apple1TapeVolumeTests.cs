// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Apple1;
using Retrocore.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  The recordings on an Apple-1's tape, read and changed.
/// </summary>
[TestClass]
public class Apple1TapeVolumeTests
{
    private static readonly byte[] s_data = [.. Enumerable.Range(0, 64).Select(value => (byte)(value * 37))];
    private static readonly byte[] s_more = [.. Enumerable.Range(0, 40).Select(value => (byte)(value * 91))];

    /// <summary>
    ///  The recordings are found in a WAV file and change, and an Apple-1 reads one made here.
    /// </summary>
    [TestMethod]
    public void TheMachineReadsAChangedTape()
    {
        ITapeVolume volume = Open(Apple1Tape.FromData(s_data).ToWave());
        volume.FileSystem.Should().Be("Apple-1 tape");
        volume.Problems.Should().BeEmpty();
        volume.Read("DATA").Should().Equal(s_data);
        volume = Open(volume.Write("OTHER", s_more));
        volume.List().Should().HaveCount(2);
        volume = Open(volume.Move(volume.List()[1].Path, 0));
        volume.Read(volume.List()[0].Path).Should().Equal(s_more);
        volume.Read(volume.List()[1].Path).Should().Equal(s_data);
        volume.Problems.Should().BeEmpty();

        // The card's R command waits out the leader, so each recording is read by one.
        Apple1Machine machine = Apple1MachineTests.Boot();
        Apple1CassetteDrive drive = machine.CassetteDrive ?? throw new InvalidOperationException("No cassette interface.");
        drive.Play(Apple1Tape.FromWave(volume.Write(volume.List()[1].Path, s_data, overwrite: true)), "data");
        Apple1MachineTests.TypeLine(machine, "C100R");
        Apple1MachineTests.TypeLine(machine, "0300.0327R 0400.043FR", seconds: 40, tape: MediaSpeed.Normal);
        Apple1MachineTests.Bytes(machine, 0x0300, 40).Should().Equal(s_more);
        Apple1MachineTests.Bytes(machine, 0x0400, 64).Should().Equal(s_data);
    }

    /// <summary>
    ///  What the card's W command records reads as a file.
    /// </summary>
    [TestMethod]
    public void WhatTheMachineRecordsReads()
    {
        Apple1Machine machine = Apple1MachineTests.Boot();
        Apple1CassetteDrive drive = machine.CassetteDrive ?? throw new InvalidOperationException("No cassette interface.");
        Apple1Tape recording = new();
        drive.Record(recording, "out");
        Apple1MachineTests.TypeLine(machine, "C100R");
        Apple1MachineTests.TypeLine(machine, "C100.C1FFW", seconds: 30, tape: MediaSpeed.Normal);
        ITapeVolume volume = Open(recording.ToWave());
        volume.Read("DATA").Should().Equal(Apple1MachineTests.Bytes(machine, 0xC100, 256));
        volume.List()[0].Problem.Should().BeNull();
    }

    /// <summary>
    ///  A tape has no names, types or addresses to give, and a coarse recording takes no new file.
    /// </summary>
    [TestMethod]
    public void WhatATapeLacksIsRefused()
    {
        ITapeVolume volume = Open(Apple1Tape.FromData(s_data).ToWave());
        volume.Invoking(tape => tape.Rename("DATA", "X")).Should().Throw<IOException>().WithMessage("*no name*");
        volume.Invoking(tape => tape.Write("X", s_data, new(Address: 0x300))).Should().Throw<ArgumentException>();
        volume.Invoking(tape => tape.Write("X", [])).Should().Throw<ArgumentException>();
        ITapeVolume coarse = Open(TapeMark.Add(WaveFile.Create(0, 4000), "Apple-1 tape"));
        coarse.Invoking(tape => tape.Write("X", s_data)).Should().Throw<IOException>().WithMessage("*samples a second*");
    }

    private static ITapeVolume Open(byte[] image) => BlankTapeTests.Open(image, ".wav");
}
