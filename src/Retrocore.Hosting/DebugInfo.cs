// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  The debug modules of a session: the program and the SDK's ROM sources, each tied to the memory it runs from.
/// </summary>
internal sealed class DebugInfo
{
    private readonly List<IDebugModule> _modules = [];

    // The modules that may describe each address, in order, found when an address is first looked up: a lookup
    // follows every instruction, and most modules cover few addresses. A page for each 64K, the one last used kept
    // apart.
    private readonly Dictionary<uint, IDebugModule[]?[]> _covering = [];
    private IDebugModule[]?[]? _lastPage;
    private uint _lastPageNumber;

    /// <summary>
    ///  Gets the modules, searched in the order they were added, but for those whose places <see cref="Swap"/>
    ///  exchanged.
    /// </summary>
    internal IReadOnlyList<IDebugModule> Modules => _modules;

    /// <summary>
    ///  Gets what to tell the user about the SDK's modules, such as where a ROM's source came from.
    /// </summary>
    internal List<string> Notices { get; } = [];

    /// <summary>
    ///  Adds a module.
    /// </summary>
    /// <param name="module">The module.</param>
    internal void Add(IDebugModule module)
    {
        _modules.Add(module);
        _covering.Clear();
        _lastPage = null;
    }

    /// <summary>
    ///  Removes a module, for code that is no longer in memory.
    /// </summary>
    /// <param name="module">The module.</param>
    internal void Remove(IDebugModule module)
    {
        _modules.Remove(module);
        _covering.Clear();
        _lastPage = null;
    }

    /// <summary>
    ///  Exchanges two modules' places, so a name both define is the second's first: for two versions of a program, once
    ///  the later one is in memory.
    /// </summary>
    /// <param name="first">A module.</param>
    /// <param name="second">Another module.</param>
    internal void Swap(IDebugModule first, IDebugModule second)
    {
        int from = _modules.IndexOf(first), to = _modules.IndexOf(second);
        (_modules[from], _modules[to]) = (second, first);
        _covering.Clear();
        _lastPage = null;
    }

    // The modules that cover an address, in their order.
    private IDebugModule[] Covering(uint address)
    {
        uint number = address >> 16;
        IDebugModule[]?[]? covering = _lastPage;
        if (covering is null || number != _lastPageNumber)
        {
            if (!_covering.TryGetValue(number, out covering))
            {
                covering = new IDebugModule[]?[0x10000];
                _covering.Add(number, covering);
            }

            _lastPage = covering;
            _lastPageNumber = number;
        }

        if (covering[address & 0xFFFF] is { } found) { return found; }
        List<IDebugModule>? modules = null;
        foreach (IDebugModule module in _modules)
        {
            if (module.Covers(address)) { (modules ??= []).Add(module); }
        }

        return covering[address & 0xFFFF] = modules is null ? [] : [.. modules];
    }

    /// <summary>
    ///  Gets or sets the launch's hints file, whose names win over the modules' in expressions, as they do when
    ///  disassembling.
    /// </summary>
    internal MemoryHints Hints { get; set; } = MemoryHints.Empty;

    /// <summary>
    ///  Gets or sets the highest address the CPU has, so a symbol beyond it is not looked up in memory; the session
    ///  sets it for its target's CPU, and it is $FFFF, a 16-bit CPU's, until then.
    /// </summary>
    internal uint AddressMask { get; set; } = 0xFFFF;

    /// <summary>
    ///  Tests whether a module describes the memory an address reads under the current memory map: a module that
    ///  names no area describes any memory but one that <see cref="IAreaScopedMemory.ScopesAreas"/>.
    /// </summary>
    /// <param name="module">The module.</param>
    /// <param name="memory">The machine's memory.</param>
    /// <param name="address">The address.</param>
    /// <returns>Whether the module applies.</returns>
    internal static bool Active(IDebugModule module, IDebugMemory memory, uint address) =>
        module.Area is not { } area
            ? memory is not IAreaScopedMemory { ScopesAreas: true }
            : area.Equals(memory.ReadArea(address));

    // Whether a module applies, reading the address's area only for the first module that names one: a lookup
    // searches many modules, and reading the area boxes it.
    private static bool Active(IDebugModule module, IDebugMemory memory, uint address, ref Enum? read) =>
        module.Area is not { } area
            ? memory is not IAreaScopedMemory { ScopesAreas: true }
            : area.Equals(read ??= memory.ReadArea(address));

    /// <summary>
    ///  Gets the local variables of a call from the first module that knows of some.
    /// </summary>
    /// <param name="memory">The machine's memory.</param>
    /// <param name="address">Where the call's code is.</param>
    /// <param name="register">Gives the call's registers by name.</param>
    /// <returns>The variables.</returns>
    internal IReadOnlyList<DebugLocal> Locals(IDebugMemory memory, uint address, Func<string, long?> register)
    {
        foreach (IDebugModule module in Covering(address))
        {
            IReadOnlyList<DebugLocal> locals = module.Locals(memory, address, register);
            if (locals.Count != 0 && Active(module, memory, address)) { return locals; }
        }

        return [];
    }

    /// <summary>
    ///  Gets whether the code at an address is known: a source's bytes are there, or a ROM that has symbols is.
    /// </summary>
    /// <param name="memory">The memory.</param>
    /// <param name="address">The address.</param>
    /// <returns><see langword="true"/> when the code is known.</returns>
    internal bool Knows(IDebugMemory memory, uint address) =>
        Position(memory, address) is not null
            || Covering(address).Any(module => module is SymbolModule && Active(module, memory, address));

    /// <summary>
    ///  Gets the source behind an address from the first module that applies to it.
    /// </summary>
    /// <param name="memory">The machine's memory.</param>
    /// <param name="address">The address.</param>
    /// <returns>The position, or null when no module describes the code there.</returns>
    internal DebugPosition? Position(IDebugMemory memory, uint address)
    {
        Enum? read = null;
        foreach (IDebugModule module in Covering(address))
        {
            if (Active(module, memory, address, ref read) && module.Position(memory, address) is { } position)
            {
                return position;
            }
        }

        return null;
    }

    /// <summary>
    ///  Resolves a symbol: from the first module whose code is where the symbol names, installed and mapped, else from
    ///  the first module in memory whose bytes there have changed, else from the first module that defines it.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A card's firmware that works in any slot is a module for each slot, so its routines resolve to the slot the
    ///   card is in.
    ///  </para>
    ///  <para>
    ///   Names are found in any case, but the modules that spell the name as it is given come before the others: on a
    ///   Kaypro, <c>READ</c> is the ROM's routine and <c>read</c> CP/M's.
    ///  </para>
    ///  <para>
    ///   A variable that has changed no longer holds the bytes it was assembled with, so its module has no position
    ///   there. While the module's code is in memory, a later module takes the name only with a symbol outside any
    ///   scope: a ROM routine's inner label does not hide the variable. A module whose
    ///   <see cref="IDebugModule.NamesComeFirst"/> is set ends the search: its name is taken where no module before it
    ///   has one.
    ///  </para>
    ///  <para>
    ///   A name the hints file gives in the space wins, as its names do over the sources' in the listing.
    ///  </para>
    /// </remarks>
    /// <param name="name">The name.</param>
    /// <param name="memory">The machine's memory, or null to take the first module that defines the name.</param>
    /// <param name="space">
    ///  The hints file's space the name is looked for in first: a bank's name, or empty for memory as the CPU maps it.
    /// </param>
    /// <returns>The value.</returns>
    /// <exception cref="FormatException">Neither the hints file nor any module defines the name.</exception>
    internal long Resolve(string name, IDebugMemory? memory = null, string space = "")
    {
        foreach ((int address, string named) in Hints.Names(space))
        {
            if (string.Equals(named, name, StringComparison.Ordinal)) { return address; }
        }

        return Resolve(name, memory, spelled: true)
            ?? Resolve(name, memory, spelled: false)
            ?? throw new FormatException($"Unknown label '{name}'.");
    }

    // Resolves a symbol from the modules that define it, or from only those that spell it as it is given.
    private long? Resolve(string name, IDebugMemory? memory, bool spelled)
    {
        long? first = null;
        long? changed = null;
        foreach (IDebugModule module in _modules)
        {
            if ((spelled && !module.Spells(name)) || !module.TryResolve(name, out long value)) { continue; }
            if (memory is null) { return value; }
            if (module.NamesComeFirst) { return changed ?? first ?? value; }
            if (changed is not null && module.IsInnerName(name)) { continue; }
            first ??= value;
            if (value >= 0 && value <= AddressMask && Active(module, memory, (uint)value))
            {
                if (module.Position(memory, (uint)value) is not null) { return value; }

                // The value is in one of the module's statements, but memory no longer matches it. A value outside its
                // statements, or a program that is not in memory, leaves the name to the later modules.
                if (changed is null && module.Covers((uint)value) && module.InMemory(memory)) { changed = value; }
            }
        }

        return changed ?? first;
    }

    /// <summary>
    ///  Gets the closest preceding label from the module that applies at an address.
    /// </summary>
    /// <param name="memory">The machine's memory.</param>
    /// <param name="address">The address.</param>
    /// <returns>The label, or null.</returns>
    internal string? Label(IDebugMemory memory, uint address)
    {
        Enum? read = null;
        foreach (IDebugModule module in Covering(address))
        {
            if (Active(module, memory, address, ref read) && module.LabelApplies(memory, address))
            {
                return module.Label(address);
            }
        }

        return null;
    }
}
