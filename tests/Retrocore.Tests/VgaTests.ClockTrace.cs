// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Pc;

namespace Retrocore.Tests;

public partial class VgaTests
{
    /// <summary>
    ///  Matches the eager card at 380f17b7d: both bus lines on every clock, and register, DAC, memory and
    ///  picture observations at uneven intervals in every mode in the BIOS table and an unchained 256-color mode.
    /// </summary>
    /// <param name="monitor">The attached monitor.</param>
    /// <param name="expected">The original trace hash.</param>
    [TestMethod]
    [DataRow(VgaMonitor.Color, "4F8F7EA14AD6905F")]
    [DataRow(VgaMonitor.Monochrome, "4BAA28A8B48007B3")]
    public void ClockTrace(VgaMonitor monitor, string expected)
    {
        Random random = new(0x350);
        ulong trace = 0;
        foreach (string mode in s_modes.Keys.Append("X"))
        {
            Vga video = new(new byte[PcRoms.VgaBiosSize], monitor);
            video.WritePort(EnablePort, 8);
            SetMode(video, "12");
            for (int plane = 0; plane < 4; plane++)
            {
                WriteIndexed(video, 0x3C4, 2, (byte)(1 << plane));
                for (uint offset = 0; offset < 0x10000; offset++)
                {
                    video.WriteMemory(Graphics + offset, (byte)random.Next(256));
                }
            }

            video.WritePort(0x3C8, 0);
            for (int color = 0; color < 256 * 3; color++) { video.WritePort(0x3C9, (byte)random.Next(64)); }
            SetMode(video, mode == "X" ? "13" : mode);
            VgaCrtc controller = video.Crtc;
            ImsG171 dac = video.Dac;
            int crtc = video.HasPort(0x3B4) ? 0x3B4 : 0x3D4;
            if (mode == "X")
            {
                WriteIndexed(video, 0x3C4, 4, 0x06);
                WriteIndexed(video, crtc, 0x14, 0);
                WriteIndexed(video, crtc, 0x17, 0xE3);
            }

            int status = crtc + 6;
            uint window = (video.Memory.Graphics[6] & 0x0C) switch
            {
                8 => MonochromeText,
                12 => ColorText,
                _ => Graphics
            };

            Advance(390_019);
            Picture();
            WriteIndexed(video, crtc, 0x11, (byte)((video.Crtc.Registers[0x11] & 15) | 0x10));
            for (int step = 0; step < 500; step++)
            {
                Advance(step % 43 == 0 ? random.Next(8000) : random.Next(90));
                byte data = (byte)random.Next(256);
                uint address = window + (uint)random.Next(0x6000);
                switch (step % 17)
                {
                    case 0:
                        video.SelectMemory(address, value: null);
                        Advance(random.Next(3));
                        video.WritePort(0x3C2, (byte)(video.Miscellaneous ^ 4));
                        Advance(7);
                        break;
                    case 1: video.WriteMemory(address, data); break;
                    case 2: Sample(video.ReadMemory(address)); break;
                    case 3: Sample(video.PeekMemory(address)); break;
                    case 4: WriteIndexed(video, 0x3CE, random.Next(9), data); break;
                    case 5: WriteIndexed(video, crtc, 0x0D, data); break;
                    case 6: WriteIndexed(video, crtc, 0x18, data); break;
                    case 7: WriteAttribute(video, 0x13, (byte)(data & 7)); break;
                    case 8: WriteAttribute(video, 0x12, data); break;
                    case 9:
                        video.WritePort(0x3C8, data);
                        video.WritePort(0x3C9, data);
                        break;
                    case 10:
                        video.WritePort(0x3C7, data);
                        Sample(video.ReadPort(0x3C7));
                        Sample(video.ReadPort(0x3C9));
                        break;
                    case 11: dac.Write(2, data); break;
                    case 12: WriteIndexed(video, crtc, 0x0F, data); break;
                    case 13: WriteIndexed(video, 0x3C4, 1, (byte)(data & 0x3D)); break;
                    case 14: WriteIndexed(video, crtc, random.Next(5), data); break;
                    case 15: WriteIndexed(video, crtc, 0x11, (byte)(data & 0x3F)); break;
                    default: Sample(video.ReadPort(0x3C2)); break;
                }

                Sample(video.ReadPort(status));
                if (step % 61 == 0) { Picture(); }
                if (step == 291)
                {
                    video.Reset();
                    SetMode(video, mode == "X" ? "13" : mode);
                }
            }

            void Advance(int clocks)
            {
                for (int clock = 0; clock < clocks; clock++)
                {
                    video.Clock();
                    Sample(video.InterruptRequests | (video.IsReady ? 1 : 0));
                }
            }

            void Picture()
            {
                int line = controller.Line;
                Sample(video.Width);
                Sample(video.Height);
                Sample(video.CyclesPerFrame);
                Sample(line);
                foreach (byte value in video.RenderBitmap()) { Sample(value); }
            }
        }

        Assert.AreEqual(expected, trace.ToString("X16"));

        void Sample(int value) => trace = (trace ^ (uint)value) * 1_099_511_628_211;
    }
}
