// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Pc;
using Retrocore.Machines.Tandy1000;

namespace Retrocore.Tests;

public partial class Tandy1000VideoTests
{
    /// <summary>
    ///  Matches the eager video at aca4d8b6d, with the vertical sync sampled on every clock and uneven observations of the
    ///  beam. The SX's hash has changed since, because R4 and R9 written within a line no longer make that line the
    ///  frame's last (see <see cref="Machines.Chips.Crtc6845"/>).
    /// </summary>
    /// <param name="monitor">The connection to the display.</param>
    /// <param name="isSx">Whether it is the 1000 SX's.</param>
    /// <param name="expected">The original trace hash.</param>
    [TestMethod]
    [DataRow(CgaMonitor.Rgb, false, "028A1CF9B348D287")]
    [DataRow(CgaMonitor.Composite, true, "1F5C30E02333789F")]
    public void ClockTrace(CgaMonitor monitor, bool isSx, string expected)
    {
        Random random = new(0x6845);
        byte[] characters = new byte[Tandy1000Video.CharacterSize];
        random.NextBytes(characters);
        byte[] pixels = new byte[Tandy1000Video.FrameWidth * Tandy1000Video.FrameHeight * 4];
        ulong trace = 0;
        foreach ((byte[] table, byte mode, byte control, byte pages) in
            ((byte[], byte, byte, byte)[])
            [
                (s_text40, 0x28, 0x00, 0x3F),
                (s_text80, 0x29, 0x04, 0x24),
                (s_graphics40, 0x2A, 0x00, 0x00),
                (s_graphics40, 0x1E, 0x00, 0x12),
                (s_graphics40, 0x0A, 0x10, 0x3F),
                (s_graphics80, 0x0B, 0x10, 0xF6),
                (s_graphics80, 0x0B, 0x08, 0xF6),
                (s_graphics80, 0x1F, 0x00, 0xC0)
            ])
        {
            Tandy1000Video video = Create(table, mode, pages, characters, isSx);
            random.NextBytes(video.Memory);
            WriteArray(video, 3, control);
            video.Monitor = monitor;
            int dots = isSx ? Tandy1000Timing.DotsPerFastClock : Tandy1000Timing.DotsPerSlowClock;
            Advance((Tandy1000Video.DotsPerFrame * 2 / dots) + 179);
            Picture(scanned: true);
            for (int step = 0; step < 800; step++)
            {
                Advance(step % 43 == 0 ? random.Next(5000, 9800) : random.Next(310));
                byte data = (byte)random.Next(256);
                int address = random.Next(Tandy1000Video.MemorySize);
                switch (step % 16)
                {
                    case 0: SetRegister(video, 5, (byte)(data & 7)); break;
                    case 1:
                    case 2:
                        for (int count = 0; count < 40; count++)
                        {
                            video.WriteMemory(random.Next(Tandy1000Video.MemorySize), data);
                            Advance(random.Next(6));
                        }

                        break;
                    case 3: video.Memory[address] = data; break;
                    case 4:
                        WriteArray(video, (byte)(0x10 | (data & 0x0F)), (byte)(data >> 4));
                        video.Write(0x3DA, 0);
                        break;
                    case 5: WriteArray(video, (byte)(1 + (data & 1)), (byte)(data >> 4)); break;
                    case 6: video.Write(0x3DA, (byte)(data & 0x1F)); break;
                    case 7:
                        video.Write(0x3DB, 0);
                        Advance(random.Next(20));
                        video.Write(0x3DC, 0);
                        Sample(LightPenLow(video));
                        break;
                    case 8: SetRegister(video, 3, data); break;
                    case 9: SetRegister(video, 13, data); break;
                    case 10: SetRegister(video, 15, data); break;
                    case 11: video.Write(0x3D8, (byte)(mode ^ (data & 0x0D))); break;
                    case 12: video.Write(0x3D8, mode); break;
                    case 13: Sample(video.Crtc.Address); break;
                    case 14:
                        video.Write(0x3DF, (byte)(pages ^ (data & 0x07)));
                        video.Write(0x3DD, (byte)(data >> 3));
                        video.Write(0x3D9, data);
                        break;
                    default:
                        for (int count = 0; count < 20; count++)
                        {
                            Sample(video.Read(0x3DA));
                            Advance(random.Next(8));
                        }

                        break;
                }

                if (step % 97 == 0)
                {
                    // The vertical sync's place, and the row and line counts that lead to it.
                    SetRegister(video, 7, (byte)random.Next(table[4] + 3));
                    SetRegister(video, 8, (byte)random.Next(4));
                    SetRegister(video, 9, (byte)random.Next(10));
                }

                if (step % 97 == 60)
                {
                    SetRegister(video, 4, table[4]);
                    SetRegister(video, 7, table[7]);
                    SetRegister(video, 8, table[8]);
                    SetRegister(video, 9, table[9]);
                }

                if (step % 137 == 0) { Picture(scanned: true); }
                if (step == 621)
                {
                    video.Reset();
                    video.Write(0x3D8, mode);
                }
            }

            Picture(scanned: true);
            Picture(scanned: false);

            void Advance(int clocks)
            {
                for (int clock = 0; clock < clocks; clock++)
                {
                    video.Advance(dots);
                    Sample(video.VerticalSync ? 1 : 0);
                }
            }

            void Picture(bool scanned)
            {
                video.Render(pixels, scanned);
                foreach (byte value in pixels) { Sample(value); }
            }
        }

        Assert.AreEqual(expected, trace.ToString("X16"));

        void Sample(int value) => trace = (trace ^ (uint)value) * 1_099_511_628_211;
    }
}
