// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices.Documents;

/// <summary>
///  A dot matrix printer's characters, as a font for the documents made of its pages.
/// </summary>
/// <param name="Family">The font's name.</param>
/// <param name="Upright">Its characters.</param>
/// <param name="Italic">Its slanted ones.</param>
/// <remarks>
///  <para>
///   At its usual size a character's space is a tenth of an inch wide, unless the font is proportional and each has its
///   own. What isn't set is as on Epson's printers.
///  </para>
/// </remarks>
public sealed record PrinterFont(string Family, IReadOnlyList<PrinterGlyph> Upright, IReadOnlyList<PrinterGlyph> Italic)
{
    /// <summary>
    ///  The size in points at which the font is as large as the printer prints it, 10 characters to the inch.
    /// </summary>
    public const int NaturalSize = 12;

    /// <summary>
    ///  How much wider than the head's wire a dot is, as the ink spreads: what a fresh ribbon leaves on good paper.
    /// </summary>
    public const double InkSpreadMillimeters = 0.03;

    /// <summary>
    ///  Gets the font's name without the size, such as <c>FX-850 Roman</c>.
    /// </summary>
    public string Name
    {
        get
        {
            string size = $" {NaturalSize}pt";
            return Family.EndsWith(size, StringComparison.Ordinal) ? Family[..^size.Length] : Family;
        }
    }

    /// <summary>
    ///  Gets the font's name with the words that it cuts short in full, such as <c>FX-80 Proportional 12pt</c>. It can be
    ///  longer than the 31 characters that Word takes.
    /// </summary>
    public string FullName => string.Join(' ', Family.Split(' ').Select(word => word switch
    {
        "Prop" => "Proportional",
        "Corr" => "Correspondence",
        _ => word
    }));

    /// <summary>
    ///  Gets the printer's name, with its maker's.
    /// </summary>
    public string Printer { get; init; } = "";

    /// <summary>
    ///  Gets what the printer's documents call the face, or nothing for one that has no name.
    /// </summary>
    public string Face { get; init; } = "";

    /// <summary>
    ///  Gets a sentence on where the dots are from.
    /// </summary>
    public string Source { get; init; } = "";

    /// <summary>
    ///  Gets whether the characters are printed in two passes, the second below the first by a step of the paper, with
    ///  columns half as far apart as others unless <see cref="ColumnsPerInch"/> says how far.
    /// </summary>
    public bool IsFine { get; init; }

    /// <summary>
    ///  Gets how many columns of dots an inch has: 120, or twice as many in a font that is <see cref="IsFine"/>.
    /// </summary>
    public int ColumnsPerInch
    {
        get => field != 0 ? field : IsFine ? 240 : 120;
        init;
    }

    /// <summary>
    ///  Gets how many of the head's pins an inch would have: 72 unless it says otherwise.
    /// </summary>
    public int PinsPerInch { get; init; } = 72;

    /// <summary>
    ///  Gets how wide a dot is: 0.32 mm unless it says otherwise, Epson's wire of 0.29 and the ink's spread.
    /// </summary>
    public double DotMillimeters { get; init; } = 0.29 + InkSpreadMillimeters;

    /// <summary>
    ///  Gets the row of dots that the underline is in, with the top one 0. Only lines and blocks
    ///  that reach the next line have dots below it. It is the ninth pin's unless the font says otherwise.
    /// </summary>
    public int UnderlineRow { get; init; } = 8;

    /// <summary>
    ///  Gets how far apart the dots of the underline are, in 1/7200 inch: 1/60 inch unless it says otherwise.
    /// </summary>
    public int UnderlineStep { get; init; } = 120;

    /// <summary>
    ///  Gets how far right of a dot a wide character has it again, in 1/7200 inch: 1/60 inch unless it says otherwise, or
    ///  half that in a font that is <see cref="IsFine"/>.
    /// </summary>
    public int WideStep
    {
        get => field != 0 ? field : IsFine ? 60 : 120;
        init;
    }

    /// <summary>
    ///  Gets how far right of a dot an emphasized character has it again, in 1/7200 inch: 1/120 inch unless it says
    ///  otherwise.
    /// </summary>
    public int BoldStep { get; init; } = 60;

    /// <summary>
    ///  Gets whether the printer can underline characters, with a line of its own or with <c>_</c>.
    /// </summary>
    public bool HasUnderline { get; init; } = true;

    /// <summary>
    ///  Gets whether the printer has no underline of its own, so that it is a line of <c>_</c> printed over the text, with
    ///  the gaps between those.
    /// </summary>
    public bool IsUnderscored { get; init; }

    /// <summary>
    ///  Gets how many rows of a <see cref="PrinterGlyph.IsLineHigh"/> character the head prints before the paper moves
    ///  half a line, 1/12 inch, for the others, or 0 when the rows are all as far apart as the pins.
    /// </summary>
    public int UpperRows { get; init; }

    /// <summary>
    ///  Gets how many of the units that <see cref="PrinterGlyph.Width"/> counts an inch has.
    /// </summary>
    public int WidthsPerInch { get; init; } = 120;

    /// <summary>
    ///  Gets how much of each character's <see cref="PrinterGlyph.Width"/> is space that the printer puts after it, which
    ///  isn't twice as wide after a wide one.
    /// </summary>
    public int Spacing { get; init; }

    /// <summary>
    ///  Gets how many of the steps that the second pass is lower by an inch has.
    /// </summary>
    public int StepsPerInch { get; init; } = 216;

    /// <summary>
    ///  Gets whether each character has a width of its own.
    /// </summary>
    public bool IsProportional { get; init; }

    /// <summary>
    ///  Gets the other ways that the printer prints the characters, by their <see cref="PrinterFontMode.Set"/>.
    /// </summary>
    public IReadOnlyList<PrinterFontMode> Modes { get; init; } = [];

    /// <summary>
    ///  Gets the printer's own accents, <c>´</c>, <c>`</c> and <c>¨</c>, which the font then has over small vowels,
    ///  or none for one that has its letters with accents already; or null for a printer without, whose font has every
    ///  letter that the signs of ASCII can make.
    /// </summary>
    public IReadOnlyList<PrinterGlyph>? Accents { get; init; }

    /// <summary>
    ///  Gets whether the printer always strikes the characters as emphasized ones, so that the bold font is the same.
    /// </summary>
    public bool IsEmphasized { get; init; }

    /// <summary>
    ///  Gets whether the printer has no emphasized characters, so that the bold font is only there for programs that
    ///  want one.
    /// </summary>
    public bool IsBoldMade { get; init; }

    /// <summary>
    ///  Gets the version of the font's files, which goes up when they change.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Once a font is released, its name stands for what the printer prints and for the numbers of its modes. Whatever
    ///   makes it more like the printer is its next version, 1.1 after 1.0: better dots, but also other widths or lines,
    ///   more characters or modes, or a character less that the printer doesn't have. A change to what isn't the printer's,
    ///   such as a mode's name or number or the natural size, makes another font, and so does taking away a mode, the
    ///   underline or a file: one with another name, such as MX-80 12pt v2, and version 2.0.
    ///  </para>
    /// </remarks>
    public Version Version { get; init; } = new(1, 0);

    /// <summary>
    ///  Gets whether the printer has slanted characters that differ from the upright ones.
    /// </summary>
    public bool HasItalic => Italic.Count != 0
        && !(Italic.Count == Upright.Count
            && Italic.Zip(Upright).All(pair => pair.First.Character == pair.Second.Character
                && pair.First.Width == pair.Second.Width
                && pair.First.Columns.SequenceEqual(pair.Second.Columns)));

    /// <summary>
    ///  Gets the font's name in full, what it is of and its natural size, in sentences.
    /// </summary>
    internal string Description
    {
        get
        {
            string face = Face.Length == 0 ? "" : $", {Face}";
            string spacing = IsProportional ? ", proportionally spaced" : "";
            string pitch = IsProportional ? "" : "10 characters and ";
            string characters = $"The characters of the {Printer}{face}{spacing}.";
            string size = $"The natural size is {NaturalSize} points, as large as the printer prints them:";
            return $"{FullName}. {characters} {size} {pitch}6 lines to the inch.";
        }
    }

    /// <summary>
    ///  Finds the mode that text was printed in.
    /// </summary>
    /// <param name="styles">How the text looks.</param>
    /// <param name="width">How wide its characters are, in inches.</param>
    /// <param name="column">How wide a column of the paper is, in inches.</param>
    /// <returns>
    ///  The mode's place among <see cref="Modes"/>, -1 for the normal one, or null when the font has no such one.
    /// </returns>
    internal int? FindMode(PrintedStyles styles, double width, double column)
    {
        if (Modes.Count == 0 || (styles & (PrintedStyles.Tall | PrintedStyles.Short)) != 0) { return null; }
        bool isSuperscript = (styles & PrintedStyles.Superscript) != 0;
        bool isSmall = isSuperscript || (styles & PrintedStyles.Subscript) != 0;
        bool isTwice = (styles & PrintedStyles.DoubleStrike) != 0;
        for (int index = -1; index < Modes.Count; index++)
        {
            PrinterFontMode mode = index < 0 ? PrinterFontMode.Normal : Modes[index];
            double characters = BlankWidth * (mode.IsWide ? 2 : 1) * mode.HalfDot / PrinterFontMode.UsualHalfDot;

            // A character that doesn't fill whole columns of the paper is less than one wider or narrower than the font's.
            // On coarse paper a column can be more than what two modes differ by, and those are never as near as a tenth.
            if (Math.Abs(characters - width) < Math.Min(width / 20, column)
                && mode.Upright.Count + mode.Italic.Count == 0
                && (mode.SmallPin is { } pin ? isSmall && isSuperscript == (pin == 0) : !isSmall && mode.IsDoubleStrike == isTwice))
            {
                return index;
            }
        }

        return null;
    }

    /// <summary>
    ///  Gets the width of a blank, as a part of an inch.
    /// </summary>
    internal double BlankWidth
    {
        get
        {
            PrinterGlyph blank = Upright.FirstOrDefault(glyph => glyph.Character.Value == ' ');
            return (double)(blank.Width > 0 ? blank.Width : 12) / WidthsPerInch;
        }
    }

    /// <summary>
    ///  Makes a TrueType font file, which has the <see cref="Modes"/> as stylistic sets and, with those, the head's own
    ///  underline as discretionary ligatures.
    /// </summary>
    /// <param name="isBold">Whether each dot is struck again a little to the right, as emphasized ones are.</param>
    /// <param name="isItalic">Whether it has the slanted characters.</param>
    /// <returns>The file.</returns>
    public byte[] ToTrueType(bool isBold, bool isItalic) =>
        TrueTypeFont.Write(this, isBold, isItalic, PrinterFontParts.All);

    /// <summary>
    ///  Gets the usual name of a TrueType font's file: its PostScript name, such as <c>MX-80-12pt-Bold.ttf</c>.
    /// </summary>
    /// <param name="isBold">Whether it is the bold one.</param>
    /// <param name="isItalic">Whether it is the slanted one.</param>
    /// <returns>The file's name.</returns>
    public string FileName(bool isBold, bool isItalic) =>
        $"{TrueTypeFont.PostScriptName(Family, isBold, isItalic)}.ttf";
}
