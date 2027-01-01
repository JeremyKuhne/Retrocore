// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Globalization;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;
using Retrocore.Debug;
using Retrocore.Hosting;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Tests;

/// <summary>
///  A dot matrix printer's files: each form of its pages, in one file after another, and what becomes of them when the
///  paper is taken or a file can't be written.
/// </summary>
[TestClass]
public sealed class PrinterJobTests
{
    private const long TicksPerSecond = 1_000_000;

    private readonly string _folder = Directory.CreateTempSubdirectory("retrocore-print-").FullName;
    private readonly List<Mx80Printer> _printers = [];

    /// <summary>
    ///  Closes the files that a printer still has, as Windows won't delete an open one, and removes them.
    /// </summary>
    [TestCleanup]
    public void Clean()
    {
        MediaActions.CloseOutput([.. _printers.Select(printer => printer.Device)]);
        Directory.Delete(_folder, recursive: true);
    }

    /// <summary>
    ///  Pages that were printed before a file was named go into it, whatever its form, with those that come after.
    /// </summary>
    [TestMethod]
    public void PutsEveryPageInEachForm()
    {
        Mx80Printer printer = Printer();
        Send(printer, "One\r\n\f");
        Record(printer, "a.pdf");
        Send(printer, "Two\r\n\f");
        PdfPages.Read(Read("a.pdf")).Should().HaveCount(2);

        Record(printer, "b.docx");
        PdfPages.Read(Read("a.pdf")).Should().HaveCount(2, "nothing was on the paper as it was closed");
        Word("b.docx").Should().Equal("One", "Two");
        Send(printer, "Three\r\n\f");
        Word("b.docx").Should().Equal("One", "Two", "Three");
        PdfPages.Read(Read("a.pdf")).Should().HaveCount(2);

        Record(printer, "c.txt");
        Encoding.UTF8.GetString(Read("c.txt")).Should().Be("One\n\fTwo\n\fThree\n\f");
        Record(printer, "d.prn");
        Send(printer, "Four");
        MediaActions.FlushOutput([printer.Device]);
        Encoding.Latin1.GetString(Read("d.prn")).Should().Be("One\r\n\fTwo\r\n\fThree\r\n\fFour");
    }

    /// <summary>
    ///  A file that is closed gets the sheet that is still in the printer. The next one, without the paper taken out,
    ///  gets that sheet when it is done.
    /// </summary>
    [TestMethod]
    public void ClosesAFileWithTheSheetInThePrinter()
    {
        Mx80Printer printer = Printer();
        Record(printer, "a.docx");
        Send(printer, "Half\r\n");
        Word("a.docx").Should().Equal("");
        Record(printer, "b.txt");
        Word("a.docx").Should().Equal("Half");
        Send(printer, "a page\r\n\f");
        Encoding.UTF8.GetString(Read("b.txt")).Should().Be("Half\na page\n\f");
    }

    /// <summary>
    ///  Ejecting takes the paper out: the next file starts with what is printed after it, at the top of a sheet and in
    ///  the modes that the printer is in.
    /// </summary>
    [TestMethod]
    public void EjectingStartsAJob()
    {
        Mx80Printer printer = Printer();
        Record(printer, "a.txt");
        Send(printer, "One\r\n\f\r\n\r\nHalf\r\n\eE");
        Eject(printer);
        Encoding.UTF8.GetString(Read("a.txt")).Should().Be("One\n\f\n\nHalf\n\f");
        printer.Device.Media.Should().BeNull();
        printer.Device.Held.Length.Should().Be(0);

        Send(printer, "Next");
        printer.Device.Held.Length.Should().Be(4, "it is in no file");
        Send(printer, "\r\n\f");
        Record(printer, "b.docx");
        WordText document = new(Read("b.docx"));
        document.Lines.Should().Equal("Next");
        WordText.Styled(document.Paragraphs[0]).Should().Be("{b:Next}", "emphasized is still on");
        Eject(printer);

        Send(printer, "Last\r\n");
        Record(printer, "c.pdf");
        PdfPages.Read(Read("c.pdf")).Should().HaveCount(1, "the file has the page that is still in the printer");
        Send(printer, "More\r\n");
        Eject(printer);
        PdfPages.Read(Read("c.pdf")).Should().HaveCount(1);
        Encoding.Latin1.GetString(Read("c.pdf")).Should().Contain("1 0 0 1 18 749 Tm <4C617374> Tj", "it is on the first line");
    }

    /// <summary>
    ///  A Word document that another program changed isn't written over. The next page, or closing the file, tries
    ///  again, and another file can take everything.
    /// </summary>
    [TestMethod]
    public void KeepsAnotherProgramsChanges()
    {
        Mx80Printer printer = Printer();
        Send(printer, "One\r\n\f");
        string path = Record(printer, "a.docx");
        byte[] first = Read("a.docx");
        File.WriteAllText(path, "changed");
        Send(printer, "Two\r\n\f");
        printer.Device.Media?.Warning.Should().Contain("another program has changed it");
        File.ReadAllText(path).Should().Be("changed");
        MediaActions.PrepareCloseOutput([printer.Device]).Should().ContainSingle().Which.Should().Contain("a.docx");

        File.WriteAllBytes(path, first);
        MediaActions.PrepareCloseOutput([printer.Device]).Should().BeEmpty();
        printer.Device.Media?.Warning.Should().BeNull();
        Word("a.docx").Should().Equal("One", "Two");

        File.WriteAllText(path, "changed");
        Send(printer, "Three\r\n\f");
        Action again = () => Record(printer, "a.docx");
        again.Should().Throw<InvalidOperationException>("it is the file that it has");
        Record(printer, "b.docx");
        Word("b.docx").Should().Equal("One", "Two", "Three");
        File.ReadAllText(path).Should().Be("changed");
    }

    /// <summary>
    ///  Ejecting a file that couldn't be written lets it go and keeps the pages for another.
    /// </summary>
    [TestMethod]
    public void KeepsPagesThatAFileDidntTake()
    {
        Mx80Printer printer = Printer();
        string path = Record(printer, "a.docx");
        File.Delete(path);
        Send(printer, "One\r\nHalf");
        ((Action)(() => Eject(printer))).Should().Throw<IOException>().WithMessage("*another program*");
        printer.Device.Media.Should().NotBeNull();
        Eject(printer);
        printer.Device.Media.Should().BeNull();
        printer.Device.Held.Length.Should().Be(9);
        File.Exists(path).Should().BeFalse();

        Send(printer, "\r\n\f");
        Record(printer, "b.docx");
        Word("b.docx").Should().Equal("One", "Half");
        MediaActions.CloseOutput([printer.Device]).Should().BeEmpty();
    }

    /// <summary>
    ///  A line that the program didn't end goes into the file that is closed, and isn't in the next.
    /// </summary>
    [TestMethod]
    public void ClosesAFileWithTheLastLine()
    {
        Mx80Printer printer = Printer();
        Record(printer, "a.txt");
        Send(printer, "No end");
        MediaActions.PrepareCloseOutput([printer.Device]).Should().BeEmpty();
        Encoding.UTF8.GetString(Read("a.txt")).Should().Be("No end\n\f", "nothing is left for after the close");
        Eject(printer);
        Encoding.UTF8.GetString(Read("a.txt")).Should().Be("No end\n\f");
        Send(printer, "Next\r\n");
        Record(printer, "b.txt");
        Eject(printer);
        Encoding.UTF8.GetString(Read("b.txt")).Should().Be("Next\n\f");
    }

    /// <summary>
    ///  When the machine isn't closed after all, the sheet that the files got for that is replaced by the whole one.
    /// </summary>
    /// <param name="name">The file.</param>
    [TestMethod]
    [DataRow("a.pdf")]
    [DataRow("a.txt")]
    [DataRow("a.docx")]
    public void GoesOnAfterACloseThatWasCalledOff(string name)
    {
        Mx80Printer printer = Printer();
        Record(printer, name);
        Send(printer, "One\r\n\fHalf");
        MediaActions.PrepareCloseOutput([printer.Device]).Should().BeEmpty();
        Send(printer, " a");
        MediaActions.PrepareCloseOutput([printer.Device]).Should().BeEmpty();
        Send(printer, " page\r\n\fLast");
        Eject(printer);

        Mx80Printer other = Printer();
        Record(other, "b" + name);
        Send(other, "One\r\n\fHalf a page\r\n\fLast");
        Eject(other);
        if (name == "a.docx") { Word(name).Should().Equal("One", "Half a page", "Last"); }
        else { Read(name).Should().Equal(Read("b" + name)); }
    }

    /// <summary>
    ///  A line that the printer forgets after a close that was called off, before striking it, leaves the file.
    /// </summary>
    /// <param name="name">The file.</param>
    [TestMethod]
    [DataRow("a.pdf")]
    [DataRow("a.txt")]
    [DataRow("a.docx")]
    public void ForgetsALineAfterACloseThatWasCalledOff(string name)
    {
        Mx80Printer printer = Printer();
        Record(printer, name);
        Send(printer, "One\r\n\fHalf");
        MediaActions.PrepareCloseOutput([printer.Device]).Should().BeEmpty();
        Send(printer, "\e@");
        Eject(printer);

        Mx80Printer other = Printer();
        Record(other, "b" + name);
        Send(other, "One\r\n\f");
        Eject(other);
        if (name == "a.docx") { Word(name).Should().Equal("One"); }
        else { Read(name).Should().Equal(Read("b" + name)); }
    }

    /// <summary>
    ///  A document that can't take its last sheet is said so before the next file is touched. Once it can, ejecting it
    ///  ends the job, and closing the machine says nothing.
    /// </summary>
    [TestMethod]
    public void WritesTheLastSheetBeforeAnotherFile()
    {
        Mx80Printer printer = Printer();
        string path = Record(printer, "a.docx");
        byte[] own = Read("a.docx");
        Send(printer, "Half\r\n");
        File.WriteAllText(path, "changed");
        File.WriteAllText(Path.Join(_folder, "b.txt"), "before");
        ((Action)(() => Record(printer, "b.txt"))).Should().Throw<IOException>();
        File.ReadAllText(Path.Join(_folder, "b.txt")).Should().Be("before");
        MediaActions.PrepareCloseOutput([printer.Device]).Should().ContainSingle();

        File.WriteAllBytes(path, own);
        Eject(printer);
        Word("a.docx").Should().Equal("Half");
        Send(printer, "Next\r\n");
        Record(printer, "c.docx");
        printer.Device.Media?.Warning.Should().BeNull();
        Word("c.docx").Should().Equal("Next");
        own = Read("c.docx");
        File.WriteAllText(Path.Join(_folder, "c.docx"), "changed");
        Send(printer, "\f");
        printer.Device.Media?.Warning.Should().NotBeNull();
        File.WriteAllBytes(Path.Join(_folder, "c.docx"), own);
        MediaActions.CloseOutput([printer.Device]).Should().BeEmpty();
        Word("c.docx").Should().Equal("Next");
    }

    /// <summary>
    ///  A document that is written again keeps who can read it.
    /// </summary>
    [TestMethod]
    public void KeepsADocumentsMode()
    {
        if (OperatingSystem.IsWindows())
        {
            return;
        }

        const UnixFileMode Mode = UnixFileMode.UserRead | UnixFileMode.UserWrite;
        Mx80Printer printer = Printer();
        string path = Record(printer, "a.docx");
        File.SetUnixFileMode(path, Mode);
        Send(printer, "One\r\n\f");
        Word("a.docx").Should().Equal("One");
        File.GetUnixFileMode(path).Should().Be(Mode);
    }

    /// <summary>
    ///  A PDF file, which is added to, is let go at the first failure, and the next file starts with the first page.
    /// </summary>
    [TestMethod]
    public void StartsOverAfterAFailedPdf()
    {
        Mx80Printer printer = Printer();
        printer.Device.Attach(new FailingStream(), "full.pdf", "PDF");
        Send(printer, "One\r\n\f");
        printer.Device.Media?.Warning.Should().Contain("disk full");
        Send(printer, "Two\r\n\f");
        printer.Device.Held.Length.Should().Be(12);
        Record(printer, "a.pdf");
        PdfPages.Read(Read("a.pdf")).Should().HaveCount(2);
        printer.Device.Media?.Warning.Should().BeNull();
        printer.Device.Written.Should().Be(Read("a.pdf").Length);
    }

    /// <summary>
    ///  <c>--print</c> prints a file that Record saved, and writes the printer's font.
    /// </summary>
    [TestMethod]
    public void TheCommandPrintsAFile()
    {
        string raw = Path.Join(_folder, "a.prn");
        File.WriteAllText(raw, "One\rTwo\r");
        PrintCommand.Run([raw, Path.Join(_folder, "a.txt")]).Should().Be(0);
        string word = Path.Join(_folder, "b.docx");
        PrintCommand.Run([raw, word, "--auto-lf", "--layout", "printed", "--printer", "mx80"]).Should().Be(0);
        Word("b.docx").Should().Equal("One", "Two");
        PrintCommand.Run([raw, Path.Join(_folder, "c.pdf")]).Should().Be(0);
        PdfPages.Read(Read("c.pdf")).Should().HaveCount(1);

        PrintCommand.Run(["font", Path.Join(_folder, "f.ttf"), "--bold"]).Should().Be(0);
        Read("f.ttf").AsSpan(0, 4).ToArray().Should().Equal(0, 1, 0, 0);

        string roman = Path.Join(_folder, "r.ttf");
        PrintCommand.Run(["font", roman, "--printer", "fx850", "--face", "roman-prop"]).Should().Be(0);
        Encoding.BigEndianUnicode.GetString(Read("r.ttf")).Should().NotBeEmpty();
        PrintCommand.Run(["font", roman, "--printer", "fx850", "--face", "gothic"]).Should().Be(2);
        PrintCommand.Run([raw, word, "--printer", "fx80"]).Should().Be(0);
        PrintCommand.Run([raw, word, "--auto-lf", "--printer", "gemini10x"]).Should().Be(0);
        PrintCommand.Run(["font", roman, "--printer", "gemini10x", "--face", "gemini-10x", "--italic"]).Should().Be(0);
        PrintCommand.Run([raw, word, "--auto-lf", "--printer", "imagewriter2"]).Should().Be(0);
        Word("b.docx").Should().Equal("One", "Two");
        PrintCommand.Run(["font", roman, "--printer", "imagewriter2", "--face", "nlq-prop", "--bold"]).Should().Be(0);
        PrintCommand.Run(["font", roman, "--printer", "imagewriter", "--face", "imagewriter-prop"]).Should().Be(0);

        string narrow = Path.Join(_folder, "n.txt");
        File.WriteAllText(raw, new string('n', 90) + "\r");
        PrintCommand.Run([raw, narrow, "--printer", "centronics779"]).Should().Be(0);
        File.ReadAllText(narrow).TrimEnd().Should().Be(new string('N', 80));
        PrintCommand.Run([raw, narrow, "--printer", "centronics779", "--density", "16.5"]).Should().Be(0);
        File.ReadAllText(narrow).TrimEnd().Should().Be(new string('N', 90));
        PrintCommand.Run([raw, narrow, "--printer", "centronics779", "--density", "17"]).Should().Be(2);
        PrintCommand.Run([raw, narrow, "--printer", "centronics779", "--density", "pica"]).Should().Be(2);

        PrintCommand.Run([raw, Path.Join(_folder, "a.gif")]).Should().Be(2);
        PrintCommand.Run([raw, Path.Join(_folder, "a.txt"), "--printer", "daisy"]).Should().Be(2);
        PrintCommand.Run([raw, Path.Join(_folder, "a.txt"), "--layout"]).Should().Be(2);
        PrintCommand.Run([raw, Path.Join(_folder, "a.txt"), "--bold"]).Should().Be(2);
        PrintCommand.Run([Path.Join(_folder, "none.prn"), Path.Join(_folder, "a.txt")]).Should().Be(1);
    }

    /// <summary>
    ///  <c>--print fonts</c> writes each of the printers' fonts once, with the slanted ones where they differ, and the
    ///  version that they carry.
    /// </summary>
    [TestMethod]
    public void TheCommandWritesEveryFont()
    {
        string folder = Path.Join(_folder, "fonts");
        PrintCommand.Run(["fonts", folder]).Should().Be(0);
        string[] names = [.. Directory.GetFiles(folder).Select(file => Path.GetFileName(file))];
        string[] families = [.. PrinterModel.All.SelectMany(model => model.Fonts).Select(font => font.Family)];
        families.Should().OnlyHaveUniqueItems();
        foreach (PrinterFont font in PrinterModel.All.SelectMany(model => model.Fonts))
        {
            // Every font's name says which printer it is of, but for the maker, in what Word takes.
            string family = font.Family;
            string printer = font.Printer == "Apple ImageWriter II" ? "ImageWriter 2" : font.Printer;
            family.Should().Match(name => name.Length <= 31);
            family.Should().Be($"{font.Name} 12pt");
            string named = string.Join(' ', font.Name.Split(' ').TakeWhile(word => printer.Contains(word)));
            named.Should().NotBeEmpty();
            printer.Should().EndWith(named);
            font.Source.Should().EndWith(".");
            string name = family.Replace(' ', '-');
            names.Should().Contain([$"{name}-Regular.ttf", $"{name}-Bold.ttf"]);
        }

        // Epson's have slanted characters. The ImageWriter's are the upright ones, and the Microline 80 has none.
        names.Should().Contain(["FX-850-Roman-12pt-Italic.ttf", "FX-850-Roman-12pt-BoldItalic.ttf", "MX-80-12pt-Italic.ttf"]);
        names.Should().NotContain(["ImageWriter-12pt-Italic.ttf", "Microline-80-12pt-Italic.ttf"]);

        byte[] roman = File.ReadAllBytes(Path.Join(folder, "FX-850-Roman-12pt-Bold.ttf"));
        roman.AsSpan().IndexOf(Encoding.BigEndianUnicode.GetBytes("Version 1.0")).Should().BePositive();
        int head = BinaryPrimitives.ReadInt32BigEndian(roman.AsSpan(roman.AsSpan().IndexOf("head"u8) + 8));
        (BinaryPrimitives.ReadInt32BigEndian(roman.AsSpan(head + 4)) / 65536.0).ToString("0.0", CultureInfo.InvariantCulture)
            .Should().Be("1.0");

        roman.AsSpan().IndexOf(Encoding.BigEndianUnicode.GetBytes("The natural size is 12 points")).Should().BePositive();

        // The page has every font, with a file for each style and the characters that the file has.
        File.ReadAllText(Path.Join(folder, "index.html")).Should().StartWith("<!DOCTYPE html>").And.Contain("fonts.js");
        string script = File.ReadAllText(Path.Join(folder, "fonts.js"));
        using JsonDocument data = JsonDocument.Parse(script["const printerFonts = ".Length..script.LastIndexOf(';')]);
        JsonElement[] fonts = [.. data.RootElement.GetProperty("fonts").EnumerateArray()];
        fonts.Select(font => font.GetProperty("family").GetString()).Should().Equal(families);
        fonts.SelectMany(font => font.GetProperty("files").EnumerateArray())
            .Select(file => file.GetProperty("name").GetString())
            .Should().BeEquivalentTo(names.Where(name => name.EndsWith(".ttf", StringComparison.Ordinal)));

        fonts.Single(font => font.GetProperty("family").ValueEquals("MX-80 12pt")).GetProperty("upright").EnumerateArray()
            .Select(letter => (letter[0].GetInt32(), letter[2].GetInt32()))
            .Should().Contain([('A', 1), ('é', 0)]);

        // The page draws each mode's dots itself, by what the font has of it.
        JsonElement modes = fonts.Single(font => font.GetProperty("family").ValueEquals("MX-80 12pt")).GetProperty("modes");
        modes.EnumerateArray().Select(mode => (mode.GetProperty("name").GetString(), mode.GetProperty("halfDot").GetInt32()))
            .Should().Contain([("Wide", 60), ("Compressed", 35), ("Compressed Superscript", 35)]);

        // The fonts can follow a release of the same ones, and not one of a font that they lack.
        string last = Path.Join(folder, "fonts.json");
        script.Should().NotContain("\"download\"");
        PrintCommand.Run(["fonts", folder, "--since", last, "--download", "all.zip"]).Should().Be(0);
        File.ReadAllText(Path.Join(folder, "fonts.js")).Should().Contain("\"download\":\"all.zip\"");
        string other = Path.Join(_folder, "last.json");
        File.WriteAllText(other, File.ReadAllText(last).Replace("MX-80 12pt", "MX-70 12pt", StringComparison.Ordinal));
        PrintCommand.Run(["fonts", folder, "--since", other]).Should().Be(1);

        // What has moved is written for the release's notes, and only then.
        string moved = Path.Join(folder, "layout-changes.md");
        File.Exists(moved).Should().BeFalse();
        JsonObject lines = JsonNode.Parse(File.ReadAllText(last)).Should().BeOfType<JsonObject>().Subject;
        lines["MX-80 12pt"].Should().BeOfType<JsonObject>().Subject["ascent"] = 1;
        File.WriteAllText(other, lines.ToJsonString());
        PrintCommand.Run(["fonts", folder, "--since", other]).Should().Be(0);
        File.ReadAllLines(moved).Should().Equal("- MX-80 12pt: its line height");
        PrintCommand.Run(["fonts", folder, "--since", last]).Should().Be(0);
        File.Exists(moved).Should().BeFalse();
        PrintCommand.Run(["fonts", folder, "--bold"]).Should().Be(2);
        PrintCommand.Run(["font", Path.Join(_folder, "m.ttf"), "--printer", "ml80", "--italic"]).Should().Be(2);
    }

    private Mx80Printer Printer()
    {
        Mx80Printer printer = new(TicksPerSecond, "a test") { IsInstant = true };
        _printers.Add(printer);
        return printer;
    }

    private static void Send(Mx80Printer printer, string text)
    {
        foreach (byte value in Encoding.Latin1.GetBytes(text))
        {
            printer.Strobe(value);
            while (printer.Lines != PrinterLines.Selected)
            {
                printer.Advance(TicksPerSecond / 1000);
            }
        }

        // The sheets that are done come out.
        printer.Advance(TicksPerSecond);
        printer.Advance(TicksPerSecond);
    }

    private string Record(Mx80Printer printer, string name)
    {
        string path = Path.Join(_folder, name);
        MediaActions.Device(printer.Device, "record", new JsonObject { ["path"] = path });
        return path;
    }

    private static void Eject(Mx80Printer printer) => MediaActions.Device(printer.Device, "eject", []);

    private byte[] Read(string name)
    {
        using FileStream file = new(Path.Join(_folder, name), FileMode.Open, FileAccess.Read, FileShare.ReadWrite);
        byte[] bytes = new byte[file.Length];
        file.ReadExactly(bytes);
        return bytes;
    }

    private IEnumerable<string> Word(string name) => new WordText(Read(name)).Lines;
}
