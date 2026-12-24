// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Text.RegularExpressions;

namespace Retrocore.Debug;

// The Alto's assembler, ASM.RUN, whose compiled files the loader takes as it does the BCPL compiler's (Alto Subsystems,
// October 1979, "ASM"). It writes its errors in a source's .ER file (/E), and last there how much it assembled, and
// its lines with their code in the .LS file (/L).
internal static partial class EmulatedBcplTools
{
    private const string Assembler = "ASM.RUN";

    /// <summary>
    ///  Reads the errors in what the assembler wrote of a source.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Each has its line's number and file: <c>IN LINE 8 OF FILE add.asm, BAD ADDRESS FIELD:</c>, then the line. The
    ///   assembler reads a source twice, so it can give an error twice.
    ///  </para>
    /// </remarks>
    /// <param name="messages">The <c>.ER</c> file's text.</param>
    /// <param name="sources">The path of each file put on the pack, by its name there.</param>
    /// <returns>The errors, each once.</returns>
    internal static IEnumerable<BcplError> AssemblerErrors(string messages, IReadOnlyDictionary<string, string> sources) =>
        messages.Split('\n')
            .Select(line => AssemblerError().Match(line))
            .Where(match => match.Success)
            .Select(match => new BcplError(
                sources.GetValueOrDefault(match.Groups["file"].Value, match.Groups["file"].Value),
                int.Parse(match.Groups["line"].ValueSpan, CultureInfo.InvariantCulture),
                match.Groups["message"].Value))
            .Distinct();

    // Whether the assembler came to a source's end: what it assembled is the last it writes.
    private static bool Assembled(string messages) => messages.Contains(" CODE WORDS, ", StringComparison.Ordinal);

    // The file that a source's lines are listed in.
    private static string AssemblyListing(string source) => Path.ChangeExtension(source, ".LS");

    private static bool IsAssembly(string file) => Path.GetExtension(file).Equals(".asm", StringComparison.OrdinalIgnoreCase);

    // A file an assembly source gets, with .GET or .GETNOLIST, in either case.
    [GeneratedRegex("""\.get(nolist)?\s*"(?<name>[^"]+)""", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant)]
    private static partial Regex AssemblyGet();

    [GeneratedRegex(";.*$", RegexOptions.CultureInvariant)]
    private static partial Regex AssemblyComment();

    [GeneratedRegex(@"^IN LINE (?<line>[0-9]{1,9}) OF FILE (?<file>[^,]+), (?<message>.+):\s*$", RegexOptions.CultureInvariant)]
    private static partial Regex AssemblerError();
}
