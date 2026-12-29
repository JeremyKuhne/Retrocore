// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using System.Text.Json;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Hosting;

/// <summary>
///  A web page that shows the printers' fonts, with all their characters and measures, from the folder that they are in.
/// </summary>
/// <remarks>
///  <para>
///   The page is <c>index.html</c>, and what it knows of the fonts is <c>fonts.js</c>: a script, as a browser reads no
///   data file for a page that is opened from a disk.
///  </para>
/// </remarks>
internal static class PrinterFontPage
{
    /// <summary>
    ///  The page's file name.
    /// </summary>
    internal const string FileName = "index.html";

    /// <summary>
    ///  Writes the fonts of all the printers and the page.
    /// </summary>
    /// <param name="folder">The folder, which is made if it isn't there.</param>
    /// <param name="download">The file beside the page that has all of them, for it to link, or null for none.</param>
    /// <returns>How many fonts it wrote.</returns>
    internal static int WriteAll(string folder, string? download = null)
    {
        Directory.CreateDirectory(folder);
        int count = 0;
        foreach (PrinterFont font in PrinterModel.All.SelectMany(model => model.Fonts))
        {
            foreach ((bool isBold, bool isItalic) in PrinterFontRelease.Styles(font))
            {
                File.WriteAllBytes(Path.Join(folder, font.FileName(isBold, isItalic)), font.ToTrueType(isBold, isItalic));
                count++;
            }
        }

        Write(folder, download);
        return count;
    }

    private static void Write(string folder, string? download)
    {
        using (Stream page = typeof(PrinterFontPage).Assembly
            .GetManifestResourceStream("Retrocore.Hosting.PrinterFontPage.html")
            ?? throw new InvalidOperationException("The page isn't in the assembly."))
        using (FileStream file = File.Create(Path.Join(folder, FileName)))
        {
            page.CopyTo(file);
        }

        using MemoryStream data = new();
        using (Utf8JsonWriter writer = new(data))
        {
            WriteFonts(writer, folder, download);
        }

        File.WriteAllText(
            Path.Join(folder, "fonts.js"),
            $"const printerFonts = {Encoding.UTF8.GetString(data.GetBuffer(), 0, (int)data.Length)};\n");
    }

    private static void WriteFonts(Utf8JsonWriter writer, string folder, string? download)
    {
        writer.WriteStartObject();
        if (download is not null) { writer.WriteString("download", download); }
        writer.WriteNumber("naturalSize", PrinterFont.NaturalSize);
        writer.WriteNumber("unitsPerEm", TrueTypeFont.UnitsPerEm);
        writer.WriteNumber("ascent", TrueTypeFont.Ascent);
        writer.WriteNumber("descent", TrueTypeFont.Descent);
        writer.WriteStartArray("fonts");
        foreach (PrinterFont font in PrinterModel.All.SelectMany(model => model.Fonts))
        {
            WriteFont(writer, font, folder);
        }

        writer.WriteEndArray();
        writer.WriteEndObject();
    }

    private static void WriteFont(Utf8JsonWriter writer, PrinterFont font, string folder)
    {
        writer.WriteStartObject();
        writer.WriteString("family", font.Family);
        writer.WriteString("name", font.Name);
        writer.WriteString("fullName", font.FullName);
        writer.WriteString("version", font.Version.ToString());
        writer.WriteString("printer", font.Printer);
        writer.WriteString("face", font.Face);
        writer.WriteString("source", font.Source);
        writer.WriteBoolean("proportional", font.IsProportional);
        writer.WriteBoolean("fine", font.IsFine);
        writer.WriteBoolean("emphasized", font.IsEmphasized);
        writer.WriteBoolean("boldMade", font.IsBoldMade);
        writer.WriteNumber("columnsPerInch", font.ColumnsPerInch);
        writer.WriteNumber("pinsPerInch", font.PinsPerInch);
        writer.WriteNumber("stepsPerInch", font.StepsPerInch);
        writer.WriteNumber("widthsPerInch", font.WidthsPerInch);
        writer.WriteNumber("spacing", font.Spacing);
        writer.WriteNumber("dot", font.DotMillimeters);
        writer.WriteNumber("underlineRow", font.UnderlineRow);
        writer.WriteNumber("underlineStep", font.UnderlineStep);
        writer.WriteNumber("wideStep", font.WideStep);
        writer.WriteNumber("boldStep", font.BoldStep);
        writer.WriteBoolean("underlines", font.HasUnderline);
        writer.WriteBoolean("underscored", font.IsUnderscored);
        writer.WriteNumber("upperRows", font.UpperRows);
        writer.WriteStartArray("files");
        WriteFile(isBold: false, isItalic: false);
        WriteFile(isBold: true, isItalic: false);
        if (font.HasItalic)
        {
            WriteFile(isBold: false, isItalic: true);
            WriteFile(isBold: true, isItalic: true);
        }

        writer.WriteEndArray();
        WriteCharacters(writer, "upright", font, isItalic: false);
        if (font.HasItalic) { WriteCharacters(writer, "italic", font, isItalic: true); }
        writer.WriteStartArray("modes");
        foreach (PrinterFontMode mode in font.Modes) { WriteMode(writer, mode); }
        writer.WriteEndArray();
        writer.WriteEndObject();

        void WriteFile(bool isBold, bool isItalic)
        {
            string name = font.FileName(isBold, isItalic);
            writer.WriteStartObject();
            writer.WriteString("name", name);
            writer.WriteBoolean("bold", isBold);
            writer.WriteBoolean("italic", isItalic);
            writer.WriteNumber("size", new FileInfo(Path.Join(folder, name)).Length);
            writer.WriteEndObject();
        }
    }

    // How a mode prints, with its half dot in 1/7200 inch, and what it prints emphasized characters as.
    private static void WriteMode(Utf8JsonWriter writer, PrinterFontMode mode)
    {
        writer.WriteStartObject();
        writer.WriteString("name", mode.Name);
        writer.WriteNumber("set", mode.Set);
        writer.WriteNumber("halfDot", mode.HalfDot);
        writer.WriteBoolean("wide", mode.IsWide);
        writer.WriteBoolean("twice", mode.IsDoubleStrike);
        writer.WriteBoolean("neverBold", mode.IsNeverEmphasized);
        if (mode.SmallPin is { } pin) { writer.WriteNumber("smallPin", pin); }
        if (mode.Upright.Count != 0)
        {
            writer.WriteStartArray("upright");
            foreach (PrinterGlyph glyph in mode.Upright) { WriteCharacter(writer, glyph, isOwn: true); }
            writer.WriteEndArray();
        }

        if (mode.Italic.Count != 0)
        {
            writer.WriteStartArray("italic");
            foreach (PrinterGlyph glyph in mode.Italic) { WriteCharacter(writer, glyph, isOwn: true); }
            writer.WriteEndArray();
        }

        if (mode.WhenEmphasized is { } emphasized)
        {
            writer.WritePropertyName("bold");
            WriteMode(writer, emphasized);
        }

        writer.WriteEndObject();
    }

    private static void WriteCharacters(Utf8JsonWriter writer, string name, PrinterFont font, bool isItalic)
    {
        HashSet<Rune> own = [.. (isItalic ? font.Italic : font.Upright).Select(glyph => glyph.Character)];
        writer.WriteStartArray(name);
        foreach (PrinterGlyph glyph in PrintedAccents.Add(font, isItalic))
        {
            WriteCharacter(writer, glyph, own.Contains(glyph.Character));
        }

        writer.WriteEndArray();
    }

    // Each character is its code, its width, what it is, and then its columns of dots. What it is adds up 1 if the
    // printer has it and it wasn't made of a letter and an accent that the printer has, 2 if it always reaches the next
    // line's, 4 if as many columns follow for when it is small, and 8 for each pin that it hangs down by then.
    private static void WriteCharacter(Utf8JsonWriter writer, PrinterGlyph glyph, bool isOwn)
    {
        writer.WriteStartArray();
        writer.WriteNumberValue(glyph.Character.Value);
        writer.WriteNumberValue(glyph.Width);
        int kind = (isOwn ? 1 : 0) + (glyph.IsLineHigh ? 2 : 0) + (glyph.SmallColumns is null ? 0 : 4) + (8 * glyph.Drop);
        writer.WriteNumberValue(kind);
        foreach (uint column in glyph.Columns.Concat(glyph.SmallColumns ?? []))
        {
            writer.WriteNumberValue(column);
        }

        writer.WriteEndArray();
    }
}
