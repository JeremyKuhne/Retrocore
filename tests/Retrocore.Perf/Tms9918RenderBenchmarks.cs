// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using BenchmarkDotNet.Attributes;
using Retrocore.Machines.Chips;

namespace Retrocore.Perf;

/// <summary>
///  Measures expanding a scanned TMS9918A frame and rendering a frame directly from VDP memory.
/// </summary>
[MemoryDiagnoser]
public class Tms9918RenderBenchmarks
{
    private Tms9918? _vdp;
    private byte[] _frame = [];

    /// <summary>
    ///  Populates a TMS9928A Graphics II screen with pseudo-random patterns, colours, and four active sprites, then
    ///  scans one complete frame.
    /// </summary>
    [GlobalSetup]
    public void Setup()
    {
        Tms9918 vdp = new(Tms9918Model.Tms9928A);
        WriteRegister(vdp, 0, 0x02);
        WriteRegister(vdp, 1, 0x42);
        WriteRegister(vdp, 2, 0x06);
        WriteRegister(vdp, 3, 0xFF);
        WriteRegister(vdp, 4, 0x03);
        WriteRegister(vdp, 5, 0x36);
        WriteRegister(vdp, 6, 0x07);
        WriteRegister(vdp, 7, 0x04);

        Random random = new(9918);
        random.NextBytes(vdp.Memory);
        for (int sprite = 0; sprite < 4; sprite++)
        {
            int offset = 0x1B00 + (sprite * 4);
            vdp.Memory[offset] = (byte)(32 + (sprite * 24));
            vdp.Memory[offset + 1] = (byte)(24 + (sprite * 40));
            vdp.Memory[offset + 2] = (byte)(sprite * 4);
            vdp.Memory[offset + 3] = (byte)(2 + sprite);
        }

        vdp.Memory[0x1B10] = 208;
        vdp.Run(vdp.ClocksPerFrame);
        _vdp = vdp;
        _frame = new byte[vdp.Width * vdp.Height * 4];
    }

    /// <summary>
    ///  Expands the beam-scanned colour buffer into RGBA pixels.
    /// </summary>
    /// <returns>A byte of the rendered frame.</returns>
    [Benchmark(Baseline = true)]
    public byte Scanned()
    {
        Tms9918 vdp = _vdp ?? throw new InvalidOperationException("Benchmark setup was not run.");
        vdp.Render(_frame, scanned: true);
        return _frame[^4];
    }

    /// <summary>
    ///  Draws all rows from current VDP memory and expands them into RGBA pixels.
    /// </summary>
    /// <returns>A byte of the rendered frame.</returns>
    [Benchmark]
    public byte Direct()
    {
        Tms9918 vdp = _vdp ?? throw new InvalidOperationException("Benchmark setup was not run.");
        vdp.Render(_frame, scanned: false);
        return _frame[^4];
    }

    private static void WriteRegister(Tms9918 vdp, int register, byte value)
    {
        vdp.WriteControl(value);
        vdp.WriteControl((byte)(0x80 | register));
    }
}
