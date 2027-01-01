// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;
using Retrocore.Machines.Acorn;
using Retrocore.Media.Acorn;

namespace Retrocore.Tests;

/// <summary>
///  The BBC Micro's picture, sound, interrupts and serial line against traces, also with the video drawn on every
///  cycle.
/// </summary>
[TestClass]
public class BbcClockTraceTests
{
    // The 6845's registers in modes 0 and 2, 3, 4-5 and 7, as the operating system sets them, but for the addresses.
    private static readonly byte[] s_mode0 = [127, 80, 98, 0x28, 38, 0, 32, 34, 1, 7, 0x67, 8, 0x06, 0, 0x06, 9];
    private static readonly byte[] s_mode3 = [127, 80, 98, 0x28, 30, 2, 25, 27, 1, 9, 0x67, 9, 0x08, 0, 0x08, 9];
    private static readonly byte[] s_mode4 = [63, 40, 49, 0x24, 38, 0, 32, 34, 1, 7, 0x67, 8, 0x0B, 0, 0x0B, 9];
    private static readonly byte[] s_mode7 = [63, 40, 51, 0x24, 30, 2, 25, 28, 0x93, 18, 0x72, 19, 0x28, 0, 0x28, 9];

    /// <summary>
    ///  Matches a bus that is made to catch up on every cycle, under any 6845 registers, while single blocks of RAM are
    ///  written just after or before they are shown.
    /// </summary>
    /// <param name="control">The video ULA's control register.</param>
    [TestMethod]
    [DataRow(0x9C, DisplayName = "80 columns")]
    [DataRow(0x88, DisplayName = "40 columns")]
    [DataRow(0x4B, DisplayName = "Teletext")]
    public void WritesLeaveWhatWasShown(int control)
    {
        Random random = new(0x6845 + control);
        byte[] characters = new byte[BbcRoms.CharacterRomSize];
        random.NextBytes(characters);
        byte[] ram = new byte[0x8000];
        random.NextBytes(ram);
        BbcBus bus = Create();
        BbcBus watched = Create();
        byte[] pixels = new byte[bus.Video.Width * bus.Video.Height * 4];
        byte[] expected = new byte[pixels.Length];
        for (int round = 0; round < 1000; round++)
        {
            // Lines of a quarter to the whole of a television's, some of which the display fills, so it never turns off.
            int scale = (control & 0x10) != 0 ? 2 : 1;
            int total = random.Next(16, 64) * scale;
            int rows = random.Next(3, 20);
            ReadOnlySpan<int> registers =
            [
                total, random.Next(total / 2, total + 8), random.Next(4) == 0 ? random.Next(total) : total - random.Next(12),
                (random.Next(3) == 0 ? random.Next(16) << 4 : 0x20) | random.Next(1, 9),
                rows, random.Next(4), random.Next(rows / 2, rows + 4), rows - random.Next(3),
                random.Next(4) | (random.Next(3) << 4), random.Next(20),
                0x20, 0, random.Next(64), random.Next(256), random.Next(64), random.Next(256)
            ];

            for (int register = 0; register < registers.Length; register++)
            {
                if (round % 4 == 0 || random.Next(4) == 0)
                {
                    SetCrtc(register, registers[register]);
                }
            }

            if (round % 5 == 4)
            {
                // Frames of a row, whose sync starts again as it ends, so it is on while they show.
                SetCrtc(3, 0x02);
                SetCrtc(4, 0);
                SetCrtc(5, 0);
                SetCrtc(6, 1);
                SetCrtc(7, 0);
                SetCrtc(9, 7);
            }

            for (int step = 0; step < 12; step++)
            {
                Advance(random.Next(random.Next(4) == 0 ? 9000 : 400));
                switch (random.Next(7))
                {
                    case 0: SetCrtc(random.Next(12, 14), random.Next(256)); break;
                    case 1:
                        // The latch's bits 4 and 5, the screen's wrap.
                        Write(0xFE40, (byte)(random.Next(4, 6) | (random.Next(2) << 3)));
                        break;
                    case 2:
                        // A line that goes round the column counter.
                        SetCrtc(0, 255);
                        Advance(random.Next(700));
                        if (random.Next(2) == 0) { SetCrtc(1, random.Next(total)); }
                        SetCrtc(0, total);
                        break;
                    case 3:
                        // The display's end, perhaps where the line has passed it.
                        SetCrtc(1, random.Next(total + 8));
                        break;
                    case 4:
                        // Half or twice the 6845's clock, for a while.
                        Write(0xFE20, (byte)(control ^ 0x10));
                        Advance(random.Next(6000));
                        Write(0xFE20, (byte)control);
                        break;
                    default: break;
                }

                Advance(random.Next(random.Next(2) == 0 ? 12 : 4000));

                // Mostly where the beam is or has just been. Only the bus that always catches up may be asked.
                int shown = watched.Video.Crtc.Address - random.Next(random.Next(2) == 0 ? 4 : 200);
                if (random.Next(4) == 0)
                {
                    // The last frame's end, as the next frame starts.
                    int frame = watched.Video.Crtc.Fields;
                    for (int cycle = 0; cycle < 20_000 && watched.Video.Crtc.Fields == frame; cycle++)
                    {
                        shown = watched.Video.Crtc.Address;
                        Advance(1);
                    }

                    Advance(random.Next(8));
                }

                int block = random.Next(4) == 0 ? random.Next(32) << 10 : watched.Video.ScreenAddress(shown & 0x3FFF, 0) & 0x7C00;
                for (int address = 0; address < 0x400; address++)
                {
                    Write((ushort)(block | address), (byte)(round + step));
                }

                if (random.Next(2) == 0) { continue; }

                // Before the next frame hides a difference.
                Advance(random.Next(100));
                bus.Video.Render(pixels, scanned: true);
                watched.Video.Render(expected, scanned: true);
                pixels.AsSpan().SequenceEqual(expected).Should().BeTrue($"round {round} shows what RAM held when the beam read it");
                bus.Video.Crtc.Address.Should().Be(watched.Video.Crtc.Address);
            }
        }

        BbcBus Create()
        {
            BbcBus made = new BbcMachine(new BbcRoms(new byte[BbcRoms.RomSize], characters)).Bus;
            ram.CopyTo(made.Ram);
            made.Write(0xFE42, 0x0F);
            made.Write(0xFE20, (byte)control);
            for (int logical = 0; logical < 16; logical++)
            {
                made.Write(0xFE21, (byte)((logical << 4) | (logical ^ 7)));
            }

            return made;
        }

        void Advance(int count)
        {
            for (int cycle = 0; cycle < count; cycle++)
            {
                bus.Tick();
                watched.Tick();
                _ = watched.Video.Crtc;
                if (bus.SystemVia.CA1 != watched.SystemVia.CA1)
                {
                    Assert.Fail("The vertical sync changes in its own cycle.");
                }
            }
        }

        void Write(ushort address, byte value)
        {
            bus.Write(address, value);
            watched.Write(address, value);
        }

        void SetCrtc(int register, int value)
        {
            Write(0xFE00, (byte)register);
            Write(0xFE01, (byte)value);
        }
    }

    /// <summary>
    ///  Matches the hash of the interrupts in each cycle and the rest at uneven times, as when every device runs, or the
    ///  video is drawn, on every cycle. The hashes were recorded so at ff7d80301, and again as the 6522, the 6845 and the
    ///  ULA changed to do what was measured, and as the beam's row came to show the last frame from the beam on.
    /// </summary>
    /// <param name="mode">The screen mode.</param>
    /// <param name="model">The model.</param>
    /// <param name="expected">
    ///  The trace's hash, of a picture that is drawn as it is asked for or on every cycle.
    /// </param>
    [TestMethod]
    [DataRow(0, BbcModel.ModelB, "8A2B9E1C4FB69457")]
    [DataRow(2, BbcModel.ModelB, "1717C6AD3BC97C36")]
    [DataRow(3, BbcModel.ModelB, "0F9138C8ACA2D966")]
    [DataRow(4, BbcModel.ModelA, "619EDC4AD3D55FF7")]
    [DataRow(5, BbcModel.ModelB, "947713A006567E62")]
    [DataRow(7, BbcModel.ModelA, "216947C865AF4555")]
    [DataRow(7, BbcModel.ModelB, "14B1E61E26D3EED2")]
    public void ClockTrace(int mode, BbcModel model, string expected)
    {
        Parallel.For(0, 2, watched => Trace(mode, model, watched != 0).Should().Be(expected));
    }

    private static string Trace(int mode, BbcModel model, bool isWatched)
    {
        Random random = new(0x6502 + mode);
        byte control = mode switch { 0 => 0x9C, 2 => 0xF4, 3 => 0x9C, 4 => 0x88, 5 => 0xC4, _ => 0x4B };
        byte[] table = mode switch { 0 or 2 => s_mode0, 3 => s_mode3, 7 => s_mode7, _ => s_mode4 };
        byte[] characters = new byte[BbcRoms.CharacterRomSize];
        random.NextBytes(characters);
        BbcMachine machine = new(new BbcRoms(new byte[BbcRoms.RomSize], characters), model);
        BbcBus bus = machine.Bus;
        BbcVideo video = bus.Video;
        random.NextBytes(bus.Ram);
        byte[] pixels = new byte[video.Width * video.Height * 4];
        ulong trace = 0;
        int sent = 0;
        CollectingAudioSink sink = new();
        bus.Acia.Transmitted = value => Sample(value, bus.Cycles);

        // The slow bus and the latch are outputs. CA1 is the vertical sync, CB2 the light pen's strobe.
        SetVia(3, 0xFF);
        SetVia(2, 0x0F);
        SetVia(12, 0xE4);
        SetVia(11, 0x40);
        SetVia(14, 0xD3);
        SetVia(4, 0x0E);
        SetVia(5, 0x27);
        if (bus.UserVia is not null)
        {
            // The user VIA's timer runs on, and its interrupt is never taken for long.
            bus.Write(0xFE6B, 0x40);
            bus.Write(0xFE6E, 0xC2);
            bus.Write(0xFE64, 0x34);
            bus.Write(0xFE65, 0x12);
        }

        Shape();
        for (int logical = 0; logical < 16; logical++) { bus.Write(0xFE21, (byte)((logical << 4) | (logical ^ 7))); }
        Advance((BbcTiming.CyclesPerFrame * 2) + 179);
        Picture(scanned: true);
        for (int step = 0; step < 4000; step++)
        {
            Advance(step % 43 == 0 ? random.Next(20000, 60000) : random.Next(400));
            byte data = (byte)random.Next(256);
            switch (step % 20)
            {
                case 0: bus.Write(0xFE21, data); break;
                case 1:
                    // Bytes that have just been shown, among others, and the picture before the beam comes round again.
                    Advance(random.Next(16000));
                    for (int count = 0; count < 2048; count++) { bus.Write((ushort)random.Next(0x8000), data); }
                    if (step % 3 == 0) { Picture(scanned: true); }
                    break;
                case 2:
                case 3:
                    for (int count = 0; count < 40; count++)
                    {
                        bus.Write((ushort)random.Next(0x8000), data);
                        Advance(random.Next(9));
                    }

                    break;
                case 4: bus.Write(0xFE20, (byte)(control ^ (data & ((step & 1) != 0 ? 0x01 : 0xF1)))); break;
                case 5: SetVia(0, (byte)(4 | (data & 9))); break;
                case 6: SetCrtc(12, data); break;
                case 7: SetCrtc(13, data); break;
                case 8: SetCrtc(14, (byte)((data & 7) + table[12])); break;
                case 9:
                case 10:
                case 11: SetSound(data); break;
                case 12:
                    // The light pen, then where it was.
                    SetVia(12, 0xC4);
                    Advance(random.Next(5));
                    SetVia(12, 0xE4);
                    Advance(random.Next(5));
                    bus.Write(0xFE00, 16);
                    Sample(bus.Read(0xFE01));
                    bus.Write(0xFE00, 17);
                    Sample(bus.Read(0xFE01));
                    break;
                case 13:
                    for (int register = 4; register < 14; register++) { Sample(bus.Read((ushort)(0xFE40 + register))); }
                    break;
                case 14: SetSerial(data); break;
                case 15:
                    bus.Write(0xFE09, data);
                    Sample(bus.Read(0xFE08), bus.Read(0xFE09));
                    break;
                case 16:
                    // The keyboard scans, or the CPU looks at a key.
                    SetVia(0, (byte)(3 | (data & 8)));
                    SetVia(1, (byte)(data >> 1));
                    Sample(bus.Read(0xFE41), bus.Keyboard.Column);
                    break;
                case 17:
                    BbcKey key = (BbcKey)((data & 0x07) | 0x10);
                    if ((data & 0x40) != 0) { bus.Keyboard.Press(key); }
                    else if ((data & 0x20) != 0) { bus.Keyboard.ReleaseAll(); }
                    else { bus.Keyboard.Release(key); }
                    break;
                case 18:
                    bus.Write(0xFEC0, data);

                    // A character for the printer, whose acknowledge interrupts.
                    bus.Write(0xFE61, data);
                    bus.Write(0xFE6C, 0x0C);
                    bus.Write(0xFE6C, 0x0E);
                    break;
                default:
                    Sample(bus.Read(0xFEC0), bus.Read(0xFEC1));
                    Sample(video.Crtc.Address, video.Crtc.Fields);
                    Sample(bus.SerialUla.Carrier ? 1 : 0, machine.Cassette.Position);
                    break;
            }

            if (step % 97 == 0)
            {
                // The syncs' places and widths, the skews, and the counts that lead to them. The display can fill the line,
                // so it never turns off.
                foreach (int register in (int[])[1, 2, 3, 4, 6, 7, 8, 9])
                {
                    if (random.Next(2) == 0) { continue; }
                    int limit = register switch
                    {
                        1 => table[0] * 2,
                        2 => table[0],
                        3 or 8 => 256,
                        _ => table[register] + 3
                    };

                    SetCrtc(register, (byte)random.Next(limit));
                }
            }

            if (step % 97 == 30)
            {
                // Lines, some of which go round the column counter, with the next frame somewhere else.
                for (int count = 0; count < 6; count++)
                {
                    SetCrtc(0, 255);
                    Advance(random.Next(150, 900));
                    SetCrtc(0, table[0]);
                    SetCrtc(12, (byte)random.Next(256));
                    Advance(random.Next(200));
                    bus.Write(0xFE21, (byte)count);
                    Advance(random.Next(600));
                    for (int write = 0; write < 2048; write++) { bus.Write((ushort)random.Next(0x8000), data); }
                    Picture(scanned: true);
                }
            }

            if (step % 97 == 45)
            {
                // The light pen's strobe rising as the converter finishes, which ends CB2's handshake.
                SetVia(12, 0x84);
                SetVia(0, 0x0E);
                bus.Write(0xFEC0, 0);
                Advance(25_000);
                bus.Write(0xFE00, 16);
                Sample(bus.Read(0xFE01));
                bus.Write(0xFE00, 17);
                Sample(bus.Read(0xFE01));
                SetVia(12, 0xE4);
            }

            if (step % 97 == 60) { Shape(); }
            if (step == 500) { machine.Audio.Sink = sink; }
            if (step % 1301 == 0) { machine.Audio.Flush(); }
            if (step % 611 == 0) { bus.Keyboard.Type((byte)'q'); }
            if (step % 211 == 0)
            {
                // Silence, no keys and no tape, for long enough that everything rests.
                foreach (byte quiet in (byte[])[0x9F, 0xBF, 0xDF, 0xFF]) { SetSound(quiet); }
                bus.Keyboard.ReleaseAll();
                bus.Write(0xFE10, (byte)(data & 0x7F));
                Advance(200_000);
            }

            if (step == 1500)
            {
                machine.Cassette.Insert(AcornTapeBuilder.Build([new("TRACE", 0, 0, [1, 2, 3, 4])]), "trace.uef");
                machine.Cassette.Play();
            }

            if (step == 3000) { machine.Cassette.Record(); }
            if (step == 3456) { machine.PressBreak(); }
        }

        machine.Audio.Flush();
        Picture(scanned: true);
        Picture(scanned: false);
        foreach (int half in machine.Cassette.Tape?.HalfCycles ?? []) { Sample(half); }
        sink.Samples.Length.Should().BePositive();
        foreach (float value in sink.Samples) { Sample(BitConverter.SingleToInt32Bits(value)); }
        return trace.ToString("X16");

        void Advance(int count)
        {
            for (int cycle = 0; cycle < count; cycle++)
            {
                bus.Tick();
                if (isWatched) { _ = video.Crtc; }
                Sample(bus.InterruptRequested ? 1 : 0);
                if (sent != sink.Samples.Length)
                {
                    // A block goes in the cycle that fills it.
                    sent = sink.Samples.Length;
                    Sample(bus.Cycles);
                }

                // The operating system takes most interrupts soon.
                if (bus.InterruptRequested && bus.Cycles % 157 == 0)
                {
                    Sample(bus.Read(0xFE4D), bus.Read(0xFE08));
                    SetVia(13, 0x7F);
                    bus.Write(0xFE6D, 0x7F);
                }
            }
        }

        void Shape()
        {
            bus.Write(0xFE20, control);
            for (int register = 0; register < table.Length; register++) { SetCrtc(register, table[register]); }
        }

        void Picture(bool scanned)
        {
            video.Render(pixels, scanned);
            foreach (int value in MemoryMarshal.Cast<byte, int>(pixels)) { Sample(value); }
        }

        void SetCrtc(int register, byte value)
        {
            bus.Write(0xFE00, (byte)register);
            bus.Write(0xFE01, value);
        }

        void SetVia(int register, byte value) => bus.Write((ushort)(0xFE40 + register), value);

        void SetSound(byte value)
        {
            // The latch's bit 0 low is the sound chip's write enable.
            SetVia(0, 0x0B);
            SetVia(15, value);
            SetVia(0, 0x00);
            SetVia(0, 0x08);
        }

        void SetSerial(byte value)
        {
            if ((value & 0x03) == 0) { bus.Write(0xFE08, 0x03); }
            bus.Write(0xFE08, (byte)((value & 0xFC) | 0x01));
            bus.Write(0xFE10, (byte)random.Next(256));
        }

        void Sample(params ReadOnlySpan<long> values)
        {
            foreach (long value in values) { trace = (trace ^ (ulong)value) * 1_099_511_628_211; }
        }
    }
}
