// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using BenchmarkDotNet.Attributes;
using Retrocore.Machines.Apple3;
using Retrocore.Machines.Coco;
using Retrocore.Machines.Trs80;

namespace Retrocore.Perf;

/// <summary>
///  Measures the video scan/render and bus advance hot paths across <see cref="Trs80Video"/>,
///  <see cref="Trs80Model3Video"/>, <see cref="Coco3Video"/>, <see cref="CocoBus"/>, <see cref="Apple3Video"/>, and
///  <see cref="Apple3Bus"/>.
/// </summary>
[MemoryDiagnoser]
public class MachineVideoAndBusBenchmarks
{
    private Trs80Machine? _trs80Model1;
    private byte[] _model1Frame = [];

    private Trs80Model3Machine? _trs80Model4;
    private byte[] _model4Frame = [];

    private Coco3Video? _coco3Video;
    private CocoBus? _coco3Bus;
    private byte[] _coco3Frame = [];

    private Apple3Machine? _apple3;
    private byte[] _apple3Frame = [];

    /// <summary>
    ///  Sets up deterministic video memory and bus workloads across TRS-80, CoCo 3, and Apple III.
    /// </summary>
    [GlobalSetup]
    public void Setup()
    {
        Random random = new(80);

        // 1. TRS-80 Model I (lowercase + mixed glyphs and 2x3 block graphics).
        byte[] cg1 = new byte[Trs80Roms.CharacterGeneratorSize];
        random.NextBytes(cg1);
        _trs80Model1 = new Trs80Machine(
            new Trs80Configuration { LowercaseModification = true },
            new Trs80Roms(new byte[0x3000], cg1));

        for (int i = 0; i < 0x400; i++)
        {
            _trs80Model1.Bus.Video.Write(i, (byte)i);
        }

        _model1Frame = new byte[_trs80Model1.Bus.Video.Width * _trs80Model1.Bus.Video.Height * 4];

        // 2. TRS-80 Model 4 (80x24 mode, mixed ASCII, blocks, and special glyphs).
        byte[] cg4 = new byte[Trs80Model3Roms.CharacterGeneratorSize];
        random.NextBytes(cg4);
        _trs80Model4 = new Trs80Model3Machine(
            new Trs80Model3Configuration { Variant = Trs80Model3Variant.Model4, RamKilobytes = 64 },
            new Trs80Model3Roms(new byte[Trs80Model3Roms.SystemSize], cg4));

        _trs80Model4.Bus.Video.Eighty = true;
        for (int i = 0; i < 0x800; i++)
        {
            _trs80Model4.Bus.Video.Write(i, (byte)i);
        }

        _model4Frame = new byte[_trs80Model4.Bus.Video.Width * _trs80Model4.Bus.Video.Height * 4];

        // 3. CoCo 3 GIME 320x225x16 composite video with HSYNC-burst palette updates + mid-line split on every line.
        CocoMachine coco3 = new(
            new CocoConfiguration
            {
                Model = CocoModel.Coco3,
                RgbMonitor = false,
                ArtifactColors = CocoArtifactColors.None,
            },
            CocoRoms.ForCoco3(new byte[CocoRoms.Coco3Size]));

        random.NextBytes(coco3.Bus.Ram);
        CocoGime gime = coco3.Bus.Gime ?? throw new InvalidOperationException("Missing GIME.");
        gime.Write(0xFF90, 0x00);
        gime.Write(0xFF98, 0x80);
        gime.Write(0xFF99, 0x7E);
        for (int i = 0; i < 16; i++)
        {
            gime.Write((ushort)(0xFFB0 + i), (byte)(i * 4));
        }

        Coco3Video coco3Video = coco3.Bus.Coco3Video ?? throw new InvalidOperationException("Missing Coco3Video.");
        _coco3Bus = coco3.Bus;
        _coco3Video = coco3Video;
        _coco3Frame = new byte[coco3Video.Width * coco3Video.Height * 4];
        coco3Video.Reset();
        for (int line = 0; line < CocoTiming.Coco3LinesPerField; line++)
        {
            coco3.Bus.Tick(2);
            for (int reg = 0; reg < 4; reg++)
            {
                coco3.Bus.Write((ushort)(0xFFB0 + reg), (byte)((line + reg) & 0x3F));
            }

            coco3.Bus.Tick(58);
            coco3.Bus.Write(0xFFB0, (byte)(0x20 | (line & 0x1F)));
            coco3.Bus.Tick(CocoTiming.UnitsPerLine - 60);
        }

        // 4. Apple III video (80-column text and 280x192 color hi-res).
        _apple3 = new Apple3Machine(new Apple3Roms(new byte[0x1000], new byte[256]));
        random.NextBytes(_apple3.Bus.Ram);
        random.NextBytes(_apple3.Video.CharacterRam);
        _apple3Frame = new byte[_apple3.Video.Width * _apple3.Video.Height * 4];
    }

    /// <summary>
    ///  Validates that benchmarked workloads left live machine and frame buffers populated.
    /// </summary>
    [GlobalCleanup]
    public void Cleanup()
    {
        if (_trs80Model1 is null || _trs80Model4 is null || _coco3Video is null || _apple3 is null)
        {
            throw new InvalidOperationException("Benchmark instances were not initialized.");
        }

        if (_model1Frame.Length == 0 || _model4Frame.Length == 0 || _coco3Frame.Length == 0 || _apple3Frame.Length == 0)
        {
            throw new InvalidOperationException("Frame buffers were not initialized.");
        }
    }

    /// <summary>
    ///  Scans one full frame of <see cref="Trs80Video.Tick"/> and renders the 64-column picture.
    /// </summary>
    /// <returns>A rendered frame byte.</returns>
    [Benchmark]
    public byte Trs80Model1ScanAndRender()
    {
        Trs80Video video = (_trs80Model1 ?? throw new InvalidOperationException("Setup not run.")).Bus.Video;
        for (int tick = 0; tick < Trs80Timing.CyclesPerFrame; tick++)
        {
            video.Tick();
        }

        video.Render(_model1Frame, scanned: true);
        return _model1Frame[^4];
    }

    /// <summary>
    ///  Scans one full frame of <see cref="Trs80Model3Video.Tick"/> and renders the 80x24 Model 4 picture.
    /// </summary>
    /// <returns>A rendered frame byte.</returns>
    [Benchmark]
    public byte Trs80Model4ScanAndRender()
    {
        Trs80Model3Video video = (_trs80Model4 ?? throw new InvalidOperationException("Setup not run.")).Bus.Video;
        for (int tick = 0; tick < Trs80Model3Timing.CyclesPerFrame; tick++)
        {
            video.Tick();
        }

        video.Render(_model4Frame, scanned: true);
        return _model4Frame[^4];
    }

    /// <summary>
    ///  Renders a scanned CoCo 3 320x225x16 GIME frame with HSYNC burst and mid-line palette splits.
    /// </summary>
    /// <returns>A rendered frame byte.</returns>
    [Benchmark]
    public byte Coco3RenderSplitsFrame()
    {
        Coco3Video video = _coco3Video ?? throw new InvalidOperationException("Setup not run.");
        video.Render(_coco3Frame, scanned: true);
        return _coco3Frame[^4];
    }

    /// <summary>
    ///  Scans one CoCo 3 field with RAM writes through <see cref="CocoBus"/>.
    /// </summary>
    /// <returns>The completed field count.</returns>
    [Benchmark]
    public long Coco3ScanFieldWithRamWrites()
    {
        CocoBus bus = _coco3Bus ?? throw new InvalidOperationException("Setup not run.");
        Coco3Video video = _coco3Video ?? throw new InvalidOperationException("Setup not run.");
        for (int unit = 0; unit < CocoTiming.UnitsPerLine * CocoTiming.Coco3LinesPerField; unit++)
        {
            bus.Write((ushort)(unit & 0x7FFF), (byte)unit);
            bus.Tick(1);
        }

        return video.Fields;
    }

    /// <summary>
    ///  Renders an Apple III frame across 80-column text and 280x192 color hi-res modes.
    /// </summary>
    /// <returns>A rendered frame byte.</returns>
    [Benchmark]
    public byte Apple3RenderTextAndHires()
    {
        Apple3Machine apple3 = _apple3 ?? throw new InvalidOperationException("Setup not run.");
        apple3.Bus.Read(0xC050); // Gr off (text / B&W)
        apple3.Bus.Read(0xC053); // MIX on (80-column text)
        apple3.Bus.Read(0xC056); // HIRES off
        apple3.Video.Render(_apple3Frame, scanned: false);

        apple3.Bus.Read(0xC051); // Gr on (color)
        apple3.Bus.Read(0xC052); // MIX off (280x192 color hi-res)
        apple3.Bus.Read(0xC057); // HIRES on
        apple3.Video.Render(_apple3Frame, scanned: false);
        return _apple3Frame[^4];
    }

    /// <summary>
    ///  Advances <see cref="Apple3Bus"/> across one video frame of VIA, DAC audio, and idle paddle timing.
    /// </summary>
    /// <returns>The updated master clock time.</returns>
    [Benchmark]
    public long Apple3BusAdvanceFrame()
    {
        Apple3Bus bus = (_apple3 ?? throw new InvalidOperationException("Setup not run.")).Bus;
        for (int step = 0; step < 2_000; step++)
        {
            bus.Advance(119_300);
        }

        return bus.Time;
    }
}
