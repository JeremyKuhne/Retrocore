// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Documentation;

namespace Retrocore.Hosting;

/// <summary>
///  The lines of a FORTH source file that a launch had the Jupiter Ace's ROM compile, as debug information.
/// </summary>
/// <remarks>
///  <para>
///   A line applies while the words that it compiled are where they were, so not once the program forgets or redefines
///   them. The names are those of the dictionary, which <see cref="JupiterAceWordsModule"/> reads.
///  </para>
/// </remarks>
/// <param name="path">The file's full path.</param>
/// <param name="dictionaryEnd">The address of the ROM's variable that has the end of the dictionary.</param>
/// <param name="ranges">What its lines compiled, by address.</param>
/// <param name="heads">
///  The lists that start for a line elsewhere than what the line compiled: a word's, for a line that only begins it,
///  such as <c>: SQUARE</c>, and what the made words do, for one with <c>DOES&gt;</c> or <c>RUNS&gt;</c>. A breakpoint
///  on the line stops there too.
/// </param>
internal sealed class JupiterAceForthModule(
    string path,
    ushort dictionaryEnd,
    IReadOnlyList<JupiterAceForthRange> ranges,
    IReadOnlyList<(int Line, ushort List)> heads) : IDebugModule
{
    /// <summary>
    ///  Gets what the file's lines compiled, by address.
    /// </summary>
    internal IReadOnlyList<JupiterAceForthRange> Ranges => ranges;

    /// <inheritdoc/>
    public Enum? Area => null;

    /// <inheritdoc/>
    public IEnumerable<(string Name, long Value)> Labels => [];

    /// <inheritdoc/>
    public DocumentationSet Documentation { get; } = DocumentationSet.Create([], new Dictionary<string, long>());

    /// <inheritdoc/>
    public DebugPosition? Position(IDebugMemory memory, uint address) =>
        Find(address) is { } range && Holds(memory, range)
            ? new([new(path, range.Line)], EntryDepth: 0, range.Start, range.Bytes.Length)
            : null;

    /// <inheritdoc/>
    public bool Covers(uint address) => Find(address) is not null;

    /// <inheritdoc/>
    public IEnumerable<uint> Entries(string file, int line) =>
        string.Equals(Path.GetFullPath(file), path, StringComparison.OrdinalIgnoreCase)
            ? ranges.Where(range => range.Line == line).Select(range => (uint)range.Start)
                .Concat(heads.Where(head => head.Line == line).Select(head => (uint)head.List))
            : [];

    /// <inheritdoc/>
    public bool TryResolve(string name, out long value)
    {
        value = 0;
        return false;
    }

    /// <inheritdoc/>
    public bool Spells(string name) => false;

    /// <inheritdoc/>
    public string? Label(uint address) => null;

    /// <inheritdoc/>
    public bool LabelApplies(IDebugMemory memory, uint address) => false;

    /// <inheritdoc/>
    public bool InMemory(IDebugMemory memory) => ranges.Any(range => Holds(memory, range));

    private JupiterAceForthRange? Find(uint address)
    {
        int low = 0;
        int high = ranges.Count - 1;
        while (low <= high)
        {
            int middle = (low + high) / 2;
            JupiterAceForthRange range = ranges[middle];
            if (address < range.Start) { high = middle - 1; }
            else if (address >= range.Start + range.Bytes.Length) { low = middle + 1; }
            else { return range; }
        }

        return null;
    }

    private bool Holds(IDebugMemory memory, JupiterAceForthRange range)
    {
        // What was forgotten stays in memory after the dictionary, until something else goes there.
        int end = memory.Peek(dictionaryEnd) | (memory.Peek(dictionaryEnd + 1u) << 8);
        if (range.Start + range.Bytes.Length > end) { return false; }
        for (int index = 0; index < range.Bytes.Length; index++)
        {
            if (memory.Peek((uint)(range.Start + index)) != range.Bytes[index]) { return false; }
        }

        return true;
    }
}
