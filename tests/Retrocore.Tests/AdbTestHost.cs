// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  A host on the Apple Desktop Bus that times its commands as the <em>Apple IIGS Hardware Reference</em> has them, in
///  steps of one microsecond.
/// </summary>
internal sealed class AdbTestHost
{
    private ulong _now;

    /// <summary>
    ///  Creates the host with devices on its bus.
    /// </summary>
    /// <param name="devices">The devices.</param>
    public AdbTestHost(params AdbDevice[] devices)
    {
        foreach (AdbDevice device in devices) { Bus.Connect(device); }
    }

    /// <summary>
    ///  Gets the bus.
    /// </summary>
    public AdbBus Bus { get; } = new(ticksPerMicrosecond: 1);

    /// <summary>
    ///  Gets how long the last command's stop bit was low, in microseconds.
    /// </summary>
    public int StopTime { get; private set; }

    /// <summary>
    ///  Sends a command and gives what a device answers.
    /// </summary>
    /// <param name="command">The command.</param>
    /// <returns>The answer's bytes in hexadecimal, or an empty string for none.</returns>
    public string Talk(byte command)
    {
        Send(command);
        List<bool> bits = [];
        int wait = 0;
        while (Bus.Line && wait++ < 260) { Wait(1); }
        while (!Bus.Line)
        {
            int low = 0;
            int high = 0;
            for (; !Bus.Line; low++) { Wait(1); }
            for (; Bus.Line && high < 130; high++) { Wait(1); }
            bits.Add(low < high);
        }

        if (bits.Count == 0) { return ""; }
        bits[0].Should().BeTrue("the start bit is a 1");
        (bits.Count % 8).Should().Be(2, "whole bytes come between the start and stop bits");
        byte[] bytes = new byte[bits.Count / 8];
        for (int i = 0; i < bytes.Length * 8; i++)
        {
            if (bits[i + 1]) { bytes[i / 8] |= (byte)(0x80 >> (i % 8)); }
        }

        return Convert.ToHexString(bytes);
    }

    /// <summary>
    ///  Sends a command and the two bytes that follow it.
    /// </summary>
    /// <param name="command">The command, a Listen.</param>
    /// <param name="data">The bytes, high first.</param>
    /// <param name="pause">The microseconds the line stays high after them.</param>
    public void Listen(byte command, ushort data, int pause = 200)
    {
        Send(command);
        Wait(200);
        SendBit(bit: true);
        for (int bit = 15; bit >= 0; bit--) { SendBit((data & (1 << bit)) != 0); }
        Pull(65);
        Wait(pause);
    }

    /// <summary>
    ///  Sends a command, to the end of its stop bit's low.
    /// </summary>
    /// <param name="command">The command.</param>
    public void Send(byte command)
    {
        Pull(800);
        Wait(70);
        for (int bit = 7; bit >= 0; bit--) { SendBit((command & (1 << bit)) != 0); }
        Pull(65);
        StopTime = 65;
        while (!Bus.Line)
        {
            Wait(1);
            StopTime++;
        }
    }

    /// <summary>
    ///  Pulls the line low for a time.
    /// </summary>
    /// <param name="time">The microseconds.</param>
    public void Pull(int time)
    {
        Bus.HostPullsLow = true;
        Wait(time);
        Bus.HostPullsLow = false;
    }

    /// <summary>
    ///  Lets time pass.
    /// </summary>
    /// <param name="time">The microseconds.</param>
    public void Wait(int time)
    {
        for (int i = 0; i < time; i++) { Bus.Run(_now++); }
    }

    private void SendBit(bool bit)
    {
        Pull(bit ? 35 : 65);
        Wait(bit ? 65 : 35);
    }
}
