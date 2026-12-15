// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Documentation;
using Retrocore.Hosting;
using System.Globalization;
using System.Text.RegularExpressions;

namespace Retrocore.Debug;

/// <summary>
///  Checks documented <c>Keeps:</c> (and optionally <c>Uses:</c>) contracts when calls return.
/// </summary>
/// <remarks>
///  <para>
///   A call is the JSR (or the 68000's BSR) to a documented routine; it returns when the PC reaches the address after
///   the call with the stack back at its depth, as for call cycle counts. A stack reset abandons the calls it
///   discards. Addresses are the CPU's, up to the 68000's 24 bits.
///  </para>
/// </remarks>
internal sealed partial class DebugContracts
{
    private const int MaximumPending = 256;

    private readonly Func<uint, DebugContract?> _lookup;
    private readonly uint _addressMask;
    private readonly bool _checkChanges;
    private readonly DebugRegisters _registers;
    private readonly IReadOnlyList<string> _used;
    private readonly List<(DebugContract Contract, uint Return, int Stack, DebugFrame Registers, byte[] Memory)>
        _pending = [];

    /// <summary>
    ///  Creates the checker.
    /// </summary>
    /// <param name="lookup">Gets the contract of the routine at an address, or null.</param>
    /// <param name="checkChanges">Whether to report registers changed that <c>Uses:</c> does not list.</param>
    /// <param name="registers">The CPU's registers and flags by name.</param>
    /// <param name="used">The registers <c>Uses:</c> accounts for.</param>
    /// <param name="addressMask">The CPU's addresses: $FFFF, or $FFFFFF for the 68000.</param>
    internal DebugContracts(
        Func<uint, DebugContract?> lookup,
        bool checkChanges,
        DebugRegisters registers,
        IReadOnlyList<string> used,
        uint addressMask = 0xFFFF)
    {
        _addressMask = addressMask;
        _registers = registers;
        _used = used;
        _lookup = lookup;
        _checkChanges = checkChanges;
    }

    /// <summary>
    ///  Forgets pending calls.
    /// </summary>
    internal void Clear() => _pending.Clear();

    /// <summary>
    ///  Gets whether observing an instruction can change anything: it makes a call, or its stack is back where a
    ///  pending call's was. Otherwise <see cref="Observe"/> neither reads the registers nor reports anything.
    /// </summary>
    /// <param name="stack">The stack pointer before the instruction.</param>
    /// <param name="call">Whether the instruction makes a call.</param>
    /// <returns>Whether to observe the instruction.</returns>
    internal bool Observes(int stack, bool call) => call || (_pending.Count != 0 && stack >= _pending[^1].Stack);

    /// <summary>
    ///  Observes an instruction boundary.
    /// </summary>
    /// <param name="registers">The registers before the instruction.</param>
    /// <param name="call">The call the instruction makes, or null.</param>
    /// <param name="peek">Reads memory without side effects.</param>
    /// <returns>The broken promises of a call that returned here, or none.</returns>
    internal IReadOnlyList<string> Observe(
        in DebugFrame registers,
        (uint Target, int Length)? call,
        Func<uint, byte> peek)
    {
        // Most instructions return no call, so they share the empty list rather than each allocating one.
        IReadOnlyList<string> broken = [];
        uint pc = registers.ProgramCounter & _addressMask;
        int stack = registers.StackPointer;
        while (_pending.Count != 0 && stack >= _pending[^1].Stack)
        {
            (DebugContract contract, uint returnAddress, int callStack, DebugFrame entry, byte[] memory) = _pending[^1];
            _pending.RemoveAt(_pending.Count - 1);
            if (stack == callStack && pc == returnAddress)
            {
                if (Compare(contract, entry, registers, memory, peek) is { } found) { broken = found; }
                break;
            }
        }

        if (call is ({ } target, int callLength) && _pending.Count < MaximumPending)
        {
            if (_lookup(target & _addressMask) is { } contract)
            {
                List<byte> memory = [];
                foreach ((_, uint address, int length) in contract.Memory)
                {
                    for (int offset = 0; offset < length; offset++)
                    {
                        memory.Add(peek((uint)((address + offset) & _addressMask)));
                    }
                }

                _pending.Add((contract, (uint)((pc + callLength) & _addressMask), stack, registers, [.. memory]));
            }
        }

        return broken;
    }

    // The promises a call broke, or null when it kept them all, so a kept call allocates nothing.
    private List<string>? Compare(
        DebugContract contract,
        in DebugFrame entry,
        in DebugFrame exit,
        byte[] memory,
        Func<uint, byte> peek)
    {
        List<string>? broken = null;
        void Report(string item, long before, long after) =>
            (broken ??= []).Add(string.Create(
                CultureInfo.InvariantCulture,
                $"{contract.Routine} returned with {item} changed: ${before:X2} at entry, ${after:X2} at return. Its documentation says it keeps {item}."));

        foreach (string register in contract.Registers)
        {
            (long before, long after) = Value(register, entry, exit);
            if (before != after) { Report(register, before, after); }
        }

        int offset = 0;
        foreach ((string name, uint address, int length) in contract.Memory)
        {
            for (int index = 0; index < length; index++)
            {
                byte now = peek((uint)((address + index) & _addressMask));
                if (now != memory[offset + index])
                {
                    Report(length == 1 ? name : $"{name}+{index}", memory[offset + index], now);
                    break;
                }
            }

            offset += length;
        }

        if (!_checkChanges || contract.Changes is not { } changes) { return broken; }
        foreach (string register in _used)
        {
            if (changes.Contains(register) || contract.Registers.Contains(register)) { continue; }
            (long before, long after) = Value(register, entry, exit);
            if (before != after)
            {
                (broken ??= []).Add(string.Create(
                    CultureInfo.InvariantCulture,
                    $"{contract.Routine} changed {register} (${before:X2} to ${after:X2}), which its documentation does not list."));
            }
        }

        return broken;
    }

    private (long Before, long After) Value(string register, in DebugFrame entry, in DebugFrame exit) =>
        (_registers.Kept(entry, register) ?? 0, _registers.Kept(exit, register) ?? 0);

    /// <summary>
    ///  Builds the contracts of every documented routine in a module.
    /// </summary>
    /// <param name="resolver">The module's documentation resolver.</param>
    /// <param name="model">The launched model, such as <c>Enhanced</c>, for model-specific sections.</param>
    /// <param name="registers">The CPU's registers and flags, which a <c>Keeps:</c> item may name.</param>
    /// <param name="symbol">
    ///  The module's value of a symbol, or null when it does not define it, for sections under conditions such as
    ///  <c>MODEL = 1</c>.
    /// </param>
    /// <param name="addressMask">The CPU's addresses: $FFFF, or $FFFFFF for the 68000.</param>
    /// <returns>Contracts by routine and entry address.</returns>
    internal static Dictionary<uint, DebugContract> Build(
        DocumentationResolver resolver,
        string model,
        DebugRegisters registers,
        Func<string, long?>? symbol = null,
        uint addressMask = 0xFFFF)
    {
        Dictionary<uint, DebugContract> contracts = [];
        uint At(long value) => (uint)value & addressMask;
        DocumentationSet set = resolver.Current;

        // Each routine's contract at its start first, then entries' keeps clauses, then other entries' contracts,
        // each where nothing came before, in source order.
        List<(uint At, DebugContract Contract)> entered = [];
        List<(uint At, DebugContract Contract)> plain = [];
        foreach (DocumentationTopic documented in set.Topics)
        {
            if (documented.Kind != DocumentationKind.Routine || documented.Value is not { } value) { continue; }
            DocumentationTopic topic = resolver.Effective(documented);
            bool Applies(DocumentationSection section) => DocumentationResolver.Applies(section.Condition, model, symbol);

            (List<string> kept, List<(string, uint, int)> memory) = Kept(
                topic.SectionsNamed("Keeps").Where(Applies).SelectMany(section => section.Items).Select(WithoutNote));

            HashSet<string>? changes = null;
            if (topic.SectionsNamed("Uses").Any(Applies))
            {
                changes = [with(StringComparer.OrdinalIgnoreCase)];
                IEnumerable<string> uses = topic.SectionsNamed("Uses").Where(Applies).SelectMany(section => section.Items).Select(WithoutNote);
                changes.UnionWith(uses.SelectMany(Each));
                foreach (DocumentationEntry entry in topic.SectionsNamed("Out").Where(Applies).SelectMany(section => section.Entries))
                {
                    string[] parts = entry.Name.Split(['/', ','], StringSplitOptions.RemoveEmptyEntries);
                    changes.UnionWith(parts.Select(part => part.Trim()).SelectMany(Each));
                }
            }

            // An Entry: whose meaning ends in "; keeps ..." promises that instead, and no Uses:, at a call there,
            // unless the label is a routine of its own with a contract; a label at the same address takes the clause
            // too.
            Dictionary<uint, IReadOnlyList<string>> clauses = [];
            foreach (DocumentationEntry entry in topic.SectionsNamed("Entry").Where(Applies).SelectMany(section => section.Entries))
            {
                string label = set.EntrySymbol(documented, entry.Name);
                if (entry.Keeps is { } keeps
                    && set.Symbols.TryGetValue(label, out long at)
                    && At(at) != At(value)
                    && !(set.Find(label) is { } found && resolver.Effective(found).HasContract(Applies)))
                {
                    clauses.TryAdd(At(at), keeps);
                }
            }

            foreach ((uint at, IReadOnlyList<string> keeps) in clauses)
            {
                (List<string> entryKept, List<(string, uint, int)> entryMemory) = Kept(keeps);
                entered.Add((at, new(topic.Name, entryKept, entryMemory, Changes: null)));
            }

            // Another entry takes the routine's contract where the label has no comment of its own. A routine that
            // documents Keeps: or Uses: holds its addresses even where they name nothing checked, as the analysis does.
            DebugContract? routine = null;
            if (topic.HasContract(Applies))
            {
                routine = new(topic.Name, kept, memory, changes);
                contracts.TryAdd(At(value), routine);
            }

            foreach (string label in topic.EntryLabels.Select(entry => set.EntrySymbol(documented, entry)))
            {
                if (routine is not null
                    && set.Symbols.TryGetValue(label, out long entry)
                    && At(entry) != At(value)
                    && !clauses.ContainsKey(At(entry))
                    && set.Find(label) is null)
                {
                    plain.Add((At(entry), routine));
                }
            }
        }

        // A clause that keeps nothing holds its address, so no other contract is checked there, but checks nothing.
        foreach ((uint at, DebugContract contract) in entered.Concat(plain)) { contracts.TryAdd(at, contract); }
        foreach ((uint at, DebugContract contract) in contracts.ToArray())
        {
            if (contract.Registers.Count == 0 && contract.Memory.Count == 0 && contract.Changes is null)
            {
                contracts.Remove(at);
            }
        }

        return contracts;

        // The registers, flags and memory a Keeps: list names.
        (List<string> Kept, List<(string, uint, int)> Memory) Kept(IEnumerable<string> items)
        {
            List<string> kept = [];
            List<(string, uint, int)> memory = [];
            foreach (string item in items)
            {
                string upper = item.ToUpperInvariant();
                if (registers.Knows(upper))
                {
                    // Registers read in capitals; flags keep their words, as in "kept carry".
                    kept.Add(registers.IndexOf(item) >= 0 ? upper : item.ToLowerInvariant());
                }
                else if (RegisterRange(upper) is { } range && range.All(registers.Knows))
                {
                    // A 68000 range of registers, such as d0-d2, keeps each.
                    kept.AddRange(range);
                }
                else if (Memory(set, item, addressMask) is { } location)
                {
                    memory.Add((item, location.Address, location.Length));
                }
            }

            return (kept, memory);
        }
    }

    // A kept memory item: a symbol, symbol+n, or a range symbol..symbol+n.
    // A Uses or Keeps item without the note in parentheses that may follow it: "Y (for a sound channel)" is Y, as
    // the documentation check reads it.
    private static string WithoutNote(string item)
    {
        int note = item.IndexOf(" (", StringComparison.Ordinal);
        return note > 0 && item.EndsWith(')') ? item[..note] : item;
    }

    private static (uint Address, int Length)? Memory(DocumentationSet set, string item, uint addressMask)
    {
        string[] range = item.Split("..");
        if (Address(set, range[0]) is not { } start) { return null; }
        if (range.Length == 1) { return ((uint)start & addressMask, 1); }
        if (Address(set, range[1]) is not { } end || end < start) { return null; }
        return ((uint)start & addressMask, (int)(end - start + 1));
    }

    // A Uses: or Out: name, or each register of a range such as d0-d2 in it.
    private static IEnumerable<string> Each(string name) => RegisterRange(name.ToUpperInvariant()) ?? [name];

    // The registers a range such as D0-D2 or A1-A4 names, in capitals, or null when the item is no such range.
    private static List<string>? RegisterRange(string item)
    {
        Match match = RangePattern().Match(item);
        if (!match.Success) { return null; }
        string bank = match.Groups["bank"].Value;
        int first = int.Parse(match.Groups["first"].Value, CultureInfo.InvariantCulture);
        int last = int.Parse(match.Groups["last"].Value, CultureInfo.InvariantCulture);
        return first < last ? [.. Enumerable.Range(first, last - first + 1).Select(number => $"{bank}{number}")] : null;
    }

    [GeneratedRegex(@"^(?<bank>[A-Z]+)(?<first>[0-9])-\k<bank>(?<last>[0-9])$")]
    private static partial Regex RangePattern();

    private static long? Address(DocumentationSet set, string text)
    {
        string[] parts = text.Split('+');
        if (!set.Symbols.TryGetValue(parts[0].Trim(), out long value)) { return null; }
        for (int index = 1; index < parts.Length; index++)
        {
            string number = parts[index].Trim();
            bool hex = number.StartsWith('$');
            NumberStyles style = hex ? NumberStyles.HexNumber : NumberStyles.Integer;
            if (!long.TryParse(hex ? number[1..] : number, style, CultureInfo.InvariantCulture, out long add))
            {
                return null;
            }

            value += add;
        }

        return value;
    }
}
