// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines;

namespace Retrocore.Hosting;

/// <summary>
///  A target's program loading and mapping, forwarding to the program members the target overrides on
///  <see cref="DebugTargetBase"/>.
/// </summary>
/// <param name="target">The machine.</param>
internal sealed class TargetProgram(DebugTargetBase target) : IProgramService
{
    /// <inheritdoc/>
    public int DefaultLoadAddress => target.DefaultLoadAddress;

    /// <inheritdoc/>
    public Enum ProgramArea => target.ProgramArea;

    /// <inheritdoc/>
    public string ContractModel => target.ContractModel;

    /// <inheritdoc/>
    public ICharacterSet? CharacterSet => target.CharacterSet;

    /// <inheritdoc/>
    public void Load(int address, ReadOnlySpan<byte> bytes) => target.Load(address, bytes);

    /// <inheritdoc/>
    public void AddSdkModules(DebugInfo debug, string? directory) => target.AddSdkModules(debug, directory);

    /// <inheritdoc/>
    public bool AddLoadedModules(DebugInfo debug) => target.AddLoadedModules(debug);

    /// <inheritdoc/>
    public IReadOnlyList<uint> LoadPoints => target.LoadPoints;

    /// <inheritdoc/>
    public bool CollapsesMacros(AssemblyDialect? dialect) => target.CollapsesMacros(dialect);
}
