// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Text;

namespace Retrocore.Machines.Devices.Documents;

internal static partial class TrueTypeFont
{
    // The name table's first number for names of the font's own, which the modes have.
    private const int FirstModeName = 256;

    // The GSUB table: the printer's modes as stylistic sets, in the order of their numbers, and the underline, the last of
    // the substitutions if it is there, as discretionary ligatures. A program does a font's lookups in the order that they have in the
    // table, so the underline goes on what a mode has put there.
    private static byte[] Substitutions(List<Substitution> features)
    {
        // One script's features, which are those of any language in it.
        bool hasUnderline = features[^1].Set is null;
        int modes = features.Count - (hasUnderline ? 1 : 0);
        TableData script = new();
        script.Word(4);
        script.Word(0);
        script.Word(0);
        script.Word(0xFFFF);
        script.Word(features.Count);
        for (int index = 0; index < features.Count; index++) { script.Word(index); }

        TableData scripts = new();
        scripts.Word(2);
        scripts.Bytes("DFLT"u8);
        scripts.Word(14);
        scripts.Bytes("latn"u8);
        scripts.Word(14);
        scripts.Bytes(script.ToArray());

        // By their tags' order: dlig, with only a lookup, and then the sets, each with a name too.
        const int LigaturesLength = 6;
        const int SetLength = 10;
        int start = 2 + (6 * features.Count);
        TableData list = new();
        list.Word(features.Count);
        if (hasUnderline)
        {
            list.Bytes("dlig"u8);
            list.Word(start);
            start += LigaturesLength;
        }

        for (int index = 0; index < modes; index++)
        {
            list.Bytes(Encoding.ASCII.GetBytes(string.Create(CultureInfo.InvariantCulture, $"ss{features[index].Set:00}")));
            list.Word(start + (SetLength * index));
        }

        if (hasUnderline)
        {
            list.Word(0);
            list.Word(1);
            list.Word(modes);
        }

        for (int index = 0; index < modes; index++)
        {
            list.Word(6);
            list.Word(1);
            list.Word(index);
            list.Word(0);
            list.Word(FirstModeName - 1 + (features[index].Set ?? 1));
        }

        // Each lookup has one subtable: a number to add to the glyphs' own, and which glyphs those are.
        const int LookupLength = 24;
        TableData lookups = new();
        lookups.Word(features.Count);
        for (int index = 0; index < features.Count; index++)
        {
            lookups.Word(2 + (2 * features.Count) + (LookupLength * index));
        }

        foreach ((_, int first, int count, int other) in features)
        {
            ReadOnlySpan<int> words = [1, 0, 1, 8, 1, 6, other - first, 2, 1, first, first + count - 1, 0];
            foreach (int word in words) { lookups.Word(word); }
        }

        TableData table = new();
        const int HeaderLength = 10;
        table.Long(0x0001_0000);
        table.Word(HeaderLength);
        table.Word(HeaderLength + scripts.Length);
        table.Word(HeaderLength + scripts.Length + list.Length);
        table.Bytes(scripts.ToArray());
        table.Bytes(list.ToArray());
        table.Bytes(lookups.ToArray());
        return table.ToArray();
    }

    // A digital signature table without a signature. The fonts that were tried in Word had one: some programs are said
    // to offer a font's features only when it has the table.
    private static byte[] Signature()
    {
        TableData table = new();
        table.Long(1);
        table.Long(0);
        return table.ToArray();
    }
}
