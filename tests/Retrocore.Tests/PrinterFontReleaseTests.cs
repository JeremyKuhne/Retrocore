// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Tests;

/// <summary>
///  What of the printers' fonts can be released after those of the last release: documents name the fonts, so what they
///  count on stays under the name, and fixes toward the printer are new versions.
/// </summary>
[TestClass]
public class PrinterFontReleaseTests
{
    private static readonly PrinterFont s_font = Mx80Font.Font;
    private static readonly PrinterFont s_next = s_font with { Version = new(1, 1) };

    /// <summary>
    ///  Better dots, more characters and more modes are the next version of the font, and a font that is the same isn't.
    /// </summary>
    [TestMethod]
    public void AChangedFontIsTheNextVersion()
    {
        PrinterFont changed = s_font with { DotMillimeters = 0.35 };
        Check(s_font).Should().BeEmpty();
        Check(changed).Should().Equal("MX-80 12pt has changed since version 1.0, and is still 1.0. Raise it.");
        Check(s_next).Should().Equal("MX-80 12pt is version 1.1, but nothing has changed since 1.0.");
        Check(changed with { Version = new(1, 1) }).Should().BeEmpty();
        Check(s_next with { Upright = [.. s_font.Upright, new('Ω', [1, 2, 4])] }).Should().BeEmpty();
        Check(s_next with { Modes = [.. s_font.Modes, new("Tall", Set: 13)] }).Should().BeEmpty();
        PrinterFontRelease.Check([], PrinterFontRelease.Describe([s_font])).Should().BeEmpty("a new font is no change");
    }

    /// <summary>
    ///  A fix toward the printer is the next version, also when it moves a document's lines, and the notes say that it does.
    /// </summary>
    [TestMethod]
    public void AFixOfTheLayoutIsTheNextVersion()
    {
        PrinterGlyph[] without = [.. s_font.Upright.Where(glyph => glyph.Character.Value != 'q')];
        Allows(s_font with { Upright = without }, "- MX-80 12pt: without `` q ``");

        PrinterGlyph[] narrower = [.. s_font.Italic];
        int place = Array.FindIndex(narrower, glyph => glyph.Character.Value == 'i');
        narrower[place] = narrower[place] with { Width = 8 };
        Allows(s_font with { Italic = narrower }, "- MX-80 12pt: the width of `` i ``");

        // The accented letters are made of these, and are as wide.
        PrinterFont all = s_font with { Italic = [.. s_font.Italic.Select(glyph => glyph with { Width = 8 })] };
        int count = PrintedAccents.Add(all, isItalic: true).Select(glyph => glyph.Character).Distinct().Count();
        Allows(all, $"- MX-80 12pt: the width of {count} characters");

        PrinterGlyph[] spaced = [.. s_font.Italic];
        place = Array.FindIndex(spaced, glyph => glyph.Character.Value == ' ');
        spaced[place] = spaced[place] with { Width = 8 };
        Allows(s_font with { Italic = spaced }, "- MX-80 12pt: the width of `` space ``");

        // Nothing moves with these.
        Allows(s_font with { UnderlineRow = 9 });
        Allows(s_font with { DotMillimeters = 0.35 });

        JsonObject last = PrinterFontRelease.Describe([s_font]);
        JsonObject lower = PrinterFontRelease.Describe([s_next with { DotMillimeters = 0.35 }]);
        Of(lower)["descent"] = 0;
        PrinterFontRelease.Check(last, lower).Should().BeEmpty();
        PrinterFontRelease.LayoutChanges(last, lower).Should().Equal("- MX-80 12pt: its line height");

        static void Allows(PrinterFont font, params string[] moved)
        {
            Check(font).Should().Equal("MX-80 12pt has changed since version 1.0, and is still 1.0. Raise it.");
            PrinterFont next = font with { Version = new(1, 1) };
            Check(next).Should().BeEmpty();
            PrinterFontRelease.LayoutChanges(PrinterFontRelease.Describe([s_font]), PrinterFontRelease.Describe([next]))
                .Should().Equal(moved);
        }
    }

    /// <summary>
    ///  The modes that documents choose and the natural size can't change, whatever the version.
    /// </summary>
    [TestMethod]
    public void WhatDocumentsCountOnStays()
    {
        Refuses(s_next with { HasUnderline = false }, "its underline, which is missing");
        Refuses(s_next with { Modes = [.. s_font.Modes.SkipLast(1)] }, "set 12, which was Slashed Zero");
        PrinterFontMode[] renamed = [s_font.Modes[0] with { Name = "Emphasized" }, .. s_font.Modes.Skip(1)];
        Refuses(s_next with { Modes = renamed }, "set 1, which was Double Strike");

        Refuses(s_next with { Italic = [] }, "MX-80-12pt-Italic.ttf, which is missing");
        JsonObject last = PrinterFontRelease.Describe([s_font]);
        JsonObject larger = PrinterFontRelease.Describe([s_font]);
        Of(larger)["naturalSize"] = 10;
        PrinterFontRelease.Check(last, larger).Should().ContainSingle().Which.Should().Contain("its natural size");
        JsonObject other = PrinterFontRelease.Describe([s_font with { Family = "MX-80 12pt v2" }]);
        PrinterFontRelease.Check(last, other).Should()
            .Equal("MX-80 12pt is missing. Documents name it, so it has to stay.");

        static void Refuses(PrinterFont font, string what) =>
            Check(font).Should().ContainSingle().Which.Should().Contain(what).And.EndWith("It needs another name.");
    }

    /// <summary>
    ///  All the printers' fonts can be described, and are as they were described when nothing changes.
    /// </summary>
    [TestMethod]
    public void DescribesEveryFont()
    {
        PrinterFont[] fonts = [.. PrinterModel.All.SelectMany(model => model.Fonts)];
        fonts.Select(font => font.Family).Should().OnlyHaveUniqueItems();
        JsonObject described = PrinterFontRelease.Describe(fonts);
        described.Should().HaveSameCount(fonts);
        PrinterFontRelease.Check(PrinterFontRelease.Describe(fonts), described).Should().BeEmpty();
    }

    private static JsonObject Of(JsonObject described) => described[s_font.Family].Should().BeOfType<JsonObject>().Subject;

    private static List<string> Check(PrinterFont font) =>
        PrinterFontRelease.Check(PrinterFontRelease.Describe([s_font]), PrinterFontRelease.Describe([font]));
}
