// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Text.RegularExpressions;
using Retrocore.Hosting;
using Retrocore.Hosting.Comparison;

namespace Retrocore.Desktop;

/// <summary>
///  A file's instructions, as <see cref="CodeListing"/> shows them, without what depends on where they load.
/// </summary>
/// <remarks>
///  <para>
///   An instruction is the same wherever it is, so its address and bytes are left out. An address in it that is one of the
///   file's own is left open, to be compared by the lines that it leads to.
///  </para>
/// </remarks>
internal sealed partial class DiffCode
{
    private readonly int[] _addresses;
    private readonly int[] _sizes;
    private readonly (int Address, DiffRange Digits)?[] _targets;
    private readonly Dictionary<int, int> _lineOf = [];

    /// <summary>
    ///  Reads a listing.
    /// </summary>
    /// <param name="lines">Its lines.</param>
    internal DiffCode(string[] lines)
    {
        Texts = [.. lines];
        Starts = new int[lines.Length];
        _addresses = new int[lines.Length];
        _sizes = new int[lines.Length];
        _targets = new (int, DiffRange)?[lines.Length];
        for (int line = 0; line < lines.Length; line++)
        {
            Match match = Instruction().Match(lines[line]);
            if (!match.Success) { continue; }
            Starts[line] = match.Length;
            Texts[line] = lines[line][match.Length..];
            _addresses[line] = Hex(match.Groups["address"].ValueSpan);
            _sizes[line] = match.Groups["byte"].Captures.Count;
            for (int at = 0; at < _sizes[line]; at++) { _lineOf.TryAdd(_addresses[line] + at, line); }
        }

        for (int line = 0; line < lines.Length; line++)
        {
            // Data has no addresses that are known to be some.
            if (_sizes[line] == 0 || Texts[line].StartsWith('.')) { continue; }
            Group digits = Target().Match(Texts[line]).Groups["digits"];
            if (!digits.Success || Hex(digits.ValueSpan) is var address && !_lineOf.ContainsKey(address)) { continue; }
            _targets[line] = (address, new(digits.Index, digits.Index + digits.Length));
            Texts[line] = $"{Texts[line][..digits.Index]}{new string('x', digits.Length)}{Texts[line][(digits.Index + digits.Length)..]}";
        }

        static int Hex(ReadOnlySpan<char> digits) => int.Parse(digits, NumberStyles.HexNumber, CultureInfo.InvariantCulture);
    }

    /// <summary>
    ///  Gets each line's instruction, with an x for each digit of an address in the file.
    /// </summary>
    internal string[] Texts { get; }

    /// <summary>
    ///  Gets where in each line its instruction starts.
    /// </summary>
    internal int[] Starts { get; }

    /// <summary>
    ///  Gets the place in a line's text of the address in the file that it leads to.
    /// </summary>
    /// <param name="line">The line.</param>
    /// <returns>The digits, or null when it has none.</returns>
    internal DiffRange? TargetOf(int line) => _targets[line]?.Digits;

    /// <summary>
    ///  Gets whether two lines lead to the same place in their files.
    /// </summary>
    /// <param name="line">The line.</param>
    /// <param name="other">The other file.</param>
    /// <param name="otherLine">Its line.</param>
    /// <param name="isSame">Whether a line of this file and one of the other are in the same place.</param>
    /// <returns>Whether they do, or neither leads to one.</returns>
    internal bool LeadsAlike(int line, DiffCode other, int otherLine, Func<int, int, bool> isSame)
    {
        if (_targets[line] is not { } ours || other._targets[otherLine] is not { } theirs)
        {
            return _targets[line] is null && other._targets[otherLine] is null;
        }

        // The same address is written the same, whatever is there now.
        if (ours.Address == theirs.Address) { return true; }
        int first = _lineOf[ours.Address];
        int second = other._lineOf[theirs.Address];
        return ours.Address - _addresses[first] == theirs.Address - other._addresses[second] && isSame(first, second);
    }

    // The address, and as many columns of bytes as the processor's listing has.
    [GeneratedRegex("^(?:(?<address>[0-9A-F]{4}) (?=.{15}  )(?: (?<byte>[0-9A-F]{2})){1,5}|(?<address>[0-9A-F]{6}) (?=.{30}  )(?: (?<byte>[0-9A-F]{2})){1,10}) +", RegexOptions.ExplicitCapture)]
    private static partial Regex Instruction();

    [GeneratedRegex(@"\$(?<digits>[0-9A-F]{4,6})(?![0-9A-F])", RegexOptions.ExplicitCapture)]
    private static partial Regex Target();
}
