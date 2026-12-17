// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Alto;

/// <summary>
///  What <see cref="AltoMicroassembler"/> made of a source: the microcode bank, the constant memory, the labels and
///  where each microinstruction came from.
/// </summary>
public sealed class AltoMicroassembly
{
    /// <summary>
    ///  Initializes a new instance of the <see cref="AltoMicroassembly"/> class.
    /// </summary>
    /// <param name="microcode">The microinstructions by microaddress.</param>
    /// <param name="sources">The statement at each microaddress.</param>
    /// <param name="constants">The constant memory.</param>
    /// <param name="constantsUsed">Which constant locations are used.</param>
    /// <param name="labels">The labels' addresses.</param>
    /// <param name="diagnostics">The errors.</param>
    internal AltoMicroassembly(
        uint[] microcode,
        AltoMicroassemblySource?[] sources,
        ushort[] constants,
        bool[] constantsUsed,
        IReadOnlyDictionary<string, int> labels,
        IReadOnlyList<AltoMicroassemblyDiagnostic> diagnostics)
    {
        Microcode = microcode;
        Sources = sources;
        Constants = constants;
        ConstantsUsed = constantsUsed;
        Labels = labels;
        Diagnostics = diagnostics;
    }

    /// <summary>
    ///  Gets the microinstructions in logical form, by microaddress; a location no statement was assembled into is 0.
    /// </summary>
    public IReadOnlyList<uint> Microcode { get; }

    /// <summary>
    ///  Gets the statement each microaddress was assembled from, or <see langword="null"/> for an unused location.
    /// </summary>
    public IReadOnlyList<AltoMicroassemblySource?> Sources { get; }

    /// <summary>
    ///  Gets the constant memory, by RSELECT and BS (<c>RSELECT &lt;&lt; 3 | BS</c>); an unused location is 0.
    /// </summary>
    public IReadOnlyList<ushort> Constants { get; }

    /// <summary>
    ///  Gets whether each constant memory location was given a value; location 0 always holds constant 0.
    /// </summary>
    public IReadOnlyList<bool> ConstantsUsed { get; }

    /// <summary>
    ///  Gets the microaddress of each statement's label, by name.
    /// </summary>
    public IReadOnlyDictionary<string, int> Labels { get; }

    /// <summary>
    ///  Gets the errors; the microcode is complete only when there are none.
    /// </summary>
    public IReadOnlyList<AltoMicroassemblyDiagnostic> Diagnostics { get; }

    /// <summary>
    ///  Gets whether the source assembled without errors.
    /// </summary>
    public bool Succeeded => Diagnostics.Count == 0;
}
