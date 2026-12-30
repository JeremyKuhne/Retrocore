// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using BenchmarkDotNet.Attributes;
using Retrocore.Machines.Acorn;

namespace Retrocore.Perf;

/// <summary>
///  Measures copying a scanned BBC Micro Mode 7 teletext frame versus rendering a full frame directly from memory.
/// </summary>
[MemoryDiagnoser]
public class BbcVideoBenchmarks
{
    private BbcVideo? _video;
    private byte[] _frame = [];

    /// <summary>
    ///  Configures a Mode 7 teletext screen with pseudo-random characters and colour/graphics control codes, then
    ///  scans one frame.
    /// </summary>
    [GlobalSetup]
    public void Setup()
    {
        byte[] ram = new byte[0x8000];
        byte[] rom = new byte[960];
        Random random = new(6845);
        random.NextBytes(rom);
        for (int index = 0; index < 1000; index++)
        {
            ram[0x7C00 + index] = (byte)random.Next(0x01, 0x7F);
        }

        BbcVideo video = new(ram, rom);
        video.Write(0, 0x4B);
        byte[] crtcRegisters = [63, 40, 51, 0x24, 30, 2, 25, 28, 0x93, 18, 0x72, 19, 0x28, 0x00];
        for (int index = 0; index < crtcRegisters.Length; index++)
        {
            video.Crtc.Write(0, (byte)index);
            video.Crtc.Write(1, crtcRegisters[index]);
        }

        for (int cycle = 0; cycle < BbcTiming.CyclesPerFrame * 2; cycle++)
        {
            video.Advance((cycle & 1) != 0);
        }

        _video = video;
        _frame = new byte[BbcVideo.FrameWidth * BbcVideo.FrameHeight * 4];
    }

    /// <summary>
    ///  Copies the beam-scanned frame into the caller buffer.
    /// </summary>
    /// <returns>A byte of the rendered frame.</returns>
    [Benchmark(Baseline = true)]
    public byte Scanned()
    {
        BbcVideo video = _video ?? throw new InvalidOperationException("Benchmark setup was not run.");
        video.Render(_frame, scanned: true);
        return _frame[^4];
    }

    /// <summary>
    ///  Simulates a full frame of Mode 7 teletext directly into the caller buffer without LOH allocation.
    /// </summary>
    /// <returns>A byte of the rendered frame.</returns>
    [Benchmark]
    public byte Direct()
    {
        BbcVideo video = _video ?? throw new InvalidOperationException("Benchmark setup was not run.");
        video.Render(_frame, scanned: false);
        return _frame[^4];
    }
}
