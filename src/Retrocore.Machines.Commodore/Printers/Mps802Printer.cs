// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Machines.Commodore.Printers;

/// <summary>
///  Commodore's MPS-802, which was the model 1526 before: a printer of eight dots by eight for the serial bus, that lays
///  numbers and text out by a format and has a character of the user's own.
/// </summary>
/// <remarks>
///  <para>
///   Built from the <i>MPS-802 Dot Matrix Printer User's Guide</i> (Commodore, 1984) and the <i>1526/MPS 802/4023
///   Service Manual</i> (PN-314003-03, 1985). It has no pictures. Its secondary addresses are commands of their own:
///  </para>
///  <para>
///   0 prints the graphic set and 7 the business one; 1 prints by the format (<see cref="Mps802Format"/>) that 2
///   stores; 3 sets the lines of a page; 4 has errors printed and 9 not; 5 stores the character that <c>CHR$(254)</c>
///   prints; 6 sets the space between lines, in 1/144 inch; and 10 resets the printer.
///  </para>
///  <para>
///   <b>Time.</b> The guide's 45, 78 and 124 lines a minute at 80, 40 and 20 columns are the paper's 200 ms a line and
///   565 dots a second.
///  </para>
///  <para>
///   <b>The page.</b> <c>CHR$(147)</c> turns paging on, with the top of a page where the paper is; its first three
///   lines and its last three stay blank. <c>CHR$(19)</c> goes to the top of the next page and turns it off.
///  </para>
///  <para>
///   <b>Wider and wider.</b> Each <c>CHR$(14)</c> makes characters as wide again as the usual ones: the word on page 26
///   has letters of one to five widths.
///  </para>
///  <para>
///   <b>Where the manuals differ.</b> The service manual's specifications list graphics of eight dots by 640, 9 lines
///   to the inch, but neither manual gives a command for them. The guide speaks of eleven secondary addresses and lists
///   the ten above; all others are errors here.
///  </para>
///  <para>
///   <b>Where the guide doesn't say.</b> A line feed goes back to the line's start, as on the MPS-801. After an error
///   the rest of the data, from the character that is wrong, is printed as it was received. A line in which a number
///   has overflowed is laid out to its end, and what follows it is printed as it is. A format that is wrong or empty
///   takes the place of the one before, and there is none. New lines of a page count from the next page. A command that
///   isn't ended when another secondary address comes is an error only if part of it was sent, or if a line of text was,
///   and never before address 10. Its own address again goes on with it. The user's character is the one last stored
///   when the line is printed, so that a line has one ("Multiple programmable characters in the same line can only be
///   made by overprinting"), and is blank before.
///  </para>
/// </remarks>
public sealed class Mps802Printer : CommodorePrinter
{
    private const int DotsPerInch = 80;
    private const int Pins = 8;
    private const int AllPins = 0xFF;
    private const int CharacterDots = 8;
    private const int LineColumns = 80;
    private const int DotTime = 1_000_000 / 565;
    private const int StepsPerInch = 144;
    private const int StepsPerSecond = 120;
    private const int DefaultLineSteps = StepsPerInch / 6;
    private const int DefaultPageLines = 66;
    private const int MarginLines = 3;
    private const byte ProgrammedCode = 254;

    // The secondary addresses.
    private const int FormattedAddress = 1;
    private const int FormatAddress = 2;
    private const int PageAddress = 3;
    private const int ReportAddress = 4;
    private const int CharacterAddress = 5;
    private const int SpacingAddress = 6;
    private const int BusinessAddress = 7;
    private const int QuietAddress = 9;
    private const int ResetAddress = 10;

    private static readonly PaperFormat s_paper = Mps801Model.Format(StepsPerInch);

    private readonly List<byte> _received = [];
    private readonly List<(int Place, int Scale, bool IsReversed)> _programmedPlaces = [];
    private readonly byte[] _programmed = new byte[CharacterDots];
    private Mps802Format? _format;
    private int _address;
    private bool _isEnded;
    private bool _reportsErrors;
    private bool _isBusinessAddress;
    private bool? _isBusinessLine;
    private bool _isReversed;
    private bool _isQuoted;
    private int _scale = 1;
    private int _lineSteps = DefaultLineSteps;
    private int _pageLines = DefaultPageLines;
    private int _nextPageLines = DefaultPageLines;
    private int _pageLine;
    private bool _hasPages;

    /// <summary>
    ///  Creates the printer, on, with its paper loaded.
    /// </summary>
    public Mps802Printer()
        : this(takeSheet: null)
    {
    }

    private Mps802Printer(Action<PrintedSheet>? takeSheet)
        : base("Commodore MPS-802", s_paper, Pins, DotsPerInch, Font, takeSheet)
    {
    }

    /// <summary>
    ///  Gets the printer's characters as a font.
    /// </summary>
    public static PrinterFont Font { get; } =
        Mps802Font.Characters.ToFont(
            "MPS-802",
            "The characters as the printer printed them, on page 14 of the MPS-802 User's Guide, which has no dot charts.",
            DotsPerInch,
            pinsPerInch: 72);

    /// <summary>
    ///  Creates a printer whose sheets go somewhere else than into its device's file.
    /// </summary>
    /// <param name="takeSheet">What takes each sheet.</param>
    /// <returns>The printer, on no bus.</returns>
    public static IPagePrinter Create(Action<PrintedSheet> takeSheet)
    {
        ArgumentNullException.ThrowIfNull(takeSheet);
        return new Mps802Printer(takeSheet);
    }

    /// <inheritdoc/>
    private protected override IPagePrinter CreateAnother(Action<PrintedSheet> takeSheet) => Create(takeSheet);

    /// <inheritdoc/>
    private protected override long PassTime(int dots) => (long)dots * DotTime;

    /// <inheritdoc/>
    private protected override void ResetModes()
    {
        _received.Clear();
        _programmedPlaces.Clear();
        Array.Clear(_programmed);
        _format = null;
        _address = 0;
        _isEnded = false;
        _reportsErrors = false;
        _isBusinessAddress = false;
        EndModes();
        _lineSteps = DefaultLineSteps;
        _nextPageLines = DefaultPageLines;
        _hasPages = false;
    }

    /// <inheritdoc/>
    private protected override void LoadPage()
    {
        if (_hasPages) { StartPage(); }
    }

    /// <inheritdoc/>
    private protected override int BufferSize => 256;

    /// <inheritdoc/>
    private protected override void Choose(int address)
    {
        // Each PRINT# sends the address, also one that goes on with a command.
        if (address == _address && _received.Count != 0)
        {
            return;
        }

        if (address != ResetAddress && (_received.Count != 0 || (Place != 0 && !IsText(address))))
        {
            _received.Clear();
            Report('T');
        }

        _address = address;
        _isEnded = false;
        switch (address)
        {
            case 0 or BusinessAddress:
                _isBusinessAddress = address == BusinessAddress;
                break;
            case ReportAddress or QuietAddress:
                _reportsErrors = address == ReportAddress;
                break;
            case ResetAddress:
                ClearLine();
                ResetModes();
                _address = ResetAddress;
                break;
            case FormattedAddress or FormatAddress or PageAddress or CharacterAddress or SpacingAddress:
                break;
            default:
                Report('C');
                break;
        }
    }

    /// <inheritdoc/>
    private protected override void Take(byte value)
    {
        // A carriage return with a line feed after it is one end of a command, also when an error has ended it.
        bool wasEnded = _isEnded;
        _isEnded = false;
        if (wasEnded && value == 10)
        {
            return;
        }

        if (IsText(_address))
        {
            Print(value);
            return;
        }

        // The first bytes of some commands are numbers, which can be those of an end.
        int numbers = _address switch
        {
            CharacterAddress => CharacterDots,
            PageAddress or SpacingAddress => 1,
            _ => 0
        };

        if (_received.Count >= numbers && value is 10 or 13)
        {
            byte[] received = [.. _received];
            _received.Clear();
            _isEnded = true;
            End(received);
        }
        else if (_address is not (ReportAddress or QuietAddress or ResetAddress))
        {
            _received.Add(value);
        }
    }

    // Does what a command says, once it is ended.
    private void End(byte[] received)
    {
        switch (_address)
        {
            case FormattedAddress:
                PrintFormatted(received);
                break;
            case FormatAddress:
                int error = -1;
                _format = received.Length == 0 ? null : Mps802Format.Read(received, out error);
                if (error >= 0) { ReportFormat(received, error); }
                break;
            case PageAddress:
                if (received[0] is > 13 and < 128) { _nextPageLines = received[0]; }
                else { Report('L'); }
                break;
            case CharacterAddress:
                SetCharacter(received);
                break;
            case SpacingAddress:
                if (received[0] < 128) { _lineSteps = received[0]; }
                break;
        }
    }

    // The bytes are columns, their highest bit the top row.
    private void SetCharacter(byte[] received)
    {
        for (int column = 0; column < CharacterDots; column++)
        {
            int pins = 0;
            for (int pin = 0; pin < Pins; pin++)
            {
                if ((received[column] & (0x80 >> pin)) != 0) { pins |= 1 << pin; }
            }

            _programmed[column] = (byte)pins;
        }
    }

    private void PrintFormatted(ReadOnlySpan<byte> data)
    {
        bool hasOverflowed = false;
        if (_format is not null)
        {
            List<byte> line = _format.Apply(data, out char? error, out int position, out hasOverflowed);
            if (error is { } kind)
            {
                Report(kind);
                data = data[Math.Min(position, data.Length)..];
            }
            else
            {
                data = CollectionsMarshal.AsSpan(line);
            }
        }

        foreach (byte code in data) { Print(code); }
        Print(13);
        if (hasOverflowed) { PrintAsReceived(); }
    }

    private void Print(byte value)
    {
        if (value == 13)
        {
            ReturnAndFeed();
        }
        else if (CommodoreCharacters.IsPrinted(value))
        {
            AddCharacter(value);
            if (value == '"') { _isQuoted = !_isQuoted; }
        }
        else if (_isQuoted)
        {
            AddCharacter((byte)(value + 0x40), isShown: true);
        }
        else
        {
            Control(value);
        }
    }

    private void Control(byte value)
    {
        switch (value)
        {
            case 10:
                EndLine();
                FeedLine();
                break;
            case 14:
                _scale = Math.Min(_scale + 1, LineColumns);
                break;
            case 129:
                _scale = 1;
                break;
            case 17 or 145:
                _isBusinessLine = value == 17;
                break;
            case 18 or 146:
                _isReversed = value == 18;
                break;
            case 19:
                if (_hasPages)
                {
                    EndLine();
                    Feed((_pageLines - _pageLine) * _lineSteps, StepsPerSecond);
                    _hasPages = false;
                }

                break;
            case 141:
                EndLine();
                EndModes();
                break;
            case 147:
                if (!_hasPages)
                {
                    EndLine();
                    _hasPages = true;
                    StartPage();
                }

                break;
        }
    }

    // Goes to the next line first when there is no room, which ends reversed and wide characters. A code that is shown
    // in quotes is reversed all the same.
    private void AddCharacter(byte code, bool isShown = false)
    {
        if (Place + (_scale * CharacterDots) > LineDots) { ReturnAndFeed(); }
        bool isReversed = isShown || _isReversed;
        if (code == ProgrammedCode)
        {
            _programmedPlaces.Add((Place, _scale, isReversed));
            Place += _scale * CharacterDots;
        }
        else
        {
            AddCharacter(
                Mps802Font.Characters,
                code,
                _isBusinessLine ?? _isBusinessAddress,
                isReversed,
                _scale,
                AllPins);
        }
    }

    /// <inheritdoc/>
    private protected override void EndLine()
    {
        foreach ((int place, int scale, bool isReversed) in _programmedPlaces)
        {
            for (int column = 0; column < scale * CharacterDots; column++)
            {
                int pins = _programmed[column / scale];
                AddDots(place + column, isReversed ? pins ^ AllPins : pins, isPicture: true);
            }
        }

        _programmedPlaces.Clear();
        base.EndLine();
    }

    private void ReturnAndFeed()
    {
        EndLine();
        EndModes();
        FeedLine();
    }

    private void EndModes()
    {
        _isReversed = false;
        _isQuoted = false;
        _isBusinessLine = null;
        _scale = 1;
    }

    // Leaves a page's first lines blank.
    private void StartPage()
    {
        _pageLines = _nextPageLines;
        _pageLine = MarginLines;
        Feed(MarginLines * _lineSteps, StepsPerSecond);
    }

    private void FeedLine()
    {
        int lines = 1;
        if (_hasPages && ++_pageLine >= _pageLines - MarginLines)
        {
            lines += _pageLines - _pageLine + MarginLines;
            _pageLines = _nextPageLines;
            _pageLine = MarginLines;
        }

        Feed(lines * _lineSteps, StepsPerSecond);
    }

    // As if secondary address 0 had been sent.
    private void PrintAsReceived()
    {
        _address = 0;
        _isBusinessAddress = false;
    }

    // Characters that follow an error are printed as they come.
    private void Report(char kind)
    {
        PrintAsReceived();
        if (_reportsErrors) { PrintLine([(byte)'*', (byte)'P', (byte)'E', (byte)':', (byte)kind, (byte)'*']); }
    }

    // The format, and an arrow to what is wrong with it.
    private void ReportFormat(byte[] format, int error)
    {
        Report('F');
        if (_reportsErrors)
        {
            PrintLine(format);
            byte[] pointer = new byte[error + 1];
            pointer.AsSpan().Fill((byte)' ');
            pointer[error] = (byte)'^';
            PrintLine(pointer);
        }
    }

    private void PrintLine(byte[] line)
    {
        if (Place != 0) { ReturnAndFeed(); }
        foreach (byte code in line) { Print(code); }
        ReturnAndFeed();
    }
}
