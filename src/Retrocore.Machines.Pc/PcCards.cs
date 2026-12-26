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
    private readonly PcPrinterAdapter? _printer;
    private readonly PcGameAdapter? _game;
    private readonly PcSerialAdapter? _serial;

    /// <summary>
    ///  Creates the cards' clock wiring.
    /// </summary>
    /// <param name="display">The display adapter.</param>
    /// <param name="printer">The separate printer adapter, if present.</param>
    /// <param name="game">The game adapter, if present.</param>
    /// <param name="serial">The serial adapter, if present.</param>
    internal PcCards(IPcCard display, PcPrinterAdapter? printer, PcGameAdapter? game, PcSerialAdapter? serial)
    {
        _cga = display as Cga;
        _ega = display as Ega;
        _mda = display as Mda;
        _printer = printer;
        _game = game;
        _serial = serial;

        List<IPcCard> cards = [display];
        if (printer is not null) { cards.Add(printer); }
        if (game is not null) { cards.Add(game); }
        if (serial is not null) { cards.Add(serial); }
        Slots = [.. cards];
    }

    /// <summary>
    ///  Gets the adapters in channel order for address selection and reset.
    /// </summary>
    internal IPcCard[] Slots { get; }

    /// <summary>
    ///  Clocks the cards and samples each one's interrupt outputs.
    /// </summary>
    /// <returns>The combined request lines, a bit per line.</returns>
    internal int Clock()
    {
        int requests = 0;
        if (_cga is { } cga)
        {
            cga.Clock();
        }
        else if (_ega is { } ega)
        {
            ega.Clock();
            requests = ega.InterruptRequests;
        }
        else if (_mda is { } mda)
        {
            mda.Clock();
            requests = mda.InterruptRequests;
        }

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

        return requests;
    }
}
