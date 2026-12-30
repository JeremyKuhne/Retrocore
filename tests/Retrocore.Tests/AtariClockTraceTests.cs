// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Atari;
using Retrocore.Media.Atari;

namespace Retrocore.Tests;

/// <summary>
///  The Atari 800's interrupts, sound, serial bus and controller ports against traces of when POKEY and all that hangs on
///  it ran on every cycle.
/// </summary>
/// <remarks>
///  <para>
///   A change to POKEY's timing or the PIA's flags changes the hashes. Take new ones from a build whose POKEY runs in
///   full on every cycle (<see cref="Machines.Chips.Pokey.Tick"/> without its shortcut, and no quiet cycles), so that
///   they still check the cycles that are skipped.
///  </para>
/// </remarks>
[TestClass]
public class AtariClockTraceTests : IAudioSink
{
    private const int Pokey = 0xD200;
    private const int PortAControl = 0xD302;
    private const int PortBControl = 0xD303;
    private const int Console = 0xD01F;

    private const ulong Prime = 0x0000_0100_0000_01B3;

    // The sound has a hash of its own, as it may come a little later.
    private ulong _hash = HashingAudioSink.Offset;
    private ulong _sound = HashingAudioSink.Offset;

    /// <summary>
    ///  Matches a trace of the interrupt line on every cycle, of the registers at uneven times and of the sound, while
    ///  registers are written at random and keys, paddles, triggers, a light pen and the recorder are used.
    /// </summary>
    /// <param name="kind">What is on the machine.</param>
    /// <param name="seed">The random numbers' seed.</param>
    /// <param name="hash">The trace's hash.</param>
    [TestMethod]
    [DataRow("chips", 1, 3314207610006141512UL)]
    [DataRow("chips", 2, 11526730186662690512UL)]
    [DataRow("chips", 3, 10452870890038962470UL)]
    [DataRow("tape", 4, 1770720816943684101UL)]
    [DataRow("tape", 5, 10980201199383879736UL)]
    [DataRow("drives", 6, 10552519579969826431UL)]
    [DataRow("drives", 8, 5183729532994332184UL)]
    [DataRow("810", 7, 14381272576460352906UL)]
    public void RunsAsTraced(string kind, int seed, ulong hash)
    {
        Random random = new(seed);
        AtariMachine machine = new(
            AtariMachineTests.Roms(),
            diskDrives: kind is "drives" or "810" ? 1 : 0,
            driveKind: kind == "810" ? AtariDiskDriveKind.Atari810 : AtariDiskDriveKind.CommandLevel,
            serialPorts: kind == "drives");

        if (kind is "drives" or "810") { machine.Drives[0].Insert(AtariDisk.Create()); }
        if (kind == "tape")
        {
            machine.Cassette.Insert(Tape(random));
            machine.Cassette.Play();
        }

        SlowPrinter? printer = seed == 6 ? new(ticksPerCharacter: 3000) : null;
        if (printer is not null) { machine.Bus.PrinterPort.Port.Connect(printer); }
        ((IAudioSource)machine).Attach(this);
        AtariBus bus = machine.Bus;

        // The OS boots its disk first, and is left alone meanwhile.
        int next = kind is "drives" or "810" ? 3_000_000 : 100_000;
        int cycles = kind == "810" ? 4_500_000 : next + 3_000_000;
        bool isListening = true;
        for (int cycle = 0; cycle < cycles; cycle++)
        {
            machine.Run(1);
            Mix((bus.InterruptRequested ? 1u : 0) | (bus.Cassette.Motor ? 2u : 0) | (bus.Sio.CommandLine ? 4u : 0));
            if (cycle < next) { continue; }

            // Some quiet stretches, some bursts.
            next = cycle + (random.Next(3) == 0 ? random.Next(1, 8) : random.Next(1, random.Next(4) == 0 ? 20_000 : 600));
            switch (random.Next(26))
            {
                case < 5:
                    // Frequencies, mostly short, and controls.
                    bus.Write((ushort)(Pokey + random.Next(8)), (byte)random.Next(random.Next(2) == 0 ? 12 : 256));
                    break;
                case 5 or 6:
                    bus.Write(Pokey + 8, (byte)(random.Next(3) == 0 ? random.Next(256) : random.Next(2)));
                    break;
                case 7:
                    bus.Write(Pokey + 9, 0);
                    break;
                case 8:
                    bus.Write((ushort)(Pokey + random.Next(10, 12)), 0);
                    break;
                case 9 or 10:
                    bus.Write(Pokey + 13, (byte)random.Next(256));
                    break;
                case 11 or 12:
                    bus.Write(Pokey + 14, (byte)(random.Next(3) == 0 ? 0 : random.Next(256)));
                    break;
                case 13 or 14:
                    // Keyboard and slow pots, sending, receiving, two tones, starting again, and anything.
                    ReadOnlySpan<byte> modes = [0x03, 0x03, 0x23, 0x13, 0x07, 0x8B, 0x00, (byte)random.Next(256)];
                    bus.Write(Pokey + 15, modes[random.Next(modes.Length)]);
                    break;
                case 15:
                    bus.Write(Console, (byte)random.Next(16));
                    break;
                case 16:
                    // The recorder's motor, on or off, or anything, a pulse included.
                    bus.Write(PortAControl, Control(random, 0x34, 0x3C));
                    break;
                case 17:
                    bus.Write(PortBControl, Control(random, 0x3C, 0x34));
                    break;
                case 18:
                    machine.Keyboard.Press((AtariKey)random.Next(64));
                    break;
                case 19:
                    for (int key = 0; key < 64; key++) { machine.Keyboard.Release((AtariKey)key); }
                    machine.Keyboard.Break = random.Next(4) == 0;
                    break;
                case 20:
                    bus.SetPaddle(random.Next(8), random.Next(3) == 0 ? null : random.Next(229));
                    bus.SetTrigger(random.Next(4), random.Next(2) == 0);
                    break;
                case 21:
                    bus.SetLightPen(random.Next(4), random.Next(2) == 0 ? null : (random.Next(336), random.Next(240)));
                    break;
                case 22:
                    Device(machine, random);
                    break;
                case 23:
                    isListening = !isListening || random.Next(4) != 0;
                    ((IAudioSource)machine).Attach(isListening ? this : null);
                    break;
                case 24:
                    ((IAudioSource)machine).Flush();
                    break;
                default:
                    Look(bus);
                    break;
            }

            if (random.Next(3) == 0) { Look(bus); }
            if (random.Next(200) == 0) { machine.PowerOn(); }
        }

        ((IAudioSource)machine).Flush();
        Look(bus);
        foreach (byte value in machine.Bus.PrinterPort.Device.Held) { Mix(value); }
        (_hash ^ _sound).Should().Be(hash);
    }

    /// <summary>
    ///  A sound sink that presses PLAY starts the recorder's motor on the next cycle, wherever its block ends.
    /// </summary>
    [TestMethod]
    public void AKeyThatASinkPressesIsSeenAtOnce()
    {
        AtariMachine machine = new(AtariMachineTests.Roms());
        machine.PowerOn();
        AtariBus bus = machine.Bus;
        machine.Cassette.Insert(Tape(new Random(1)));
        for (int cycle = 0; cycle < 2_000_000; cycle++) { machine.Run(1); }

        // The OS has started, and leaves the motor alone. CA2 low turns it on.
        bus.Write(0xD302, 0x34);
        long pressed = 0;
        int starts = 0;
        ((IAudioSource)machine).Attach(new CallbackAudioSink(() =>
        {
            machine.Cassette.Play();
            pressed = bus.Cycles;
        }));

        for (int cycle = 0; cycle < 2_000_000; cycle++)
        {
            machine.Run(1);
            if (pressed != 0 && bus.Cycles > pressed)
            {
                bus.Cassette.Motor.Should().BeTrue($"PLAY was pressed on cycle {pressed}");
                machine.Cassette.Stop();
                pressed = 0;
                starts++;
            }
        }

        starts.Should().BeGreaterThan(100);
    }

    /// <inheritdoc/>
    public void WriteSamples(ReadOnlySpan<float> interleavedStereo)
    {
        // Rounded, as sums made in another order differ in their last bits.
        foreach (float sample in interleavedStereo)
        {
            _sound = (_sound ^ (uint)(int)MathF.Round(sample * 8192)) * Prime;
        }
    }

    // Mostly one value for a PIA's control register, else the other or anything.
    private static byte Control(Random random, byte usual, byte other)
    {
        int choice = random.Next(4);
        return choice == 0 ? other : choice == 3 ? (byte)random.Next(256) : usual;
    }

    // Uses the recorder or the printer from outside.
    private static void Device(AtariMachine machine, Random random)
    {
        Atari410 recorder = machine.Cassette;
        switch (random.Next(9))
        {
            case 0:
                recorder.Stop();
                break;
            case 1:
                recorder.Rewind();
                break;
            case 2 when recorder.Tape is not null:
                recorder.Record();
                break;
            case 3:
                machine.Bus.PrinterPort.Port.Strobe((byte)random.Next(32, 96));
                break;
            case 4:
                // A line, which the 850 sends ahead of time.
                byte[] line = new byte[40];
                line.AsSpan().Fill((byte)random.Next(32, 96));
                ((IAtariSioDevice)machine.Bus.PrinterPort).Execute((byte)'W', 'N', line, machine.Bus.Cycles);
                break;
            default:
                recorder.Play();
                break;
        }
    }

    private static AtariTape Tape(Random random)
    {
        List<AtariTapeBlock> blocks = [];
        for (int block = 0; block < 12; block++)
        {
            byte[] data = new byte[random.Next(4, 40)];
            random.NextBytes(data);
            blocks.Add(new(random.Next(5, 80), random.Next(550, 700), data, Durations: null));
        }

        return new(blocks);
    }

    private void Look(AtariBus bus)
    {
        for (int register = 0; register < 16; register++) { Mix(bus.Read((ushort)(Pokey + register))); }
        for (int register = 0; register < 4; register++) { Mix(bus.Peek((ushort)(0xD300 + register))); }
        for (int trigger = 0; trigger < 4; trigger++) { Mix(bus.Peek((ushort)(0xD010 + trigger))); }
        Mix(bus.Peek(0xD40C));
        Mix(bus.Peek(0xD40D));
        Mix(bus.Pokey.SerialOutputLevel ? 1u : 0);
        Mix((bus.Pia.CA2Output ? 1u : 0) | (bus.Pia.CB2Output ? 2u : 0));
        Mix((uint)bus.PrinterPort.Port.Lines);
        Mix((uint)bus.Cassette.Transport.Position);
        Mix(BitConverter.SingleToUInt32Bits(bus.Audio.Level));
    }

    private void Mix(uint value) => _hash = (_hash ^ value) * Prime;
}
