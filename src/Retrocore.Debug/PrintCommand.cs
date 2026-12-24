// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Debug;

/// <summary>
///  Prints a file of what a program sent to a printer, such as one that Record saved as <c>.prn</c>, into a document.
/// </summary>
/// <remarks>
///  <para>
///   <c>--print input output [--printer mx80|fx80|jx80|fx850|imagewriter|imagewriter2]
///   [--layout flowing|printed] [--auto-lf]</c> writes the output in the form that its extension names: <c>.pdf</c>,
///   <c>.docx</c> or <c>.txt</c>.
///   <c>--auto-lf</c> feeds the paper after each carriage return, for a computer that leaves line feeds to the printer.
///   <c>--print font output.ttf [--printer mx80|fx80|jx80|fx850|imagewriter|imagewriter2] [--face name]
///   [--bold] [--italic]</c> writes the printer's characters as a TrueType font. The FX printers have several faces:
///   <c>draft</c>, <c>roman</c> and <c>sans-serif</c>, and with <c>-ps</c> after it each is proportionally spaced. The
///   ImageWriter has <c>imagewriter</c> and <c>imagewriter-ps</c>, and the ImageWriter II <c>iw2-draft</c>,
///   <c>iw2-correspondence</c>, <c>iw2-nlq</c> and the last two with <c>-ps</c>.
///  </para>
/// </remarks>
internal static class PrintCommand
{
    private const string Usage = "Usage: --print input output.pdf|.docx|.txt [--printer name] [--layout flowing|printed]"
        + " [--auto-lf] | --print font output.ttf [--printer name] [--face name] [--bold] [--italic]";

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
        string? face = null;
        for (int index = 0; index < args.Length; index++)
        {
            string argument = args[index];
            if (argument is "--printer" or "--layout" or "--face")
            {
                if (++index == args.Length) { return Fail(Usage, code: 2); }
                if (argument == "--printer") { printer = args[index]; }
                else if (argument == "--layout") { layout = args[index]; }
                else { face = args[index]; }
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

        try
        {
            return operands switch
            {
                ["font", string output] when IsFont(output)
                    && options.IsSubsetOf(["--printer", "--face", "--bold", "--italic"]) =>
                    WriteFont(model, output, face, options.Contains("--bold"), options.Contains("--italic")),
                [string input, string output] when options.IsSubsetOf(["--printer", "--layout", "--auto-lf"]) =>
                    Print(model, input, output, keepsLines, options.Contains("--auto-lf")),
                _ => Fail(Usage, code: 2)
            };
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            return Fail(exception.Message);
        }
    }

    private static bool IsFont(string output) =>
        Path.GetExtension(output).Equals(".ttf", StringComparison.OrdinalIgnoreCase);

    private static int WriteFont(PrinterModel model, string output, string? face, bool isBold, bool isItalic)
    {
        if ((face is null ? model.Fonts[0] : model.FindFont(face)) is not { } font)
        {
            return Fail($"The face must be {string.Join(", ", model.Fonts.Select(PrinterModel.FaceId))}.", code: 2);
        }

        File.WriteAllBytes(output, font.ToTrueType(isBold, isItalic));
        Console.WriteLine($"Wrote the font {font.Family} to {output}.");
        return 0;
    }

    private static int Print(PrinterModel model, string input, string output, bool keepsLines, bool feedsAfterReturn)
    {
        string format = Path.GetExtension(output).TrimStart('.').ToLowerInvariant();
        if (format is not ("pdf" or "docx" or "txt")) { return Fail(Usage, code: 2); }
        byte[] document = PrinterJob.Convert(
            File.ReadAllBytes(input),
            format,
            model.Fonts,
            keepsLines,
            takeSheet => model.Create(feedsAfterReturn, takeSheet));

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
