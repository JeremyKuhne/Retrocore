// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The <see cref="Mpu401"/> does what Roland's <i>MPU-401 Technical Reference Manual</i> says, by section.
/// </summary>
[TestClass]
public partial class Mpu401Tests
{
    private const byte Acknowledge = 0xFE;

    // A clock of a microsecond.
    private const int Second = 1_000_000;

    // A division of the clock at power-on: 100 beats of 120 divisions in a minute.
    private const int Division = Second * 60 / (100 * 120);

    /// <summary>
    ///  Section 2: the status says when there is a byte to read and when one can be written.
    /// </summary>
    [TestMethod]
    public void StatusShowsBothDirections()
    {
        Mpu401 unit = new(ClockRate.FromHertz(Second));
        unit.Status.Should().Be(0xBF);
        unit.Interrupt.Should().BeFalse();
        unit.WriteCommand(0xFF);
        unit.Status.Should().Be(0xFF);
        unit.Advance(Mpu401.Latency);
        unit.Status.Should().Be(0xBF);
        unit.Advance(Mpu401.Latency);
        unit.Status.Should().Be(0x3F);
        unit.Interrupt.Should().BeTrue();
        unit.ReadData().Should().Be(Acknowledge);
        unit.Status.Should().Be(0xBF);
        unit.Interrupt.Should().BeFalse();
    }

    /// <summary>
    ///  Section 5.3: UART mode passes bytes at MIDI's 31,250 baud, holds the host while it has two, and is left by a
    ///  reset with no answer.
    /// </summary>
    [TestMethod]
    public void UartModePassesBytes()
    {
        Rig rig = new();
        rig.Command(0x3F);
        rig.Unit.IsUart.Should().BeTrue();
        rig.Sent.Clear();
        int time = 0;
        foreach (byte value in (byte[])[0x90, 0x3C, 0x40, 0xF0])
        {
            while ((rig.Unit.Status & 0x40) != 0)
            {
                rig.Unit.Advance(1);
                time++;
            }

            rig.Unit.WriteData(value);
        }

        time.Should().BeInRange(320, 700);
        rig.Unit.Advance(2000);
        rig.Sent.Should().Equal(0x90, 0x3C, 0x40, 0xF0);
        rig.Unit.IsActive.Should().BeFalse();

        rig.Unit.Receive(0xFE);
        rig.Read().Should().Be(0xFE);

        rig.Unit.WriteCommand(0xFF);
        rig.Unit.Advance(1000);
        rig.Unit.IsUart.Should().BeFalse();
        rig.Unit.Interrupt.Should().BeFalse();
        rig.Command(0xFF);
    }

    /// <summary>
    ///  Sections 5.6 and 6: the version, the revision and the tempo at power-on.
    /// </summary>
    [TestMethod]
    public void AnswersWhatItIs()
    {
        Rig rig = new();
        rig.Command(0xAC);
        rig.Read().Should().Be(0x15);
        rig.Command(0xAD);
        rig.Read().Should().Be(1);
        rig.Command(0xAF);
        rig.Read().Should().Be(100);
        rig.Command(0xE0, 63);
        rig.Command(0xAF);
        rig.Read().Should().Be(63);
    }

    /// <summary>
    ///  Sections 5.2 and 5.8: 24 MIDI clocks go out for each beat, at any timebase, until they are turned off.
    /// </summary>
    /// <param name="timebase">The command for the timebase.</param>
    /// <param name="tempo">The tempo.</param>
    [TestMethod]
    [DataRow(0xC2, 100)]
    [DataRow(0xC5, 100)]
    [DataRow(0xC8, 120)]
    [DataRow(0xC5, 240)]
    public void SendsMidiClocks(int timebase, int tempo)
    {
        Rig rig = new(tracksClocks: true);
        rig.Command((byte)timebase);
        rig.Command(0xE0, (byte)tempo);
        rig.Sent.Clear();
        rig.Unit.Advance(Second * 10);
        rig.Sent.Should().OnlyContain(value => value == 0xF8);
        rig.Sent.Count.Should().BeInRange((tempo * 4) - 1, (tempo * 4) + 1);
        rig.Command(0x32);
        rig.Unit.Advance(1000);
        rig.Sent.Clear();
        rig.Unit.Advance(Second);
        rig.Sent.Should().BeEmpty();
    }

    /// <summary>
    ///  Section 5.9: a message to send at once goes out, with running status, and so does an exclusive one.
    /// </summary>
    [TestMethod]
    public void SendsWhatTheHostWants()
    {
        Rig rig = new();
        rig.Command(0xD0, 0x94, 0x45, 0x37);
        rig.Command(0xD0, 0x47, 0x37);
        rig.Command(0xD1, 0xC4, 0x05);
        rig.Command(0xDF, 0xF0, 0x41, 0x10, 0x16, 0x12, 0xF7);
        rig.Command(0xD0, 0x94, 0x45, 0x00);
        rig.Unit.Advance(20_000);
        rig.Sent.Should().Equal(
            0x94, 0x45, 0x37, 0x47, 0x37, 0xC4, 0x05,
            0xF0, 0x41, 0x10, 0x16, 0x12, 0xF7,
            0x94, 0x45, 0x00);
    }

    /// <summary>
    ///  Section 5.4: a note that is on twice in a table's channel is struck again, ends with its last off, and all notes
    ///  off follows once the channel is quiet.
    /// </summary>
    [TestMethod]
    public void TablesWatchNotes()
    {
        Rig rig = new();
        rig.Command(0xD0, 0x90, 0x3C, 0x40);
        rig.Command(0xD1, 0x90, 0x3C, 0x50);
        rig.Command(0xD0, 0x90, 0x3C, 0x00);
        rig.Command(0xD1, 0x90, 0x3C, 0x00);
        rig.Unit.Advance(20_000);
        rig.Sent.Should().Equal(
            0x90, 0x3C, 0x40, 0x3C, 0x00, 0x3C, 0x50,
            0x3C, 0x00, 0xB0, 0x7B, 0x00);
    }

    /// <summary>
    ///  Section 8, "Play tracks": the unit asks for each track's data, plays it at its time, and says when all have
    ///  ended.
    /// </summary>
    [TestMethod]
    public void PlaysTracks()
    {
        Rig rig = new();
        rig.Command(0xEC, 0x03);
        rig.Command(0xB8);
        rig.Command(0x0A);
        rig.Read().Should().Be(0xF0);
        rig.Data(10, 0x95, 0x3C, 0x40);
        rig.Read().Should().Be(0xF1);
        rig.Data(5, 0xFC);

        rig.Unit.Advance(Division * 8);
        rig.Sent.Should().Equal(0xFA);
        rig.Unit.Advance(Division * 4);
        rig.Sent.Should().Equal(0xFA, 0x95, 0x3C, 0x40);

        // The track has its status, so only data follows, and the time of 0 plays at once.
        rig.Read().Should().Be(0xF0);
        rig.Data(0, 0x3E, 0x40);
        rig.Read().Should().Be(0xF0);
        rig.Data(20, 0xFC);
        rig.Unit.Advance(2000);
        rig.Sent.Should().Equal(0xFA, 0x95, 0x3C, 0x40, 0x3E, 0x40);
        rig.Unit.Interrupt.Should().BeFalse();
        rig.Unit.Advance(Division * 21);
        rig.Read().Should().Be(0xFC);
        rig.Command(0x05);
        rig.Unit.Advance(1000);
        rig.Sent[^1].Should().Be(0xFC);
    }

    /// <summary>
    ///  Section 4.1: a time that is too long is counted in runs of 240.
    /// </summary>
    [TestMethod]
    public void OverflowWaitsAndAsksAgain()
    {
        Rig rig = new();
        rig.Command(0xEC, 0x01);
        rig.Command(0xB8);
        rig.Command(0x0A);
        rig.Read().Should().Be(0xF0);
        rig.Data(0xF8);
        rig.Unit.Advance(Division * 238);
        rig.Unit.Interrupt.Should().BeFalse();
        rig.Unit.Advance(Division * 3);
        rig.Read().Should().Be(0xF0);
    }

    /// <summary>
    ///  Section 5.1: stopping ends the notes that are on, and the host's answer to a track that asked isn't waited for.
    /// </summary>
    [TestMethod]
    public void StoppingEndsNotes()
    {
        Rig rig = new();
        rig.Command(0xEC, 0x01);
        rig.Command(0xB8);
        rig.Command(0x0A);
        rig.Read().Should().Be(0xF0);
        rig.Data(0, 0x91, 0x3C, 0x40);
        rig.Read().Should().Be(0xF0);
        rig.Unit.Advance(2000);
        rig.Sent.Clear();
        rig.Command(0x05);
        rig.Command(0xE0, 120);
        rig.Command(0xAF);
        rig.Read().Should().Be(120);
        rig.Unit.Advance(4000);
        rig.Sent.Should().Equal(0xFC, 0x3C, 0x00, 0xB1, 0x7B, 0x00);
    }

    /// <summary>
    ///  Sections 7.3 and 8: the conductor asks for commands with times, runs them, and takes a message's bytes with its
    ///  next answer.
    /// </summary>
    [TestMethod]
    public void ConductorRunsCommands()
    {
        Rig rig = new();
        rig.Command(0x8F);
        rig.Command(0xB8);
        rig.Command(0x0A);
        rig.Read().Should().Be(0xF9);
        rig.Data(10, 0xE0, 63);
        rig.Unit.Advance(Division * 11);
        rig.Read().Should().Be(0xF9);
        rig.Command(0xAF);
        rig.Read().Should().Be(63);
        rig.Data(1, 0xD2);
        rig.Unit.Advance(Division * 3);
        rig.Read().Should().Be(0xF9);
        rig.Sent.Clear();
        rig.Data(0x97, 0x30, 0x7F, 10, 0xFC);
        rig.Unit.Advance(Division * 20);
        rig.Sent.Should().Equal(0x97, 0x30, 0x7F);
        rig.Unit.Interrupt.Should().BeFalse();
    }

    /// <summary>
    ///  Section 5.10: the clock to the host comes twice in each beat unless told otherwise.
    /// </summary>
    [TestMethod]
    public void SendsClockToHost()
    {
        Rig rig = new();
        rig.Command(0x95);
        int count = 0;
        for (int time = 0; time < Second * 6; time += 100)
        {
            rig.Unit.Advance(100);
            if (!rig.Unit.Interrupt) { continue; }
            rig.Unit.ReadData().Should().Be(0xFD);
            count++;
        }

        count.Should().BeInRange(19, 20);
    }

    /// <summary>
    ///  Section 8, "Record a track": what MIDI IN gets goes to the host with its time and running status, and the
    ///  recording ends with a mark.
    /// </summary>
    [TestMethod]
    public void RecordsATrack()
    {
        Rig rig = new();
        rig.Command(0x88);
        rig.Command(0x8C);
        rig.Receive(0xC0, 0x07);
        rig.Command(0x22);
        rig.ReadAll().Should().Equal(0, 0xC0, 0x07);
        rig.Unit.Advance(Division * 10);
        rig.Receive(0x90, 0x3C, 0x40, 0x3E, 0x40, 0xFE);
        byte[] recorded = rig.ReadAll();
        recorded.Skip(1).Should().Equal(0x90, 0x3C, 0x40, 0, 0x3E, 0x40);
        recorded[0].Should().BeInRange(9, 13);
        rig.Command(0x11);
        rig.ReadAll()[^1].Should().Be(0xFC);
    }

    /// <summary>
    ///  Section 4.3: an exclusive message goes to the host after a mark, once it is asked for.
    /// </summary>
    [TestMethod]
    public void PassesExclusiveMessages()
    {
        Rig rig = new();
        rig.Receive(0xF0, 0x41, 0x10, 0xF7);
        rig.Unit.Interrupt.Should().BeFalse();
        rig.Command(0x97);
        rig.Receive(0xF0, 0x41, 0x10, 0xF7);
        rig.ReadAll().Should().Equal(0xFF, 0xF0, 0x41, 0x10, 0xF7);
    }

    /// <summary>
    ///  Section 5.5: the clocks that MIDI IN gets run the tracks once the unit follows them.
    /// </summary>
    [TestMethod]
    public void FollowsMidiClocks()
    {
        Rig rig = new();
        rig.Command(0x82);
        rig.Command(0xEC, 0x01);
        rig.Receive(0xFA);
        rig.Read().Should().Be(0xF0);
        rig.Data(20, 0x95, 0x3C, 0x40);
        rig.Unit.Advance(Second);
        rig.Sent.Should().Equal(0xFA);
        rig.Receive(0xF8, 0xF8, 0xF8);
        rig.Unit.Interrupt.Should().BeFalse();
        rig.Receive(0xF8);
        rig.Read().Should().Be(0xF0);
        rig.Unit.Advance(4000);
        rig.Sent.Should().Equal(0xFA, 0x95, 0x3C, 0x40);
    }
}
