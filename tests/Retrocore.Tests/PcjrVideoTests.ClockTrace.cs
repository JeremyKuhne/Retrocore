// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Pc;

namespace Retrocore.Tests;

public partial class PcjrVideoTests
{
    /// <summary>
    ///  Matches the eager video at aca4d8b6d, with the vertical sync sampled on every clock and uneven observations of the
    ///  beam.
    /// </summary>
    /// <param name="monitor">The connection to the display.</param>
    /// <param name="kilobytes">The RAM.</param>
    /// <param name="expected">The original trace hash.</param>
    [TestMethod]
    [DataRow(CgaMonitor.Rgb, 128, "F71608B91698ABC5")]
    [DataRow(CgaMonitor.Composite, 128, "BDEE35419DFD811D")]
    [DataRow(CgaMonitor.Rgb, 64, "382656B6C0595411")]
    public void ClockTrace(CgaMonitor monitor, int kilobytes, string expected)
    {
        Random random = new(0x6845);
        byte[] memory = new byte[kilobytes * 1024];
        byte[] characters = new byte[PcjrRoms.CharacterSize];
        random.NextBytes(characters);
        byte[] pixels = new byte[PcjrVideo.FrameWidth * PcjrVideo.FrameHeight * 4];
        ulong trace = 0;
        foreach ((byte[] table, byte mode, byte control, byte pages) in
            ((byte[], byte, byte, byte)[])
            [
                (s_text40, 0x08, 0x02, 0x3F),
                (s_text80, 0x09, 0x00, 0x24),
                (s_graphics, 0x1A, 0x00, 0x7F),
                (s_wide, 0x1B, 0x00, 0xF6),
                (s_graphics, 0x0A, 0x02, 0x7F),
                (s_wide, 0x0B, 0x00, 0xF6),
                (s_graphics, 0x0E, 0x08, 0x7F)
            ])
        {
            random.NextBytes(memory);
            PcjrVideo video = Create(memory, table, mode, control, pages, characters);
            video.Monitor = monitor;
            Advance((video.CyclesPerFrame * 2) + 179);
            Picture(scanned: true);
            for (int step = 0; step < 800; step++)
            {
                Advance(step % 43 == 0 ? random.Next(5000, 9800) : random.Next(310));
                byte data = (byte)random.Next(256);
                int address = random.Next(memory.Length);
                switch (step % 16)
                {
                    case 0: SetRegister(video, 5, (byte)(data & 7)); break;
                    case 1:
                    case 2:
                        for (int count = 0; count < 40; count++)
                        {
                            video.WriteMemory(random.Next(memory.Length), data);
                            Advance(random.Next(6));
                        }

                        break;
                    case 3: video.WriteMemory(address, data); break;
                    case 4: SetGate(video, 0x10 | (data & 0x0F), (byte)(data >> 4)); break;
                    case 5: SetGate(video, 1 + (data & 1), (byte)(data >> 4)); break;
                    case 6:
                        // The address of a palette register blanks the screen until another is written.
                        video.Read(0x3DA);
                        video.Write(0x3DA, (byte)(data & 0x1F));
                        break;
                    case 7:
                        video.Write(0x3DB, 0);
                        Advance(random.Next(20));
                        video.Write(0x3DC, 0);
                        video.Write(0x3D4, 17);
                        Sample(video.Read(0x3D5));
                        break;
                    case 8: SetRegister(video, 3, data); break;
                    case 9: SetRegister(video, 13, data); break;
                    case 10: SetRegister(video, 15, data); break;
                    case 11: SetGate(video, 0, (byte)(mode ^ (data & 0x0D))); break;
                    case 12: SetGate(video, 0, mode); break;
                    case 13: Sample(video.Crtc.Address); break;
                    case 14: video.Write(0x3DF, (byte)(pages ^ (data & 0x07))); break;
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
                    SetGate(video, 0, mode);
                }
            }

            Picture(scanned: true);
            Picture(scanned: false);

            void Advance(int clocks)
            {
                for (int clock = 0; clock < clocks; clock++)
                {
                    video.Advance(PcTiming.DotsPerClock);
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

    private static void SetRegister(PcjrVideo video, int register, byte value)
    {
        video.Write(0x3D4, (byte)register);
        video.Write(0x3D5, value);
    }
}
