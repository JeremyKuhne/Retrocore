// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using System.ComponentModel;

namespace Retrocore.Tests;

/// <summary>
///  What a machine's MIDI OUT sends reaches a device whole, in time, and with no note left on.
/// </summary>
[TestClass]
public partial class MidiPlayerTests
{
    /// <summary>
    ///  Messages come whole: running status, real-time bytes inside a message, and exclusive messages with any end.
    /// </summary>
    [TestMethod]
    public void MessagesComeWhole()
    {
        List<string> messages = [];
        MidiMessageParser parser = new(message => messages.Add(Convert.ToHexString(message)));
        foreach (byte value in Convert.FromHexString(
            "40903C40" + "3EF850" + "C005" + "06" + "F04110F8F7" + "55" + "F041" + "B17B00" + "F6" + "F905F4" + "06F7" + "F203" + "04" + "F301"))
        {
            parser.Add(value);
        }

        messages.Should().Equal(
            "903C40", "F8", "903E50", "C005", "C006", "F8", "F04110F7", "F041F7", "B17B00", "F6", "F20304", "F301");
    }

    /// <summary>
    ///  Messages that the machine sends in a bunch are as far apart as they were in its time.
    /// </summary>
    [TestMethod]
    public void MessagesKeepTheirTime()
    {
        // On a busy computer the first can go late, which brings the second nearer.
        for (int turn = 0; turn < 10; turn++)
        {
            using Port port = new();
            double time = 1;
            using (MidiPlayer player = new(() => port, () => Volatile.Read(ref time)))
            {
                foreach (byte value in (byte[])[0xC0, 1]) { player.Send(value); }
                Volatile.Write(ref time, 1.06);
                foreach (byte value in (byte[])[0xC0, 2]) { player.Send(value); }
                port.WaitFor(2);
            }

            if (port.Messages[1].At - port.Messages[0].At > 0.055) { return; }
        }

        Assert.Fail("The messages came together.");
    }

    /// <summary>
    ///  A device is opened at the first message, and tried again after it was busy.
    /// </summary>
    [TestMethod]
    public void DeviceOpensAtTheFirstMessage()
    {
        using Port port = new();
        int opens = 0;
        using MidiPlayer player = new(
            () => Interlocked.Increment(ref opens) == 1 ? throw new Win32Exception(4, "Busy") : port,
            () => 1);

        player.Silence();
        player.Send(0xF8);
        Thread.Sleep((int)(MidiPlayer.Delay * 5000));
        opens.Should().Be(0);
        player.Send(0xFA);
        SpinWait.SpinUntil(() => player.Error is not null, TimeSpan.FromSeconds(20)).Should().BeTrue();
        player.Error.Should().Be("Busy");
        SpinWait.SpinUntil(
            () =>
            {
                player.Send(0xFC);
                Thread.Sleep(50);
                return port.Messages.Count != 0;
            },
            TimeSpan.FromSeconds(20)).Should().BeTrue();

        opens.Should().Be(2);
        player.Error.Should().BeNull();
    }

    /// <summary>
    ///  Preparing opens the device and sends it nothing.
    /// </summary>
    [TestMethod]
    public void PreparingOpensTheDevice()
    {
        using Port port = new();
        using ManualResetEventSlim opened = new();
        using MidiPlayer player = new(
            () =>
            {
                opened.Set();
                return port;
            },
            () => 1);

        player.Prepare();
        opened.Wait(TimeSpan.FromSeconds(20)).Should().BeTrue();
        player.Send(0xFA);
        port.WaitFor(1);
        port.Messages.Select(message => message.Text).Should().Equal("FA");
    }

    /// <summary>
    ///  Notes end when the machine's time stands still, when it is reset and when the player goes.
    /// </summary>
    /// <param name="how">What happens.</param>
    [TestMethod]
    [DataRow("stop")]
    [DataRow("reset")]
    [DataRow("dispose")]
    public void NotesEnd(string how)
    {
        using Port port = new();
        MidiPlayer player = new(() => port, () => 1);
        foreach (byte value in (byte[])[0x91, 0x3C, 0x40]) { player.Send(value); }
        port.WaitFor(1);
        if (how == "reset") { player.Silence(); }
        if (how != "dispose") { port.WaitFor(4); }
        player.Dispose();
        port.Messages.Select(message => message.Text).Should().Equal("913C40", "B14000", "813C40", "B17B00");
    }

    /// <summary>
    ///  A launch takes an MT-32 unless it names another device.
    /// </summary>
    /// <param name="name">What the launch names.</param>
    /// <param name="index">The device.</param>
    [TestMethod]
    [DataRow("auto", 2)]
    [DataRow("wavetable", 0)]
    [DataRow("USB MIDI", 3)]
    [DataRow("piano", -1)]
    public void DeviceIsChosenByName(string name, int index)
    {
        string[] names = ["Microsoft GS Wavetable Synth", "USB MIDI Interface", "MT-32 Synth Emulator", "USB MIDI"];
        MidiOutput.Choose(names, name).Should().Be(index);
        MidiOutput.Choose(["Microsoft GS Wavetable Synth"], "auto").Should().Be(0);
        MidiOutput.Choose([], "auto").Should().Be(-1);
    }
}
