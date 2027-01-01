// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Pc;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

public partial class Mpu401CardTests
{
    /// <summary>
    ///  A note that a program sends is heard on both sides, for as long as it is held, at the time that it was sent.
    /// </summary>
    /// <param name="name">The machine.</param>
    /// <param name="midiCard">The launch's card.</param>
    /// <param name="midiOut">What the launch has on MIDI OUT.</param>
    [TestMethod]
    [DataRow(Pc, "mpu401", "mt32")]
    [DataRow(At, "lapci", "none")]
    [DataRow(Tandy, "mpu401", "cm32l")]
    [DataRow(TandySx, "lapci", "none")]
    public void NoteIsHeard(string name, string midiCard, string midiOut)
    {
        NeedRoms();
        (IMachine machine, Mpu401Card? found) = Create(name, hasCard: true);
        Mpu401Card card = found ?? throw new AssertFailedException("There is no card.");
        JsonObject args = new() { ["midiCard"] = midiCard, ["midiOut"] = midiOut };
        IAudioSource audio = (IAudioSource)machine;
        audio.Channels.Should().Be(1);
        PcLaunch.ConnectMidi(args, card, (IMachineClock)machine).Should().BeNull();
        audio.Channels.Should().Be(2);
        CollectingAudioSink sink = new();
        audio.Attach(sink);

        // The module says hello for two seconds.
        Run(machine, 3);
        PcLaunch.MidiCardRow(card).Value.Should()
            .Contain(midiCard == "lapci" ? "LAPC-I" : "MPU-401")
            .And.Contain(midiOut == "mt32" ? "MT-32: 1 2 3 4 5 R" : "CM-32L");

        WritePort(machine, 0x331, 0x3F);
        Run(machine, 0.001);
        int start = Frames();
        Send(0x91, 60, 100);
        Run(machine, 0.5);
        int end = Frames();
        Send(0x81, 60, 64);
        Run(machine, 3);
        int last = Frames();

        Loudest(start - 4800, start).Should().BeLessThan(0.001f);
        Loudest(start, start + 960).Should().BeGreaterThan(0.01f);
        Loudest(end - 4800, end).Should().BeGreaterThan(0.01f);
        Loudest(last - 4800, last).Should().BeLessThan(0.005f);

        void Send(params byte[] message)
        {
            foreach (byte value in message)
            {
                WritePort(machine, 0x330, value);
                Run(machine, 0.001);
            }
        }

        int Frames()
        {
            audio.Flush();
            return sink.Samples.Length / 2;
        }

        // The side that is the quieter of the two.
        float Loudest(int first, int after) => Math.Min(LoudestSide(first, after, 0), LoudestSide(first, after, 1));

        float LoudestSide(int first, int after, int side)
        {
            float loudest = 0;
            for (int frame = first; frame < after; frame++)
            {
                loudest = Math.Max(loudest, Math.Abs(sink.Samples[(frame * 2) + side]));
            }

            return loudest;
        }
    }

    /// <summary>
    ///  An LAPC-I takes no other module.
    /// </summary>
    [TestMethod]
    public void RefusesTwoModules()
    {
        Mpu401Card card = new(ClockRate.FromHertz(1_000_000));
        (IMachine machine, _) = Create(Pc, hasCard: false);
        JsonObject args = new() { ["midiCard"] = "lapci", ["midiOut"] = "mt32" };
        Action connect = () => PcLaunch.ConnectMidi(args, card, (IMachineClock)machine);
        connect.Should().Throw<ArgumentException>().WithMessage("*its own sound module*mt32*");
    }

    private static void NeedRoms()
    {
        string? folder = Environment.GetEnvironmentVariable(RolandRoms.Variable);
        if (string.IsNullOrEmpty(folder)) { Assert.Inconclusive($"{RolandRoms.Variable} isn't set."); }
    }
}
