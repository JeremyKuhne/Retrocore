// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using BenchmarkDotNet.Attributes;
using Retrocore.Machines.Coco;

namespace Retrocore.Perf;

/// <summary>
///  Measures the CoCo 3's video: scanning a field, which captures each line as the beam starts it, through the
///  bus's tick, which also steps the keyboard, cassette and sound; and drawing a scanned frame. The GIME shows
///  320 x 225 at 16 colors, or the compatible mode's 32-column text.
/// </summary>
[MemoryDiagnoser]
public class Coco3VideoBenchmarks
{
    private CocoBus? _bus;
    private Coco3Video? _video;
    private byte[] _frame = [];

    /// <summary>
    ///  Gets or sets whether the compatible mode's text is shown rather than the GIME's graphics.
    /// </summary>
    [Params(false, true)]
    public bool Compatible { get; set; }

    /// <summary>
    ///  Builds a CoCo 3 with blank ROMs and pseudo-random RAM, in the mode, and scans a field.
    /// </summary>
    [GlobalSetup]
    public void Setup()
    {
        CocoMachine machine = new(
            new CocoConfiguration { Model = CocoModel.Coco3, RgbMonitor = false },
            CocoRoms.ForCoco3(new byte[CocoRoms.Coco3Size]));

        new Random(3).NextBytes(machine.Bus.Ram);
        CocoGime gime = machine.Bus.Gime ?? throw new InvalidOperationException("A CoCo 3 has a GIME.");
        gime.Write(0xFF90, Compatible ? (byte)0x80 : (byte)0);
        gime.Write(0xFF98, 0x80);
        gime.Write(0xFF99, 0x7E);
        for (int index = 0; index < 16; index++) { gime.Write((ushort)(0xFFB0 + index), (byte)(index * 4)); }
        Coco3Video video = machine.Bus.Coco3Video ?? throw new InvalidOperationException("A CoCo 3 has its video.");
        _frame = new byte[video.Width * video.Height * 4];
        _bus = machine.Bus;
        _video = video;
        video.Reset();
        ScanField();
    }

    /// <summary>
    ///  Scans a field's 262 lines through the bus, a time unit at a time, the units of a fast CPU's cycles.
    /// </summary>
    [Benchmark]
    public void ScanField()
    {
        CocoBus bus = _bus ?? throw new InvalidOperationException("Not set up.");
        for (int unit = 0; unit < CocoTiming.UnitsPerLine * CocoTiming.LinesPerField; unit++) { bus.Tick(1); }
    }

    /// <summary>
    ///  Draws the scanned frame.
    /// </summary>
    [Benchmark]
    public void Render() =>
        (_video ?? throw new InvalidOperationException("Not set up.")).Render(_frame, scanned: true);
}
