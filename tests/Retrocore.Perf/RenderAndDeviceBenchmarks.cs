// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using BenchmarkDotNet.Attributes;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Atari;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Commodore;
using Retrocore.Machines.Commodore.C128;
using Retrocore.Machines.Commodore.C64;
using Retrocore.Media.Atari;

namespace Retrocore.Perf;

/// <summary>
///  Measures a frame drawn by the Apple II's line renderer in each kind of mode, by the PET's, the VIC's, the
///  VIC-II's and the VDC's and by the serial terminal; and, per cycle, a playing Atari tape.
/// </summary>
[MemoryDiagnoser]
public class RenderAndDeviceBenchmarks
{
    private const int Cycles = 1 << 16;

    private readonly byte[] _main = new byte[192 * 40];
    private readonly byte[] _auxiliary = new byte[192 * 40];
    private readonly bool[] _flash = new bool[40];
    private readonly Apple2Switches[] _switches = new Apple2Switches[40];
    private readonly byte[] _pixels = new byte[1024 * 1024 * 4];
    private readonly byte[] _indices = new byte[1024 * 1024];
    private readonly Apple2LineRenderer _apple2;
    private readonly PetVideo _pet;
    private readonly Vic6560 _vic;
    private readonly SerialTerminal _terminal;
    private readonly C128Vdc _vdc;
    private readonly Atari410 _tape;
    private readonly VicII _vicII;

    /// <summary>
    ///  Fills the screens with pseudo-random bytes and starts a tape longer than any run.
    /// </summary>
    public RenderAndDeviceBenchmarks()
    {
        Random random = new(560);
        random.NextBytes(_main);
        random.NextBytes(_auxiliary);
        byte[] characters = new byte[2048];
        random.NextBytes(characters);
        _apple2 = new(characters);
        byte[] ram = new byte[1024];
        random.NextBytes(ram);
        _pet = new(ram, characters);
        _vic = new(new EmptyVicMemory(), VicVideoStandard.Ntsc);
        Acia6850 port = new();
        _terminal = new(port, cyclesPerFrame: 1_000);
        for (int index = 0; index < 1_500; index++) { port.Transmitted?.Invoke((byte)(0x20 + (index % 95))); }

        _vdc = new();
        byte[] registers = [0, 1, 4, 6, 9, 20, 22, 23, 25, 26, 28, 29];
        byte[] values = [126, 80, 38, 25, 7, 8, 0x78, 8, 0x47, 0xF0, 0x20, 7];
        for (int index = 0; index < registers.Length; index++) { Set(_vdc, registers[index], values[index]); }

        Set(_vdc, 18, 0);
        Set(_vdc, 19, 0);
        for (int address = 0; address < 0x4000; address++) { Set(_vdc, 31, (byte)random.Next()); }

        byte[] data = new byte[50_000_000];
        random.NextBytes(data);
        AtariMachine atari = new(new AtariRoms(new byte[AtariRoms.Size]), AtariModel.Atari800);
        _tape = atari.Cassette;
        _tape.Insert(new AtariTape([new AtariTapeBlock(0, 600, data, Durations: null)]));
        _tape.Play();
        atari.Bus.Write(0xD302, 0x34);

        C64Machine c64 = new(new C64Roms(new byte[0x2000], new byte[0x2000], new byte[0x1000]));
        _vicII = c64.Vic;
    }

    /// <summary>
    ///  40-column text on a color monitor.
    /// </summary>
    [Benchmark]
    public void Apple2Text() => Apple2(Apple2Monitor.Color, Apple2Switches.Text);

    /// <summary>
    ///  Hi-res on a color monitor.
    /// </summary>
    [Benchmark]
    public void Apple2Hires() => Apple2(Apple2Monitor.Color, Apple2Switches.HiRes);

    /// <summary>
    ///  Hi-res on an RGB card's monitor.
    /// </summary>
    [Benchmark]
    public void Apple2RgbHires() => Apple2(Apple2Monitor.ColorRgb, Apple2Switches.HiRes);

    /// <summary>
    ///  Double hi-res on a color monitor.
    /// </summary>
    [Benchmark]
    public void Apple2DoubleHires() =>
        Apple2(Apple2Monitor.Color, Apple2Switches.HiRes | Apple2Switches.Column80 | Apple2Switches.DoubleHiRes);

    /// <summary>
    ///  Hi-res on a green monitor.
    /// </summary>
    [Benchmark]
    public void Apple2GreenHires() => Apple2(Apple2Monitor.Green, Apple2Switches.HiRes);

    /// <summary>
    ///  The PET's screen.
    /// </summary>
    [Benchmark]
    public void Pet() => _pet.Render(_pixels.AsSpan(0, _pet.Width * _pet.Height * 4), scanned: true);

    /// <summary>
    ///  The VIC's screen.
    /// </summary>
    [Benchmark]
    public void Vic() => _vic.Render(_pixels.AsSpan(0, _vic.Width * _vic.Height * 4), scanned: true);

    /// <summary>
    ///  The VIC-II's screen.
    /// </summary>
    [Benchmark]
    public void Vic2() => _vicII.Render(_pixels.AsSpan(0, _vicII.Width * _vicII.Height * 4), scanned: true);

    /// <summary>
    ///  The serial terminal's screen.
    /// </summary>
    [Benchmark]
    public void Terminal() => _terminal.Render(_pixels.AsSpan(0, _terminal.Width * _terminal.Height * 4), scanned: false);

    /// <summary>
    ///  The VDC's 80-column text, as color numbers.
    /// </summary>
    [Benchmark]
    public void Vdc() => _vdc.Render(_indices);

    /// <summary>
    ///  A tape playing a record, per machine cycle.
    /// </summary>
    [Benchmark(OperationsPerInvoke = Cycles)]
    public void AtariTapePlaying()
    {
        for (int cycle = 0; cycle < Cycles; cycle++) { _tape.Tick(); }
    }

    private void Apple2(Apple2Monitor monitor, Apple2Switches switches)
    {
        Apple2LineRenderer renderer = _apple2;
        renderer.Monitor = monitor;
        _switches.AsSpan().Fill(switches);
        for (int row = 0; row < 192; row++)
        {
            renderer.Render(
                _pixels.AsSpan(row * Apple2Video.Width * 4, Apple2Video.Width * 4),
                row,
                _main.AsSpan(row * 40, 40),
                _auxiliary.AsSpan(row * 40, 40),
                _switches,
                _flash);
        }
    }

    private static void Set(C128Vdc chip, int register, byte value)
    {
        chip.Write(0, (byte)register);
        chip.Write(1, value);
    }
}
