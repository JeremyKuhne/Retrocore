// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.RegularExpressions;

namespace Retrocore.Hosting;

/// <summary>
///  What to find an instruction by, such as <c>STA $C0??</c>.
/// </summary>
/// <remarks>
///  <para>
///   <c>?</c> stands for any one character and <c>*</c> for any run of them; case and the spaces around commas do not
///   matter.
///  </para>
/// </remarks>
internal sealed partial class InstructionPattern
{
    // It never backtracks, as many runs against a long label would take exponential time while the machine waits.
    private readonly Regex _matcher;

    /// <summary>
    ///  Initializes a new instance of the <see cref="InstructionPattern"/> class.
    /// </summary>
    /// <param name="pattern">The instruction as it is typed.</param>
    /// <exception cref="ArgumentException">Nothing is typed.</exception>
    internal InstructionPattern(string pattern)
    {
        string normal = Normalized(pattern);
        if (normal.Length == 0) { throw new ArgumentException("Type an instruction such as STA $C0??."); }
        string expression = string.Concat(normal.Select(character => character switch
        {
            '?' => ".",
            '*' => ".*",
            _ => Regex.Escape(character.ToString())
        }));

        _matcher = new($"^{expression}$", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant | RegexOptions.NonBacktracking);
    }

    /// <summary>
    ///  Tells whether an instruction is one that is looked for.
    /// </summary>
    /// <param name="text">Its text.</param>
    /// <returns>Whether it is.</returns>
    internal bool IsMatch(string text) => _matcher.IsMatch(Normalized(text));

    // Text with runs of spaces made one and none around commas, so LD A, B is LD A,B.
    private static string Normalized(string text) => SpacedComma().Replace(Spaces().Replace(text.Trim(), " "), ",");

    [GeneratedRegex(@"\s+")]
    private static partial Regex Spaces();

    [GeneratedRegex(@"\s*,\s*")]
    private static partial Regex SpacedComma();
}
