// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Commodore.Printers;

/// <summary>
///  What the MPS-802 prints data by, sent to secondary address 2: fields for numbers and text, blanks, and characters
///  printed as they are.
/// </summary>
/// <remarks>
///  <para>
///   From the <i>MPS-802 Dot Matrix Printer User's Guide</i>, pages 17 to 21 and the appendix, whose tables and most
///   of whose examples are in the tests.
///  </para>
///  <para>
///   <b>Where the guide doesn't say.</b> A number's digits past its field's last place are left out, as the appendix
///   says; one with more digits than places for them has asterisks in all of those. A number is 0 for <c>9</c>s alone
///   only if the last one has nothing else to print. Fields that the data has nothing left for are blank, and data
///   that there is no field left for isn't printed.
///  </para>
/// </remarks>
internal sealed partial class Mps802Format
{
    private const byte Reverse = 18;
    private const byte Skip = 29;
    private const byte ShiftedBlank = 0xA0;
    private const int SignificantDigits = 10;

    private readonly List<Item> _items = [];

    private Mps802Format() { }

    /// <summary>
    ///  Reads a format.
    /// </summary>
    /// <param name="codes">Its characters.</param>
    /// <param name="error">Where it is wrong, or -1.</param>
    /// <returns>The format, or null when it is wrong.</returns>
    internal static Mps802Format? Read(ReadOnlySpan<byte> codes, out int error)
    {
        Mps802Format format = new();
        error = -1;
        int index = 0;
        while (index < codes.Length)
        {
            int start = index;
            switch (codes[index])
            {
                case Reverse when index + 1 < codes.Length:
                    format._items.Add(new(Kind.Literal, [codes[index + 1]]));
                    index += 2;
                    break;
                case (byte)' ' or ShiftedBlank:
                    format._items.Add(new(Kind.Literal, " "u8.ToArray()));
                    index++;
                    break;
                case (byte)'A':
                    while (index < codes.Length && codes[index] == 'A') { index++; }
                    format._items.Add(new(Kind.Text, codes[start..index].ToArray()));
                    break;
                default:
                    if (ReadNumber(codes[index..]) is not (> 0 and int length))
                    {
                        error = index;
                        return null;
                    }

                    format._items.Add(new(Kind.Number, codes.Slice(index, length).ToArray()));
                    index += length;
                    break;
            }
        }

        return format;
    }

    /// <summary>
    ///  Prints data by the format.
    /// </summary>
    /// <param name="data">The data.</param>
    /// <param name="error">
    ///  What is wrong with it: <c>M</c> for something else than a number where one is wanted, <c>E</c> for an exponent
    ///  that isn't one, or null.
    /// </param>
    /// <param name="position">Where that is.</param>
    /// <param name="hasOverflowed">Whether a number had more digits than its field, which asterisks show.</param>
    /// <returns>The characters to print, or an empty list when something is wrong.</returns>
    internal List<byte> Apply(ReadOnlySpan<byte> data, out char? error, out int position, out bool hasOverflowed)
    {
        List<byte> line = [];
        hasOverflowed = false;
        error = null;
        position = 0;
        foreach (Item item in _items)
        {
            switch (item.Kind)
            {
                case Kind.Literal:
                    line.AddRange(item.Codes);
                    break;
                case Kind.Text:
                    AddText(line, data, ref position, item.Codes.Length);
                    break;
                case Kind.Number:
                    error = AddNumber(line, data, ref position, item.Codes, ref hasOverflowed);
                    if (error is not null) { return []; }
                    break;
                default:
                    throw new UnreachableException();
            }
        }

        return line;
    }

    // The length of a number's field at the start of some characters, or 0 when there is none: a sign, a dollar sign,
    // digits, a point, digits and a sign.
    private static int ReadNumber(ReadOnlySpan<byte> codes)
    {
        int index = codes[0] == 'S' ? 1 : 0;
        int start = index;
        while (index < codes.Length && codes[index] is (byte)'9' or (byte)'Z' or (byte)'$') { index++; }
        int places = index - start;
        if (index < codes.Length && codes[index] == '.')
        {
            start = ++index;
            while (index < codes.Length && codes[index] is (byte)'9' or (byte)'Z') { index++; }
            places += index - start;
        }

        if (places == 0) { return 0; }
        return index < codes.Length && codes[index] == '-' ? index + 1 : index;
    }

    // Text goes on to the next CHR$(29). Blanks before it aren't of it, but shifted ones are.
    private static void AddText(List<byte> line, ReadOnlySpan<byte> data, ref int position, int width)
    {
        while (position < data.Length && data[position] == ' ') { position++; }
        int count = 0;
        while (position < data.Length && data[position] is not Skip and byte code)
        {
            if (!CommodoreCharacters.IsPrinted(code)) { line.Add(code); }
            else if (count < width)
            {
                line.Add(code);
                count++;
            }

            position++;
        }

        position++;
        for (; count < width; count++) { line.Add((byte)' '); }
    }

    private static char? AddNumber(
        List<byte> line,
        ReadOnlySpan<byte> data,
        ref int position,
        byte[] field,
        ref bool hasOverflowed)
    {
        position = Math.Min(position, data.Length);
        while (position < data.Length && data[position] == ' ') { position++; }
        if (position == data.Length || data[position] == Skip)
        {
            position++;
            foreach (byte _ in field) { line.Add((byte)' '); }
            return null;
        }

        bool isNegative = data[position] == '-';
        if (data[position] is (byte)'-' or (byte)'+') { position++; }

        // The digits, and how many of them are before the point.
        List<byte> digits = [];
        int whole = -1;
        while (position < data.Length && data[position] is (>= (byte)'0' and <= (byte)'9') or (byte)'.')
        {
            byte code = data[position];
            if (code != '.') { digits.Add(code); }
            else if (whole < 0) { whole = digits.Count; }
            else { return 'M'; }
            position++;
        }

        if (digits.Count == 0) { return 'M'; }
        if (whole < 0) { whole = digits.Count; }
        if (position < data.Length && data[position] == 'E')
        {
            // A sign and two digits, after a number with one digit before the point.
            int at = position + 1;
            if (whole > 1
                || at + 2 >= data.Length
                || data[at] is not ((byte)'+' or (byte)'-')
                || !char.IsAsciiDigit((char)data[at + 1])
                || !char.IsAsciiDigit((char)data[at + 2]))
            {
                return 'E';
            }

            int exponent = (10 * (data[at + 1] - '0')) + data[at + 2] - '0';
            whole += data[at] == '-' ? -exponent : exponent;
            position = at + 3;
        }

        if (position < data.Length && data[position] is not ((byte)' ' or Skip)) { return 'M'; }
        while (position < data.Length && data[position] == ' ') { position++; }
        if (position < data.Length && data[position] == Skip) { position++; }

        while (digits.Count != 0 && digits[0] == '0')
        {
            digits.RemoveAt(0);
            whole--;
        }

        hasOverflowed |= Edit(line, field, digits, digits.Count == 0 ? 0 : whole, isNegative);
        return null;
    }

    // Lays a number out, and gets whether it has too many digits.
    private static bool Edit(List<byte> line, ReadOnlySpan<byte> field, List<byte> digits, int whole, bool isNegative)
    {
        bool isSigned = field[0] == 'S';
        if (isSigned)
        {
            line.Add(isNegative ? (byte)'-' : (byte)'+');
            field = field[1..];
        }

        bool hasEndSign = field[^1] == '-';
        if (hasEndSign) { field = field[..^1]; }
        int point = field.IndexOf((byte)'.');
        ReadOnlySpan<byte> before = point < 0 ? field : field[..point];
        ReadOnlySpan<byte> after = point < 0 ? [] : field[(point + 1)..];

        // One dollar sign stays where it is. If there are more and nothing else, it goes to the number.
        bool isFloating = before.Length > 1 && !before.ContainsAnyExcept((byte)'$');
        if (before.Length != 0 && before[0] == '$' && !isFloating)
        {
            line.Add((byte)'$');
            before = before[1..];
        }

        // A 0 is printed when nothing else would be.
        if (digits.Count == 0 && after.Length == 0)
        {
            digits.Add((byte)'0');
            whole = 1;
        }

        int places = isFloating ? before.Length - 1 : before.Length;
        int count = Math.Max(0, whole);
        bool hasOverflowed = count > places;
        if (hasOverflowed)
        {
            foreach (byte _ in before) { line.Add((byte)'*'); }
            if (point >= 0) { line.Add((byte)'.'); }
            foreach (byte _ in after) { line.Add((byte)'*'); }
        }
        else
        {
            // Zeros start at the first Z.
            int zeros = before.IndexOf((byte)'Z');
            if (zeros < 0) { zeros = before.Length; }
            for (int index = 0; index < before.Length; index++)
            {
                int digit = index - (before.Length - count);
                line.Add(digit >= 0
                    ? Digit(digit)
                    : isFloating && digit == -1 ? (byte)'$' : index >= zeros ? (byte)'0' : (byte)' ');
            }

            if (point >= 0) { line.Add((byte)'.'); }
            for (int index = 0; index < after.Length; index++) { line.Add(Digit(whole + index)); }
        }

        if (hasEndSign) { line.Add(isNegative && !isSigned ? (byte)'-' : (byte)' '); }
        return hasOverflowed;

        byte Digit(int index) => index >= 0 && index < Math.Min(digits.Count, SignificantDigits) ? digits[index] : (byte)'0';
    }
}
