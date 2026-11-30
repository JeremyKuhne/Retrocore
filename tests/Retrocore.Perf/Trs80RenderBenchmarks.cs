// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using BenchmarkDotNet.Attributes;
using Retrocore.Machines;
using Retrocore.Machines.Trs80;
using Retrocore.Machines.Trs80Model100;

namespace Retrocore.Perf;

/// <summary>
///  Measures drawing a frame of the Model I's video, 64 and 32 characters a line, showing every character code, and
///  of the Model 100's LCD, showing pseudo-random dots.
/// </summary>
[MemoryDiagnoser]
public class Trs80RenderBenchmarks
{
    private Trs80Machine? _model1;
    private Trs80Model100Lcd? _lcd;
    private byte[] _model1Frame = [];
    private byte[] _lcdFrame = [];

    /// <summary>
    ///  Builds the Model I with every code on its screen and a character generator of pseudo-random rows, and the
    ///  LCD with pseudo-random dots in every driver.
    /// </summary>
    [GlobalSetup]
    public void Setup()
    {
        Random random = new(80);
        byte[] characters = new byte[Trs80Roms.CharacterGeneratorSize];
        random.NextBytes(characters);
        Trs80Machine model1 = new(
            new Trs80Configuration { LowercaseModification = true },
            new Trs80Roms(new byte[0x3000], characters));

        IMemoryInspection memory = model1;
        for (int address = 0; address < 0x400; address++) { memory.Poke((ushort)(0x3C00 + address), (byte)address); }
        _model1 = model1;
        _model1Frame = new byte[model1.Bus.Video.Width * model1.Bus.Video.Height * 4];

        Trs80Model100Lcd lcd = new();
        for (int driver = 0; driver < 10; driver++)
        {
            lcd.Write(1 << driver, data: false, 0x39);
            for (int page = 0; page < 4; page++)
            {
                lcd.Write(1 << driver, data: false, (byte)(page << 6));
                for (int column = 0; column < 50; column++)
                {
                    lcd.Write(1 << driver, data: true, (byte)random.Next(256));
                }
            }
        }

        _lcd = lcd;
        _lcdFrame = new byte[Trs80Model100Lcd.Width * Trs80Model100Lcd.Height * 4];
    }

    /// <summary>
    ///  Draws the Model I's frame, 64 characters a line.
    /// </summary>
    /// <returns>A byte of the frame.</returns>
    [Benchmark]
    public byte Model1()
    {
        Trs80Video video = (_model1 ?? throw new InvalidOperationException("Benchmark setup was not run.")).Bus.Video;
        video.WideCharacters = false;
        video.Render(_model1Frame, scanned: false);
        return _model1Frame[^4];
    }

    /// <summary>
    ///  Draws the Model I's frame, 32 characters a line.
    /// </summary>
    /// <returns>A byte of the frame.</returns>
    [Benchmark]
    public byte Model1Wide()
    {
        Trs80Video video = (_model1 ?? throw new InvalidOperationException("Benchmark setup was not run.")).Bus.Video;
        video.WideCharacters = true;
        video.Render(_model1Frame, scanned: false);
        return _model1Frame[^4];
    }

    /// <summary>
    ///  Draws the Model 100's LCD.
    /// </summary>
    /// <returns>A byte of the frame.</returns>
    [Benchmark]
    public byte Model100()
    {
        Trs80Model100Lcd lcd = _lcd ?? throw new InvalidOperationException("Benchmark setup was not run.");
        lcd.Render(_lcdFrame, scanned: false);
        return _lcdFrame[^4];
    }
}
