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
    ///  Writes the page.
    /// </summary>
    /// <param name="folder">The folder, which has all the fonts by their <see cref="PrinterFont.FileName"/>.</param>
    internal static void Write(string folder)
    {
        using (Stream page = typeof(PrinterFontPage).Assembly
            .GetManifestResourceStream("Retrocore.Hosting.PrinterFontPage.html")
            ?? throw new InvalidOperationException("The page isn't in the assembly."))
        using (FileStream file = File.Create(Path.Join(folder, "index.html")))
        {
            page.CopyTo(file);
        }

        using MemoryStream data = new();
        using (Utf8JsonWriter writer = new(data))
        {
            WriteFonts(writer, folder);
        }

        File.WriteAllText(
            Path.Join(folder, "fonts.js"),
            $"const printerFonts = {Encoding.UTF8.GetString(data.GetBuffer(), 0, (int)data.Length)};\n");
    }

    private static void WriteFonts(Utf8JsonWriter writer, string folder)
    {
        writer.WriteStartObject();
        writer.WriteString("version", PrinterFont.Version);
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
        writer.WriteString("printer", font.Printer);
        writer.WriteString("face", font.Face);
        writer.WriteString("source", font.Source);
        writer.WriteBoolean("proportional", font.IsProportional);
        writer.WriteBoolean("fine", font.IsFine);
        writer.WriteNumber("columnsPerInch", font.ColumnsPerInch);
        writer.WriteNumber("pinsPerInch", font.PinsPerInch);
        writer.WriteNumber("stepsPerInch", font.StepsPerInch);
        writer.WriteNumber("widthsPerInch", font.WidthsPerInch);
        writer.WriteNumber("dot", font.DotMillimeters);
        writer.WriteNumber("underlineRow", font.UnderlineRow);
        writer.WriteStartArray("files");
        WriteFile(isBold: false, isItalic: false);
        WriteFile(isBold: true, isItalic: false);
        if (font.HasItalic)
        {
            WriteFile(isBold: false, isItalic: true);
            WriteFile(isBold: true, isItalic: true);
        }

        writer.WriteEndArray();
        WriteCharacters(writer, "upright", font.Upright);
        if (font.HasItalic) { WriteCharacters(writer, "italic", font.Italic); }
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

    // Each character is its code, its width, whether the printer has it (1) or it was made of a letter and an accent
    // that the printer has (0), and then its columns of dots.
    private static void WriteCharacters(Utf8JsonWriter writer, string name, IReadOnlyList<PrinterGlyph> glyphs)
    {
        HashSet<Rune> own = [.. glyphs.Select(glyph => glyph.Character)];
        writer.WriteStartArray(name);
        foreach (PrinterGlyph glyph in PrintedAccents.Add(glyphs))
        {
            writer.WriteStartArray();
            writer.WriteNumberValue(glyph.Character.Value);
            writer.WriteNumberValue(glyph.Width);
            writer.WriteNumberValue(own.Contains(glyph.Character) ? 1 : 0);
            foreach (uint column in glyph.Columns)
            {
                writer.WriteNumberValue(column);
            }

            writer.WriteEndArray();
        }

        writer.WriteEndArray();
    }
}
