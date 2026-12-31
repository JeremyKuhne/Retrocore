// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;
using System.Security.Cryptography;
using Retrocore.Machines;
using Retrocore.Machines.Cpc;

namespace Retrocore.Tests;

/// <summary>
///  The CPC's picture, interrupt and sound against traces of when they ran on every microsecond.
/// </summary>
[TestClass]
public class CpcClockTraceTests
{
    // The firmware's 6845 registers for 50 Hz, a picture that runs on from the RAM's third block to its fourth with
    // a delayed display enable, short frames of short lines, and horizontal syncs that end as the line does.
    private static readonly byte[][] s_crtcs =
    [
        [63, 40, 46, 0x8E, 38, 0, 25, 30, 0, 7, 0, 0, 0x30, 0],
        [63, 48, 50, 0x86, 38, 3, 34, 35, 0x10, 7, 0, 0, 0x2F, 0x80],
        [40, 32, 34, 0x54, 11, 2, 9, 10, 0, 3, 0, 0, 0x13, 0xF0],
        [63, 40, 50, 0x8E, 38, 0, 25, 30, 0, 7, 0, 0, 0x30, 0]
    ];

    /// <summary>
    ///  A write to a row's start doesn't change what was shown of it, after a line that went round the 6845's column
    ///  counter and so ended far from the start.
    /// </summary>
    [TestMethod]
    public void WriteAfterALineThatGoesRound()
    {
        Assert.AreEqual(Show(isWatched: true), Show(isWatched: false));

        static string Show(bool isWatched)
        {
            CpcBus bus = new CpcMachine(CpcModel.Cpc6128, new(new byte[0x8000], new byte[0x4000])).Bus;
            new Random(6845).NextBytes(bus.Ram);
            ReadOnlySpan<byte> table = [63, 32, 46, 0x8E, 38, 0, 25, 30, 0, 7, 0, 0, 0x3F, 0xE0];
            for (int register = 0; register < table.Length; register++) { SetCrtc(register, table[register]); }
            for (int pen = 0; pen < CpcVideo.BorderPen; pen++) { SetColour(pen, pen + 3); }
            Advance(bus.Video.CyclesPerFrame * 2);
            while (bus.Video.Crtc.Address != 0x3FE0 || bus.Video.Crtc.RowAddress != 1) { bus.Tick(); }

            // The line is let go on past its end, and the next frame is moved away from this one's RAM. A microsecond,
            // a character of the 6845's, is four clocks.
            SetCrtc(0, 255);
            Advance(4 * 200);
            SetCrtc(0, 63);
            SetCrtc(12, 0x10);
            SetCrtc(13, 0);
            Advance(4 * 96);
            SetColour(1, 7);
            Advance(4 * 44);
            if (isWatched)
            {
                bus.Video.Crtc.RowAddress.Should().Be(2);
                bus.Video.Crtc.Address.Should().BeInRange(0x3FF0, 0x3FFF);
            }

            for (int address = 0xC000; address < 0x10000; address++) { bus.Write((ushort)address, 0xFF); }
            Advance(4 * 100);
            byte[] pixels = new byte[bus.Video.Width * bus.Video.Height * 4];
            bus.Video.Render(pixels, scanned: true);
            return Convert.ToHexString(SHA256.HashData(pixels));

            void Advance(int count)
            {
                for (int clock = 0; clock < count; clock++) { bus.Tick(); }
            }

            void SetCrtc(int register, byte value)
            {
                bus.Out(0xBC00, (byte)register);
                bus.Out(0xBD00, value);
            }

            void SetColour(int pen, int colour)
            {
                bus.Out(0x7F00, (byte)pen);
                bus.Out(0x7F00, (byte)(0x40 | colour));
            }
        }
    }

    /// <summary>
    ///  Matches the video that draws every microsecond as it passes, with the interrupt sampled on every clock and uneven
    ///  observations of the rest.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   To make the hashes again after a change to the picture, edit <see cref="CpcVideo"/> for the run so that it draws
    ///   no characters together and finds an interrupt due in every microsecond.
    ///  </para>
    /// </remarks>
    /// <param name="setting">The 6845's registers.</param>
    /// <param name="expected">The hash of its trace.</param>
    [TestMethod]
    [DataRow(0, "41A77151A2C6074F")]
    [DataRow(1, "A0EBEC724EBF6B0A")]
    [DataRow(2, "1FAA3AAE8A768A7D")]
    [DataRow(3, "506E4D28E9475CB3")]
    public void ClockTrace(int setting, string expected)
    {
        Random random = new(0x6845 + setting);
        byte[] table = s_crtcs[setting];
        CpcMachine machine = new(CpcModel.Cpc6128, new(new byte[0x8000], new byte[0x4000]));
        CpcBus bus = machine.Bus;
        CpcVideo video = bus.Video;
        random.NextBytes(bus.Ram);

        // The traces have the printer's BUSY as 0, as it is with something on the port.
        bus.PrinterPort.Device.Watched = true;
        byte[] pixels = new byte[video.Width * video.Height * 4];
        ulong trace = 0;
        long clocks = 0;
        int sent = 0;
        CollectingAudioSink sink = new();

        WritePpi(3, 0x82);
        for (int register = 0; register < table.Length; register++) { SetCrtc(register, table[register]); }
        for (int pen = 0; pen <= CpcVideo.BorderPen; pen++) { SetColour(pen, pen + 3); }
        Advance((video.CyclesPerFrame * 2) + 179);
        Picture(scanned: true);
        for (int step = 0; step < 6000; step++)
        {
            Advance(step % 43 == 0 ? random.Next(20000, 60000) : random.Next(400));
            byte data = (byte)random.Next(256);
            switch (step % 16)
            {
                case 0: SetColour(data % 17, random.Next(32)); break;
                case 1:
                    // Bytes that have just been shown, among others, and the picture before the beam comes round again.
                    Advance(random.Next(8000));
                    for (int count = 0; count < 2048; count++) { bus.Write((ushort)random.Next(0x10000), data); }
                    if (step % 3 == 0) { Picture(scanned: true); }
                    break;
                case 2:
                case 3:
                    for (int count = 0; count < 40; count++)
                    {
                        bus.Write((ushort)random.Next(0x10000), data);
                        Advance(random.Next(9));
                    }

                    break;
                case 4: bus.Out(0x7F00, (byte)(0x8C | (data & 0x03))); break;
                case 5: bus.Out(0x7F00, (byte)(0xC0 | (data & 0x07))); break;
                case 6: SetCrtc(12, data); break;
                case 7: SetCrtc(13, data); break;
                case 8:
                    for (int count = 0; count < 20; count++)
                    {
                        Sample(bus.In(0xF500));
                        Advance(random.Next(8));
                    }

                    break;
                case 9:
                case 10:
                case 11: SetSound(random.Next(14), data); break;
                case 12: Sample(video.InterruptCounter + (video.Mode << 8)); break;
                case 13: if ((data & 1) != 0) { bus.Out(0x7F00, 0x9C); } break;
                case 14: Sample(video.Crtc.Address); break;
                default: SetSound(7, data); break;
            }

            if (step % 97 == 0)
            {
                // The syncs' places and widths, and the counts that lead to them.
                foreach (int register in (int[])[2, 3, 4, 7, 8, 9])
                {
                    if (random.Next(2) == 0) { continue; }
                    int limit = register is 2 or 3 ? 256 : register is 8 ? 4 : table[register] + 3;
                    SetCrtc(register, (byte)random.Next(limit));
                }
            }

            if (step % 97 == 30)
            {
                // Lines, some of which go round the column counter, with the next frame somewhere else.
                for (int count = 0; count < 8; count++)
                {
                    SetCrtc(0, 255);
                    Advance(random.Next(300, 900));
                    SetCrtc(0, table[0]);
                    SetCrtc(12, (byte)random.Next(256));
                    Advance(random.Next(200));
                    SetColour(1, count);
                    Advance(random.Next(600));
                    for (int write = 0; write < 2048; write++) { bus.Write((ushort)random.Next(0x10000), data); }
                    Picture(scanned: true);
                }
            }

            if (step % 97 == 60)
            {
                for (int register = 0; register < 10; register++) { SetCrtc(register, table[register]); }
            }

            if (step == 1000) { ((IAudioSource)machine).Attach(sink); }
            if (step % 1301 == 0) { ((IAudioSource)machine).Flush(); }
            if (step % 211 == 0)
            {
                // Quiet, but for a fixed level.
                SetSound(7, 0x3F);
                SetSound(8, data & 15);
                SetSound(9, 0);
                SetSound(10, 0);
                Advance(30000);
            }

            if (step == 4321)
            {
                bus.Reset();
                WritePpi(3, 0x82);
            }
        }

        ((IAudioSource)machine).Flush();
        Picture(scanned: true);
        Picture(scanned: false);
        sink.Samples.Length.Should().BePositive();
        foreach (float value in sink.Samples) { Sample(BitConverter.SingleToInt32Bits(value)); }
        Assert.AreEqual(expected, trace.ToString("X16"));

        void Advance(int count)
        {
            for (int clock = 0; clock < count; clock++)
            {
                bus.Tick();
                clocks++;
                Sample(video.InterruptRequest ? 1 : 0);
                if (sent != sink.Samples.Length)
                {
                    // A block goes in the clock that fills it.
                    sent = sink.Samples.Length;
                    Sample((int)clocks);
                }

                // The Z80 takes most interrupts soon.
                if (video.InterruptRequest && clocks % 157 == 0) { video.Acknowledge(); }
            }
        }

        void Picture(bool scanned)
        {
            video.Render(pixels, scanned);
            foreach (int value in MemoryMarshal.Cast<byte, int>(pixels)) { Sample(value); }
        }

        void SetCrtc(int register, byte value)
        {
            bus.Out(0xBC00, (byte)register);
            bus.Out(0xBD00, value);
        }

        void SetColour(int pen, int colour)
        {
            bus.Out(0x7F00, (byte)pen);
            bus.Out(0x7F00, (byte)(0x40 | colour));
        }

        void WritePpi(int register, int value) => bus.Out((ushort)(0xF400 | (register << 8)), (byte)value);

        void SetSound(int register, int value)
        {
            WritePpi(0, register);
            WritePpi(2, 0xC0);
            WritePpi(2, 0);
            WritePpi(0, value);
            WritePpi(2, 0x80);
            WritePpi(2, 0);
        }

        void Sample(int value) => trace = (trace ^ (uint)value) * 1_099_511_628_211;
    }
}
