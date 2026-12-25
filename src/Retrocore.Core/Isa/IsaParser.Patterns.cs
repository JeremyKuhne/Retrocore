// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;

namespace Retrocore.Isa;

public static partial class IsaParser
{
    // Bit-pattern opcode lines describe a CPU whose opcodes are 16-bit words with operand fields in their bits,
    // such as the 68000's, or 8-bit ones, such as GPL's:
    //
    //   0111_DDD_0_iiiiiiii  MOVEQ  Quick  $1=i $2=D
    //
    // The pattern gives the word's bits, highest first: 0 and 1 are fixed, a letter is an operand field's bit,
    // and _ separates groups. $n=letters binds the form's field n (from 1) to the bits of those letters, in the
    // order named, so $1=MR reads M's bits above R's wherever they are in the word. An ext field names its class
    // after a colon, such as $1=MR:alterable, which the set's ExtensionWordCodec knows. The options of an opcode
    // line follow as usual. A word that two lines match decodes as the line that fixes more bits; one where the
    // two fix as many is an error, found when the set is built. A set may have patterns of several lengths, as the
    // 8086's opcodes have a second byte only where it selects the instruction or its operands; its patterns give the
    // first byte first, whatever the set's byte order. So does a 24-bit pattern, for an opcode whose third byte does
    // that, as the 80286's after 0F: it fixes the two bytes before.
    private const int MaximumPatternBits = 24;

    // A pattern token: 8, 16 or 24 characters that are 0, 1 or a letter, with underscores between groups.
    private static bool IsPattern(string token) => PatternLength(token) is 8 or 16 or MaximumPatternBits;

    // The bits of a token of 0, 1, letter and underscore characters, or 0 for any other token.
    private static int PatternLength(string token)
    {
        int bits = 0;
        foreach (char character in token)
        {
            if (character == '_') { continue; }
            if (character is not ('0' or '1') && !IsLetter(character)) { return 0; }
            bits++;
        }

        return bits;
    }

    private static bool IsLetter(char character) => character is (>= 'a' and <= 'z') or (>= 'A' and <= 'Z');

    private static bool HasPatternField(OperandForm form)
    {
        for (int index = 0; index < form.FieldCount; index++)
        {
            if (OperandForm.IsPatternField(form.Field(index))) { return true; }
        }

        return false;
    }

    private static void PatternLine(
        List<string> tokens,
        int number,
        string section,
        SortedDictionary<ulong, IsaEntry> entries,
        HashSet<(string Section, ulong Key)> listed,
        List<OperandForm> forms)
    {
        string formName = tokens[2];
        OperandForm form = forms.Find(candidate => candidate.Name == formName)
            ?? throw Error(number, $"Unknown form '{formName}'.");

        if (form.OpcodeField >= 0)
        {
            throw Error(number, $"Form '{formName}' holds a field in three bits of an opcode byte, which a bit pattern has no use for.");
        }

        // The pattern's fixed bits, and the bit positions of each letter, highest first.
        uint value = 0;
        uint mask = 0;
        Dictionary<char, List<int>> letters = [];
        int width = PatternLength(tokens[0]);
        int bit = width;
        foreach (char character in tokens[0])
        {
            if (character == '_') { continue; }
            bit--;
            if (character is '0' or '1')
            {
                mask |= 1u << bit;
                if (character == '1') { value |= 1u << bit; }
                continue;
            }

            if (!letters.TryGetValue(character, out List<int>? positions))
            {
                positions = [];
                letters[character] = positions;
            }

            positions.Add(bit);
        }

        // The bindings, and the options for Options to read as an opcode line's.
        List<string> options = [tokens[0], tokens[1], formName];
        List<OpcodeFieldBinding> bindings = [];
        HashSet<char> bound = [];
        for (int index = 3; index < tokens.Count; index++)
        {
            string token = tokens[index];
            if (!token.StartsWith('$'))
            {
                options.Add(token);
                continue;
            }

            bindings.Add(Binding(token, number, form, letters, bound, bindings));
        }

        (bool undocumented, byte cycles, byte taken) = Options(options, 3, number);
        for (int field = 0; field < form.FieldCount; field++)
        {
            if (OperandForm.IsPatternField(form.Field(field)) && !bindings.Exists(binding => binding.Field == field))
            {
                throw Error(number, $"Field {field + 1} of form '{formName}' is held in opcode bits; bind it with ${field + 1}=letters.");
            }
        }

        foreach (char letter in letters.Keys)
        {
            if (!bound.Contains(letter))
            {
                throw Error(number, $"No field is bound to the pattern's '{letter}' bits.");
            }
        }

        if (width == MaximumPatternBits && mask >> 8 != 0xFFFF)
        {
            throw Error(number, "A pattern of three bytes must fix the first two.");
        }

        // A pattern's length is in its key, so it never stands for one of another length with the same fixed bits.
        ulong length = width switch
        {
            8 => 1UL << 62,
            MaximumPatternBits => 1UL << 61,
            _ => 0
        };

        ulong key = (1UL << 63) | length | ((ulong)mask << MaximumPatternBits) | value;
        if (!listed.Add((section, key))) { throw Error(number, "The section lists this pattern twice."); }
        bindings.Sort((left, right) => left.Field.CompareTo(right.Field));
        // The set puts the word into bytes once the description's byte order is known.
        int size = width / 8;
        entries[key] = new(value, (byte)size, tokens[1], formName, undocumented)
        {
            Cycles = cycles,
            CyclesTaken = taken,
            Pattern = new(value, mask, [.. bindings], size)
        };
    }

    // $n=letters, or $n=letters:class for an ext field.
    private static OpcodeFieldBinding Binding(
        string token,
        int number,
        OperandForm form,
        Dictionary<char, List<int>> letters,
        HashSet<char> bound,
        List<OpcodeFieldBinding> bindings)
    {
        int equals = token.IndexOf('=');
        if (equals < 2
            || !int.TryParse(token[1..equals], NumberStyles.None, CultureInfo.InvariantCulture, out int field)
            || field < 1
            || field > form.FieldCount)
        {
            throw Error(number, $"Expected '$n=letters', with n a field of form '{form.Name}', not '{token}'.");
        }

        field--;
        OperandFieldKind kind = form.Field(field);
        if (!OperandForm.IsPatternField(kind))
        {
            throw Error(number, $"Field {field + 1} of form '{form.Name}' is not held in opcode bits.");
        }

        if (bindings.Exists(binding => binding.Field == field))
        {
            throw Error(number, $"Field {field + 1} is bound twice.");
        }

        string names = token[(equals + 1)..];
        string? className = null;
        int colon = names.IndexOf(':');
        if (colon >= 0)
        {
            className = names[(colon + 1)..];
            names = names[..colon];
            if (kind != OperandFieldKind.Extended || className.Length == 0)
            {
                throw Error(number, $"Only an ext field names a class, as '${field + 1}=letters:class'.");
            }
        }
        else if (kind == OperandFieldKind.Extended)
        {
            throw Error(number, $"Field {field + 1} is an ext field; name its class, as '${field + 1}=letters:class'.");
        }

        // An ext field can take extension words alone, as an immediate does; the other kinds need bits.
        if (names.Length == 0 && kind != OperandFieldKind.Extended)
        {
            throw Error(number, $"Field {field + 1} needs the letters of its bits.");
        }

        List<byte> shifts = [];
        List<byte> widths = [];
        int previous = -2;
        foreach (char letter in names)
        {
            if (!letters.TryGetValue(letter, out List<int>? positions))
            {
                throw Error(number, $"The pattern has no '{letter}' bits.");
            }

            if (!bound.Add(letter)) { throw Error(number, $"The pattern's '{letter}' bits are bound twice."); }
            foreach (int position in positions)
            {
                // A bit just below the last one extends its run; any other starts a new one.
                if (position == previous - 1)
                {
                    shifts[^1] = (byte)position;
                    widths[^1]++;
                }
                else
                {
                    shifts.Add((byte)position);
                    widths.Add(1);
                }

                previous = position;
            }
        }

        return new(field, [.. shifts], [.. widths], className);
    }
}
