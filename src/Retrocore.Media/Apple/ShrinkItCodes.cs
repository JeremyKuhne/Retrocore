// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media;

/// <summary>
///  The table of strings that a <see cref="ShrinkItThread"/>'s LZW codes stand for, which grows as they are read.
/// </summary>
/// <remarks>
///  <para>
///   Codes below <c>$100</c> are the bytes themselves, <c>$100</c> clears LZW/2's table, and each code read after the
///   first adds a string: the one before it and the first byte of its own. Codes are 9 to 12 bits long.
///  </para>
/// </remarks>
internal sealed class ShrinkItCodes
{
    private const int ClearCode = 0x100;
    private const int FirstCode = 0x101;
    private const int Size = 4096;

    // Each string is an earlier one and a byte more.
    private readonly ushort[] _before = new ushort[Size];
    private readonly byte[] _last = new byte[Size];
    private readonly ushort[] _length = new ushort[Size];
    private int _next = FirstCode;
    private int _previous = -1;

    /// <summary>
    ///  Makes a table that knows only the bytes.
    /// </summary>
    internal ShrinkItCodes()
    {
        for (int code = 0; code < ClearCode; code++)
        {
            _last[code] = (byte)code;
            _length[code] = 1;
        }
    }

    /// <summary>
    ///  Forgets the strings.
    /// </summary>
    internal void Clear()
    {
        _next = FirstCode;
        _previous = -1;
    }

    /// <summary>
    ///  Reads codes until their strings fill a space.
    /// </summary>
    /// <param name="packed">The codes, among other data.</param>
    /// <param name="at">Where they start, a whole byte, and then the first byte after them.</param>
    /// <param name="to">The space.</param>
    /// <param name="hasClear">Whether one of the codes clears the table, as in LZW/2.</param>
    /// <returns>Whether they were right: not cut short, each known, and together as long as the space.</returns>
    internal bool TryRead(ReadOnlySpan<byte> packed, ref int at, Span<byte> to, bool hasClear)
    {
        uint bits = 0;
        int held = 0;
        while (!to.IsEmpty)
        {
            // ShrinkIt has added one string more than is known here.
            int width = (_next + 1) switch { < 0x200 => 9, < 0x400 => 10, < 0x800 => 11, _ => 12 };
            while (held < width)
            {
                if (at >= packed.Length) { return false; }
                bits |= (uint)packed[at++] << held;
                held += 8;
            }

            int code = (int)(bits & ((1u << width) - 1));
            bits >>= width;
            held -= width;
            if (code == ClearCode)
            {
                if (!hasClear) { return false; }
                Clear();
                continue;
            }

            // The next code to be made is the string before and its own first byte again.
            bool isNext = code == _next && _previous >= 0;
            if (code >= _next && !isNext) { return false; }
            int known = isNext ? _previous : code;
            int length = _length[known] + (isNext ? 1 : 0);
            if (length > to.Length) { return false; }
            int index = _length[known] - 1;
            for (int part = known; index >= 0; index--)
            {
                to[index] = _last[part];
                part = _before[part];
            }

            if (isNext) { to[length - 1] = to[0]; }
            if (_previous >= 0 && _next < Size)
            {
                _before[_next] = (ushort)_previous;
                _last[_next] = to[0];
                _length[_next] = (ushort)(_length[_previous] + 1);
                _next++;
            }

            _previous = code;
            to = to[length..];
        }

        return true;
    }
}
