// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Alto;

public sealed partial class AltoMicroassembler
{
    private void Executable(string file, int line, string statement, string written)
    {
        statement = statement.Replace("<-", "_", StringComparison.Ordinal).Replace('←', '_');

        // Labels come first, each ending at a colon; a goto clause starts with one.
        List<string> labels = [];
        int colon;
        while ((colon = statement.IndexOf(':')) > 0 && IsLabel(statement[..colon]))
        {
            labels.Add(statement[..colon]);
            statement = statement[(colon + 1)..];
        }

        int address = Place(file, line, labels);
        if (address < 0)
        {
            return;
        }

        if (_previous >= 0)
        {
            ResolveFallThrough(address);
        }

        Fields fields = new(this, file, line);
        if (statement.Length > 0)
        {
            foreach (string clause in statement.Split(','))
            {
                fields.Clause(clause);
            }
        }

        _microcode[address] = fields.Finish();
        _sources[address] = new AltoMicroassemblySource(file, line, written);
        if (fields.Goto is { } target)
        {
            _mentioned.Add(target);
            _pending.Add(new Pending(address, target, file, line));
            _previous = -1;
        }
        else
        {
            // NEXT is the next statement's address, once that is placed.
            _pending.Add(new Pending(address, Label: null, file, line));
            _previous = _pending.Count - 1;
        }
    }

    private static bool IsLabel(string text)
    {
        foreach (char c in text)
        {
            if (c is ',' or '_' or '←' or '<')
            {
                return false;
            }
        }

        return true;
    }

    private int Place(string file, int line, List<string> labels)
    {
        int address = -1;
        foreach (string label in labels)
        {
            if (_labels.ContainsKey(label))
            {
                Error(file, line, $"'{label}' is already a label.");
                continue;
            }

            if (_reserved.TryGetValue(label, out int reserved))
            {
                if (address >= 0 && address != reserved)
                {
                    Error(file, line, $"'{label}' is predefined at {Convert.ToString(reserved, 8)}B.");
                    continue;
                }

                address = reserved;
            }
        }

        if (address < 0)
        {
            address = Array.IndexOf(_slots, Slot.Free);
            if (address < 0)
            {
                Error(file, line, "The microcode memory is full.");
                return -1;
            }
        }
        else if (_slots[address] == Slot.Used)
        {
            Error(file, line, $"{Convert.ToString(address, 8)}B already holds a statement.");
            return -1;
        }

        _slots[address] = Slot.Used;
        foreach (string label in labels)
        {
            _mentioned.Add(label);
            _labels.TryAdd(label, address);
        }

        return address;
    }

    private void ResolveFallThrough(int address)
    {
        _microcode[_pending[_previous].Address] |= (uint)address;
        _pending.RemoveAt(_previous);
        _previous = -1;
    }

    private void Finish()
    {
        foreach (Pending pending in _pending)
        {
            if (pending.Label is null)
            {
                Error(pending.File, pending.Line, "The last statement has no goto and no statement follows it.");
                continue;
            }

            if (_labels.TryGetValue(pending.Label, out int target) || _reserved.TryGetValue(pending.Label, out target))
            {
                _microcode[pending.Address] |= (uint)target;
            }
            else if (_symbols.TryGetValue(pending.Label, out Symbol symbol) && symbol.Word1 >> 10 == TypeAddress)
            {
                _microcode[pending.Address] |= (uint)(symbol.Word1 & (Words - 1));
            }
            else
            {
                Error(pending.File, pending.Line, $"'{pending.Label}' is not a label.");
            }
        }
    }

    private bool TryGetSymbol(string name, out Symbol symbol) => _symbols.TryGetValue(name, out symbol);
}
