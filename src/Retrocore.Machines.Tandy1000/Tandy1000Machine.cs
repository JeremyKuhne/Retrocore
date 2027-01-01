// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8086;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Pc;

namespace Retrocore.Machines.Tandy1000;

/// <summary>
///  A Tandy 1000: an IBM PC compatible with 16-color graphics in system RAM and a four-voice sound chip.
/// </summary>
public sealed partial class Tandy1000Machine
{
    private const int DefaultMemory = Tandy1000Bus.MaximumMemory;
    private const int MemoryStep = 0x20000;

    /// <summary>
    ///  Creates the machine, its RAM cleared and its drives empty.
    /// </summary>
    /// <param name="roms">The ROMs. The fixed disk adapter is there when its BIOS is.</param>
    /// <param name="model">The model.</param>
    /// <param name="memory">The RAM in bytes: 128K to 640K, in steps of 128K.</param>
    /// <param name="serial">The RS-232 board, none unless said.</param>
    /// <param name="soundCard">The sound card, none unless said.</param>
    /// <param name="vgaMonitor">The monitor of a VGA in a slot of the SX's, or null for no such card.</param>
    /// <param name="hasMidiCard">Whether a slot has Roland's MIDI interface, an MPU-401.</param>
    /// <param name="drives">The floppy drives, or none for two 40-track 5¼-inch ones.</param>
    /// <exception cref="ArgumentOutOfRangeException">There can't be that much RAM or that many drives.</exception>
    /// <exception cref="ArgumentException">
    ///  The fixed disk adapter is in a 1000 with 128K, which has no DMA controller for it, or its BIOS is another, or the
    ///  VGA is in a 1000, or has no BIOS.
    /// </exception>
    public Tandy1000Machine(
        Tandy1000Roms roms,
        Tandy1000Model model = Tandy1000Model.Tandy1000,
        int memory = DefaultMemory,
        Tandy1000Serial serial = Tandy1000Serial.None,
        PcSoundCard soundCard = PcSoundCard.None,
        VgaMonitor? vgaMonitor = null,
        bool hasMidiCard = false,
        params ReadOnlySpan<Upd765DriveKind> drives)
    {
        ArgumentNullException.ThrowIfNull(roms);
        if (memory is < MemoryStep or > DefaultMemory || memory % MemoryStep != 0)
        {
            throw new ArgumentOutOfRangeException(nameof(memory), "The RAM is 128K to 640K, in steps of 128K.");
        }

        if (!roms.FixedDisk.IsEmpty && model == Tandy1000Model.Tandy1000 && memory == MemoryStep)
        {
            throw new ArgumentException(
                "The fixed disk adapter needs DMA, which the 1000 has with more than 128K.",
                nameof(memory));
        }

        if (vgaMonitor is { } monitor)
        {
            if (model == Tandy1000Model.Tandy1000)
            {
                throw new ArgumentException("The 1000's BIOS doesn't start a display card's.", nameof(vgaMonitor));
            }

            Vga = new(roms.VgaBios.Span, monitor);
        }

        ArgumentOutOfRangeException.ThrowIfGreaterThan(drives.Length, 2, nameof(drives));
        Upd765DriveKind floppy = new(LastCylinder: 41);
        Model = model;
        if (drives.IsEmpty) { drives = new([floppy, floppy]); }
        Bus = new(model, roms, memory, serial, soundCard, hasMidiCard, Vga, drives);
        FloppyDrive[] devices = new FloppyDrive[drives.Length];
        for (int number = 0; number < drives.Length; number++) { devices[number] = Drive(number, drives[number]); }
        Drives = devices;
        Processor = new(I8086Model.I8088, Bus);
    }

    /// <summary>
    ///  Gets the model.
    /// </summary>
    public Tandy1000Model Model { get; }

    /// <summary>
    ///  Gets the memory and I/O.
    /// </summary>
    public Tandy1000Bus Bus { get; }

    /// <summary>
    ///  Gets the 8088.
    /// </summary>
    public I8086Processor<Tandy1000Bus> Processor { get; }

    /// <summary>
    ///  Gets the VGA, or null without one.
    /// </summary>
    public Vga? Vga { get; }

    /// <summary>
    ///  Runs one CPU clock.
    /// </summary>
    public void StepCycle()
    {
        I8086Signals signals = Bus.Interrupts.Interrupt ? I8086Signals.InterruptRequest : I8086Signals.None;
        Dma8237? dma = Bus.Dma;
        if (dma is { HoldRequest: true }) { signals |= I8086Signals.Hold; }
        if (Bus.IsHeld) { signals |= I8086Signals.NotReady; }
        if (Processor.Signals != signals) { Processor.Signals = signals; }
        Processor.StepCycle();
        dma?.HoldAcknowledge = Processor.IsHoldAcknowledged;
        if (Vga is { } vga)
        {
            Tandy1000Bus.SelectVga(
                vga,
                Processor.BusState,
                Processor.BusCycle,
                Processor.BusAddress,
                (byte)Processor.BusData);
        }

        Bus.Tick();
    }

    /// <summary>
    ///  Runs CPU clocks.
    /// </summary>
    /// <param name="cycles">The clocks.</param>
    public void Run(ulong cycles)
    {
        for (ulong index = 0; index < cycles; index++) { StepCycle(); }
    }

    /// <summary>
    ///  Runs until a time.
    /// </summary>
    /// <param name="dots">The time, as <see cref="Tandy1000Bus.Dots"/> counts it.</param>
    public void RunTo(ulong dots)
    {
        while (Bus.Dots < dots) { StepCycle(); }
    }

    /// <summary>
    ///  Presses the reset button, which on the 1000 is the only way back from a stopped CPU; the RAM keeps what it holds.
    /// </summary>
    public void Reset()
    {
        Bus.Reset();
        Processor.Reset();
    }
}
