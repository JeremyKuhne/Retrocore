// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6800;
using Retrocore.Machines.Coleco;

namespace Retrocore.Tests;

/// <summary>
///  Runs the clocked and event-driven microcomputers with identical input, comparing their visible state each clock.
/// </summary>
[TestClass]
public sealed class M6801PeripheralEventTests
{
    /// <summary>
    ///  The shared wire notifies receivers only when the last low driver releases it or the first pulls it low.
    /// </summary>
    [TestMethod]
    public void AdamNetWakesOnlyOnLevelChanges()
    {
        AdamNet net = new();
        List<bool> levels = [];
        net.SubscribeSerialInput(levels.Add).Should().BeTrue();
        net.Drive(1, level: false);
        net.Drive(2, level: false);
        net.Drive(1, level: true);
        net.Drive(2, level: true);
        levels.Should().Equal(true, false, true);
    }

    /// <summary>
    ///  Counter preset, latch, compare, overflow, the timer's interrupts, and changes while a deadline is pending.
    /// </summary>
    [TestMethod]
    public void TimerAndInterrupts()
    {
        M6801PeripheralPair pair = new();
        pair.Write(0x10, 4);
        pair.Write(0x01, 2);
        pair.Write(0x08, 0x0D);
        pair.Run(0xFE);
        pair.Write(0x0B, 0);
        pair.Run(1);
        pair.Read(0x08).Should().Be(0x0D, "writing the compare high byte inhibits this clock's match");

        pair.Write(0x0B, 1);
        pair.Write(0x0C, 0x23);
        pair.Run(1);
        pair.Write(0x0C, 0x12);
        pair.Run(0x30);
        pair.Read(0x08).Should().Be(0x4D);
        pair.Read(0x0B).Should().Be(1);
        pair.Write(0x0C, 0x55);
        pair.Run(1);
        pair.Read(0x08).Should().Be(0x0D);

        pair.Write(0x09, 0xA7);
        pair.Run(1);
        pair.Read(0x09).Should().Be(0xFF);
        pair.Run(8);
        pair.Read(0x0A).Should().Be(0xF8);
        pair.Read(0x08).Should().Be(0x2D);
        pair.Read(0x09).Should().Be(0);
        pair.Run(1);
        pair.Read(0x08).Should().Be(0x0D);

        pair.Write(0x0F, 0x48);
        pair.Strobe();
        pair.Run(20);
        pair.Read(0x0F).Should().Be(0xC8);
        pair.Read(6);
        pair.Run(20);
        pair.SetSignals(M6800Signals.InterruptRequest);
        pair.Run(20);
        pair.SetSignals(M6800Signals.NonMaskableInterrupt);
        pair.Run(20);
        pair.SetSignals(M6800Signals.Reset);
        pair.Run(6);
        pair.SetSignals(0);
        pair.Run(9);

        pair.Write(0x10, 4);
        pair.Run(40);
        pair.Reset();
        pair.Run(20);

        M6801PeripheralPair resetAtOverflow = new();
        resetAtOverflow.Write(0x10, 4);
        resetAtOverflow.Run(0xFFFF);
        resetAtOverflow.Reset();
        resetAtOverflow.Run(0xFFFF);
        resetAtOverflow.Read(0x08).Should().Be(0x60);
    }

    /// <summary>
    ///  High idle and wake-up, false start, received data, stop-bit framing, overrun and transmit bit boundaries.
    /// </summary>
    [TestMethod]
    public void SerialEvents()
    {
        M6801PeripheralPair wake = new();
        wake.Write(0x10, 4);
        wake.Write(0x11, 9);
        wake.Run(159);
        wake.Read(0x11).Should().Be(0x29);
        wake.Run(1);
        wake.Read(0x11).Should().Be(0x28);

        M6801PeripheralPair idle = new();
        idle.Write(0x10, 4);
        idle.Write(0x11, 8);
        idle.Run(4);
        idle.Frame(0x04, stop: true);
        idle.Read(0x11).Should().Be(0xA8);
        idle.Read(0x12).Should().Be(0x04);

        M6801PeripheralPair preset = new();
        preset.Write(0x10, 4);
        preset.Write(0x11, 9);
        preset.Run(20);
        preset.Write(0x09, 0xA7);
        preset.Run(1);
        preset.Read(0x11).Should().Be(0x29, "counter preset changes SCI's phase, not its count of received ones");

        M6801PeripheralPair pair = new();
        pair.Write(0x10, 4);
        pair.Write(0x11, 0x1F);
        pair.Read(0x11).Should().Be(0x3F);
        pair.Write(0x13, 0x35);
        pair.Run(158);
        pair.Read(0x11).Should().Be(0x1F);
        pair.Run(2);
        pair.Read(0x11).Should().Be(0x3E);
        pair.Write(0x11, 0x1A);

        pair.SetLine(high: false);
        pair.Run(2);
        pair.SetLine(high: true);
        pair.Run(20);
        pair.Frame(0xA6, stop: true);
        pair.Read(0x11).Should().Be(0xBA);
        pair.Read(0x12).Should().Be(0xA6);
        pair.Run(1);
        pair.Frame(0x62, stop: false);
        pair.Read(0x11).Should().Be(0x7A);
        pair.Read(0x12).Should().Be(0x62);

        pair.SetLine(high: true);
        pair.Run(16);
        pair.Frame(0x91, stop: true);
        pair.Frame(0x72, stop: true);
        pair.Read(0x11).Should().Be(0xFA);
        pair.Read(0x12).Should().Be(0x91);
        pair.Run(200);
        pair.Write(0x11, 0x1B);
        pair.Run(2);
        pair.Read(0x11).Should().Be(0x3A);
    }

    /// <summary>
    ///  Randomized program, register traffic, external clock and input edges, including modes left clocked.
    /// </summary>
    /// <param name="capture">Whether P20 may change between steps.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void RandomRegisterAndPinTraffic(bool capture)
    {
        M6801PeripheralPair pair = new(capture);
        Random random = new(6301);
        for (int block = 0; block < 64; block++)
        {
            pair.Write(0x10, (byte)(block % 16));
            for (int cycle = 0; cycle < 2048; cycle++)
            {
                if (random.Next(32) == 0) { pair.SetLine(random.Next(2) != 0); }
                if (random.Next(8) == 0)
                {
                    pair.SetClockAndCapture(random.Next(2) != 0, !capture || random.Next(2) != 0);
                }

                if (random.Next(64) == 0) { pair.Write((ushort)random.Next(0x14), (byte)random.Next(256)); }
                if (random.Next(64) == 0) { pair.Read((ushort)random.Next(0x14)); }
                if (random.Next(256) == 0) { pair.Strobe(); }
                pair.Run(1);
            }
        }
    }

    /// <summary>
    ///  The HD6301V1 holds compare off for two clocks after writing OCR high, and overflows at $0000.
    /// </summary>
    [TestMethod]
    public void Hd6301CompareHoldOffAndOverflow()
    {
        M6801PeripheralPair pair = new(model: M6800Model.Hd6301V1);
        pair.Write(0x10, 4);
        pair.Write(0x09, 0);
        pair.Write(0x0A, 0xFD);
        pair.Run(1);
        pair.Write(0x0B, 0);
        pair.Run(2);
        pair.Read(0x08).Should().Be(0);

        pair.Write(0x09, 0);
        pair.Write(0x0A, 0xFC);
        pair.Run(1);
        pair.Write(0x0B, 0);
        pair.Run(3);
        pair.Read(0x08).Should().Be(0x40);
        pair.Write(0x0C, 0xFF);

        pair.Write(0x09, 0xFF);
        pair.Write(0x0A, 0xFE);
        pair.Run(2);
        pair.Read(0x08).Should().Be(0);
        pair.Run(1);
        pair.Read(0x08).Should().Be(0x20);
    }

    /// <summary>
    ///  Reloading the HD6301V1 counter's low byte changes SCI phase but keeps samples taken before the reload.
    /// </summary>
    [TestMethod]
    public void Hd6301CounterLowWritePreservesWakeUpSamples()
    {
        M6801PeripheralPair pair = new(model: M6800Model.Hd6301V1);
        pair.Write(0x10, 4);
        pair.Write(0x11, 9);
        pair.Run(5); // Two samples of the idle line at counter values 2 and 4.
        pair.Write(0x0A, 0x20);
        pair.Run(154);
        pair.Read(0x11).Should().Be(0x29);
        pair.Run(1);
        pair.Read(0x11).Should().Be(0x28);
    }

    /// <summary>
    ///  Exercise timer and SCI writes from firmware, with intervals long enough to reach peripheral deadlines.
    /// </summary>
    /// <param name="interval">The average number of instructions between peripheral accesses.</param>
    [TestMethod]
    [DataRow(3)]
    [DataRow(96)]
    public void Hd6301RandomFirmware(int interval)
    {
        for (int seed = 0; seed < 4; seed++)
        {
            M6801PeripheralPair pair = new(model: M6800Model.Hd6301V1, seed: seed, registerAccessInterval: interval);
            Random random = new(seed);
            for (int block = 0; block < 16; block++)
            {
                pair.Write(0x10, (byte)(4 + (block & 3)));
                pair.Write(0x11, 0x1B);
                for (int burst = 0; burst < 64; burst++)
                {
                    pair.SetLine(random.Next(2) != 0);
                    pair.Run(random.Next(1, 161));
                }
            }
        }
    }
}
