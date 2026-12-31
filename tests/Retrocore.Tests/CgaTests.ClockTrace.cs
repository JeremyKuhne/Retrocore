// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Pc;

namespace Retrocore.Tests;

public partial class CgaTests
{
    /// <summary>
    ///  Matches the eager card at d2673431f, with waits sampled on every clock and uneven observations of the beam.
    ///  The hashes have changed since only because the card's counter starts at 2.
    /// </summary>
    /// <param name="monitor">The attached monitor.</param>
    /// <param name="version">The board revision.</param>
    /// <param name="expected">The original trace hash.</param>
    [TestMethod]
    [DataRow(CgaMonitor.Rgb, CgaVersion.Old, "B884DB4698A2BF17")]
    [DataRow(CgaMonitor.Composite, CgaVersion.Old, "0592DE1CBD49BDFF")]
    [DataRow(CgaMonitor.Composite, CgaVersion.New, "CFBB4DA28A9B7223")]
    [DataRow(CgaMonitor.Television, CgaVersion.New, "A2744C4CFF792B43")]
    public void ClockTrace(CgaMonitor monitor, CgaVersion version, string expected)
    {
        Random random = new(0x6845);
        byte[] characters = new byte[PcRoms.CharacterSize];
        random.NextBytes(characters);
        ulong trace = 0;
        foreach (byte mode in new byte[] { 0x28, 0x29, 0x2A, 0x1A })
        {
            byte[] timing = (mode & 2) != 0 ? s_graphics : (mode & 1) != 0 ? s_text80 : s_text40;
            Cga video = Create(timing, mode, characters, version);
            byte[] pixels = new byte[video.Width * video.Height * 4];
            Sample(video.Width);
            Sample(video.Height);
            Sample(video.CyclesPerFrame);
            video.Monitor = monitor;
            random.NextBytes(video.Memory);
            video.WritePort(0x3D9, 0x26);
            Advance((video.CyclesPerFrame * 2) + 179);
            Picture();
            for (int step = 0; step < 1000; step++)
            {
                Advance(step % 43 == 0 ? random.Next(5000, 9800) : random.Next(310));
                byte data = (byte)random.Next(256);
                uint address = Cga.MemoryAddress + (uint)random.Next(Cga.MemorySize);
                switch (step % 16)
                {
                    case 0:
                        video.SelectMemory(address, data);
                        Advance(random.Next(5));
                        video.SelectMemory(address, value: null);
                        Advance(23);
                        break;
                    case 1:
                    case 2:
                    case 3: video.WriteMemory(address, data); break;
                    case 4: Sample(video.ReadMemory(address)); break;
                    case 5: Sample(video.PeekMemory(address)); break;
                    case 6: video.WritePort(0x3D9, data); break;
                    case 7:
                        video.ReadPort(0x3DB);
                        Advance(random.Next(20));
                        video.WritePort(0x3DC, 0);
                        Sample(LightPenLow(video));
                        break;
                    case 8: SetRegister(video, 3, (byte)(data & 0x0F)); break;
                    case 9: SetRegister(video, 13, data); break;
                    case 10: SetRegister(video, 15, data); break;
                    case 11: video.WritePort(0x3D8, (byte)(mode ^ (data & 0x0D))); break;
                    case 12: video.WritePort(0x3D8, mode); break;
                    case 13: Sample(video.Crtc.Address); break;
                    case 14: Sample(video.Memory[address - Cga.MemoryAddress]); break;
                    default: Sample(video.ReadPort(0x3DA)); break;
                }

                if (step % 137 == 0) { Picture(); }
                if (step == 621)
                {
                    video.SelectMemory(address, data);
                    Advance(2);
                    video.Reset();
                    video.WritePort(0x3D8, mode);
                }
            }

            Picture();
            Picture(scanned: false);

            void Advance(int clocks)
            {
                for (int clock = 0; clock < clocks; clock++)
                {
                    video.Clock();
                    Sample(video.IsReady ? 1 : 0);
                }
            }

            void Picture(bool scanned = true)
            {
                video.Render(pixels, scanned);
                foreach (byte value in pixels) { Sample(value); }
            }
        }

        Assert.AreEqual(expected, trace.ToString("X16"));

        void Sample(int value) => trace = (trace ^ (uint)value) * 1_099_511_628_211;
    }
}
