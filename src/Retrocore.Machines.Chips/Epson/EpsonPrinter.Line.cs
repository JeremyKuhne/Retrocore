// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;
using System.Runtime.InteropServices;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Chips;

public abstract partial class EpsonPrinter
{
    /// <summary>
    ///  Half a dot at 10 characters to the inch.
    /// </summary>
    private protected const int PicaHalfDot = EpsonPaper.PlacesPerInch / 120;

    /// <summary>
    ///  Half a dot in the compressed mode, whose 17.16 characters to the inch come out as 17.14.
    /// </summary>
    internal const int CompressedHalfDot = 7;

    /// <summary>
    ///  The first pin, from 0, that prints a subscript on Epson's printers.
    /// </summary>
    internal const int FirstSubscriptPin = 4;

    /// <summary>
    ///  How many half dots a character is wide.
    /// </summary>
    private protected const int CharacterHalfDots = 12;

    // The bottom pin, which underlines.
    private const int UnderlinePin = 0x100;

    // A tall character's rows start this many pins above the line, so that it stands where the others do.
    private const int TallRise = 7;

    // How many rows of dots lines of text are apart, and so are in characters that reach the next one.
    private const int LineRows = 12;

    private const LineStyles Small = LineStyles.Superscript | LineStyles.Subscript;

    /// <summary>
    ///  What is gathered to print: characters, tabs and pictures.
    /// </summary>
    private protected readonly List<LineItem> _line = [];

    // The pins that strike in each column of the paper's grid, by how many of the paper's steps below the line the head
    // passes and by the inks that it strikes through, with yellow before what it mixes with. Pictures are apart.
    private readonly SortedDictionary<(int Steps, PrinterInk Ink, bool IsPicture), ushort[]> _passes = [];
    private readonly Stack<ushort[]> _blankPasses = [];

    /// <summary>
    ///  Gets whether the paper goes back after a second pass, and doesn't stay a step further on.
    /// </summary>
    private protected abstract bool GoesBackAfterPasses { get; }

    /// <summary>
    ///  Gets whether blanks at the ends of a line are underlined.
    /// </summary>
    private protected abstract bool UnderlinesEdges { get; }

    /// <summary>
    ///  Gets how many of the paper's steps lower than the line the bottom pin underlines.
    /// </summary>
    private protected abstract int UnderlineOffset { get; }

    /// <summary>
    ///  Gets the first pin, from 0, that prints a subscript.
    /// </summary>
    private protected virtual int SubscriptPin => FirstSubscriptPin;

    /// <summary>
    ///  Gets whether the head passes over lines in one direction only.
    /// </summary>
    private protected abstract bool IsOneWay { get; }

    /// <summary>
    ///  Gets how many places the head passes in a second at full speed.
    /// </summary>
    private protected abstract int PlacesPerSecond { get; }

    /// <summary>
    ///  Has the head pass over what is gathered.
    /// </summary>
    private protected void PrintLine()
    {
        ReadOnlySpan<LineItem> line = CollectionsMarshal.AsSpan(_line);
        int last = line.Length - 1;
        while (last >= 0 && IsNothing(line[last]))
        {
            last--;
        }

        bool isBlank = true;
        for (int index = 0; index < line.Length; index++)
        {
            LineItem item = line[index];
            isBlank &= IsNothing(item);
            if (item.Dots != 0) { AddPins(Passes(0, item.Ink, isPicture: true), item.Place, item.Dots); }
            if (item.Character is { } character) { StrikeCharacter(item, character); }
            if ((item.Styles & LineStyles.Underlined) != 0 && !isBlank && index <= last)
            {
                StrikeUnderline(item, isLast: index == last && !UnderlinesEdges);
            }
        }

        if (last >= 0) { PassOver(line); }
        _line.Clear();
    }

    private bool IsNothing(LineItem item) =>
        item.IsBlank && !(UnderlinesEdges && (item.Styles & LineStyles.Underlined) != 0);

    private void StrikeCharacter(LineItem item, EpsonCharacter character)
    {
        LineStyles styles = item.Styles;
        bool isSmall = (styles & Small) != 0;
        if (isSmall && character.IsLineHigh)
        {
            styles &= ~(Small | LineStyles.DoubleStrike);
            isSmall = false;
        }

        ReadOnlySpan<ushort> columns = character.Columns;
        ReadOnlySpan<ushort> second = character.SecondColumns;
        bool isFine = second.Length != 0;
        bool isWide = (styles & LineStyles.Wide) != 0;
        for (int column = 0; column < columns.Length; column++)
        {
            int pins = columns[column];
            int secondPins = isFine ? second[column] : (styles & LineStyles.DoubleStrike) != 0 ? pins : 0;
            if (isSmall && character.SmallColumns.Length != 0)
            {
                pins = character.SmallColumns[column];
                secondPins = 0;
            }

            if ((pins | secondPins) == 0)
            {
                continue;
            }

            // A fine character's columns are half as far apart.
            int columnPlace = column * item.HalfDot * (isWide ? 2 : 1);
            int place = item.Place + item.Shift + (isFine ? columnPlace / 2 : columnPlace);
            for (int copy = 0; copy < (isWide ? 2 : 1); copy++)
            {
                int left = place + (copy * (isFine ? item.HalfDot : 2 * item.HalfDot));
                StrikeColumn(left, pins, secondPins, isFine, character.Drop, styles, item.Ink);
                if ((styles & LineStyles.Emphasized) != 0)
                {
                    StrikeColumn(left + item.HalfDot, pins, secondPins, isFine, character.Drop, styles, item.Ink);
                }
            }
        }
    }

    private void StrikeColumn(
        int place,
        int pins,
        int secondPins,
        bool isFine,
        int drop,
        LineStyles styles,
        PrinterInk ink)
    {
        if ((styles & LineStyles.Tall) != 0)
        {
            // Each row twice as high, struck by the pins over two passes of the head, one above the other.
            int secondRows = isFine ? secondPins : pins;
            for (int pin = 0; pin < LineRows; pin++)
            {
                if ((pins & (1 << pin)) != 0) { StrikeTall(place, 2 * pin, ink); }
                if ((secondRows & (1 << pin)) != 0) { StrikeTall(place, (2 * pin) + 1, ink); }
            }

            return;
        }

        if ((styles & Small) != 0)
        {
            int shift = drop + ((styles & LineStyles.Subscript) != 0 ? SubscriptPin : 0);
            int rows = (pins | secondPins) >> drop;
            AddPins(Passes(0, ink), place, (int)DotColumns.EveryOther((uint)rows) << shift);
            AddPins(Passes(1, ink), place, (int)DotColumns.EveryOther((uint)rows >> 1) << shift);
            return;
        }

        AddRows(steps: 0, pins);
        AddRows(steps: 1, secondPins);

        // The rows that the head doesn't reach are struck by its lowest pins, in a pass that is lower by those rows.
        void AddRows(int steps, int rows)
        {
            if (rows != 0) { AddPins(Passes(steps, ink), place, rows & ((1 << EpsonPaper.Pins) - 1)); }
            if (rows >> EpsonPaper.Pins != 0)
            {
                const int Lower = LineRows - EpsonPaper.Pins;
                AddPins(Passes(steps + (Lower * StepsPerDot), ink), place, rows >> EpsonPaper.Pins << (EpsonPaper.Pins - Lower));
            }
        }
    }

    private void StrikeTall(int place, int row, PrinterInk ink)
    {
        int pin = row % EpsonPaper.Pins;
        int offset = row - pin - TallRise;
        AddPins(Passes(offset * StepsPerDot, ink), place, 1 << pin);
    }

    // The line goes on to the next character; the last one's is as wide as its dots.
    private void StrikeUnderline(LineItem item, bool isLast)
    {
        int step = 2 * item.HalfDot;
        int space = (item.Styles & LineStyles.Wide) != 0 ? 4 * item.HalfDot : step;
        int end = isLast ? item.Width - space : item.Width;
        bool isDouble = (item.Styles & LineStyles.DoubleStrike) != 0;
        for (int place = 0; place < end; place += step)
        {
            Underline(item.Place + place);
            if ((item.Styles & LineStyles.Emphasized) != 0) { Underline(item.Place + place + item.HalfDot); }
        }

        void Underline(int place)
        {
            AddPins(Passes(UnderlineOffset, item.Ink), place, UnderlinePin);
            if (isDouble) { AddPins(Passes(UnderlineOffset + 1, item.Ink), place, UnderlinePin); }
        }
    }

    private static void AddPins(ushort[] pass, int place, int pins)
    {
        // The last character's second dots can be past the end of the head's way.
        int column = EpsonPaper.Column(place);
        if (column >= 0 && column < pass.Length) { pass[column] |= (ushort)pins; }
    }

    // Gets the pins of the pass in some inks that is so many of the paper's steps below the line.
    private ushort[] Passes(int steps, PrinterInk ink, bool isPicture = false)
    {
        if (!_passes.TryGetValue((steps, ink, isPicture), out ushort[]? pins))
        {
            pins = _blankPasses.TryPop(out ushort[]? blank) ? blank : new ushort[EpsonPaper.LineColumns];
            _passes.Add((steps, ink, isPicture), pins);
        }

        return pins;
    }

    /// <summary>
    ///  Prints what is gathered before a change out of double strike or into another kind of it: the paper has then
    ///  moved, where it doesn't go back.
    /// </summary>
    private protected void EndDoubleStrike()
    {
        foreach (LineItem item in _line)
        {
            if ((item.Styles & LineStyles.DoubleStrike) != 0)
            {
                PrintLine();
                return;
            }
        }
    }

    private void PassOver(ReadOnlySpan<LineItem> line)
    {
        long work = 0;
        bool isOnLine = false;
        bool isDouble = false;
        foreach (LineItem item in line)
        {
            // Of tall characters alone there are no dots in the pass between their two.
            isOnLine |= (item.Styles & LineStyles.Tall) == 0;
            isDouble |= (item.Styles & LineStyles.DoubleStrike) != 0;
            work += item.Work;
            if (item.Character is { } character)
            {
                int column = EpsonPaper.Column(item.Place);
                _paper.Mark(
                    column,
                    EpsonPaper.Column(item.Place + item.Width) - column,
                    character.Unicode,
                    item.PrintedStyles,
                    item.Face,
                    EpsonPaper.Column(item.Pitch),
                    item.Ink);
            }
        }

        // The head passes over blanks too, but takes no ink for them that nothing else is in.
        if (isOnLine) { PassOnce(0); }
        if (isDouble) { PassOnce(1); }

        // With one way to print, the head first goes back.
        if (IsOneWay) { work += Math.Max(0, line[^1].Place + line[^1].Width - line[0].Place); }
        int place = 0;
        PrinterInk passed = PrinterInk.None;
        foreach (((int steps, PrinterInk ink, bool isPicture), ushort[] pins) in _passes)
        {
            if (steps != place)
            {
                Feed(steps - place);
                passed = PrinterInk.None;
            }

            // The head goes over the line once for each of the ribbon's inks.
            place = steps;
            Pass(pins, ink, isPicture);
            Work(BitOperations.PopCount((uint)(ink & ~passed)) * work, PlacesPerSecond);
            passed |= ink;
            Array.Clear(pins);
            _blankPasses.Push(pins);
        }

        _passes.Clear();
        if (GoesBackAfterPasses && place != 0) { Feed(-place); }
        else { _sag += place; }
        _paper.TearOff();

        void PassOnce(int steps)
        {
            if (!_passes.Keys.Any(pass => pass.Steps == steps)) { Passes(steps, PrinterInk.Black); }
        }
    }

    private void Pass(ushort[] pins, PrinterInk ink, bool isPicture)
    {
        for (int column = 0; column < pins.Length; column++)
        {
            if (pins[column] != 0) { _paper.Strike(column, pins[column], isPicture, ink); }
        }
    }
}
