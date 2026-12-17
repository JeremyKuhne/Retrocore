// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Alto;

public sealed partial class AltoMicroassembler
{
    // $name$Lw1,w2,w3; $name$Rn; $name$Mb:v; $name$n;
    private void Declaration(string file, int line, string statement)
    {
        int end = statement.IndexOf('$', 1);
        if (end < 2 || end == statement.Length - 1)
        {
            Error(file, line, $"'{statement}' is not a declaration.");
            return;
        }

        string name = statement[1..end];
        string value = statement[(end + 1)..];
        if (_symbols.ContainsKey(name))
        {
            Error(file, line, $"'{name}' is already defined.");
            return;
        }

        switch (char.ToUpperInvariant(value[0]))
        {
            case 'L':
                string[] words = value[1..].Split(',');
                if (words.Length != 3
                    || !TryOctal(words[0], out int word1)
                    || !TryOctal(words[1], out int word2)
                    || !TryOctal(words[2], out int attributes)
                    || (word1 | word2 | attributes) > 0xFFFF)
                {
                    Error(file, line, $"'{value}' is not three octal words.");
                    return;
                }

                _symbols[name] = new Symbol(word1, word2, attributes);
                break;
            case 'R':
                if (!TryOctal(value[1..], out int register) || register >= 0x40)
                {
                    Error(file, line, $"'{value}' is not an R register from 0 to 77B.");
                    return;
                }

                _symbols[name] = new Symbol(
                    (TypeRDestination << 10) | register,
                    (TypeRSource << 10) | register,
                    RequiresBus | RequiresAlu | DefinesBus);

                break;
            case 'M':
                string[] parts = value[1..].Split(':');
                if (parts.Length != 2
                    || !TryOctal(parts[0], out int busSource)
                    || busSource is < 4 or > 7
                    || !TryOctal(parts[1], out int mask)
                    || mask > 0xFFFF)
                {
                    Error(file, line, $"'{value}' is not a bus source from 4 to 7 and a 16-bit value.");
                    return;
                }

                int maskAddress = MaskConstant(busSource, (ushort)mask);
                if (maskAddress < 0)
                {
                    Error(file, line, $"The constant memory has no free location for bus source {busSource}.");
                    return;
                }

                _symbols[name] = new Symbol(0, (TypeMaskConstant << 10) | maskAddress, ConstantAttributes);
                break;
            default:
                if (!TryOctal(value, out int constant) || constant > 0xFFFF)
                {
                    Error(file, line, $"'{value}' is not a 16-bit octal constant.");
                    return;
                }

                int address = Constant((ushort)constant);
                if (address < 0)
                {
                    Error(file, line, "The constant memory is full.");
                    return;
                }

                _symbols[name] = new Symbol(0, (TypeConstant << 10) | address, ConstantAttributes);
                break;
        }
    }

    private const int ConstantAttributes = RequiresL | RequiresBus | RequiresAlu | DefinesBus;

    // A constant goes to the first location that is free or already holds its value, searching up from 0; a mask
    // constant above the first free location isn't found.
    private int Constant(ushort value)
    {
        for (int address = 0; address < _constants.Length; address++)
        {
            if (!_constantsUsed[address])
            {
                SetConstant(address, value);
                return address;
            }

            if (_constants[address] == value)
            {
                return address;
            }
        }

        return -1;
    }

    // A mask constant searches the same way among the locations whose BS is its bus source.
    private int MaskConstant(int busSource, ushort value)
    {
        for (int address = busSource; address < _constants.Length; address += 8)
        {
            if (!_constantsUsed[address])
            {
                SetConstant(address, value);
                return address;
            }

            if (_constants[address] == value)
            {
                return address;
            }
        }

        return -1;
    }

    private void SetConstant(int address, ushort value)
    {
        _constants[address] = value;
        _constantsUsed[address] = true;
    }

    // !n,k,names: the lowest block of k locations whose last address ANDed with n is n.
    private void Predefinition(string file, int line, string text)
    {
        string[] parts = text.Split(',');
        if (parts.Length < 2
            || !TryOctal(parts[0], out int mask)
            || !TryOctal(parts[1], out int count)
            || count is < 1 or > Words)
        {
            Error(file, line, $"'!{text}' is not a predefinition.");
            return;
        }

        List<string> names = Names(parts.AsSpan(2));
        if (names.Count > count)
        {
            Error(file, line, $"{names.Count} names for a block of {count}.");
            names.RemoveRange(count, names.Count - count);
        }

        for (int start = 0; start + count <= Words; start++)
        {
            if (((start + count - 1) & mask) == mask && Free(count, index => start + index))
            {
                Reserve(file, line, names, index => start + index);
                return;
            }
        }

        Error(file, line, $"There is no free block of {count} for '!{text}'.");
    }

    // %mask2,mask1,init,names: the lowest P with P AND mask1 = init where every place up to the last name is free,
    // the names at P ORed with the successive values of mask2's bits that P leaves 0.
    private void MaskedPredefinition(string file, int line, string text)
    {
        string[] parts = text.Split(',');
        if (parts.Length < 3
            || !TryOctal(parts[0], out int step)
            || !TryOctal(parts[1], out int mask)
            || !TryOctal(parts[2], out int initial)
            || step >= Words
            || mask >= Words
            || initial >= Words)
        {
            Error(file, line, $"'%{text}' is not a predefinition.");
            return;
        }

        List<string> names = Names(parts.AsSpan(3));
        int positions = Positions(step & ~(initial & mask));
        if (names.Count > positions)
        {
            Error(file, line, $"{names.Count} names for {positions} places.");
            names.RemoveRange(positions, names.Count - positions);
        }

        for (int start = 0; start < Words; start++)
        {
            if ((start & mask) == initial
                && Positions(step & ~start) >= names.Count
                && Free(names.Count, index => Deposit(start, step, index)))
            {
                Reserve(file, line, names, index => Deposit(start, step, index));
                return;
            }
        }

        Error(file, line, $"There is no free place for '%{text}'.");
    }

    // How many places the bits of step give.
    private static int Positions(int step) => 1 << System.Numerics.BitOperations.PopCount((uint)step);

    // start ORed with index's bits spread over the bits of step that are 0 in start, low bit to low bit.
    private static int Deposit(int start, int step, int index)
    {
        int address = start;
        for (int bit = 1; bit < Words && index != 0; bit <<= 1)
        {
            if ((step & ~start & bit) != 0)
            {
                if ((index & 1) != 0)
                {
                    address |= bit;
                }

                index >>= 1;
            }
        }

        return address;
    }

    private static List<string> Names(ReadOnlySpan<string> parts)
    {
        List<string> names = [.. parts];
        while (names.Count > 0 && names[^1].Length == 0)
        {
            names.RemoveAt(names.Count - 1);
        }

        return names;
    }

    // Whether a block's places are all free, named or not.
    private bool Free(int count, Func<int, int> address)
    {
        for (int index = 0; index < count; index++)
        {
            if (_slots[address(index)] != Slot.Free)
            {
                return false;
            }
        }

        return true;
    }

    private void Reserve(string file, int line, List<string> names, Func<int, int> address)
    {
        for (int index = 0; index < names.Count; index++)
        {
            string name = names[index];
            if (name.Length == 0)
            {
                continue;
            }

            if (!_mentioned.Add(name))
            {
                Error(file, line, $"'{name}' is already used or predefined.");
                continue;
            }

            _reserved[name] = address(index);
            _slots[address(index)] = Slot.Reserved;
        }
    }
}
