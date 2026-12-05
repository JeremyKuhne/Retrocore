// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using BenchmarkDotNet.Attributes;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Coco;

namespace Retrocore.Perf;

/// <summary>
///  Measures the CoCo 3's video: scanning a field, which captures each line's picture as the beam reaches it, through the
///  bus's tick, which also steps the keyboard, cassette and sound; and drawing a scanned frame on composite. The
///  GIME shows 320 x 225 at 16 colors, alone or with a palette split in every line but the field's first, which
///  only drawing sees; the compatible mode's 32-column text; its 256-dot two-color graphics (PMODE 4); or the GIME's
///  640-dot two-color graphics; the two-color graphics with and without artifact colors, which only they show.
/// </summary>
[MemoryDiagnoser]
public class Coco3VideoBenchmarks
{
    private CocoBus? _bus;
    private Coco3Video? _video;
    private byte[] _frame = [];

    /// <summary>
    ///  Gets or sets what is shown: <c>gime</c>, <c>text</c>, <c>pmode4</c> or <c>hires</c> (640 dots in two
    ///  colors), or <c>splits</c>, the GIME's graphics with a palette write that changes entry 0 in the middle of
    ///  every line but the field's first.
    /// </summary>
    [Params("gime", "text", "pmode4", "hires", "splits")]
    public string Mode { get; set; } = "gime";

    /// <summary>
    ///  Gets or sets the composite monitor's artifact colors.
    /// </summary>
    [Params(CocoArtifactColors.BlueRed, CocoArtifactColors.None)]
    public CocoArtifactColors Artifacts { get; set; }

    /// <summary>
    ///  Builds a CoCo 3 with blank ROMs and pseudo-random RAM, in the mode, and scans a field.
    /// </summary>
    [GlobalSetup]
    public void Setup()
    {
        CocoMachine machine = new(
            new CocoConfiguration { Model = CocoModel.Coco3, RgbMonitor = false, ArtifactColors = Artifacts },
            CocoRoms.ForCoco3(new byte[CocoRoms.Coco3Size]));

        new Random(3).NextBytes(machine.Bus.Ram);
        CocoGime gime = machine.Bus.Gime ?? throw new InvalidOperationException("A CoCo 3 has a GIME.");
        bool compatible = Mode is "text" or "pmode4";
        gime.Write(0xFF90, compatible ? (byte)0x80 : (byte)0);
        Pia6821 pia = machine.Bus.Pia1;
        pia.Write(3, 0);
        pia.Write(2, 0xF8);
        pia.Write(3, 4);
        pia.Write(2, Mode == "pmode4" ? (byte)0xF8 : (byte)0x00);
        if (Mode == "pmode4")
        {
            machine.Bus.Sam.Write(0xFFC3);
            machine.Bus.Sam.Write(0xFFC5);
        }

        gime.Write(0xFF98, 0x80);
        gime.Write(0xFF99, Mode == "hires" ? (byte)0x74 : (byte)0x7E);
        for (int index = 0; index < 16; index++) { gime.Write((ushort)(0xFFB0 + index), (byte)(index * 4)); }
        Coco3Video video = machine.Bus.Coco3Video ?? throw new InvalidOperationException("A CoCo 3 has its video.");
        _frame = new byte[video.Width * video.Height * 4];
        _bus = machine.Bus;
        _video = video;
        video.Reset();
        ScanField();
        if (Mode == "splits")
        {
            // A palette write through the bus 60 units into each line after the first, so those lines draw twice; the
            // field's first line is captured again as the loop ends.
            for (int line = 0; line < CocoTiming.Coco3LinesPerField; line++)
            {
                machine.Bus.Tick(60);
                machine.Bus.Write(0xFFB0, (byte)(0x20 | (line & 0x1F)));
                machine.Bus.Tick(CocoTiming.UnitsPerLine - 60);
            }
        }
    }

    /// <summary>
    ///  Scans a field's 263 lines through the bus, a time unit at a time, the units of a fast CPU's cycles.
    /// </summary>
    [Benchmark]
    public void ScanField()
    {
        CocoBus bus = _bus ?? throw new InvalidOperationException("Not set up.");
        for (int unit = 0; unit < CocoTiming.UnitsPerLine * CocoTiming.Coco3LinesPerField; unit++) { bus.Tick(1); }
    }

    /// <summary>
    ///  Draws the scanned frame.
    /// </summary>
    [Benchmark]
    public void Render() =>
        (_video ?? throw new InvalidOperationException("Not set up.")).Render(_frame, scanned: true);
}
