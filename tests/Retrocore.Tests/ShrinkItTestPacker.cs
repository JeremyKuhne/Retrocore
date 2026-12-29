// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Tests;

/// <summary>
///  An LZW packer as ShrinkIt's, whose table is by its strings and lasts until it is cleared.
/// </summary>
internal sealed class ShrinkItTestPacker
{
    private readonly Dictionary<string, int> _table = [];
    private int _next = 0x101;
    private string _before = "";

    /// <summary>
    ///  Forgets every string.
    /// </summary>
    internal void Clear()
    {
        _table.Clear();
        _next = 0x101;
        _before = "";
    }

    /// <summary>
    ///  Packs a chunk, whose codes start on a byte of their own.
    /// </summary>
    /// <param name="chunk">The chunk.</param>
    /// <param name="clears">Whether a full table is cleared by a code; LZW/1 clears it for each chunk instead.</param>
    /// <returns>The codes' bytes.</returns>
    internal byte[] Pack(byte[] chunk, bool clears)
    {
        List<int> codes = [];
        List<int> widths = [];
        string text = string.Create(chunk.Length, chunk, static (span, bytes) =>
        {
            for (int index = 0; index < span.Length; index++) { span[index] = (char)bytes[index]; }
        });

        for (int at = 0; at < text.Length;)
        {
            // The string made of the last one and what is next can be used at once.
            if (_before.Length != 0 && _next < 4096)
            {
                _table.TryAdd(_before + text[at], _next);
                _next++;
            }

            if (clears && _next >= 4094)
            {
                codes.Add(0x100);
                widths.Add(12);
                Clear();
            }

            int length = 1;
            while (at + length < text.Length && _table.ContainsKey(text.Substring(at, length + 1))) { length++; }
            string found = text.Substring(at, length);
            codes.Add(length == 1 ? found[0] : _table[found]);

            // The reader has not made the last string yet, and its codes get longer one before the table needs it.
            int known = _before.Length != 0 ? _next - 1 : _next;
            widths.Add((known + 1) switch { < 0x200 => 9, < 0x400 => 10, < 0x800 => 11, _ => 12 });
            _before = found;
            at += length;
        }

        return ShrinkItTestArchive.Codes(codes, index => widths[index]);
    }
}
