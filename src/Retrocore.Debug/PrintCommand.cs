// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Text.Json;
using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Debug;

/// <summary>
///  Prints a file of what a program sent to a printer, such as one that Record saved as <c>.prn</c>, into a document.
/// </summary>
/// <remarks>
///  <para>
///   <c>--print input output [--printer name] [--layout flowing|printed] [--fonts used|complete]
///   [--paper margin|perforation]
///   [--density number] [--auto-lf]</c>, where the name is one that the launch's <c>printer</c> option takes (<c>mx80</c>, unless given), writes the output in the form
///   that its extension names: <c>.pdf</c>, <c>.docx</c> or <c>.txt</c>. <c>--fonts</c> is what a document has of the printer's
///   fonts, as the launch's <c>printerFonts</c>. <c>--paper</c> is where
///   its pages start, as the launch's <c>printerPaper</c>. <c>--density</c> is the Centronics 779's characters to the inch. <c>--auto-lf</c> feeds the paper after each carriage return, for a computer that leaves line
///   feeds to the printer; Commodore's always feed it. <c>--print font output.ttf [--printer name] [--face name]
///   [--bold] [--italic]</c> writes the printer's characters as a TrueType font. The FX printers have <c>draft</c>,
///   and the FX-850 <c>roman</c> and <c>sans-serif</c> too, and with <c>-prop</c> after it each is proportionally spaced. The
///   ImageWriter has <c>imagewriter</c> and <c>imagewriter-prop</c>, and the ImageWriter II <c>draft</c>,
///   <c>correspondence</c> and <c>nlq</c>, the last two also with <c>-prop</c>. The ZX Printer has no characters,
///   so its rows of dots go only into a PDF. <c>--print fonts folder</c> writes every printer's fonts: regular and
///   bold, and slanted where the printer's own slanted characters differ. It also writes a page to explore them with,
///   <c>index.html</c>, and its data, <c>fonts.js</c>, and describes the fonts in <c>fonts.json</c>. With
///   <c>--since</c> it checks them against the last release's, and fails when they can't be released after those: when a
///   font has changed and not its version, or in a way that takes a new name. What can move a document's line breaks
///   it lists in <c>layout-changes.md</c>, if anything does. With <c>--download</c> the page links a file
///   beside it that has them all, for a web site.
///  </para>
/// </remarks>
internal static class PrintCommand
{
    private const string Usage = "Usage: --print input output.pdf|.docx|.txt [--printer name] [--layout flowing|printed] [--fonts used|complete]"
        + " [--paper margin|perforation] [--density number] [--auto-lf] | --print font output.ttf [--printer name] [--face name] [--bold] [--italic] | --print fonts folder [--since fonts.json] [--download name.zip]";

    /// <summary>
    ///  Runs the command.
    /// </summary>
    /// <param name="args">The arguments after <c>--print</c>.</param>
    /// <returns>The process exit code.</returns>
    internal static int Run(string[] args)
    {
        List<string> operands = [];
        HashSet<string> options = [with(StringComparer.Ordinal)];
        string printer = PrinterModel.All[0].Id;
        string? layout = null;
        string? fonts = null;
        string? since = null;
        string? download = null;
        string? paper = null;
        string? face = null;
        double? density = null;
        for (int index = 0; index < args.Length; index++)
        {
            string argument = args[index];
            if (argument is "--printer" or "--layout" or "--fonts" or "--since" or "--download" or "--paper" or "--face" or "--density")
            {
                if (++index == args.Length) { return Fail(Usage, code: 2); }
                if (argument == "--printer") { printer = args[index]; }
                else if (argument == "--layout") { layout = args[index]; }
                else if (argument == "--fonts") { fonts = args[index]; }
                else if (argument == "--since") { since = args[index]; }
                else if (argument == "--download") { download = args[index]; }
                else if (argument == "--paper") { paper = args[index]; }
                else if (argument == "--face") { face = args[index]; }
                else { density = Number(args[index]); }
                options.Add(argument);
            }
            else if (argument.StartsWith("--", StringComparison.Ordinal))
            {
                options.Add(argument);
            }
            else
            {
                operands.Add(argument);
            }
        }

        if (PrinterModel.Find(printer) is not { } model)
        {
            return Fail($"The printer must be {LaunchPrinter.Ids}.", code: 2);
        }

        if (LaunchPrinter.KeepsLines(layout) is not { } keepsLines)
        {
            return Fail(Usage, code: 2);
        }

        if (LaunchPrinter.EmbedsCompleteFonts(fonts) is not { } embedsCompleteFonts)
        {
            return Fail(Usage, code: 2);
        }

        if (LaunchPrinter.StartsAtPerforation(paper) is not { } startsAtPerforation)
        {
            return Fail(Usage, code: 2);
        }

        if (LaunchPrinter.Density(density) is not { } charactersPerInch)
        {
            return Fail("The density must be from 10 to 16.5 characters to the inch.", code: 2);
        }

        PrinterSwitches switches = new(
            options.Contains("--auto-lf"),
            IsInstant: true,
            keepsLines,
            charactersPerInch,
            startsAtPerforation,
            embedsCompleteFonts);

        try
        {
            return operands switch
            {
                ["font", string output] when IsFont(output)
                    && options.IsSubsetOf(["--printer", "--face", "--bold", "--italic"]) =>
                    WriteFont(model, output, face, options.Contains("--bold"), options.Contains("--italic")),
                ["fonts", string folder] when options.IsSubsetOf(["--since", "--download"]) => WriteFonts(folder, since, download),
                [string input, string output] when options.IsSubsetOf(["--printer", "--layout", "--fonts", "--paper", "--density", "--auto-lf"]) =>
                    Print(model, input, output, switches),
                _ => Fail(Usage, code: 2)
            };
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or JsonException)
        {
            return Fail(exception.Message);
        }
    }

    // A density that isn't a number is refused as one that the printer doesn't have.
    private static double Number(string text) =>
        double.TryParse(text, NumberStyles.Float, CultureInfo.InvariantCulture, out double number) ? number : double.NaN;

    private static bool IsFont(string output) =>
        Path.GetExtension(output).Equals(".ttf", StringComparison.OrdinalIgnoreCase);

    private static int WriteFont(PrinterModel model, string output, string? face, bool isBold, bool isItalic)
    {
        if (model.Fonts.Count == 0) { return Fail($"The {model.Name} has no characters of its own.", code: 2); }
        if ((face is null ? model.Fonts[0] : model.FindFont(face)) is not { } font)
        {
            return Fail($"The face must be {string.Join(", ", model.Fonts.Select(PrinterModel.FaceId))}.", code: 2);
        }

        if (isItalic && font.Italic.Count == 0)
        {
            return Fail($"The {model.Name} has no slanted characters.", code: 2);
        }

        File.WriteAllBytes(output, font.ToTrueType(isBold, isItalic));
        Console.WriteLine($"Wrote the font {font.Family} to {output}.");
        return 0;
    }

    // Writes the fonts of all the printers, the page that shows them and what the next release is checked against. After a
    // release's, also what has moved since then, for the next one's notes.
    private static int WriteFonts(string folder, string? since, string? download)
    {
        int count = PrinterFontPage.WriteAll(folder, download);
        JsonObject described = PrinterFontRelease.Describe(PrinterModel.All.SelectMany(model => model.Fonts));
        File.WriteAllText(Path.Join(folder, "fonts.json"), described.ToJsonString());
        Console.WriteLine($"Wrote {count} fonts to {folder}.");
        if (since is null) { return 0; }
        JsonObject last = JsonNode.Parse(File.ReadAllText(since))?.AsObject() ?? throw new JsonException($"{since} is empty.");
        string changes = Path.Join(folder, "layout-changes.md");
        File.Delete(changes);
        List<string> moved = PrinterFontRelease.LayoutChanges(last, described);
        if (moved.Count != 0) { File.WriteAllLines(changes, moved); }
        List<string> problems = PrinterFontRelease.Check(last, described);
        foreach (string problem in problems) { Fail(problem); }
        return problems.Count == 0 ? 0 : 1;
    }

    private static int Print(PrinterModel model, string input, string output, PrinterSwitches switches)
    {
        string format = Path.GetExtension(output).TrimStart('.').ToLowerInvariant();
        if (format is not ("pdf" or "docx" or "txt")) { return Fail(Usage, code: 2); }
        if (model.Fonts.Count == 0 && format != "pdf")
        {
            return Fail($"The {model.Name} is only sent dots, so its pages can only go into a PDF.", code: 2);
        }

        byte[] document = PrinterJob.Convert(
            File.ReadAllBytes(input),
            format,
            model.Fonts,
            switches.KeepsLines,
            takeSheet =>
            {
                IPagePrinter printer = model.Create(switches, takeSheet);
                printer.StartsAtPerforation = switches.StartsAtPerforation;
                return printer;
            },
            switches.EmbedsCompleteFonts);

        File.WriteAllBytes(output, document);
        Console.WriteLine($"Printed {input} to {output}.");
        return 0;
    }

    private static int Fail(string message, int code = 1)
    {
        Console.Error.WriteLine(message);
        return code;
    }
}
