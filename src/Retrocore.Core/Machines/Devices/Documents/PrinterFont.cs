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
    ///  Gets the font's name without Retrocore's and the size, such as <c>FX-850 Roman</c>.
    /// </summary>
    public string Name
    {
        get
        {
            const string Maker = "Retrocore ";
            string size = $" {NaturalSize}pt";
            string name = Family.StartsWith(Maker, StringComparison.Ordinal) ? Family[Maker.Length..] : Family;
            return name.EndsWith(size, StringComparison.Ordinal) ? name[..^size.Length] : name;
        }
    }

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
    ///  Gets how wide a dot is: 0.29 mm unless it says otherwise.
    /// </summary>
    public double DotMillimeters { get; init; } = 0.29;

    /// <summary>
    ///  Gets the row of dots that the underline is in, with the top one 0. No character has dots below it. It is the
    ///  ninth pin's unless the font says otherwise.
    /// </summary>
    public int UnderlineRow { get; init; } = 8;

    /// <summary>
    ///  Gets how many of the units that <see cref="PrinterGlyph.Width"/> counts an inch has.
    /// </summary>
    public int WidthsPerInch { get; init; } = 120;

    /// <summary>
    ///  Gets how many of the steps that the second pass is lower by an inch has.
    /// </summary>
    public int StepsPerInch { get; init; } = 216;

    /// <summary>
    ///  Gets whether each character has a width of its own.
    /// </summary>
    public bool IsProportional { get; init; }

    /// <summary>
    ///  Gets the other ways that the printer prints the characters. Their places are the numbers that documents know
    ///  them by, so they stay as they are once the font is released.
    /// </summary>
    public IReadOnlyList<PrinterFontMode> Modes { get; init; } = [];

    /// <summary>
    ///  Gets the printer's own accents, <c>´</c>, <c>`</c> and <c>¨</c>, which the font then has over small vowels; or
    ///  null for a printer without, whose font has every letter that the signs of ASCII can make.
    /// </summary>
    public IReadOnlyList<PrinterGlyph>? Accents { get; init; }

    /// <summary>
    ///  Gets the version of the fonts that <see cref="ToTrueType"/> makes, such as <c>1.0</c>.
    /// </summary>
    public static string Version => $"{TrueTypeFont.MajorVersion}.{TrueTypeFont.MinorVersion}";

    /// <summary>
    ///  Gets whether the printer has slanted characters that differ from the upright ones.
    /// </summary>
    public bool HasItalic => Italic.Count != 0
        && !(Italic.Count == Upright.Count
            && Italic.Zip(Upright).All(pair => pair.First.Character == pair.Second.Character
                && pair.First.Width == pair.Second.Width
                && pair.First.Columns.SequenceEqual(pair.Second.Columns)));

    /// <summary>
    ///  Gets what the font is of and its natural size, in sentences.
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
            return $"{characters} {size} {pitch}6 lines to the inch.";
        }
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
    /// <param name="isBold">Whether each dot is struck again half a dot to the right, as emphasized ones are.</param>
    /// <param name="isItalic">Whether it has the slanted characters.</param>
    /// <returns>The file.</returns>
    public byte[] ToTrueType(bool isBold, bool isItalic) =>
        TrueTypeFont.Write(this, isBold, isItalic, hasModes: true);

    /// <summary>
    ///  Gets the usual name of a TrueType font's file: its PostScript name, such as <c>MX-80-12pt-Bold.ttf</c>.
    /// </summary>
    /// <param name="isBold">Whether it is the bold one.</param>
    /// <param name="isItalic">Whether it is the slanted one.</param>
    /// <returns>The file's name.</returns>
    public string FileName(bool isBold, bool isItalic) =>
        $"{TrueTypeFont.PostScriptName(Family, isBold, isItalic)}.ttf";
}
