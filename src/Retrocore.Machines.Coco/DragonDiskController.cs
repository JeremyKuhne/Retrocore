// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Coco;

/// <summary>
///  The Dragon's disk controller cartridge: a WD2797, a latch, and DragonDOS or a DOS written for the same board.
/// </summary>
/// <remarks>
///  <para>
///   From the cartridge's circuit diagram, redrawn by the National Dragon Users Group from the original of June 1983.
///   A 74LS139 decodes only A3 and R/W in <c>$FF40-$FF5F</c>. With it low the chip is read or written, if A2 is low too: status
///   or command, track, sector and data at <c>$FF40-$FF43</c>. With it high a write sets the latch, a 74LS174, at
///   <c>$FF48</c>; nothing answers a read. The registers repeat where the undecoded lines differ.
///  </para>
///  <para>
///   The latch's bits 0-1 number the drive and bit 2 runs the motors and lets the drive be selected. Bit 3 selects
///   single density, bit 4 the chip's write precompensation, which changes nothing here, and bit 5 lets INTRQ raise
///   NMI. RESET clears the latch and resets the chip. DRQ is wired to CART, so it reaches FIRQ through PIA 1's CB1, and
///   the chip's side select output is the drives' side select. READY is tied true.
///  </para>
/// </remarks>
public sealed class DragonDiskController : CocoDiskPak
{
    private const byte DriveNumber = 0x03;
    private const byte Motor = 0x04;
    private const byte SingleDensity = 0x08;

    /// <summary>
    ///  Creates the controller with its ROM.
    /// </summary>
    /// <param name="rom">DragonDOS, or another DOS for the board, 8 KB.</param>
    /// <param name="model">The Dragon whose cartridge port it goes in.</param>
    /// <exception cref="ArgumentException">The ROM is not 8 KB, or the model is not a Dragon.</exception>
    public DragonDiskController(ReadOnlySpan<byte> rom, CocoModel model = CocoModel.Dragon64)
        : base(
            rom,
            CocoBoard.For(model) is { IsDragon: true } board
                ? board
                : throw new ArgumentException("The controller goes in a Dragon.", nameof(model)),
            new((int)CocoBoard.For(model).TimeRate.Hertz, wd179x: true, readyTied: true, sideSelectOutput: true),
            haltEnable: 0,
            Info)
    {
        Reset();
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   DRQ drives CART.
    ///  </para>
    /// </remarks>
    internal override bool? Cart(bool q) => Chip.DataRequest;

    /// <inheritdoc/>
    internal override byte? Read(ushort address, bool scs, byte floating) =>
        !scs ? null : (address & 0x0C) == 0 ? Chip.Read(address & 3) : floating;

    /// <inheritdoc/>
    internal override byte? Peek(ushort address, bool scs, byte floating) =>
        !scs ? null : (address & 0x0C) == 0 ? Chip.Peek(address & 3) : floating;

    /// <inheritdoc/>
    internal override void Write(ushort address, byte value, bool scs)
    {
        if (!scs) { return; }
        if ((address & 0x08) != 0)
        {
            Control = value;
            Select();
        }
        else if ((address & 0x04) == 0)
        {
            Chip.Write(address & 3, value);
        }
    }

    /// <inheritdoc/>
    internal override void Tick(int units)
    {
        for (int unit = 0; unit < units; unit++) { Chip.Tick(); }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   It clears the latch, which stops the motors, and resets the chip.
    ///  </para>
    /// </remarks>
    internal override void Reset()
    {
        Control = 0;
        Select();
        Chip.Reset();
    }

    private static DeviceInfo Info(int drive) => new()
    {
        // DragonDOS numbers its drives from 1.
        Name = $"Drive {drive + 1}",
        ShortName = $"{drive + 1}",
        Description = "5¼-inch floppy drive",
        FloppySize = FloppySize.Inch525,
        Controller = "WD2797 in the Dragon's disk controller cartridge",
        Formats = ["vdk", "dsk", "jvc", "dmk", "hfe", "a2r", "scp", "raw"],
        SaveFormats = ["vdk", "dsk", "jvc", "dmk", "hfe"],
        Operations = MediaOperations.Insert | MediaOperations.Eject | MediaOperations.WriteProtect | MediaOperations.Save,
        Tracks = 80,
        Sides = 2
    };

    private void Select()
    {
        bool motor = (Control & Motor) != 0;
        Chip.Control(motor ? Control & DriveNumber : -1, Chip.Side, motor, doubleDensity: (Control & SingleDensity) == 0);
    }
}
