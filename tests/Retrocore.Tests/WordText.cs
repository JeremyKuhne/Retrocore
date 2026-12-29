// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.IO.Compression;
using System.Xml.Linq;

namespace Retrocore.Tests;

/// <summary>
///  What a Word document has, read from its file.
/// </summary>
/// <param name="file">The file.</param>
internal sealed class WordText(byte[] file)
{
    private static readonly XNamespace s_word = "http://schemas.openxmlformats.org/wordprocessingml/2006/main";

    /// <summary>
    ///  Gets the paragraphs.
    /// </summary>
    public XElement[] Paragraphs { get; } =
    [
        .. XDocument.Parse(Part(file, "word/document.xml")).Descendants(s_word + "p")
    ];

    /// <summary>
    ///  Gets the paragraphs' text, with tabs.
    /// </summary>
    public IEnumerable<string> Lines => Paragraphs.Select(Text);

    /// <summary>
    ///  Gets one of the file's parts as text.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <param name="name">The part.</param>
    /// <returns>The text.</returns>
    public static string Part(byte[] file, string name)
    {
        using StreamReader reader = new(new MemoryStream(Bytes(file, name)));
        return reader.ReadToEnd();
    }

    /// <summary>
    ///  Gets one of the file's parts.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <param name="name">The part.</param>
    /// <returns>Its bytes.</returns>
    public static byte[] Bytes(byte[] file, string name)
    {
        using ZipArchive archive = new(new MemoryStream(file));
        using Stream part = (archive.GetEntry(name) ?? throw new FileNotFoundException(name)).Open();
        using MemoryStream bytes = new();
        part.CopyTo(bytes);
        return bytes.ToArray();
    }

    /// <summary>
    ///  Gets the paragraph that starts with a text.
    /// </summary>
    /// <param name="start">The text.</param>
    /// <returns>The paragraph.</returns>
    public XElement Find(string start) => Paragraphs.First(paragraph => Text(paragraph).StartsWith(start, StringComparison.Ordinal));

    /// <summary>
    ///  Gets a paragraph's setting.
    /// </summary>
    /// <param name="paragraph">The paragraph.</param>
    /// <param name="element">The setting's element, such as <c>ind</c>.</param>
    /// <param name="attribute">Its attribute.</param>
    /// <returns>The value, or null without one.</returns>
    public static string? Setting(XElement paragraph, string element, string attribute = "val") =>
        paragraph.Element(s_word + "pPr")?.Element(s_word + element)?.Attribute(s_word + attribute)?.Value;

    /// <summary>
    ///  Gets a paragraph's text, each run that isn't plain in braces after its styles, such as <c>{b:heading}</c>.
    /// </summary>
    /// <param name="paragraph">The paragraph.</param>
    /// <returns>The text.</returns>
    public static string Styled(XElement paragraph)
    {
        return string.Concat(paragraph.Elements(s_word + "r").Select(Run));

        static string Run(XElement run)
        {
            string names = string.Join(',', run.Elements(s_word + "rPr").Elements().Select(Name));
            return names.Length == 0 ? Text(run) : $"{{{names}:{Text(run)}}}";
        }

        static string Name(XElement style)
        {
            string name = style.Name.LocalName;
            return name is "vertAlign" or "w" or "rStyle" ? $"{name}={style.Attribute(s_word + "val")?.Value}" : name;
        }
    }

    private static string Text(XElement element) => string.Concat(element.Descendants().Select(
        part => part.Name == s_word + "t" ? part.Value : part.Name == s_word + "tab" && part.Parent?.Name == s_word + "r" ? "\t" : ""));
}
