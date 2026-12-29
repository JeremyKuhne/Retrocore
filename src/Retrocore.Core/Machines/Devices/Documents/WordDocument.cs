// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.IO.Compression;
using System.Text;
using System.Xml;

namespace Retrocore.Machines.Devices.Documents;

/// <summary>
///  Writes a document as a Word file, <c>.docx</c>.
/// </summary>
/// <remarks>
///  <para>
///   Built from <i>ECMA-376, Office Open XML File Formats</i>, fifth edition: WordprocessingML and DrawingML in part 1,
///   and the package in part 2. The printer's font goes into the file, hidden as part 1's 17.8.1 says, so that the
///   text looks as printed where the font isn't installed.
///  </para>
/// </remarks>
internal static partial class WordDocument
{
    private const string Main = "http://schemas.openxmlformats.org/wordprocessingml/2006/main";
    private const string Relationships = "http://schemas.openxmlformats.org/officeDocument/2006/relationships";
    private const string PackageRelationships = "http://schemas.openxmlformats.org/package/2006/relationships";
    private const string ContentTypes = "http://schemas.openxmlformats.org/package/2006/content-types";
    private const string Placing = "http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing";
    private const string Drawing = "http://schemas.openxmlformats.org/drawingml/2006/main";
    private const string Picture = "http://schemas.openxmlformats.org/drawingml/2006/picture";
    private const string WordType = "application/vnd.openxmlformats-officedocument.wordprocessingml.";

    private const string Compatibility = "http://schemas.openxmlformats.org/markup-compatibility/2006";

    // Word's own additions, for the features of a font: [MS-DOCX] 2.6.
    private const string Word2010 = "http://schemas.microsoft.com/office/word/2010/wordml";

    private const int TwipsPerInch = 1440;
    private const int UnitsPerInch = 914_400;

    // The height of a line of the characters, 12 points, in twips.
    private const int SingleLine = 240;

    // The size of the characters, 12 points, in halves.
    private const int HalfPoints = 24;

    private static readonly (string Name, bool IsBold, bool IsItalic)[] s_faces =
    [
        ("embedRegular", IsBold: false, IsItalic: false),
        ("embedBold", IsBold: true, IsItalic: false),
        ("embedItalic", IsBold: false, IsItalic: true),
        ("embedBoldItalic", IsBold: true, IsItalic: true)
    ];

    // How many of a font file's bytes are hidden.
    private const int HiddenBytes = 32;

    /// <summary>
    ///  Writes a document.
    /// </summary>
    /// <param name="layout">The document.</param>
    /// <param name="fonts">The printer's characters, by the numbers of its faces.</param>
    /// <param name="embedsCompleteFonts">
    ///  Whether the fonts in it are complete, and not only what the text uses of them.
    /// </param>
    /// <returns>The file.</returns>
    internal static byte[] Write(DocumentLayout layout, IReadOnlyList<PrinterFont> fonts, bool embedsCompleteFonts)
    {
        List<PrintedPicture> pictures = [];
        DocumentRun[] runs = [.. layout.Paragraphs.SelectMany(paragraph => paragraph.Runs)];

        // The face that most of the text is in is the document's, and other text names its own.
        int usual = runs.GroupBy(run => run.Face).MaxBy(face => face.Sum(run => run.Text.Length))?.Key ?? 0;
        IEnumerable<FontFace> needed = embedsCompleteFonts ? CompleteFaces(runs, fonts, usual) : UsedFaces(layout, fonts, usual);
        FontFace[] faces = [.. needed];
        using MemoryStream file = new();
        using (ZipArchive package = new(file, ZipArchiveMode.Create, leaveOpen: true))
        {
            // The pictures are numbered as the text is written.
            byte[] body = Part(writer => WriteBody(writer, layout, pictures, fonts, usual));
            Add(package, "[Content_Types].xml", Part(WriteContentTypes));
            Add(package, "_rels/.rels", Part(writer => WriteRelationships(writer, [("officeDocument", "word/document.xml")])));
            Add(package, "word/document.xml", body);
            Add(package, "word/styles.xml", Part(writer => WriteStyles(writer, fonts[usual], faces)));
            Add(package, "word/settings.xml", Part(WriteSettings));
            Add(package, "word/fontTable.xml", Part(writer => WriteFontTable(writer, faces)));
            Add(package, "word/_rels/document.xml.rels", Part(writer => WriteRelationships(
                writer,
                [
                    .. pictures.Select((_, index) => ("image", $"media/image{index + 1}.png")),
                    ("styles", "styles.xml"),
                    ("settings", "settings.xml"),
                    ("fontTable", "fontTable.xml")
                ])));

            Add(package, "word/_rels/fontTable.xml.rels", Part(writer => WriteRelationships(
                writer,
                [.. faces.Select((_, index) => ("font", $"fonts/font{index + 1}.odttf"))])));

            for (int index = 0; index < pictures.Count; index++)
            {
                Add(package, $"word/media/image{index + 1}.png", pictures[index].Image);
            }

            for (int index = 0; index < faces.Length; index++)
            {
                (PrinterFont font, _, bool isBold, bool isItalic, PrinterFontParts parts) = faces[index];
                byte[] face = TrueTypeFont.Write(font, isBold, isItalic, parts);
                Hide(face, Key(index));
                Add(package, $"word/fonts/font{index + 1}.odttf", face);
            }
        }

        return file.ToArray();
    }

    // What the text uses, by what the font table calls the faces. The regular one of each font is always there.
    private static IEnumerable<FontFace> UsedFaces(DocumentLayout layout, IReadOnlyList<PrinterFont> fonts, int usual)
    {
        Dictionary<(int Face, bool IsBold, bool IsItalic), PrinterFontParts> used = [];
        used.Add((usual, false, false), value: default);
        foreach (DocumentParagraph paragraph in layout.Paragraphs)
        {
            foreach (DocumentRun run in paragraph.Runs)
            {
                TextLook look = TextLook.Read(run, fonts[run.Face], layout.Format, IsJustified(paragraph));
                used.TryAdd((run.Face, false, false), value: default);
                (int, bool, bool) face = (run.Face, look.IsBold, look.IsItalic);
                used[face] = used.GetValueOrDefault(face).With(look.Parts);
            }
        }

        foreach (int face in used.Keys.Select(face => face.Face).Distinct().Order())
        {
            foreach ((string name, bool isBold, bool isItalic) in s_faces)
            {
                if (used.TryGetValue((face, isBold, isItalic), out PrinterFontParts parts))
                {
                    yield return new(fonts[face], name, isBold, isItalic, parts);
                }
            }
        }
    }

    // All that the fonts of the text have.
    private static IEnumerable<FontFace> CompleteFaces(DocumentRun[] runs, IReadOnlyList<PrinterFont> fonts, int usual)
    {
        foreach (int face in runs.Select(run => run.Face).Append(usual).Distinct().Order())
        {
            foreach ((string name, bool isBold, bool isItalic) in s_faces)
            {
                if (!isItalic || fonts[face].HasItalic)
                {
                    yield return new(fonts[face], name, isBold, isItalic, PrinterFontParts.All);
                }
            }
        }
    }

    // Any keys do: they only have to be in the font table as well.
    private static Guid Key(int index) => new(0x5EB0_C06E, 0x4D58, 0x4038, [0x80, 0, 0, 0, 0, 0, 0, (byte)(index + 1)]);

    // The key's bytes are taken from the end of its text, and used twice.
    private static void Hide(byte[] font, Guid key)
    {
        byte[] bytes = Convert.FromHexString(key.ToString("N"));
        for (int index = 0; index < HiddenBytes; index++)
        {
            font[index] ^= bytes[bytes.Length - 1 - (index % bytes.Length)];
        }
    }

    private static void Add(ZipArchive package, string name, byte[] data)
    {
        ZipArchiveEntry entry = package.CreateEntry(name, CompressionLevel.Optimal);

        // The earliest time that the format has, so that the same pages are always the same file.
        entry.LastWriteTime = new DateTimeOffset(1980, 1, 1, 0, 0, 0, TimeSpan.Zero);
        using Stream stream = entry.Open();
        stream.Write(data);
    }

    private static byte[] Part(Action<XmlWriter> write)
    {
        using MemoryStream part = new();
        XmlWriterSettings settings = new() { Encoding = new UTF8Encoding(encoderShouldEmitUTF8Identifier: false) };
        using (XmlWriter writer = XmlWriter.Create(part, settings))
        {
            writer.WriteStartDocument(standalone: true);
            write(writer);
            writer.WriteEndDocument();
        }

        return part.ToArray();
    }

    private static void WriteContentTypes(XmlWriter writer)
    {
        writer.WriteStartElement("Types", ContentTypes);
        Default("rels", "application/vnd.openxmlformats-package.relationships+xml");
        Default("xml", "application/xml");
        Default("png", "image/png");
        Default("odttf", "application/vnd.openxmlformats-officedocument.obfuscatedFont");
        Override("document", "document.main");
        Override("styles", "styles");
        Override("settings", "settings");
        Override("fontTable", "fontTable");
        writer.WriteEndElement();

        void Default(string extension, string type)
        {
            writer.WriteStartElement("Default", ContentTypes);
            writer.WriteAttributeString("Extension", extension);
            writer.WriteAttributeString("ContentType", type);
            writer.WriteEndElement();
        }

        void Override(string part, string type)
        {
            writer.WriteStartElement("Override", ContentTypes);
            writer.WriteAttributeString("PartName", $"/word/{part}.xml");
            writer.WriteAttributeString("ContentType", $"{WordType}{type}+xml");
            writer.WriteEndElement();
        }
    }

    private static void WriteRelationships(XmlWriter writer, IReadOnlyList<(string Type, string Target)> targets)
    {
        writer.WriteStartElement("Relationships", PackageRelationships);
        for (int index = 0; index < targets.Count; index++)
        {
            writer.WriteStartElement("Relationship", PackageRelationships);
            writer.WriteAttributeString("Id", $"rId{index + 1}");
            writer.WriteAttributeString("Type", $"{Relationships}/{targets[index].Type}");
            writer.WriteAttributeString("Target", targets[index].Target);
            writer.WriteEndElement();
        }

        writer.WriteEndElement();
    }

    private static void WriteStyles(XmlWriter writer, PrinterFont usual, FontFace[] faces)
    {
        Start(writer, "styles");
        writer.WriteAttributeString("xmlns", "w14", ns: null, Word2010);
        writer.WriteAttributeString("mc", "Ignorable", Compatibility, "w14");
        Start(writer, "docDefaults");
        Start(writer, "rPrDefault");
        Start(writer, "rPr");
        WriteFont(writer, usual);
        writer.WriteEndElement();
        writer.WriteEndElement();
        Start(writer, "pPrDefault");
        writer.WriteEndElement();
        writer.WriteEndElement();
        Start(writer, "style");
        Attribute(writer, "type", "paragraph");
        Attribute(writer, "default", "1");
        Attribute(writer, "styleId", "Normal");
        Element(writer, "name", ("val", "Normal"));
        Element(writer, "qFormat");
        writer.WriteEndElement();
        PrinterFont[] fonts = [.. faces.Select(face => face.Font).Distinct().Where(font => font.Modes.Count != 0)];
        if (fonts.Length != 0)
        {
            Start(writer, "style");
            Attribute(writer, "type", "character");
            Attribute(writer, "default", "1");
            Attribute(writer, "styleId", "DefaultParagraphFont");
            Element(writer, "name", ("val", "Default Paragraph Font"));
            Element(writer, "uiPriority", ("val", "1"));
            Element(writer, "semiHidden");
            Element(writer, "unhideWhenUsed");
            writer.WriteEndElement();
        }

        foreach (PrinterFont font in fonts)
        {
            WriteTextStyle(writer, font);
            if (font.HasUnderline) { WriteModeStyle(writer, font, mode: -1, hasDots: true); }
            for (int mode = 0; mode < font.Modes.Count; mode++)
            {
                WriteModeStyle(writer, font, mode, hasDots: false);
                if (font.HasUnderline) { WriteModeStyle(writer, font, mode, hasDots: true); }
            }
        }

        writer.WriteEndElement();
    }

    // A paragraph in the printer's font.
    private static void WriteTextStyle(XmlWriter writer, PrinterFont font)
    {
        StartStyle(writer, "paragraph", $"{font.Name} Text", "Normal", isShown: true);
        Start(writer, "rPr");
        WriteFont(writer, font);
        writer.WriteEndElement();
        writer.WriteEndElement();
    }

    // Text in one of the printer's modes, under its name: Word's own menus have only the sets' numbers. A character has
    // one such style, so each mode has another with the underline. The gallery shows those that aren't mixtures.
    private static void WriteModeStyle(XmlWriter writer, PrinterFont font, int mode, bool hasDots)
    {
        bool isShown = mode < 0 || (!hasDots && font.Modes[mode].IsSingle);
        StartStyle(writer, "character", ModeStyle(font, mode, hasDots), "DefaultParagraphFont", isShown);
        Start(writer, "rPr");
        WriteFont(writer, font);
        if (hasDots)
        {
            writer.WriteStartElement("w14", "ligatures", Word2010);
            writer.WriteAttributeString("w14", "val", Word2010, "historicalDiscretional");
            writer.WriteEndElement();
        }

        if (mode >= 0)
        {
            writer.WriteStartElement("w14", "stylisticSets", Word2010);
            writer.WriteStartElement("w14", "styleSet", Word2010);
            writer.WriteAttributeString("w14", "id", Word2010, Number(font.Modes[mode].Set));
            writer.WriteEndElement();
            writer.WriteEndElement();
        }

        writer.WriteEndElement();
        writer.WriteEndElement();
    }

    private static void StartStyle(XmlWriter writer, string type, string name, string basedOn, bool isShown)
    {
        Start(writer, "style");
        Attribute(writer, "type", type);
        Attribute(writer, "customStyle", "1");
        Attribute(writer, "styleId", StyleId(name));
        Element(writer, "name", ("val", name));
        Element(writer, "basedOn", ("val", basedOn));
        Element(writer, "uiPriority", ("val", isShown ? "10" : "20"));
        if (isShown) { Element(writer, "qFormat"); }
    }

    private static string ModeStyle(PrinterFont font, int mode, bool hasDots) =>
        $"{font.Name}{(mode < 0 ? "" : $" {font.Modes[mode].Name}")}{(hasDots ? " Underline" : "")}";

    private static string StyleId(string name) => string.Concat(name.Where(char.IsAsciiLetterOrDigit));

    private static void WriteFont(XmlWriter writer, PrinterFont font)
    {
        WriteFamily(writer, font);
        Element(writer, "sz", ("val", Number(HalfPoints)));
        Element(writer, "szCs", ("val", Number(HalfPoints)));
    }

    private static void WriteFamily(XmlWriter writer, PrinterFont font)
    {
        string family = font.Family;
        Element(writer, "rFonts", ("ascii", family), ("eastAsia", family), ("hAnsi", family), ("cs", family));
    }

    private static void WriteSettings(XmlWriter writer)
    {
        Start(writer, "settings");
        Element(writer, "embedTrueTypeFonts");
        Element(writer, "defaultTabStop", ("val", "720"));
        Start(writer, "compat");
        Element(
            writer,
            "compatSetting",
            ("name", "compatibilityMode"),
            ("uri", "http://schemas.microsoft.com/office/word"),
            ("val", "15"));

        writer.WriteEndElement();
        writer.WriteEndElement();
    }

    private static void WriteFontTable(XmlWriter writer, FontFace[] faces)
    {
        Start(writer, "fonts");
        writer.WriteAttributeString("xmlns", "r", ns: null, Relationships);
        for (int index = 0; index < faces.Length; index++)
        {
            PrinterFont font = faces[index].Font;
            if (index == 0 || faces[index - 1].Font != font)
            {
                Start(writer, "font");
                Attribute(writer, "name", font.Family);

                // A program that can't use the font in the file takes one whose characters are about as wide.
                bool isFixed = !font.IsProportional;
                Element(writer, "altName", ("val", isFixed ? "Courier New" : "Times New Roman"));
                Element(writer, "panose1", ("val", isFixed ? "02000509000000000000" : "02000503000000000000"));
                Element(writer, "charset", ("val", "00"));
                Element(writer, "family", ("val", isFixed ? "modern" : "auto"));
                Element(writer, "pitch", ("val", isFixed ? "fixed" : "variable"));
            }

            Start(writer, faces[index].Name);
            writer.WriteAttributeString("id", Relationships, $"rId{index + 1}");
            Attribute(writer, "fontKey", Key(index).ToString("B").ToUpperInvariant());
            writer.WriteEndElement();
            if (index == faces.Length - 1 || faces[index + 1].Font != font) { writer.WriteEndElement(); }
        }

        writer.WriteEndElement();
    }

    private static void WriteBody(
        XmlWriter writer,
        DocumentLayout layout,
        List<PrintedPicture> pictures,
        IReadOnlyList<PrinterFont> fonts,
        int usual)
    {
        PaperFormat format = layout.Format;
        Start(writer, "document");
        writer.WriteAttributeString("xmlns", "r", ns: null, Relationships);
        Start(writer, "body");
        foreach (DocumentParagraph paragraph in layout.Paragraphs)
        {
            WriteParagraph(writer, layout, paragraph, pictures, fonts, usual);
        }

        Start(writer, "sectPr");
        Start(writer, "pgSz");
        Attribute(writer, "w", Number(format.WidthPoints * TwipsPerInch / 72));
        Attribute(writer, "h", Number(format.HeightPoints * TwipsPerInch / 72));

        // Word needs to be told that a page wider than high is one, to have it print the right way around.
        if (format.WidthPoints > format.HeightPoints) { Attribute(writer, "orient", "landscape"); }
        writer.WriteEndElement();

        Element(
            writer,
            "pgMar",
            ("top", Number(Down(layout.Top))),
            ("right", Number(Across(format.Width - layout.Right))),
            ("bottom", Number(Down(format.Height - layout.Bottom))),
            ("left", Number(Across(layout.Left))),
            ("header", "0"),
            ("footer", "0"),
            ("gutter", "0"));

        writer.WriteEndElement();
        writer.WriteEndElement();
        writer.WriteEndElement();

        int Across(int columns) => Scale(columns, TwipsPerInch, format.ColumnsPerInch);
        int Down(int rows) => Scale(rows, TwipsPerInch, format.RowsPerInch);
    }

    private static void WriteParagraph(
        XmlWriter writer,
        DocumentLayout layout,
        DocumentParagraph paragraph,
        List<PrintedPicture> pictures,
        IReadOnlyList<PrinterFont> fonts,
        int usual)
    {
        PaperFormat format = layout.Format;
        Start(writer, "p");
        Start(writer, "pPr");
        if (fonts[usual].Modes.Count != 0) { Element(writer, "pStyle", ("val", StyleId($"{fonts[usual].Name} Text"))); }
        if (paragraph.StartsPage) { Element(writer, "pageBreakBefore"); }
        Element(writer, "widowControl", ("val", "0"));
        if (paragraph.Tabs.Count != 0)
        {
            Start(writer, "tabs");
            foreach (DocumentTab tab in paragraph.Tabs.DistinctBy(tab => tab.Column).OrderBy(tab => tab.Column))
            {
                Element(writer, "tab", ("val", tab.IsRight ? "right" : "left"), ("pos", Number(Across(tab.Column - layout.Left))));
            }

            writer.WriteEndElement();
        }

        // Characters twice as high reach into the space above, and so their line has it. With none above, where the
        // printer has them go into the line before, an exact line doesn't show their tops.
        bool isTall = paragraph.Runs.Any(IsTall);
        int above = isTall ? Math.Min(paragraph.SpaceBefore, format.RowsPerInch / 6) : 0;
        int line = Down(paragraph.LineHeight + (paragraph.IsLineExact ? above : 0));
        int after = 0;
        if (isTall && !paragraph.IsLineExact)
        {
            // A line that isn't exact is in 240ths of what its characters take, which is twice as much for these. What
            // the lines are higher than printed is taken from the space, and what is left of that is below them.
            after = Math.Max(0, Down(above) - Math.Max(0, (2 * SingleLine) - line));
            line = Math.Max(SingleLine, line / 2);
        }

        Element(
            writer,
            "spacing",
            ("before", Number(Down(paragraph.SpaceBefore - above))),
            ("after", Number(after)),
            ("line", Number(line)),
            ("lineRule", paragraph.IsLineExact ? "exact" : "auto"));

        int first = Across(paragraph.First - paragraph.Left);
        Element(
            writer,
            "ind",
            ("left", Number(Across(paragraph.Left - layout.Left))),
            ("right", Number(Across(layout.Right - (paragraph.Right ?? layout.Right)))),
            first < 0 ? ("hanging", Number(-first)) : ("firstLine", Number(first)));

        string? alignment = paragraph.Alignment switch
        {
            DocumentAlignment.Center => "center",
            DocumentAlignment.Right => "right",
            DocumentAlignment.Justified => "both",
            _ => null
        };

        if (alignment is not null) { Element(writer, "jc", ("val", alignment)); }
        writer.WriteEndElement();
        foreach ((PrintedPicture picture, int rows) in paragraph.Behind)
        {
            pictures.Add(picture);
            WritePicture(writer, format, picture, pictures.Count, (rows, paragraph.IsPlacedOnPage));
        }

        if (paragraph.Picture is { } alone)
        {
            pictures.Add(alone);
            WritePicture(writer, format, alone, pictures.Count, place: null);
        }

        for (int index = 0; index < paragraph.Runs.Count; index++)
        {
            DocumentRun run = paragraph.Runs[index];
            TextLook look = Look(run);

            // Characters that don't fill whole columns are a column wider here and there. The font has their real width.
            while (look.Mode is not null
                && index + 1 < paragraph.Runs.Count
                && paragraph.Runs[index + 1] is var next
                && next with { Text = run.Text, Width = run.Width } == run
                && Look(next) == look)
            {
                run = run with { Text = run.Text + next.Text };
                index++;
            }

            WriteRun(writer, format, run, fonts[run.Face], look, isUsual: run.Face == usual);
        }

        writer.WriteEndElement();

        TextLook Look(DocumentRun run) => TextLook.Read(run, fonts[run.Face], format, IsJustified(paragraph));
        int Across(int columns) => Scale(columns, TwipsPerInch, format.ColumnsPerInch);
        int Down(int rows) => Scale(rows, TwipsPerInch, format.RowsPerInch);
    }

    private static bool IsJustified(DocumentParagraph paragraph) => paragraph.Alignment == DocumentAlignment.Justified;

    private static bool IsTall(DocumentRun run) => (run.Styles & PrintedStyles.Tall) != 0;

    private static void WriteRun(
        XmlWriter writer,
        PaperFormat format,
        DocumentRun run,
        PrinterFont font,
        TextLook look,
        bool isUsual)
    {
        Start(writer, "r");
        Start(writer, "rPr");
        if (look.Mode >= 0 || look.HasDots)
        {
            Element(writer, "rStyle", ("val", StyleId(ModeStyle(font, look.Mode ?? -1, look.HasDots))));
        }

        if (!isUsual) { WriteFamily(writer, font); }
        if (look.IsBold) { Element(writer, "b"); }
        if (look.IsItalic) { Element(writer, "i"); }
        if ((run.Styles & PrintedStyles.Strikethrough) != 0) { Element(writer, "strike"); }
        bool isReversed = (run.Styles & PrintedStyles.Reversed) != 0;
        if (isReversed)
        {
            Element(writer, "color", ("val", "FFFFFF"));
        }
        else if (run.Ink != PrinterInk.Black)
        {
            (byte red, byte green, byte blue) = PrinterInks.Color(run.Ink);
            Element(writer, "color", ("val", $"{red:X2}{green:X2}{blue:X2}"));
        }

        // The font has a mode's own width. Otherwise a character of another size is as much wider or narrower, and w has it as wide as it was printed.
        int halfPoints = IsTall(run) ? 2 * HalfPoints : (run.Styles & PrintedStyles.Short) != 0 ? HalfPoints / 2 : HalfPoints;
        int percent = (int)Math.Round(100.0 * run.Width * HalfPoints / (format.ColumnsPerInch * font.BlankWidth * halfPoints));
        if (look.Mode is null && percent is not (0 or 100)) { Element(writer, "w", ("val", Number(percent))); }
        if (halfPoints != HalfPoints) { Element(writer, "sz", ("val", Number(halfPoints))); }
        if (!look.HasDots && (run.Styles & PrintedStyles.Underline) != 0) { Element(writer, "u", ("val", "single")); }
        if (isReversed) { Element(writer, "shd", ("val", "clear"), ("color", "auto"), ("fill", "000000")); }
        const PrintedStyles Small = PrintedStyles.Superscript | PrintedStyles.Subscript;
        if (look.Mode is null && (run.Styles & Small) != 0)
        {
            bool isAbove = (run.Styles & PrintedStyles.Superscript) != 0;
            Element(writer, "vertAlign", ("val", isAbove ? "superscript" : "subscript"));
        }

        writer.WriteEndElement();
        string[] pieces = run.Text.Split('\t');
        for (int index = 0; index < pieces.Length; index++)
        {
            if (index != 0) { Element(writer, "tab"); }
            if (pieces[index].Length != 0)
            {
                Start(writer, "t");
                writer.WriteAttributeString("xml", "space", ns: null, "preserve");
                writer.WriteString(pieces[index]);
                writer.WriteEndElement();
            }
        }

        writer.WriteEndElement();
    }

    // Writes a picture that is a character of the text, or one behind it, so many rows below its paragraph or the
    // sheet's top edge.
    private static void WritePicture(
        XmlWriter writer,
        PaperFormat format,
        PrintedPicture picture,
        int number,
        (int Rows, bool IsOnPage)? place)
    {
        string width = Number(Scale(picture.Width, UnitsPerInch, format.ColumnsPerInch));
        string height = Number(Scale(picture.Height, UnitsPerInch, format.RowsPerInch));
        Start(writer, "r");
        Start(writer, "drawing");
        writer.WriteStartElement("wp", place is null ? "inline" : "anchor", Placing);
        ReadOnlySpan<string> sides = ["distT", "distB", "distL", "distR"];
        foreach (string side in sides)
        {
            writer.WriteAttributeString(side, "0");
        }

        if (place is { } at)
        {
            writer.WriteAttributeString("simplePos", "0");
            writer.WriteAttributeString("relativeHeight", Number(number));
            writer.WriteAttributeString("behindDoc", "1");
            writer.WriteAttributeString("locked", "0");
            writer.WriteAttributeString("layoutInCell", "1");
            writer.WriteAttributeString("allowOverlap", "1");
            Placed("simplePos", ("x", "0"), ("y", "0"));
            Position("positionH", "page", Scale(picture.Column, UnitsPerInch, format.ColumnsPerInch));
            Position(
                "positionV",
                at.IsOnPage ? "page" : "paragraph",
                Scale(at.Rows, UnitsPerInch, format.RowsPerInch));
        }

        Placed("extent", ("cx", width), ("cy", height));
        if (place is not null) { Placed("wrapNone"); }
        Placed("docPr", ("id", Number(number)), ("name", $"Picture {number}"));
        writer.WriteStartElement("a", "graphic", Drawing);
        writer.WriteStartElement("a", "graphicData", Drawing);
        writer.WriteAttributeString("uri", Picture);
        writer.WriteStartElement("pic", "pic", Picture);
        writer.WriteStartElement("pic", "nvPicPr", Picture);
        writer.WriteStartElement("pic", "cNvPr", Picture);
        writer.WriteAttributeString("id", Number(number));
        writer.WriteAttributeString("name", $"image{number}.png");
        writer.WriteEndElement();
        writer.WriteElementString("pic", "cNvPicPr", Picture, value: null);
        writer.WriteEndElement();
        writer.WriteStartElement("pic", "blipFill", Picture);
        writer.WriteStartElement("a", "blip", Drawing);
        writer.WriteAttributeString("embed", Relationships, $"rId{number}");
        writer.WriteEndElement();
        writer.WriteStartElement("a", "stretch", Drawing);
        writer.WriteElementString("a", "fillRect", Drawing, value: null);
        writer.WriteEndElement();
        writer.WriteEndElement();
        writer.WriteStartElement("pic", "spPr", Picture);
        writer.WriteStartElement("a", "xfrm", Drawing);
        Drawn("off", ("x", "0"), ("y", "0"));
        Drawn("ext", ("cx", width), ("cy", height));
        writer.WriteEndElement();
        writer.WriteStartElement("a", "prstGeom", Drawing);
        writer.WriteAttributeString("prst", "rect");
        writer.WriteElementString("a", "avLst", Drawing, value: null);
        for (int depth = 0; depth < 8; depth++)
        {
            writer.WriteEndElement();
        }

        void Placed(string name, params ReadOnlySpan<(string Name, string Value)> attributes)
        {
            writer.WriteStartElement("wp", name, Placing);
            foreach ((string attribute, string value) in attributes)
            {
                writer.WriteAttributeString(attribute, value);
            }

            writer.WriteEndElement();
        }

        void Drawn(string name, params ReadOnlySpan<(string Name, string Value)> attributes)
        {
            writer.WriteStartElement("a", name, Drawing);
            foreach ((string attribute, string value) in attributes)
            {
                writer.WriteAttributeString(attribute, value);
            }

            writer.WriteEndElement();
        }

        void Position(string name, string from, int offset)
        {
            writer.WriteStartElement("wp", name, Placing);
            writer.WriteAttributeString("relativeFrom", from);
            writer.WriteElementString("wp", "posOffset", Placing, Number(offset));
            writer.WriteEndElement();
        }
    }

    private static void Start(XmlWriter writer, string name) => writer.WriteStartElement("w", name, Main);

    private static void Attribute(XmlWriter writer, string name, string value) =>
        writer.WriteAttributeString("w", name, Main, value);

    private static void Element(
        XmlWriter writer,
        string name,
        params ReadOnlySpan<(string Name, string Value)> attributes)
    {
        Start(writer, name);
        foreach ((string attribute, string value) in attributes)
        {
            Attribute(writer, attribute, value);
        }

        writer.WriteEndElement();
    }

    private static int Scale(int value, int perInch, int gridPerInch) =>
        (int)Math.Round((double)value * perInch / gridPerInch);

    private static string Number(int value) => value.ToString(CultureInfo.InvariantCulture);
}
