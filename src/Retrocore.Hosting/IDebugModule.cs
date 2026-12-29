// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Documentation;
using Retrocore.Isa;

namespace Retrocore.Hosting;

/// <summary>
///  Debug information for one body of code, such as a program or a ROM built from SDK sources.
/// </summary>
internal interface IDebugModule
{
    /// <summary>
    ///  Gets the memory area the code lives in, or null when it applies whatever the memory map selects.
    /// </summary>
    Enum? Area { get; }

    /// <summary>
    ///  Gets the source behind an address, when the module covers it and memory holds the code it describes.
    /// </summary>
    /// <param name="memory">The machine's memory, for reading the bytes at the address.</param>
    /// <param name="address">The CPU address.</param>
    /// <returns>The position, or null.</returns>
    DebugPosition? Position(IDebugMemory memory, uint address);

    /// <summary>
    ///  Gets whether the module may have a position at an address: when false, <see cref="Position"/> is null there
    ///  whatever memory holds. What a module covers must not change once it is added to a session.
    /// </summary>
    /// <param name="address">The CPU address.</param>
    /// <returns>False when the module never describes the address.</returns>
    bool Covers(uint address) => true;

    /// <summary>
    ///  Gets whether the module's routines can be the one a frame at an address is in: every module's can, but a part
    ///  of a module tied to one range of addresses only within it, so the code after the range, such as the 64's
    ///  kernal after BASIC's part of its chip, is not taken for the range's last routine.
    /// </summary>
    /// <param name="memory">The machine's memory: some modules apply only while it holds their program.</param>
    /// <param name="address">The frame's address.</param>
    /// <returns>Whether the module's routines can hold the address.</returns>
    bool DocumentsAt(IDebugMemory memory, uint address) => true;

    /// <summary>
    ///  Gets the addresses where a breakpoint on a source line stops: each start of that line's code.
    /// </summary>
    /// <param name="path">The full source path.</param>
    /// <param name="line">The one-based line.</param>
    /// <returns>The addresses.</returns>
    IEnumerable<uint> Entries(string path, int line);

    /// <summary>
    ///  Gets the local variables of a call in progress.
    /// </summary>
    /// <param name="memory">The machine's memory.</param>
    /// <param name="address">Where the call's code is: for a caller, at the call it made.</param>
    /// <param name="register">Gives the call's registers by name, or null for one the CPU doesn't have.</param>
    /// <returns>The variables; none where the module knows of none.</returns>
    IReadOnlyList<DebugLocal> Locals(IDebugMemory memory, uint address, Func<string, long?> register) => [];

    /// <summary>
    ///  Resolves a symbol.
    /// </summary>
    /// <param name="name">The name, which may be qualified as scope::name.</param>
    /// <param name="value">The value.</param>
    /// <returns>Whether the module defines the name.</returns>
    bool TryResolve(string name, out long value);

    /// <summary>
    ///  Gets whether the module spells a name it resolves just so. Names are found in any case, so one program's
    ///  <c>read</c> would otherwise hide another's <c>READ</c>.
    /// </summary>
    /// <param name="name">The name, as for <see cref="TryResolve"/>.</param>
    /// <returns>Whether the module defines the name in that case.</returns>
    bool Spells(string name);

    /// <summary>
    ///  Gets whether the module's names hide those of the modules after it, whatever is in memory there.
    /// </summary>
    bool NamesComeFirst => false;

    /// <summary>
    ///  Gets whether a name the module resolves is only the plain name of a symbol in a scope: <c>Next</c> for
    ///  <c>Copy::Next</c>, where no symbol outside the scopes has it. A module that does not tell the two
    ///  apart says no.
    /// </summary>
    /// <param name="name">The name, as for <see cref="TryResolve"/>.</param>
    /// <returns>Whether the module knows that code outside the symbol's scope would not reach it by the name.</returns>
    bool IsInnerName(string name) => false;

    /// <summary>
    ///  Gets the closest label at or before an address.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The label, or null.</returns>
    string? Label(uint address);

    /// <summary>
    ///  Gets the module's labels: the names it gives addresses, not its constants.
    /// </summary>
    IEnumerable<(string Name, long Value)> Labels { get; }

    /// <summary>
    ///  Gets the module's constants that its instructions address memory through, such as a zero-page equate that
    ///  <c>STA CH</c> stores to, with the CPU whose instructions do and the source that defines it, so a memory view
    ///  can name those bytes.
    /// </summary>
    IEnumerable<(string Name, long Value, IsaDescription Cpu, string? Path)> AddressConstants => [];

    /// <summary>
    ///  Gets whether memory holds the module's code now, so its <see cref="AddressConstants"/> name what it uses: a
    ///  card's firmware is not there without the card, nor a ROM with RAM mapped over it.
    /// </summary>
    /// <param name="memory">The machine's memory.</param>
    /// <returns>Whether any of its code is in memory.</returns>
    bool InMemory(IDebugMemory memory) => true;

    /// <summary>
    ///  Gets where the statements the module makes data, such as <c>.byte</c>, start, which positions describe.
    /// </summary>
    IEnumerable<uint> DataStatements => [];

    /// <summary>
    ///  Gets whether the module's label for an address applies to memory now, where the module itself does.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   By default a label applies where memory holds the code the module describes, so a program's labels go once
    ///   other code replaces it.
    ///  </para>
    /// </remarks>
    /// <param name="memory">The machine's memory, for reading the bytes at the address.</param>
    /// <param name="address">The CPU address.</param>
    /// <returns>True when the label names what is at the address now.</returns>
    bool LabelApplies(IDebugMemory memory, uint address) => Position(memory, address) is not null;

    /// <summary>
    ///  Gets the documentation comments of the module's sources, with its symbol values.
    /// </summary>
    DocumentationSet Documentation { get; }
}
