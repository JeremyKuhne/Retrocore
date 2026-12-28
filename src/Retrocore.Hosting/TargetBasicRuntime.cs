// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;

namespace Retrocore.Hosting;

/// <summary>
///  A target's BASIC, read from the BASIC members the target overrides on <see cref="DebugTargetBase"/>, which say
///  where the machine keeps its BASIC and its interpreter's state.
/// </summary>
/// <param name="target">The machine.</param>
internal sealed class TargetBasicRuntime(DebugTargetBase target) : IBasicRuntime
{
    private IAddressSpace[]? _reads;

    /// <inheritdoc/>
    public string Language => "basic";

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The dialect's name, or "BASIC" while none is in memory.
    ///  </para>
    /// </remarks>
    public string Name => target.Basic?.DisplayName ?? "BASIC";

    /// <inheritdoc/>
    public IDebugProcessor Host => target;

    /// <inheritdoc/>
    public IReadOnlyList<IAddressSpace> Reads => _reads ??= [target.Memory];

    /// <inheritdoc/>
    public bool Active => target.Basic is not null && target.BasicPagedIn;

    /// <inheritdoc/>
    public IBasicMemory Memory => target.BasicMemory;

    /// <inheritdoc/>
    public BasicDialect? Dialect => target.Basic;

    /// <inheritdoc/>
    public bool HasSource => target.HasBasicSource;

    /// <inheritdoc/>
    public double BootSeconds => target.BasicBootSeconds;

    /// <inheritdoc/>
    public bool PressesReturnForPrompt => target.PressesReturnForPrompt;

    /// <inheritdoc/>
    public char PromptKey(BasicDialect? dialect) => target.BasicPromptKey(dialect);

    /// <inheritdoc/>
    public ushort Place(ushort pc) => target.BasicPlace(pc);

    /// <inheritdoc/>
    public BasicRom? Rom => target.BasicRom;

    /// <inheritdoc/>
    public bool PagedIn => target.BasicPagedIn;

    /// <inheritdoc/>
    public bool ProgramPagedIn => target.BasicProgramPagedIn;

    /// <inheritdoc/>
    public bool ProgramMoves => target.BasicProgramMoves;

    /// <inheritdoc/>
    public bool RomInMemory => target.BasicRomInMemory;

    /// <inheritdoc/>
    public bool InDirectMode => target.BasicInDirectMode;

    /// <inheritdoc/>
    public string? AwayMessage => target.BasicAwayMessage;

    /// <inheritdoc/>
    public int CurrentLine => target.BasicCurrentLine;

    /// <inheritdoc/>
    public (int Line, int Address)? StatementStart(ushort pc) => target.BasicStatementStart(pc);

    /// <inheritdoc/>
    public IReadOnlyList<(int Line, int TextPointer)>? Gosubs => target.BasicGosubs;

    /// <inheritdoc/>
    public IReadOnlyList<(int Line, int TextPointer, string Kind)>? Calls => target.BasicCalls;

    /// <inheritdoc/>
    public IReadOnlyList<BasicScope>? Scopes => target.BasicScopes;

    /// <inheritdoc/>
    public int TextPointer => target.BasicTextPointer;

    /// <inheritdoc/>
    public int Stack => target.BasicStack;

    /// <inheritdoc/>
    public int LiveStack => target.BasicLiveStack;

    /// <inheritdoc/>
    public int ForSize => target.BasicForSize;

    /// <inheritdoc/>
    public int GosubSize => target.BasicGosubSize;

    /// <inheritdoc/>
    public (int Code, string Message, bool Handled) Error() => target.BasicError();

    /// <inheritdoc/>
    public void SetStatement(int line, int textPointer) => target.SetBasicStatement(line, textPointer);

    /// <inheritdoc/>
    public bool InRom(uint address) => target.InRom(address);

    /// <inheritdoc/>
    public void Write(BasicProgram program) => target.WriteBasicProgram(program);

    /// <inheritdoc/>
    public void EnterPrompt(BasicRom rom) => target.EnterBasicPrompt(rom);
}
