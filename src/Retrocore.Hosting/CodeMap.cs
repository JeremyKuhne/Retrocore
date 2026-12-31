// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Isa;

namespace Retrocore.Hosting;

/// <summary>
///  Tells a program's instructions from its data by following it from where it starts.
/// </summary>
/// <remarks>
///  <para>
///   <see cref="AnalysisEngine"/> follows the calls, jumps and branches. Two more things lead to code: a table of
///   addresses in bytes that nothing gets to, and bytes after code or data that read as a routine and either call or
///   jump to one that is known or branch within themselves. What is left is data where the program reads or writes it, or where it is
///   text or one byte over and over, and is otherwise <see cref="CodeKind.Unsure"/>.
///  </para>
///  <para>
///   All of a program is unsure when it has nothing to follow: it doesn't say where it starts and its first byte doesn't
///   read as a routine, or it is too long or loads past the end of memory.
///  </para>
/// </remarks>
internal sealed class CodeMap
{
    // A longer program is not followed, as it is again after each edit.
    private const int LongestFollowed = 0x4_0000;

    // How many times what is found can lead to more.
    private const int Rounds = 8;

    // In addresses, characters, bytes and instructions, the fewest that are more than chance. Text with its top bits set
    // needs more, as many of the 6502's instructions have them. A routine's fewest also counts its bytes.
    private const int ShortestTable = 4;
    private const int ShortestText = 6;
    private const int ShortestHighText = 8;
    private const int ShortestFill = 6;
    private const int ShortestRoutine = 4;
    private const int LongestText = 256;

    // What is not yet at its end after this many instructions is taken for none.
    private const int LongestRoutine = 400;

    // How many branches within a routine say that it is one: twice as many where nearly any byte is an instruction.
    private const int FewestBranches = 2;

    private readonly byte[] _bytes;
    private readonly int _address;
    private readonly InstructionSet _set;
    private readonly int _unit;
    private readonly bool _isSparse;
    private readonly bool _hasTraps;
    private readonly CodeKind[] _kinds;
    private readonly bool[] _starts;
    private readonly IReadOnlyCollection<int> _marks;

    private CodeMap(byte[] bytes, int address, InstructionSet set, int unit, IReadOnlyCollection<int> marks)
    {
        _bytes = bytes;
        _address = address;
        _set = set;
        _unit = unit;
        _marks = marks;

        // Data soon has a byte that is no instruction of the first 6502's, two fifths of whose are undocumented.
        _isSparse = set.Name == "Mos6502";

        // The 68000's.
        _hasTraps = unit == 2 && set.AddressBits > 16;
        _kinds = new CodeKind[bytes.Length];
        _starts = new bool[bytes.Length];
    }

    /// <summary>
    ///  Gets what a byte is.
    /// </summary>
    /// <param name="at">Its place in the bytes.</param>
    /// <returns>Its kind.</returns>
    internal CodeKind this[int at] => _kinds[at];

    /// <summary>
    ///  Tells whether an instruction that the program gets to starts at a place.
    /// </summary>
    /// <param name="at">The place in the bytes.</param>
    /// <returns>Whether one does.</returns>
    internal bool IsStart(int at) => _starts[at];

    /// <summary>
    ///  Gets the places in the bytes that the program reads or writes.
    /// </summary>
    internal HashSet<int> Used { get; } = [];

    /// <summary>
    ///  Follows a program.
    /// </summary>
    /// <param name="bytes">Its bytes, which load one after another.</param>
    /// <param name="address">The address that the first loads at.</param>
    /// <param name="set">The processor's instructions.</param>
    /// <param name="unit">How many bytes an instruction's length is a multiple of.</param>
    /// <param name="entry">The place in the bytes where the program starts, or null when nothing says.</param>
    /// <param name="marks">The places where instructions are known to start.</param>
    /// <returns>What each byte is.</returns>
    internal static CodeMap Of(byte[] bytes, int address, InstructionSet set, int unit, int? entry, IReadOnlyCollection<int> marks)
    {
        CodeMap map = new(bytes, address, set, unit, marks);
        bool fits = address >= 0 && address + (long)bytes.Length <= 1L << set.PcWrapBits;
        if (bytes.Length is 0 or > LongestFollowed || !fits) { return map; }

        // A program that says nothing of where it starts does so at its first byte, when that reads as instructions.
        if (entry is null && map.Routine(0) > 0) { entry = 0; }

        // No instruction starts between its processor's units.
        List<int> sure = [.. entry is { } first ? [first] : Array.Empty<int>(), .. marks.Where(mark => mark != entry).OrderDescending()];
        sure.RemoveAll(start => start % unit != 0);
        if (sure.Count == 0) { return map; }
        HashSet<int> tabled = [];
        HashSet<int> called = [];

        // The routines that nothing is seen to call, by where they start, with their lengths.
        Dictionary<int, int> guesses = [];
        HashSet<int> wrong = [];
        for (int round = 0; round < Rounds; round++)
        {
            map.Follow(Starts(), called);
            int kept = wrong.Count;
            foreach ((int guess, int length) in guesses)
            {
                if (map.IsWrong(guess, length, called)) { wrong.Add(guess); }
            }

            if (wrong.Count != kept)
            {
                foreach (int guess in wrong) { guesses.Remove(guess); }
                map.Follow(Starts(), called);
            }

            int before = tabled.Count + guesses.Count;
            map.AddTables(tabled);
            map.MarkData(called);
            map.AddRoutines(guesses, wrong, called);
            if (tabled.Count + guesses.Count == before) { break; }
        }

        return map;

        // The surest come last, as the last is followed first, so that what is less sure can't take their bytes. What is
        // marked is followed before where the program starts. Each is there once, as only its first place would count.
        IEnumerable<int> Starts() => [.. guesses.Keys.Except(tabled).Except(sure).Order(), .. tabled.Except(sure).Order(), .. sure];
    }

    private void Follow(IEnumerable<int> from, HashSet<int> called)
    {
        AnalysisProject project = new(_bytes, _address, _set)
        {
            GenerateLabels = false,
            CpuVectors = false,

            // The 68000's TRAP calls the system, which returns. This goes on after its rare ILLEGAL too.
            StopOnBreak = !_hasTraps
        };

        project.EntryPoints.Clear();
        foreach (int entry in from) { project.EntryPoints.Add((uint)(_address + entry)); }
        DisassemblyResult result = Disassembler.Analyze(project);
        Array.Clear(_kinds);
        Array.Clear(_starts);
        Used.Clear();
        called.Clear();
        foreach (AnalysisRegion region in result.Regions)
        {
            if (region.Kind != AnalysisRegionKind.Data) { continue; }
            _kinds.AsSpan((int)region.Address - _address, region.Length).Fill(CodeKind.Data);
        }

        // The pointer of a jump can be what is marked as an instruction.
        foreach (int mark in _marks) { _kinds[mark] = CodeKind.Unsure; }

        foreach (DisassembledInstruction instruction in result.Instructions)
        {
            int at = (int)instruction.Address - _address;
            if (instruction.IsUndocumented || at % _unit != 0) { continue; }
            _starts[at] = true;
            _kinds.AsSpan(at, Math.Min(instruction.Size, _bytes.Length - at)).Fill(CodeKind.Code);
        }

        foreach (DisassemblyReference reference in result.References)
        {
            int target = (int)reference.Target - _address;
            if (target < 0 || target >= _bytes.Length) { continue; }
            if (reference.Kind is DisassemblyReferenceKind.Call && target % _unit == 0) { called.Add(target); }
            if (reference.Kind is DisassemblyReferenceKind.Read
                or DisassemblyReferenceKind.Write
                or DisassemblyReferenceKind.ReadWrite)
            {
                Used.Add(target);
            }
        }
    }

    // Addresses in a row, in bytes that nothing gets to, that each lead to a routine.
    private void AddTables(HashSet<int> tabled)
    {
        // The 68000's tables are of long words or of distances.
        if (_set.AddressBits > 16) { return; }

        // The 6502's RTS goes to the address after the one it takes.
        ReadOnlySpan<int> afters = _set.Name.Contains("6502", StringComparison.Ordinal) || _set.Name.Contains("65C02", StringComparison.Ordinal) ? [0, 1] : [0];
        List<int> targets = [];
        foreach (int after in afters)
        {
            for (int at = 0; at + ShortestTable * 2 <= _bytes.Length; at += _unit)
            {
                targets.Clear();
                int end = at;
                for (; end + 1 < _bytes.Length && _kinds[end] == CodeKind.Unsure && _kinds[end + 1] == CodeKind.Unsure && !_marks.Contains(end) && !_marks.Contains(end + 1); end += 2)
                {
                    int target = Word(end) + after - _address;
                    if (target < 0 || target >= _bytes.Length || target % _unit != 0) { break; }
                    if (!_starts[target] && (_kinds[target] != CodeKind.Unsure || Routine(target) == 0)) { break; }
                    targets.Add(target);
                }

                if (targets.Count < ShortestTable) { continue; }

                // One address over and over is no table. What comes after it is not tried again from each of its words, as
                // that takes far too long for many zeros.
                if (targets.Distinct().Count() * 2 < targets.Count + 1)
                {
                    at = end - _unit;
                    continue;
                }

                foreach (int target in targets) { tabled.Add(target); }
                _kinds.AsSpan(at, end - at).Fill(CodeKind.Data);
                at = end - _unit;
            }
        }
    }

    // Routines that nothing is seen to call, straight after code or somewhere after data.
    private void AddRoutines(Dictionary<int, int> guesses, HashSet<int> wrong, HashSet<int> called)
    {
        bool isAfterData = false;
        for (int at = _unit; at < _bytes.Length; at += _unit)
        {
            if (_kinds[at] != CodeKind.Unsure)
            {
                isAfterData = _kinds[at] == CodeKind.Data;
                continue;
            }

            if ((!isAfterData && _kinds[at - 1] == CodeKind.Unsure) || Used.Contains(at)) { continue; }
            int length = wrong.Contains(at) ? 0 : Routine(at, called);
            if (length == 0)
            {
                // The next that may be one is after this instruction, not in it.
                at += Math.Max(_unit, SizeAt(at)) - _unit;
                continue;
            }

            guesses[at] = length;
            at += length - _unit;
            isAfterData = false;
        }
    }

    // Whether what was found since says that a guess is wrong: something called starts in one of its instructions, or so soon
    // after it that what is between is the end of the data before.
    private bool IsWrong(int guess, int length, HashSet<int> called)
    {
        if (called.Contains(guess)) { return false; }
        for (int at = guess; at < guess + length && _starts[at];)
        {
            if (!Disassembler.TryDecode(_bytes.AsSpan(at), (uint)(_address + at), _set, out DisassembledInstruction instruction))
            {
                return false;
            }

            for (int inside = at + 1; inside < at + instruction.Size; inside++)
            {
                if (called.Contains(inside)) { return true; }
            }

            at += instruction.Size;
            if (called.Contains(at)) { return at - guess < ShortestRoutine; }
        }

        return false;
    }

    // The size of the instruction at a place, or 0 when there is none that is documented.
    private int SizeAt(int at) =>
        Disassembler.TryDecode(_bytes.AsSpan(at), (uint)(_address + at), _set, out DisassembledInstruction instruction) && !instruction.IsUndocumented
            ? instruction.Size
            : 0;

    private int Word(int at) => _set.Endianness == Endianness.Big
        ? (_bytes[at] << 8) | _bytes[at + 1]
        : _bytes[at] | (_bytes[at + 1] << 8);

    // The length of a routine that starts at a place, or 0 when its bytes don't read as one: it ends in a return or a
    // jump, or in code that is known, and has nothing that is unlikely in one. With what is called there must be more to
    // say so: that it calls one of those or jumps to known code, or that its own branches go to instructions of its own.
    private int Routine(int start, HashSet<int>? called = null)
    {
        int count = 0;
        int known = 0;
        List<int>? starts = called is null ? null : [];
        List<int> branches = [];
        for (int at = start; at < _bytes.Length && count < LongestRoutine;)
        {
            if (_starts[at]) { return Enough(at) ? at - start : 0; }
            if (_kinds[at] != CodeKind.Unsure) { return 0; }
            bool decodes = Disassembler.TryDecode(_bytes.AsSpan(at), (uint)(_address + at), _set, out DisassembledInstruction instruction);
            if (!decodes || instruction.IsUndocumented || IsBreak(instruction) || IsIdle(instruction)) { return 0; }

            if (instruction.DirectTarget is { } address)
            {
                int target = (int)address - _address;
                if (target >= 0 && target < _bytes.Length)
                {
                    if (_kinds[target] != CodeKind.Unsure && !_starts[target]) { return 0; }
                    bool isKnown = called?.Contains(target) == true || (instruction.Flow == DisassemblyFlow.Jump && _starts[target]);
                    if (isKnown) { known++; }
                    if (instruction.Flow == DisassemblyFlow.ConditionalBranch) { branches.Add(target); }
                }
            }

            count++;
            starts?.Add(at);
            at += instruction.Size;
            if (instruction.Flow is DisassemblyFlow.Jump or DisassemblyFlow.Return or DisassemblyFlow.IndirectJump)
            {
                return Enough(at) && at <= _bytes.Length ? at - start : 0;
            }
        }

        return 0;

        bool Enough(int end)
        {
            if (starts is null) { return count > 0; }
            if (count < ShortestRoutine || TextAt(start) != 0) { return false; }
            int own = 0;
            foreach (int target in branches)
            {
                if (target < start || target >= end) { continue; }
                if (starts.BinarySearch(target) < 0) { return false; }
                own++;
            }

            return known > 0 || own >= (_isSparse ? FewestBranches : FewestBranches * 2);
        }
    }

    private bool IsBreak(in DisassembledInstruction instruction) =>
        instruction.Flow == DisassemblyFlow.Stop
            || (instruction.Flow == DisassemblyFlow.Break && !(_hasTraps && instruction.Mnemonic == "TRAP"));

    // One that does nothing, as few programs have and zeros and letters read as.
    private static bool IsIdle(in DisassembledInstruction instruction)
    {
        string mnemonic = instruction.Mnemonic;
        if (mnemonic is "HALT" or "HLT" || (mnemonic == "NOP" && instruction.GetByte(0) == 0)) { return true; }
        if (mnemonic is not ("LD" or "MOV") || instruction.Size != 1) { return false; }
        string text = instruction.ToString();
        int comma = text.IndexOf(',');
        return comma > 0 && text[(comma + 1)..].Trim() == text[(mnemonic.Length + 1)..comma].Trim();
    }

    private void MarkData(HashSet<int> called)
    {
        for (int at = 0; at < _bytes.Length;)
        {
            // What is marked as an instruction is no data, even when it is none that is documented.
            if (_kinds[at] != CodeKind.Unsure || _marks.Contains(at))
            {
                at++;
                continue;
            }

            int length = Math.Max(TextAt(at), FillAt(at));
            if (length == 0 && Used.Contains(at)) { length = UsedAt(at, called); }
            if (length == 0)
            {
                at++;
                continue;
            }

            for (int end = at + length; at < end && !_marks.Contains(at); at++) { _kinds[at] = CodeKind.Data; }
        }
    }

    // What the program reads or writes goes on until what may be a routine.
    private int UsedAt(int start, HashSet<int> called)
    {
        int at = start + 1;
        while (at < _bytes.Length && _kinds[at] == CodeKind.Unsure && !Used.Contains(at) && !called.Contains(at))
        {
            // One byte over and over is no routine, though zeros are instructions of the 6809 and the 68000.
            int fill = FillAt(at);
            if (fill == 0 && at % _unit == 0 && Routine(at) >= ShortestRoutine * 2) { break; }
            at += Math.Max(1, fill);
        }

        return at - start;
    }

    private int TextAt(int start)
    {
        int at = start;
        bool isHigh = _bytes[start] >= 0x80;
        int letters = 0;
        for (; at < _bytes.Length && at - start < LongestText && _kinds[at] == CodeKind.Unsure; at++)
        {
            int character = _bytes[at] & 0x7F;
            if ((_bytes[at] >= 0x80) != isHigh || character is < 0x20 or 0x7F) { break; }
            if (char.IsAsciiLetter((char)character) || character == ' ') { letters++; }
        }

        int length = at - start;
        return length >= (isHigh ? ShortestHighText : ShortestText) && letters * 4 >= length * 3 ? length : 0;
    }

    private int FillAt(int start)
    {
        int at = start + 1;
        while (at < _bytes.Length && _kinds[at] == CodeKind.Unsure && _bytes[at] == _bytes[start]) { at++; }
        return at - start >= ShortestFill ? at - start : 0;
    }
}
