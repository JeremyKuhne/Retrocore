// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Commodore.Printers;

/// <summary>
///  Commodore's MPS-801 and MPS-803: printers of seven dots by six for the serial bus, with pictures of seven rows.
/// </summary>
/// <remarks>
///  <para>
///   Built from the <i>MPS-801 Dot Matrix Printer User's Manual</i>, the <i>MPS-801 Service Manual</i> (PN-314003-04,
///   1985) and the <i>MPS-803 Printer User's Guide</i> (1984). The two printers have the same commands; what is not the
///   same is in <see cref="Mps801Model"/>.
///  </para>
///  <para>
///   <b>Secondary addresses.</b> 7 prints the business set and any other the graphic one. The MPS-801's manual lists
///   6, 8 and 10 too, for the space between lines, the graphic set and a reset, but says elsewhere that there are only
///   0 and 7, and explains no others.
///  </para>
///  <para>
///   <b>Pictures.</b> After <c>CHR$(8)</c>, a code from 128 prints a column of dots, bit 0 the top one. The other codes
///   of a picture are commands, or nothing. <c>CHR$(14)</c> and <c>CHR$(15)</c> go back to characters. The paper is
///   fed as far as the mode at the end of the line has it.
///  </para>
///  <para>
///   <b>Where the manuals don't say.</b> A line that is full is printed by the next character that doesn't fit, with
///   the paper fed and the modes as they were. A place on the line past its end, by <c>CHR$(16)</c> or <c>CHR$(27)</c>,
///   is the start of the next line, as the MPS-803's manual says of those past 639. That manual gives its line 480 dots
///   everywhere else, so for both printers a place from 480 on is on the next line here. A code that the printer
///   doesn't have is passed over. The MPS-803's other line spacing, 8 to the inch, is that of the European ones and
///   isn't modeled.
///  </para>
/// </remarks>
public sealed partial class Mps801Printer : CommodorePrinter
{
    /// <summary>
    ///  How many dots an inch has, side by side.
    /// </summary>
    internal const int DotsPerInch = 60;

    private const int Pins = 7;
    private const int AllPins = 0x7F;
    private const int CharacterDots = 6;

    private readonly Mps801Model _model;
    private Phase _phase;
    private int _first;
    private bool _isBusinessAddress;
    private bool? _isBusinessLine;
    private bool _isWide;
    private bool _isPicture;
    private bool _isReversed;
    private bool _isQuoted;

    /// <summary>
    ///  Creates the printer, on, with its paper loaded.
    /// </summary>
    /// <param name="model">Which one it is.</param>
    public Mps801Printer(Mps801Model model)
        : this(model, takeSheet: null)
    {
    }

    private Mps801Printer(Mps801Model model, Action<PrintedSheet>? takeSheet)
        : base(
            $"Commodore {(model ?? throw new ArgumentNullException(nameof(model))).Name}",
            model.Paper,
            Pins,
            DotsPerInch,
            model.Font,
            takeSheet) => _model = model;

    /// <summary>
    ///  Creates a printer whose sheets go somewhere else than into its device's file.
    /// </summary>
    /// <param name="model">Which one it is.</param>
    /// <param name="takeSheet">What takes each sheet.</param>
    /// <returns>The printer, on no bus.</returns>
    public static IPagePrinter Create(Mps801Model model, Action<PrintedSheet> takeSheet)
    {
        ArgumentNullException.ThrowIfNull(takeSheet);
        return new Mps801Printer(model, takeSheet);
    }

    /// <inheritdoc/>
    private protected override IPagePrinter CreateAnother(Action<PrintedSheet> takeSheet) => Create(_model, takeSheet);

    /// <inheritdoc/>
    private protected override long PassTime(int dots) => ((long)dots * _model.DotTime) + _model.CarriageTime;

    /// <inheritdoc/>
    private protected override void Choose(int address) => _isBusinessAddress = address == 7;

    /// <inheritdoc/>
    private protected override void ResetModes()
    {
        _phase = Phase.None;
        _isBusinessAddress = false;
        _isBusinessLine = null;
        _isWide = false;
        _isPicture = false;
        _isReversed = false;
        _isQuoted = false;
    }

    /// <inheritdoc/>
    private protected override void Take(byte value)
    {
        Phase phase = _phase;
        _phase = Phase.None;
        switch (phase)
        {
            case Phase.TabTens:
                _first = value;
                _phase = Phase.TabUnits;
                return;

            // The two are digits.
            case Phase.TabUnits:
                if (char.IsAsciiDigit((char)_first) && char.IsAsciiDigit((char)value))
                {
                    Go(CharacterDots * ((10 * (_first - '0')) + value - '0'));
                }

                return;

            case Phase.Escape:
                if (value == 16)
                {
                    _phase = Phase.PlaceHigh;
                    return;
                }

                break;

            case Phase.PlaceHigh:
                _first = value;
                _phase = Phase.PlaceLow;
                return;

            // The MPS-801's manual shows one bit of the first, and the MPS-803's two.
            case Phase.PlaceLow:
                Go(((_first & (_model == Mps801Model.Mps801 ? 1 : 3)) << 8) | value);
                return;

            case Phase.RepeatCount:
                _first = value == 0 ? 256 : value;
                _phase = Phase.RepeatDots;
                return;

            case Phase.RepeatDots:
                for (int count = 0; count < _first; count++) { AddPicture(value); }
                return;
        }

        if (value == 13)
        {
            EndLine();
            FeedLine();
            _isReversed = false;
            _isQuoted = false;
            _isBusinessLine = null;
        }
        else if (_isPicture && value >= 0x80)
        {
            AddPicture(value);
        }
        else if (CommodoreCharacters.IsPrinted(value))
        {
            if (!_isPicture) { AddCharacter(value, _isReversed); }
            if (value == '"' && !_isPicture) { _isQuoted = !_isQuoted; }
        }
        else if (_isQuoted && !_isPicture)
        {
            AddCharacter((byte)(value + 0x40), isReversed: true);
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
            case 8:
                _isPicture = true;
                break;
            case 10:
                EndLine();
                FeedLine();
                break;
            case 14 or 15:
                _isPicture = false;
                _isWide = value == 14;
                break;
            case 16:
                _phase = Phase.TabTens;
                break;
            case 17 or 145:
                _isBusinessLine = value == 17;
                break;
            case 18 or 146:
                _isReversed = value == 18;
                break;
            case 26:
                _phase = Phase.RepeatCount;
                break;
            case 27:
                _phase = Phase.Escape;
                break;
        }
    }

    private void Go(int place)
    {
        if (place < LineDots)
        {
            Place = place;
        }
        else
        {
            WrapLine();
        }
    }

    private void AddCharacter(byte code, bool isReversed)
    {
        int scale = _isWide ? 2 : 1;
        if (Place + (scale * CharacterDots) > LineDots) { WrapLine(); }
        AddCharacter(_model.Characters, code, _isBusinessLine ?? _isBusinessAddress, isReversed, scale, AllPins);
    }

    private void AddPicture(byte dots)
    {
        if (Place == LineDots) { WrapLine(); }
        AddDots(Place++, dots & AllPins, isPicture: true);
    }

    private void WrapLine()
    {
        EndLine();
        FeedLine();
    }

    private void FeedLine()
    {
        if (_isPicture) { Feed(_model.PictureSteps, _model.PictureStepsPerSecond); }
        else { Feed(_model.TextSteps, _model.TextStepsPerSecond); }
    }
}
