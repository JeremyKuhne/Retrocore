// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Pc;

namespace Retrocore.Tests;

public partial class EgaTests
{
    /// <summary>
    ///  Matches the eager card at d2673431f, sampling READY and IRQ 2 every clock without observing the beam.
    /// </summary>
    /// <param name="monitor">The attached monitor.</param>
    /// <param name="expected">The original trace hash.</param>
    [TestMethod]
    [DataRow(EgaMonitor.Color, "00B3927FD9EACE4A")]
    [DataRow(EgaMonitor.Enhanced, "8800A7E60DC97B40")]
    [DataRow(EgaMonitor.Monochrome, "2FD9030173346911")]
    public void ClockTrace(EgaMonitor monitor, string expected)
    {
        Random random = new(0x5154);
        ulong trace = 0;
        foreach (string mode in s_modes.Keys)
        {
            Ega video = Create("10", monitor, mode == "0F-64K" ? 64 : 256);
            byte[] data = new byte[video.Memory.PlaneSize];
            for (int plane = 0; plane < 4; plane++)
            {
                random.NextBytes(data);
                WriteIndexed(video, 0x3C4, 2, (byte)(1 << plane));
                for (int offset = 0; offset < data.Length; offset++)
                {
                    video.WriteMemory(Graphics + (uint)offset, data[offset]);
                }
            }

            SetMode(video, mode);
            int crtc = video.HasPort(0x3D4) ? 0x3D4 : 0x3B4;
            uint window = (video.Memory.Graphics[6] & 0x0C) switch
            {
                8 => 0xB0000,
                12 => ColorText,
                _ => Graphics
            };

            byte retraceEnd = (byte)(video.Crtc.Registers[0x11] & 0x0F);
            WriteIndexed(video, crtc, 0x11, (byte)(retraceEnd | 0x20));
            Advance(video.CyclesPerFrame * 2 + 19);
            Add(video.ScanLines);
            Advance(197);
            Picture();
            WriteIndexed(video, crtc, 0x11, (byte)(retraceEnd | 0x10));
            Advance(video.CyclesPerFrame + 107);
            Picture();

            for (int step = 0; step < 160; step++)
            {
                Advance(step % 13 == 0 ? random.Next(5000, 9000) : random.Next(1, 200));
                uint address = window + (uint)random.Next(0x1000);
                byte value = (byte)random.Next(256);
                switch (step % 12)
                {
                    case 0:
                        video.SelectMemory(address, value: null);
                        Advance(1);
                        video.WritePort(0x3C2, (byte)(video.Miscellaneous ^ 0x04));
                        Advance(8);
                        break;
                    case 1: video.WriteMemory(address, value); break;
                    case 2: Add(video.ReadMemory(address)); break;
                    case 3: Add(video.PeekMemory(address)); break;
                    case 4: WriteIndexed(video, crtc, 0x0D, value); break;
                    case 5: WriteAttribute(video, 0x13, (byte)(value & 7)); break;
                    case 6: WriteAttribute(video, value & 15, (byte)(value >> 2)); break;
                    case 7: WriteIndexed(video, crtc, 0x05, (byte)(value & 0x7F)); break;
                    case 8: WriteIndexed(video, 0x3C4, 1, (byte)(value & 0x0F)); break;
                    case 9:
                        video.WritePort(crtc + 8, 0);
                        video.WritePort(crtc + 7, 0);
                        video.WritePort(crtc, 0x10);
                        Add(video.ReadPort(crtc + 1));
                        break;
                    case 10: WriteIndexed(video, crtc, 0x11, (byte)(retraceEnd | (value & 0x30))); break;
                    case 11:
                        video.WritePort(0x3C2, (byte)(video.Miscellaneous | 0x04));
                        WriteIndexed(video, 0x3C4, 1, (byte)(video.Memory.Sequencer[1] & ~2));
                        video.SelectMemory(address, value);
                        video.Reset();
                        Advance(8);
                        SetMode(video, mode);
                        break;
                }

                Add(video.ReadPort(crtc + 6));
                Add(video.ReadPort(0x3C2));
                if (step % 37 == 0) { Picture(); }
            }

            void Advance(int clocks)
            {
                for (int clock = 0; clock < clocks; clock++)
                {
                    video.Clock();
                    Add(video.InterruptRequests | (video.IsReady ? 1 : 0));
                }
            }

            void Picture()
            {
                foreach (byte value in video.RenderBitmap()) { Add(value); }
                Advance(193);
                Add(video.Crtc.Line);
                Add(video.CyclesPerFrame);
            }
        }

        Assert.AreEqual(expected, trace.ToString("X16"));

        void Add(int value) => trace = (trace * 1_099_511_628_211) ^ (uint)value;
    }
}
