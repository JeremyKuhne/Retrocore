// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Coco;

/// <summary>
///  The Color Computer's disk controller cartridge: the 26-3022's WD1793 command model, the drive control
///  register, and Disk Extended Color BASIC's ROM in the cartridge slot. Later cartridges use a WD1773.
/// </summary>
/// <remarks>
///  <para>
///   Writing <c>$FF40</c> (mirrored to <c>$FF47</c>) sets the drive control register: bits 0-2 select drives 0-2,
///   bit 6 drive 3 or, with another drive, side 1; bit 3 runs the motors; bit 5 selects double density and lets the
///   WD1793's INTRQ drive NMI; bit 7 lets the WD1793's DRQ release HALT. The WD1793's status or command, track,
///   sector and data registers are <c>$FF48-$FF4B</c>, mirrored to <c>$FF4F</c>.
///  </para>
///  <para>
///   Disk BASIC reads and writes sectors with bit 7 set: the CPU halts until each byte is ready, so a tight loop
///   moves the data, and INTRQ at the command's end clears bit 7 and interrupts the loop through NMI.
///  </para>
///  <para>
///   Tandy's cartridge fits a Dragon's port too, with a DOS written for that pair, such as the Tano Dragon's.
///  </para>
/// </remarks>
public sealed class CocoDiskController : CocoDiskPak
{
    private const byte HaltEnable = 0x80;
    private const byte DriveThreeOrSide = 0x40;
    private const byte DoubleDensity = NonMaskableInterruptEnable;
    private const byte Motor = 0x08;

    /// <summary>
    ///  Creates the controller with its ROM.
    /// </summary>
    /// <param name="rom">Disk Extended Color BASIC, or a Dragon's DOS for the cartridge, 8 KB.</param>
    /// <param name="model">The machine whose cartridge port it goes in, which clocks it.</param>
    /// <exception cref="ArgumentException">The ROM is not 8 KB.</exception>
    public CocoDiskController(ReadOnlySpan<byte> rom, CocoModel model = CocoModel.Coco2)
        : base(
            rom,
            CocoBoard.For(model),
            // The WD1793 is clocked at 1 MHz; the time units are twice the CPU's slow clock.
            new((int)CocoBoard.For(model).TimeRate.Hertz, wd179x: true, readyTied: true),
            HaltEnable,
            drive => Info(drive, CocoBoard.For(model).IsDragon))
    {
        Reset();
    }

    /// <summary>
    ///  Reads <c>$FF40-$FF5F</c>: the WD1793 at <c>$FF48-$FF4F</c>; the control register reads the floating bus.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="floating">The floating bus's value.</param>
    /// <returns>The value.</returns>
    internal byte Read(ushort address, byte floating)
    {
        if ((address & 0x18) != 0x08) { return floating; }
        byte value = Chip.Read(address & 3);
        Update();
        return value;
    }

    /// <summary>
    ///  Reads without side effects.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="floating">The floating bus's value.</param>
    /// <returns>The value.</returns>
    internal byte Peek(ushort address, byte floating) =>
        (address & 0x18) == 0x08 ? Chip.Peek(address & 3) : floating;

    /// <summary>
    ///  Writes <c>$FF40-$FF5F</c>.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The value.</param>
    internal void Write(ushort address, byte value)
    {
        switch (address & 0x18)
        {
            case 0x00:
                Control = value;
                Select();
                break;
            case 0x08:
                Chip.Write(address & 3, value);
                break;
        }

        Update();
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The controller answers SCS alone.
    ///  </para>
    /// </remarks>
    internal override byte? Read(ushort address, bool scs, byte floating) => scs ? Read(address, floating) : null;

    /// <inheritdoc/>
    internal override byte? Peek(ushort address, bool scs, byte floating) => scs ? Peek(address, floating) : null;

    /// <inheritdoc/>
    internal override void Write(ushort address, byte value, bool scs)
    {
        if (scs) { Write(address, value); }
    }

    /// <summary>
    ///  Advances the WD1793 and the disks.
    /// </summary>
    /// <param name="units">Time units.</param>
    internal override void Tick(int units)
    {
        for (int unit = 0; unit < units; unit++) { Chip.Tick(); }
        Update();
    }

    /// <summary>
    ///  Clears the control register, stopping the motors.
    /// </summary>
    internal override void Reset()
    {
        Control = 0;
        Select();
    }

    private static DeviceInfo Info(int drive, bool dragon) => new()
    {
        // Disk BASIC numbers its drives from 0, and a Dragon's DOS from 1.
        Name = $"Drive {(dragon ? drive + 1 : drive)}",
        ShortName = $"{(dragon ? drive + 1 : drive)}",
        Description = "5¼-inch floppy drive",
        FloppySize = FloppySize.Inch525,
        Controller = "WD1793 in the disk controller cartridge",
        Formats = ["dsk", "jvc", "vdk", "dmk", "hfe", "a2r", "scp", "raw"],
        SaveFormats = ["dsk", "jvc", "vdk", "dmk", "hfe"],
        Operations = MediaOperations.Insert | MediaOperations.Eject | MediaOperations.WriteProtect | MediaOperations.Save,
        Tracks = 40,

        // Drive 3's select line is the other drives' side select, so drive 3 is single-sided.
        Sides = drive == 3 ? 1 : 2
    };

    // Drive selects: bit 2 drive 2, bit 1 drive 1, bit 0 drive 0, else bit 6 drive 3. Bit 6 with drives 0-2 is
    // side 1, as on double-sided drives.
    private void Select()
    {
        int drive = Control switch
        {
            _ when (Control & 0x04) != 0 => 2,
            _ when (Control & 0x02) != 0 => 1,
            _ when (Control & 0x01) != 0 => 0,
            _ when (Control & DriveThreeOrSide) != 0 => 3,
            _ => -1
        };

        int side = drive is >= 0 and < 3 && (Control & DriveThreeOrSide) != 0 ? 1 : 0;
        Chip.Control(drive, side, motor: (Control & Motor) != 0, doubleDensity: (Control & DoubleDensity) != 0);
    }

    // INTRQ ends halting: the command is over, so no more bytes come.
    private void Update()
    {
        if (Chip.InterruptRequest) { Control &= unchecked((byte)~HaltEnable); }
    }
}
