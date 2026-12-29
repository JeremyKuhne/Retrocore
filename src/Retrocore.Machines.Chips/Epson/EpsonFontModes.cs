// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Machines.Chips;

/// <summary>
///  The modes of the fonts of Epson's printers, and of Star's with the like commands, as stylistic sets with the same numbers in all of them.
/// </summary>
/// <remarks>
///  <para>
///   An app turns on one set at a time, so each mixture is a mode of its own. Emphasized is the bold font. Documents have
///   the numbers, so one that has been released never changes.
///  </para>
///  <para>
///   Word has 20 sets. Those of the FX-80 are 18, without its wide characters that are small too, which would make 24.
///   The FX-850 has 19 of the 32 that its draft has, and the 20th is free. Of its elite characters that are compressed
///   too, only those that are in no other mode as well are among them. Characters twice as high are a larger font size.
///  </para>
/// </remarks>
internal static class EpsonFontModes
{
    // In 1/7200 inch, 5 of which are one of the printers' places.
    private const int Compressed = 5 * EpsonPrinter.CompressedHalfDot;
    private const int Elite = 50;
    // In 1/7200 inch, 5 of which are one of the printers' places.
    private const int CompressedElite = 30;

    private static readonly PrinterFontMode s_wide = new("Wide", Set: 2) { IsWide = true };

    /// <summary>
    ///  Gets the modes of characters that are all as wide.
    /// </summary>
    /// <param name="slashedZero">The dots of the zero with a slash.</param>
    /// <param name="italicSlashedZero">Those of the slanted one.</param>
    /// <param name="hasElite">Whether the printer has 12 characters to the inch, which it doesn't emphasize.</param>
    /// <param name="emphasizesSmall">
    ///  Whether small characters are emphasized. Otherwise emphasized ones have their full height, and are struck twice
    ///  as small ones are.
    /// </param>
    /// <returns>The modes.</returns>
    internal static PrinterFontMode[] Create(
        IReadOnlyList<uint> slashedZero,
        IReadOnlyList<uint> italicSlashedZero,
        bool hasElite,
        bool emphasizesSmall)
    {
        PrinterFontMode twice = new("Double Strike", Set: 1) { IsDoubleStrike = true };
        PrinterFontMode wideTwice = new("Wide Double Strike", Set: 3) { IsWide = true, IsDoubleStrike = true };
        PrinterFontMode? emphasized = emphasizesSmall ? null : twice;
        PrinterFontMode above = Small("Superscript", set: 8, pin: 0, emphasized);
        PrinterFontMode below = Small("Subscript", set: 9, EpsonPrinter.FirstSubscriptPin, emphasized);

        List<PrinterFontMode> modes =
        [
            twice,
            s_wide,
            wideTwice,
            Narrow("Compressed", PrinterFontMode.Normal, set: 4),
            Narrow("Compressed", twice, set: 5),
            Narrow("Compressed", s_wide, set: 6),
            Narrow("Compressed", wideTwice, set: 7),
            above,
            below,
            Narrow("Compressed", above, set: 10),
            Narrow("Compressed", below, set: 11),
            SlashedZero(slashedZero, italicSlashedZero)
        ];

        if (hasElite)
        {
            PrinterFontMode[] full = [PrinterFontMode.Normal, twice, s_wide, wideTwice, above, below];
            modes.AddRange(full.Select((mode, index) => Narrow("Elite", mode, set: 13 + index)));
        }

        return [.. modes];
    }

    /// <summary>
    ///  Gets the modes of the FX-80's proportional characters, which it strikes once and never makes small or narrower.
    /// </summary>
    /// <param name="slashedZero">The dots of the zero with a slash, and its width.</param>
    /// <param name="italicSlashedZero">Those of the slanted one.</param>
    /// <returns>The modes.</returns>
    internal static PrinterFontMode[] CreateProportional(PrinterGlyph slashedZero, PrinterGlyph italicSlashedZero) =>
        [s_wide, SlashedZero(slashedZero, italicSlashedZero)];

    /// <summary>
    ///  Gets the modes of the FX-850's characters, which it emphasizes in all of them.
    /// </summary>
    /// <param name="slashedZero">The dots of the zero with a slash, and its width.</param>
    /// <param name="italicSlashedZero">Those of the slanted one.</param>
    /// <param name="isProportional">Whether they have widths of their own, which it never makes narrower.</param>
    /// <param name="isFine">Whether they are of near letter quality, which it doesn't strike twice.</param>
    /// <returns>The modes.</returns>
    internal static PrinterFontMode[] CreateFx850(
        PrinterGlyph slashedZero,
        PrinterGlyph italicSlashedZero,
        bool isProportional,
        bool isFine)
    {
        IEnumerable<PrinterFontMode> modes = Create(slashedZero.Columns, italicSlashedZero.Columns, hasElite: true, emphasizesSmall: true)
            .Select(mode => mode.Upright.Count != 0
                ? SlashedZero(slashedZero, italicSlashedZero)
                : mode with { WhenEmphasized = null, IsNeverEmphasized = false })
            .Append(new("Elite Compressed", Set: 19) { HalfDot = CompressedElite });

        return
        [
            .. from mode in modes
               where !isProportional || mode.HalfDot == PrinterFontMode.Normal.HalfDot
               where !isFine || !mode.IsDoubleStrike || mode.SmallPin is not null
               select mode
        ];
    }

    /// <summary>
    ///  Gets the modes of the Gemini-10X's characters. It has no zero with a slash, and emphasizes neither compressed
    ///  characters nor elite ones, but prints them as they are. Small characters are struck twice,
    ///  and stay so with their full height once they are emphasized.
    /// </summary>
    /// <returns>The modes.</returns>
    internal static PrinterFontMode[] CreateGemini()
    {
        PrinterFontMode[] modes = Create(slashedZero: [], italicSlashedZero: [], hasElite: true, emphasizesSmall: false);
        return [.. modes.Where(mode => mode.Upright.Count == 0).Select(Star)];

        static PrinterFontMode Star(PrinterFontMode mode)
        {
            bool isNarrow = mode.HalfDot != PrinterFontMode.Normal.HalfDot;
            return mode with
            {
                SmallPin = mode.SmallPin == EpsonPrinter.FirstSubscriptPin ? GeminiPrinter.TopOfSubscript : mode.SmallPin,
                WhenEmphasized = isNarrow ? null : mode.WhenEmphasized,
                IsNeverEmphasized = isNarrow
            };
        }
    }

    private static PrinterFontMode SlashedZero(IReadOnlyList<uint> upright, IReadOnlyList<uint> italic) =>
        SlashedZero(new PrinterGlyph('0', upright), new PrinterGlyph('0', italic));

    private static PrinterFontMode SlashedZero(PrinterGlyph upright, PrinterGlyph italic) =>
        new("Slashed Zero", Set: 12) { Upright = [upright], Italic = [italic] };

    private static PrinterFontMode Small(string name, int set, int pin, PrinterFontMode? emphasized) =>
        new(name, set) { IsDoubleStrike = true, SmallPin = pin, WhenEmphasized = emphasized };

    // The printer emphasizes no narrower characters: compressed ones are then as wide as others, and elite ones stay
    // as they are.
    private static PrinterFontMode Narrow(string name, PrinterFontMode full, int set)
    {
        bool isElite = name == "Elite";
        return full with
        {
            Name = full == PrinterFontMode.Normal ? name : $"{name} {full.Name}",
            Set = set,
            HalfDot = isElite ? Elite : Compressed,
            WhenEmphasized = isElite ? null : full.WhenEmphasized ?? full,
            IsNeverEmphasized = isElite
        };
    }
}
