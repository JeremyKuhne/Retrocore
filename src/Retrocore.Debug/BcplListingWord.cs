// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.RegularExpressions;

namespace Retrocore.Debug;

/// <summary>
///  A word of code in a BCPL compiler's listing (<see cref="BcplListing"/>).
/// </summary>
/// <param name="Place">Its place in the file's code, from 1.</param>
/// <param name="Labeled">Whether it has a label, which is its place in octal.</param>
/// <param name="JumpsTo">The place of the label it jumps to, or null.</param>
/// <param name="JumpsThrough">For one that jumps, the place it jumps to: the label's, or that of a far jump.</param>
/// <param name="FarJump">Whether a far jump begins here, which others go through.</param>
/// <param name="Enters">Whether a procedure begins here.</param>
/// <param name="Returns">Whether it returns from a procedure.</param>
/// <param name="Results">Whether it jumps to the end of a <c>valof</c>, with the value.</param>
/// <param name="Chooses">Whether it chooses a case of a switch.</param>
/// <param name="Use">The local variable it uses, or null.</param>
internal sealed partial record BcplListingWord(
    int Place,
    bool Labeled,
    int? JumpsTo,
    int? JumpsThrough,
    bool FarJump,
    bool Enters,
    bool Returns,
    bool Results,
    bool Chooses,
    BcplUse? Use)
{
    /// <summary>
    ///  Reads a line of the listing.
    /// </summary>
    /// <param name="line">The line.</param>
    /// <returns>The word, or null for a line that isn't one of code.</returns>
    internal static BcplListingWord? Read(string line)
    {
        if (Code().Match(line) is not { Success: true } code) { return null; }
        string rest = code.Groups["rest"].Value;
        int place = Convert.ToInt32(code.Groups["place"].Value, fromBase: 8);
        Match jump = Jump().Match(rest);
        int? through = null;
        if (jump.Success)
        {
            int distance = Convert.ToInt32(jump.Groups["distance"].Value, fromBase: 8);
            through = jump.Groups["back"].Success ? place - distance : place + distance;
        }

        BcplUse? use = null;
        if (Local().Match(rest) is { Success: true } local && !Temporary().IsMatch(local.Groups["name"].Value))
        {
            use = new(
                place,
                local.Groups["name"].Value,
                Convert.ToInt32(local.Groups["offset"].Value, fromBase: 8),
                Stores: local.Groups["operation"].Value == "sta");
        }

        return new(
            place,
            code.Groups["label"].Success,
            jump.Success ? Convert.ToInt32(jump.Groups["label"].Value, fromBase: 8) : null,
            through,
            rest.Contains("= LONGJUMP to ", StringComparison.Ordinal),
            rest.Contains("(TEMP1) of last frame", StringComparison.Ordinal),
            rest.Contains("(RETURN)", StringComparison.Ordinal),
            rest.EndsWith("(RESULT IN AC0)", StringComparison.Ordinal),
            Choice().IsMatch(rest),
            use);
    }

    [GeneratedRegex(@"^ *[0-7]{1,6}\t(?<label>LAB)? +(?<place>[0-7]{1,6})\t(?<rest>.*)$", RegexOptions.CultureInvariant)]
    private static partial Regex Code();

    [GeneratedRegex(@"^jmp\s+\.(?:\+|(?<back>-))(?<distance>[0-7]+)\s.*\(LAB(?<label>[0-7]+)\)", RegexOptions.CultureInvariant)]
    private static partial Regex Jump();

    [GeneratedRegex(@"\((BRANCH|LOOKUP)\)", RegexOptions.CultureInvariant)]
    private static partial Regex Choice();

    // An instruction on a word of the stack frame, with the name of what is there.
    [GeneratedRegex(
        @"^(?<operation>lda|sta|isz|dsz)\s+(?:\S+\s+)?(?<offset>[0-7]+),P\s+\((?<name>[A-Za-z][A-Za-z0-9]*)\)",
        RegexOptions.CultureInvariant)]
    private static partial Regex Local();

    // The compiler's own.
    [GeneratedRegex("^TEMP[0-9]+$", RegexOptions.CultureInvariant)]
    private static partial Regex Temporary();
}
