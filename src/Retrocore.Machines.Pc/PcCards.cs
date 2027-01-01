// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  The cards on the PC or AT channel, with concrete clock targets for the per-clock path.
/// </summary>
internal sealed class PcCards
{
    private readonly Cga? _cga;
    private readonly Ega? _ega;
    private readonly Mda? _mda;
    private readonly Vga? _vga;
    private readonly PcPrinterAdapter? _printer;
    private readonly PcGameAdapter? _game;
    private readonly PcSerialAdapter? _serial;
    private readonly Mpu401Card? _midi;

    /// <summary>
    ///  Creates the cards' clock wiring.
    /// </summary>
    /// <param name="display">The display adapter.</param>
    /// <param name="printer">The separate printer adapter, if present.</param>
    /// <param name="game">The game adapter, if present.</param>
    /// <param name="serial">The serial adapter, if present.</param>
    /// <param name="adLib">The Ad Lib card, if present. It needs no clock.</param>
    /// <param name="midi">The MIDI card, if present.</param>
    /// <param name="fixedDisks">The fixed disk adapter, if present. The board runs it.</param>
    internal PcCards(
        IPcCard display,
        PcPrinterAdapter? printer,
        PcGameAdapter? game,
        PcSerialAdapter? serial,
        AdLibCard? adLib = null,
        Mpu401Card? midi = null,
        XtFixedDiskAdapter? fixedDisks = null)
    {
        _cga = display as Cga;
        _ega = display as Ega;
        _mda = display as Mda;
        _vga = display as Vga;
        _printer = printer;
        _game = game;
        _serial = serial;
        _midi = midi;
        FixedDisks = fixedDisks;
        DisplayInterruptLine = _ega is not null || _vga is not null ? 2 : -1;

        List<IPcCard> cards = [display];
        if (printer is not null) { cards.Add(printer); }
        if (game is not null) { cards.Add(game); }
        if (serial is not null) { cards.Add(serial); }
        if (adLib is not null) { cards.Add(adLib); }
        if (midi is not null) { cards.Add(midi); }
        if (fixedDisks is not null) { cards.Add(new PcFixedDiskCard(fixedDisks)); }
        Slots = [.. cards];
    }

    /// <summary>
    ///  Gets the adapters in channel order for address selection and reset.
    /// </summary>
    internal IPcCard[] Slots { get; }

    /// <summary>
    ///  Gets the fixed disk adapter, or null.
    /// </summary>
    internal XtFixedDiskAdapter? FixedDisks { get; }

    /// <summary>
    ///  Gets the display's interrupt line, or -1 if it has none.
    /// </summary>
    internal int DisplayInterruptLine { get; }

    /// <summary>
    ///  Gets whether only the display needs clocks.
    /// </summary>
    internal bool CanSleep => (_mda is null || _mda.Printer.Port.IsIdle)
        && (_printer is null || _printer.Printer.Port.IsIdle)
        && _game is not { IsActive: true }
        && _serial is not { IsActive: true }
        && _midi is not { Unit.IsActive: true };

    /// <summary>
    ///  Sets the callback for adapters whose host inputs can start work.
    /// </summary>
    /// <param name="wake">The bus's wake callback.</param>
    internal void SetWake(Action wake)
    {
        if (_mda is { } mda) { mda.Printer.Port.Wake = wake; }
        if (_printer is { } printer) { printer.Printer.Port.Wake = wake; }
        if (_game is { } game) { game.Wake = wake; }
        _serial?.SetWake(wake);
        _midi?.Unit.Wake = wake;
    }

    /// <summary>
    ///  Clocks the display and samples its interrupt request.
    /// </summary>
    /// <param name="clockPrinter">Whether to clock the MDA's printer port and sample its interrupt too.</param>
    /// <returns>The display's request line, one bit per line.</returns>
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    internal int ClockDisplay(bool clockPrinter = false)
    {
        if (_cga is { } cga)
        {
            cga.Clock();
        }
        else if (_ega is { } ega)
        {
            ega.Clock();
            return ega.InterruptRequests;
        }
        else if (_mda is { } mda)
        {
            if (clockPrinter)
            {
                mda.Clock();
                return mda.InterruptRequests;
            }

            mda.ClockPicture();
        }
        else if (_vga is { } vga)
        {
            vga.Clock();
            return vga.InterruptRequests;
        }

        return 0;
    }

    /// <summary>
    ///  Advances the idle adapters' dividers across skipped clocks.
    /// </summary>
    /// <param name="clocks">The skipped clocks.</param>
    internal void CatchUpIdle(ulong clocks)
    {
        _mda?.Printer.CatchUpIdle(clocks);
        _printer?.Printer.CatchUpIdle(clocks);
        _serial?.CatchUpIdle(clocks);
    }

    /// <summary>
    ///  Clocks the cards and samples each one's interrupt outputs.
    /// </summary>
    /// <returns>The combined request lines, a bit per line.</returns>
    internal int Clock()
    {
        int requests = ClockDisplay(clockPrinter: true);
        if (_printer is { } printer)
        {
            printer.Printer.Clock();
            requests |= printer.InterruptRequests;
        }

        _game?.Clock();
        if (_serial is { } serial)
        {
            serial.Clock();
            requests |= serial.InterruptRequests;
        }

        if (_midi is { } midi)
        {
            midi.Clock();
            requests |= midi.InterruptRequests;
        }

        return requests;
    }
}
