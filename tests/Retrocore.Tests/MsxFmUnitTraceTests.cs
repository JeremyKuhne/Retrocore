// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Msx;

namespace Retrocore.Tests;

/// <summary>
///  Traces of the CX5M's FM unit, recorded from the unit that ran both its chips on each clock.
/// </summary>
[TestClass]
public class MsxFmUnitTraceTests : IAudioSink
{
    private const int KeyRegister = 0x08;
    private const int TimerRegister = 0x14;

    private ulong _hash = 14695981039346656037UL;

    /// <inheritdoc/>
    public void WriteSamples(ReadOnlySpan<float> interleavedStereo)
    {
        foreach (float sample in interleavedStereo) { Mix(BitConverter.SingleToUInt32Bits(sample)); }
    }

    /// <summary>
    ///  Random writes to both chips, with keys, timers, noise and MIDI both ways, and long silences between, give the
    ///  interrupts and levels traced on every clock, and the registers and samples.
    /// </summary>
    /// <param name="seed">The random numbers' seed.</param>
    /// <param name="hash">The trace's hash.</param>
    [TestMethod]
    [DataRow(1, 6709037159815588517UL)]
    [DataRow(2, 17704274614736588611UL)]
    [DataRow(3, 18124650685495557665UL)]
    [DataRow(4, 821733724057818614UL)]
    public void RunsAsTraced(int seed, ulong hash)
    {
        Random random = new(seed);
        byte[] bios = new byte[MsxRoms.BiosSize];
        MsxBus bus = MsxMachine.CreateCx5m(new(bios), new(new byte[MsxFmUnit.RomSize])).Bus;
        MsxFmUnit unit = bus.FmUnit ?? throw new AssertFailedException("There is no unit.");
        int sent = 0;
        Action<byte>? send = unit.Interface.Transmitted;
        unit.Interface.Transmitted = value =>
        {
            send?.Invoke(value);
            Mix(value);
            sent++;
        };

        Ym2151 sound = unit.Sound;
        bus.Audio.Sink = this;
        int silentClocks = 0;
        for (int step = 0; step < 12_000; step++)
        {
            // Characters that wait keep the unit on every clock, so half the time there are none. Every third stretch lets
            // go of the keys, fades out fast and turns one of the timers off, or both.
            if (step % 100 == 0) { unit.MidiSender.Clear(); }
            bool isMidiOn = (step / 100) % 2 == 0;
            bool isQuiet = (step / 200) % 3 == 2;
            if (isQuiet && step % 200 == 0)
            {
                for (int slot = 0; slot < 32; slot++) { WriteSound(0xE0 + slot, 0xFF); }
                for (int channel = 0; channel < 8; channel++) { WriteSound(KeyRegister, (byte)channel); }
                WriteSound(0x12, (byte)random.Next(0xC0, 0x100));
                WriteSound(TimerRegister, (byte)(0x0C | random.Next(3)));
            }

            switch (random.Next(isQuiet ? 60 : 12))
            {
                case 0 when !isQuiet || random.Next(4) == 0:
                case 1 when !isQuiet:
                    WriteSound(KeyRegister, (byte)random.Next(256));
                    break;
                case 2 when !isQuiet || random.Next(4) == 0:
                    WriteSound(random.Next(0x10, 0x13), (byte)random.Next(256));
                    WriteSound(TimerRegister, (byte)random.Next(256));
                    break;
                case 3 or 4 or 5:
                    int register = random.Next(0x100);
                    if (register is not (KeyRegister or TimerRegister))
                    {
                        WriteSound(register, (byte)random.Next(256));
                    }

                    break;
                case 6:
                    unit.Write(0x3FF6, (byte)(random.Next(16) | (random.Next(10) == 0 ? 0x90 : 0)));
                    break;
                case 7 when isMidiOn:
                    unit.Write(0x3FF5, (byte)random.Next(256));
                    break;
                case 8 when isMidiOn || random.Next(20) == 0:
                    unit.MidiSender.Send((byte)random.Next(256));
                    break;
                case 9:
                    unit.Write((ushort)random.Next(0x3FF2, 0x3FF5), (byte)random.Next(256));
                    break;
                case 10 when random.Next(40) == 0:
                    unit.Reset();
                    break;
            }

            Mix(unit.Read((ushort)random.Next(0x3FF0, 0x3FF8)));
            Mix(unit.Peek((ushort)random.Next(0x3FF0, 0x3FF8)));
            Mix(unit.Interface.InterruptData);
            int clocks = random.Next(30) == 0 ? random.Next(isQuiet ? 80_000 : 8_000) : random.Next(200);
            for (int clock = 0; clock < clocks; clock++)
            {
                bus.Tick();
                Mix(bus.InterruptRequest ? 1U : 0);
                Mix(BitConverter.SingleToUInt32Bits(sound.Left));
                Mix(BitConverter.SingleToUInt32Bits(sound.Right));
                if (sound.Left == 0 && sound.Right == 0) { silentClocks++; }
            }
        }

        bus.Audio.Flush();
        sent.Should().BeGreaterThan(100);
        silentClocks.Should().BeGreaterThan(1_000_000);
        _hash.Should().Be(hash);

        void WriteSound(int register, byte value)
        {
            unit.Write(0x3FF0, (byte)register);
            unit.Write(0x3FF1, value);
        }
    }

    /// <summary>
    ///  A MIDI OUT that looks at the unit and sends back to MIDI IN, or that throws, leaves the unit running: the character
    ///  comes in, and a timer started before still runs out on its clock.
    /// </summary>
    /// <param name="throws">Whether the output throws, rather than looks and sends back.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void AnOutputThatCallsBackLeavesTheUnitRunning(bool throws)
    {
        MsxBus bus = MsxMachine.CreateCx5m(new(new byte[MsxRoms.BiosSize]), new(new byte[MsxFmUnit.RomSize])).Bus;
        MsxFmUnit unit = bus.FmUnit ?? throw new AssertFailedException("There is no unit.");
        int sent = 0;
        unit.Interface.Transmitted = value =>
        {
            sent++;
            if (throws) { throw new InvalidOperationException(); }
            unit.Peek(0x3FF0).Should().Be(0);
            unit.MidiSender.Send(value);
        };

        // Timer A runs out after 1,024 samples, and a character takes about 1,145 clocks.
        unit.Write(0x3FF0, TimerRegister);
        unit.Write(0x3FF1, 0x05);
        unit.Write(0x3FF6, 0x05);
        unit.Write(0x3FF5, 0x42);
        int clocks = 0;
        int thrown = 0;
        while (!bus.InterruptRequest && clocks < 100_000)
        {
            try
            {
                bus.Tick();
                clocks++;
            }
            catch (InvalidOperationException)
            {
                thrown++;
            }
        }

        sent.Should().Be(1);
        thrown.Should().Be(throws ? 1 : 0);
        clocks.Should().Be(1024 * Ym2151.ClocksPerSample);
        unit.Read(0x3FF5).Should().Be((byte)(throws ? 0 : 0x42));
    }

    /// <summary>
    ///  A character that a printer's lines send to MIDI IN, while the unit waits, comes in.
    /// </summary>
    [TestMethod]
    public void APrinterThatSendsWakesTheUnit()
    {
        MsxBus bus = MsxMachine.CreateCx5m(new(new byte[MsxRoms.BiosSize]), new(new byte[MsxFmUnit.RomSize])).Bus;
        MsxFmUnit unit = bus.FmUnit ?? throw new AssertFailedException("There is no unit.");
        unit.Write(0x3FF6, 0x05);
        for (int clock = 0; clock < 5_000; clock++) { bus.Tick(); }

        bus.PrinterPort.Strobe(0x41);
        bool sent = false;
        bus.PrinterPort.LinesChanged = () =>
        {
            if (!sent) { unit.MidiSender.Send(0x42); }
            sent = true;
        };

        for (int clock = 0; clock < 5_000; clock++) { bus.Tick(); }

        sent.Should().BeTrue();
        unit.Read(0x3FF5).Should().Be(0x42);
    }

    private void Mix(uint value) => _hash = (_hash ^ value) * 1099511628211UL;
}
