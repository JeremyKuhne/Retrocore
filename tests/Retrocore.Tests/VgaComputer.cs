// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Pc;
using Retrocore.Machines.Tandy1000;
using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

/// <summary>
///  A PC, an AT or a Tandy 1000 SX, with a disk in its drive and the memory's test left out.
/// </summary>
internal sealed class VgaComputer
{
    private readonly PcMachine? _pc;
    private readonly AtMachine? _at;
    private readonly Tandy1000Machine? _sx;

    /// <summary>
    ///  Creates the machine, with the SDK's build of its ROMs.
    /// </summary>
    /// <param name="name">PC, SX, or the AT's BIOS by its date.</param>
    /// <param name="monitor">The monitor.</param>
    /// <param name="image">The disk, 360K.</param>
    public VgaComputer(string name, VgaMonitor monitor, byte[] image)
    {
        string sources = Path.Join(AppContext.BaseDirectory, "Inputs", "Pc");
        FloppyDisk disk = new();
        for (int index = 0; index < 720; index++)
        {
            byte cylinder = (byte)(index / 18);
            byte side = (byte)(index / 9 % 2);
            byte sector = (byte)((index % 9) + 1);
            byte[] data = image[(index * 512)..((index + 1) * 512)];
            disk.Add(cylinder, side, new(cylinder, side, sector, data, doubleDensity: true));
        }

        if (name == "PC")
        {
            _pc = new(
                PcSdkModules.Build(sources, PcAdapter.Vga),
                new()
                {
                    Adapter = PcAdapter.Vga,
                    VgaMonitor = monitor,
                    RamKilobytes = 256,
                    Drives = [PcDriveKind.Inch525]
                });

            _pc.Bus.Diskettes.Slots[0].Insert(disk, "disk", "img");
            Machine = _pc;
            Video = _pc.Vga ?? throw new AssertFailedException("There is no card.");
        }
        else if (name == "SX")
        {
            _sx = new(
                Tandy1000SdkModules.Build(
                    directory: null,
                    Tandy1000Model.Tandy1000Sx,
                    hasCard: false,
                    hasVga: true),
                Tandy1000Model.Tandy1000Sx,
                memory: 0x40000,
                vgaMonitor: monitor);

            _sx.Bus.Floppy.Insert(0, disk);
            Machine = _sx;
            Video = _sx.Vga ?? throw new AssertFailedException("There is no card.");
        }
        else
        {
            (int version, int hertz) = name switch
            {
                "AT 1984" => (1, 6_000_000),
                "AT 1985-06" => (2, 6_000_000),
                _ => (3, 8_000_000)
            };

            _at = new(
                PcSdkModules.BuildAt(sources, version, PcAdapter.Vga),
                new()
                {
                    Adapter = PcAdapter.Vga,
                    VgaMonitor = monitor,
                    RamKilobytes = 256,
                    ClockHertz = hertz,
                    StartTime = new(1986, 3, 4, 5, 6, 7)
                });

            _at.Bus.Diskettes.Slots[0].Insert(disk, "disk", "img");
            _at.Bus.Keyboard.Keyboard.EndPowerOn();
            Machine = _at;
            Video = _at.Vga ?? throw new AssertFailedException("There is no card.");
        }

        Poke(0x472, 0x34, 0x12);
    }

    /// <summary>
    ///  Gets the machine.
    /// </summary>
    public IMachine Machine { get; }

    /// <summary>
    ///  Gets the card.
    /// </summary>
    public Vga Video { get; }

    /// <summary>
    ///  Gets the text on the screen, of 80 columns.
    /// </summary>
    public string[] Screen
    {
        get
        {
            uint start = Video.AreaAt(0xB8000) == PcMemoryArea.Video ? 0xB8000u : 0xB0000;
            return
            [
                .. Enumerable.Range(0, 25).Select(row => string.Concat(
                    Enumerable.Range(0, 80).Select(column =>
                        (char)Machine.Peek(start + (uint)(((row * 80) + column) * 2)))))
            ];
        }
    }

    /// <summary>
    ///  Writes memory.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="values">The bytes.</param>
    public void Poke(uint address, params ReadOnlySpan<byte> values)
    {
        foreach (byte value in values) { ((IMemoryInspection)Machine).Poke(address++, value); }
    }

    /// <summary>
    ///  Runs an instruction.
    /// </summary>
    public void StepInstruction()
    {
        _pc?.StepInstruction();
        _at?.StepInstruction();
        _sx?.StepInstruction();
    }

    /// <summary>
    ///  Runs for tenths of a second.
    /// </summary>
    /// <param name="tenths">How many.</param>
    public void Run(int tenths)
    {
        ulong clocks = (ulong)(((IMachineClock)Machine).ReferenceHertz / 10 * tenths);
        _pc?.Run(clocks);
        _at?.Run(clocks);
        _sx?.Run(clocks);
    }

    /// <summary>
    ///  Runs until something is so.
    /// </summary>
    /// <param name="isDone">Whether it is.</param>
    /// <param name="seconds">The most seconds to wait.</param>
    public void RunUntil(Func<bool> isDone, int seconds)
    {
        for (int tenth = 0; tenth < seconds * 10; tenth++)
        {
            if (isDone()) { return; }
            Run(tenths: 1);
        }

        Assert.Fail($"It didn't happen:\n{string.Join('\n', Screen)}");
    }
}
