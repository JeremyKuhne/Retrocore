// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Pc;
using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

/// <summary>
///  Either machine, with a disk in its drive and the memory's test left out.
/// </summary>
internal sealed class VgaComputer
{
    private readonly PcMachine? _pc;
    private readonly AtMachine? _at;

    /// <summary>
    ///  Creates the machine, from the dumps.
    /// </summary>
    /// <param name="name">PC, or the AT's BIOS by its date.</param>
    /// <param name="monitor">The monitor.</param>
    /// <param name="image">The disk, 360K.</param>
    public VgaComputer(string name, VgaMonitor monitor, byte[] image)
    {
        string? folder = Environment.GetEnvironmentVariable("RETROCORE_IBMPC_ROMS");
        if (string.IsNullOrEmpty(folder)) { Assert.Inconclusive("RETROCORE_IBMPC_ROMS isn't set."); }
        byte[] bios = Read("ibm_vga", "ibm-vga.bin");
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
                new(Read("ibm5150", "1501476.u33"), [], [], vgaBios: bios),
                new() { Adapter = PcAdapter.Vga, VgaMonitor = monitor, RamKilobytes = 256, DriveCount = 1 });

            _pc.Bus.Diskettes.Slots[0].Insert(disk, "disk", "img");
            Machine = _pc;
            Video = _pc.Vga ?? throw new AssertFailedException("There is no card.");
        }
        else
        {
            (string set, string even, string odd, int hertz) = name switch
            {
                "AT 1984" => ("ibm5170", "6181028.u27", "6181029.u47", 6_000_000),
                "AT 1985-06" => ("ibm5170", "6480090.u27", "6480091.u47", 6_000_000),
                _ => ("ibm5170a", "62x0820.u27", "62x0821.u47", 8_000_000)
            };

            _at = new(
                new(Read(set, even), Read(set, odd), [], vgaBios: bios),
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

        byte[] Read(string from, string file) => File.ReadAllBytes(Path.Join(folder, from, file));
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
