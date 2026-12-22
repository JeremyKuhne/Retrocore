// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Coco;

/// <summary>
///  What a machine's board has that others built around the same chips do differently: its crystal, the lines in its
///  field, how the keyboard is wired, and what PIA 1's PA1, PB0 and PB2 connect to.
/// </summary>
/// <remarks>
///  <para>
///   The Color Computers and the Dragons follow Motorola's reference design for the MC6809E, the MC6883 SAM and the
///   MC6847 VDG, so they share a bus, <see cref="CocoBus"/>. It reads the board once, as it is built, so that what a
///   board chooses costs the others nothing.
///  </para>
/// </remarks>
public sealed class CocoBoard
{
    private CocoBoard()
    {
    }

    /// <summary>
    ///  Gets a model's board.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <returns>The board.</returns>
    public static CocoBoard For(CocoModel model) => model switch
    {
        CocoModel.Dragon32 => Dragon32,
        CocoModel.Dragon64 => Dragon64,
        CocoModel.Tano64 => Tano64,
        CocoModel.Dragon200 => Dragon200,
        _ => Coco
    };

    /// <summary>
    ///  Gets the Color Computers' board: NTSC, with a serial I/O port. A CoCo 3's GIME has its own field.
    /// </summary>
    public static CocoBoard Coco { get; } = new()
    {
        Name = "Color Computer",
        TimeRate = CocoTiming.TimeRate,
        ArtifactColors = true
    };

    /// <summary>
    ///  Gets the Dragon 32's board: PAL, with a parallel printer port.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Dragon Data's drawing of the Dragon 32 (SA2120, 1982) says 14.32 MHz for the crystal, and the later one of the
    ///   Dragon 64 (CD 41505, 1983) 14.218 MHz, whose 312-line field is 49.97 Hz, the nearer to the 50 Hz of a PAL
    ///   set. This takes the later figure for both, as MAME's driver runs.
    ///  </para>
    ///  <para>
    ///   Sheet 3 of both drawings has the field. The VDG draws the same 262 lines as in an NTSC machine. 24 lines after
    ///   its field sync falls the board stops its clock for 25 lines, making line pulses for the monitor itself, and
    ///   stops it for 25 more as field sync rises. The SAM and the CPU go on.
    ///  </para>
    ///  <para>
    ///   <i>Inside the Dragon</i> (Smeed and Sommerville, 1983) has the keyboard (page 202), the printer port (section
    ///   8.4.2) and the RAM strap (appendix 7).
    ///  </para>
    /// </remarks>
    public static CocoBoard Dragon32 { get; } = new()
    {
        Name = "Dragon 32",
        TimeRate = new(14_218_000 / 8, 1),
        HeldLines = 25,
        DigitRowsFirst = true,
        ParallelPrinter = true,
        IsDragon = true
    };

    /// <summary>
    ///  Gets the Dragon 64's board: the Dragon 32's with 64 KB, a 6551 ACIA and a second BASIC ROM.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   From Dragon Data's drawing CD 41505 (1983), and appendix 5 of <i>Inside the Dragon</i>.
    ///  </para>
    /// </remarks>
    public static CocoBoard Dragon64 { get; } = Pal64("Dragon 64");

    /// <summary>
    ///  Gets the Tano Dragon 64's board: the Dragon 64's, made for NTSC.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   No drawing of it was found. An NTSC set needs neither of the circuits that make the Dragon 64 a PAL machine,
    ///   the 14.218 MHz crystal and the lines added to the field, so this gives it the Color Computer's timing and
    ///   artifact colors, as MAME's <c>tanodr64</c> has its clock.
    ///  </para>
    /// </remarks>
    public static CocoBoard Tano64 { get; } = new()
    {
        Name = "Tano Dragon 64",
        TimeRate = CocoTiming.TimeRate,
        DigitRowsFirst = true,
        ParallelPrinter = true,
        ArtifactColors = true,
        IsDragon = true,
        IsDragon64 = true
    };

    /// <summary>
    ///  Gets the Dragon 200's board, the Dragon 64's.
    /// </summary>
    public static CocoBoard Dragon200 { get; } = Pal64("Dragon 200");

    /// <summary>
    ///  Gets the machine's name.
    /// </summary>
    public required string Name { get; init; }

    /// <summary>
    ///  Gets the rate the machine's time units pass at: an eighth of its crystal.
    /// </summary>
    public required ClockRate TimeRate { get; init; }

    /// <summary>
    ///  Gets the CPU clock at the slow rate, in hertz: the crystal over 16.
    /// </summary>
    public double ClockHertz => TimeRate.Hertz / CocoTiming.UnitsPerSlowCycle;

    /// <summary>
    ///  Gets how many lines the board stops the VDG's clock for, twice a field: 0 on an NTSC board, and 25 on a PAL one.
    /// </summary>
    public int HeldLines { get; init; }

    /// <summary>
    ///  Gets the lines in the field of a machine with an MC6847: the VDG's 262 and the board's own.
    /// </summary>
    public int LinesPerField => CocoTiming.LinesPerField + (2 * HeldLines);

    /// <summary>
    ///  Gets whether the digits are on the keyboard's first two rows, PA0 and PA1, with the letters after them, rather
    ///  than on PA4 and PA5, after the letters.
    /// </summary>
    public bool DigitRowsFirst { get; init; }

    /// <summary>
    ///  Gets whether PIA 1's PA1 and PB0 are a parallel printer's strobe and busy rather than the serial I/O port.
    /// </summary>
    public bool ParallelPrinter { get; init; }

    /// <summary>
    ///  Gets whether two-color graphics make artifact colors, as they do in NTSC.
    /// </summary>
    public bool ArtifactColors { get; init; }

    /// <summary>
    ///  Gets whether the machine is a Dragon, with its own BASIC, and the memory strap that BASIC reads: PIA 1's PB2 low
    ///  for 32 KB or more. A CoCo's has it follow PIA 0's PB6 for 64 KB, and <see cref="IsDragon64"/> uses it otherwise.
    /// </summary>
    public bool IsDragon { get; init; }

    /// <summary>
    ///  Gets whether the machine is a Dragon 64, or one built as it is.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Its PIAs answer only where A2 is low. Where it is high, a 6551 ACIA answers in place of PIA 0's repeats, at
    ///   <c>$FF04</c> and every eight bytes to <c>$FF1C</c>, with its interrupt on IRQ, and nothing in place of PIA 1's.
    ///   PIA 1's PB2 chooses which of two 16 KB ROMs is at <c>$8000-$BFFF</c>: high, as its pull-up holds it from reset,
    ///   the first, and low the second, which the first copies to RAM to start the 64K mode.
    ///  </para>
    /// </remarks>
    public bool IsDragon64 { get; init; }

    private static CocoBoard Pal64(string name) => new()
    {
        Name = name,
        TimeRate = Dragon32.TimeRate,
        HeldLines = Dragon32.HeldLines,
        DigitRowsFirst = true,
        ParallelPrinter = true,
        IsDragon = true,
        IsDragon64 = true
    };
}
