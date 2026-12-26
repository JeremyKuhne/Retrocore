// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Basic;

// Locomotive BASIC's variables and arrays: lists, one for each first letter of a variable's name, one for functions and one
// for each type of array. A list's head and each link is the next entry's place after the byte before the variables or
// the arrays, or 0. An entry is its link, its name, whose last letter has bit 7 set, a byte for its type and its value.
public sealed partial class BasicVariables
{
    private const byte LocomotiveFunctionType = 0x40;
    private const byte LocomotiveTypeMask = 0x07;

    // The bit that capitals don't have, nor any character of a name in an entry.
    private const int LocomotiveCase = 0x20;

    // A FOR of integers and one of reals, each with its size as its last byte.
    private const byte LocomotiveIntegerLoop = 0x10;
    private const byte LocomotiveRealLoop = 0x16;

    // Before a string is its length, in a word, in BASIC 1.1.
    private const int LocomotiveStringHeader = 2;

    private const int LocomotiveStackSize = 0x200;
    private const int LocomotiveNameLength = 40;

    private const string LocomotiveNoRoom = "Memory full: there is no room for the variable.";

    private LocomotiveBasicDialect? Locomotive => _dialect as LocomotiveBasicDialect;

    private LocomotiveLayout LocomotiveLayout => (Locomotive ?? throw new InvalidOperationException()).Layout;

    // The entries of one list: where each is, its name, its type and what comes after that.
    private List<(int Address, string Name, byte Type, int Data)> LocomotiveEntries(int list, int area, int end)
    {
        List<(int, string, byte, int)> entries = [];
        int origin = Word(area) - 1;
        int limit = Word(end);
        HashSet<int> seen = [];

        // A link that leads outside, or back, ends the list.
        for (int link = Word(list); link != 0 && seen.Add(link); link = Word(origin + link))
        {
            int at = origin + link;
            int data = at + 2;
            bool last = false;
            for (; data < limit && !last; data++) { last = (_memory.Read(data) & High) != 0; }

            if (data >= limit) { break; }
            string name = string.Create(data - at - 2, at + 2, (span, first) =>
            {
                for (int index = 0; index < span.Length; index++)
                {
                    // The ROM makes capitals of all of a name by clearing bit 5, also of its digits and points.
                    int letter = _memory.Read(first + index) & ~High;
                    span[index] = (char)(letter < ' ' ? letter | LocomotiveCase : letter);
                }
            });

            entries.Add((at, name, _memory.Read(data), data + 1));
        }

        return entries;
    }

    private static BasicVariableKind? LocomotiveKind(int type) => type switch
    {
        2 => BasicVariableKind.Integer,
        3 => BasicVariableKind.String,
        LocomotiveNumber.Size => BasicVariableKind.Real,
        _ => null
    };

    // The variables and functions, in the order BASIC made them.
    private List<BasicVariable> LocomotiveSimple()
    {
        LocomotiveLayout layout = LocomotiveLayout;
        List<BasicVariable> variables = [];
        for (int list = layout.VariableLists; list <= layout.FunctionList; list += 2)
        {
            foreach ((int address, string name, byte type, int data) in LocomotiveEntries(list, layout.Variables, layout.Arrays))
            {
                if (LocomotiveKind((type & LocomotiveTypeMask) + 1) is not { } kind) { continue; }
                bool function = (type & LocomotiveFunctionType) != 0;
                string full = LocomotiveName(name, kind);
                variables.Add(new(function ? $"FN{full}" : full, function ? BasicVariableKind.Function : kind, address, data));
            }
        }

        variables.Sort((left, right) => left.Address.CompareTo(right.Address));
        return variables;
    }

    private List<BasicArray> LocomotiveArrays()
    {
        LocomotiveLayout layout = LocomotiveLayout;
        List<BasicArray> arrays = [];
        for (int list = layout.ArrayLists; list < layout.DefaultTypes; list += 2)
        {
            foreach ((int address, string name, byte type, int data) in LocomotiveEntries(list, layout.Arrays, layout.FreeStart))
            {
                if (LocomotiveKind((type & LocomotiveTypeMask) + 1) is not { } kind) { continue; }

                // After the type come the size of the rest, the count of dimensions and the elements in each, the last
                // subscript's first.
                int[] dimensions = new int[_memory.Read(data + 2)];
                for (int index = 0; index < dimensions.Length; index++)
                {
                    dimensions[^(index + 1)] = Word(data + 3 + (2 * index));
                }

                arrays.Add(new(
                    LocomotiveName(name, kind),
                    kind,
                    address,
                    dimensions,
                    data + 3 + (2 * dimensions.Length),
                    ValueSize(kind)));
            }
        }

        arrays.Sort((left, right) => left.Address.CompareTo(right.Address));
        return arrays;
    }

    // A name with its type's sign, but for a real whose letter has that type without one.
    private string LocomotiveName(string letters, BasicVariableKind kind) => kind switch
    {
        BasicVariableKind.Integer => letters + "%",
        BasicVariableKind.String => letters + "$",
        _ => LocomotiveDefault(letters[0]) == BasicVariableKind.Real ? letters : letters + "!"
    };

    /// <summary>
    ///  Gets the type that Locomotive BASIC's DEFINT and the others give the names that start with a letter.
    /// </summary>
    /// <param name="letter">The letter, in upper case.</param>
    /// <returns>The kind.</returns>
    internal BasicVariableKind LocomotiveDefault(char letter) => char.IsAsciiLetterUpper(letter)
        ? LocomotiveKind(_memory.Read(LocomotiveLayout.DefaultTypes + letter - 'A')) ?? BasicVariableKind.Real
        : BasicVariableKind.Real;

    // A name as a program writes it, as the entries have it.
    private (string Name, BasicVariableKind Kind) LocomotiveParse(string name)
    {
        string upper = name.Trim().ToUpperInvariant();
        string letters = upper.TrimEnd('!', '%', '$');
        if (letters.Length == 0
            || upper.Length > letters.Length + 1
            || !char.IsAsciiLetter(letters[0])
            || !letters.All(character => LocomotiveBasicDialect.IsNameCharacter(character)))
        {
            throw new ArgumentException($"'{name}' {BadName}");
        }

        BasicVariableKind kind = upper[^1] switch
        {
            '%' => BasicVariableKind.Integer,
            '$' => BasicVariableKind.String,
            '!' => BasicVariableKind.Real,
            _ => LocomotiveDefault(letters[0])
        };

        return (LocomotiveName(letters, kind), kind);
    }

    private BasicVariable? LocomotiveFind(string name)
    {
        string full = LocomotiveParse(name).Name;
        return Simple().FirstOrDefault(variable => variable.Name == full && variable.Kind != BasicVariableKind.Function);
    }

    private BasicArray? LocomotiveFindArray(string name)
    {
        string full = LocomotiveParse(name.TrimEnd('(', '[')).Name;
        return Arrays().FirstOrDefault(array => array.Name == full);
    }

    /// <summary>
    ///  Finds where a function of Locomotive BASIC is defined.
    /// </summary>
    /// <param name="name">The function's name, without FN.</param>
    /// <returns>The address of what comes after the name in its DEF FN, or 0 if the program hasn't run one.</returns>
    internal int LocomotiveDefinition(string name)
    {
        string full = $"FN{LocomotiveParse(name).Name}";
        BasicVariable? function = Simple().FirstOrDefault(
            variable => variable.Name == full && variable.Kind == BasicVariableKind.Function);

        return function is null ? 0 : Word(function.ValueAddress);
    }

    private BasicValue LocomotiveRead(BasicVariableKind kind, int address)
    {
        switch (kind)
        {
            case BasicVariableKind.Function:
                return new(0);
            case BasicVariableKind.Integer:
                return new((short)Word(address));
            case BasicVariableKind.String:
                return BasicValue.Of(LocomotiveBytes(Word(address + 1), _memory.Read(address)));
            default:
                return new(LocomotiveNumber.Read(LocomotiveBytes(address, LocomotiveNumber.Size)).Value);
        }
    }

    private byte[] LocomotiveBytes(int address, int length)
    {
        byte[] bytes = new byte[length];
        for (int index = 0; index < length; index++) { bytes[index] = _memory.Read((address + index) & 0xFFFF); }
        return bytes;
    }

    private void LocomotiveWrite(BasicVariableKind kind, int address, BasicValue value)
    {
        switch (kind)
        {
            case BasicVariableKind.Function:
                throw new ArgumentException("A function's value cannot be set.");
            case BasicVariableKind.Integer:
                double rounded = Math.Round(value.Number, MidpointRounding.AwayFromZero);
                if (rounded is < short.MinValue or > short.MaxValue)
                {
                    throw new OverflowException("Overflow: integers are -32768 to 32767.");
                }

                BasicProgram.WriteWord(_memory, address, (ushort)(short)rounded);
                break;
            case BasicVariableKind.String:
                LocomotiveWriteString(address, value.Text ?? []);
                break;
            default:
                Store(address, LocomotiveNumber.FromDouble(value.Number).ToBytes());
                break;
        }
    }

    // Puts a string under the others, as the ROM does. The one it replaces stays until BASIC next collects the strings.
    private void LocomotiveWriteString(int address, byte[] text)
    {
        if (text.Length > byte.MaxValue)
        {
            throw new OverflowException("String too long: a string holds at most 255 characters.");
        }

        if (text.Length == 0)
        {
            Store(address, [0, 0, 0]);
            return;
        }

        int header = _dialect == LocomotiveBasicDialect.Version10 ? 0 : LocomotiveStringHeader;
        int bottom = Word(LocomotiveLayout.StringBottom) - text.Length - header;
        if (bottom < Word(LocomotiveLayout.FreeStart))
        {
            throw new InvalidOperationException("String space full: there is no room for the string.");
        }

        int place = bottom + 1 + header;
        if (header != 0) { BasicProgram.WriteWord(_memory, bottom + 1, text.Length); }

        Store(place, text);
        BasicProgram.WriteWord(_memory, LocomotiveLayout.StringBottom, bottom);
        Store(address, [(byte)text.Length, (byte)place, (byte)(place >> 8)]);
    }

    // Makes a variable after the others and moves the arrays up, as the first use of its name does. It becomes the first
    // of its letter's list.
    private BasicVariable LocomotiveCreate(string name)
    {
        LocomotiveLayout layout = LocomotiveLayout;
        (string full, BasicVariableKind kind) = LocomotiveParse(name);
        string letters = full.TrimEnd('!', '%', '$');
        if (letters.Length > LocomotiveNameLength) { throw new ArgumentException($"'{name}' {BadName}"); }
        int size = ValueSize(kind);
        int list = layout.VariableLists + (2 * (letters[0] - 'A'));
        byte[] entry = new byte[2 + letters.Length + 1 + size];
        entry[0] = _memory.Read(list);
        entry[1] = _memory.Read(list + 1);
        for (int index = 0; index < letters.Length; index++)
        {
            entry[2 + index] = (byte)(letters[index] & ~LocomotiveCase);
        }

        entry[1 + letters.Length] |= High;
        entry[2 + letters.Length] = (byte)(size - 1);

        int place = Word(layout.Arrays);
        int end = Word(layout.FreeStart);
        if (end + entry.Length > Word(layout.StringBottom)) { throw new InvalidOperationException(LocomotiveNoRoom); }
        byte[] arrays = LocomotiveBytes(place, end - place);
        Store(place + entry.Length, arrays);
        Store(place, entry);
        BasicProgram.WriteWord(_memory, layout.Arrays, place + entry.Length);
        BasicProgram.WriteWord(_memory, layout.FreeStart, end + entry.Length);
        BasicProgram.WriteWord(_memory, list, place - (Word(layout.Variables) - 1));
        return new(full, kind, place, place + entry.Length - size);
    }

    // The FOR loops, the first one started first.
    private List<BasicLoop> LocomotiveLoops()
    {
        List<BasicLoop> loops = [];
        foreach ((int at, int size) in LocomotiveStack(Locomotive ?? throw new InvalidOperationException(), _stack))
        {
            if (size is not (LocomotiveIntegerLoop or LocomotiveRealLoop)) { continue; }

            // The variable's value, the limit, the step, its sign, where FOR goes on, and its line.
            BasicVariableKind kind = size == LocomotiveIntegerLoop ? BasicVariableKind.Integer : BasicVariableKind.Real;
            int bytes = ValueSize(kind);
            int line = Word(at + 5 + (2 * bytes));
            loops.Add(new(
                Word(at),
                LocomotiveRead(kind, at + 2 + bytes).Number,
                LocomotiveRead(kind, at + 2).Number,
                line == 0 ? 0 : Word(line)));
        }

        return loops;
    }

    /// <summary>
    ///  Gets the entries of Locomotive BASIC's stack: loops and subroutines, the first one started first.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Each entry's last byte is its size, and below the first is a zero. A statement that is being worked out can have
    ///   other things above them, and the ROM doesn't keep where they start in every version, so this goes down from the
    ///   highest place from which the sizes lead to the zero.
    ///  </para>
    /// </remarks>
    /// <param name="dialect">The interpreter.</param>
    /// <param name="memory">The memory.</param>
    /// <returns>Each entry's address and size.</returns>
    internal static List<(int Address, int Size)> LocomotiveStack(LocomotiveBasicDialect dialect, IBasicMemory memory)
    {
        LocomotiveLayout layout = dialect.Layout;
        int bottom = layout.Stack + 1;
        int top = Math.Min(BasicProgram.Word(memory, layout.StackPointer), BasicProgram.Word(memory, layout.StatementStack));
        if (top > layout.Stack + LocomotiveStackSize) { return []; }
        for (int from = top; from > bottom; from--)
        {
            List<(int, int)> entries = [];
            int at = from;
            while (at > bottom)
            {
                byte size = memory.Read(at - 1);
                if (size is not (0x06 or 0x07 or LocomotiveIntegerLoop or LocomotiveRealLoop)) { break; }
                at -= size;
                entries.Add((at, size));
            }

            if (at != bottom) { continue; }
            entries.Reverse();
            return entries;
        }

        return [];
    }
}
