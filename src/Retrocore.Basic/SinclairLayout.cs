// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Basic;

/// <summary>
///  Where one of Sinclair's BASICs has its system variables, each the address of two bytes.
/// </summary>
internal sealed record SinclairLayout
{
    /// <summary>
    ///  Gets what follows the program: the Spectrum's variables or the ZX81's screen.
    /// </summary>
    public required int ProgramEnd { get; init; }

    /// <summary>
    ///  Gets the variables.
    /// </summary>
    public required int Variables { get; init; }

    /// <summary>
    ///  Gets the line that is typed, after the variables.
    /// </summary>
    public required int EditLine { get; init; }

    /// <summary>
    ///  Gets the end of the calculator's stack, where the free memory starts.
    /// </summary>
    public required int CalculatorTop { get; init; }

    /// <summary>
    ///  Gets where the machine's stack has the address that an error returns to.
    /// </summary>
    public required int ErrorStack { get; init; }

    /// <summary>
    ///  Gets the first of the pointers that move with what they point to; the calculator's stack's end is the last.
    /// </summary>
    public required int FirstPointer { get; init; }

    /// <summary>
    ///  Gets how many of those pointers there are.
    /// </summary>
    public required int PointerCount { get; init; }

    /// <summary>
    ///  Gets the lowest address that a program can have.
    /// </summary>
    public required int LowestProgram { get; init; }

    /// <summary>
    ///  Gets the bytes that the ROM keeps free below the machine's stack.
    /// </summary>
    public required int StackRoom { get; init; }

    /// <summary>
    ///  Gets the bytes of a FOR's variable after its name: the value, the limit, the step, the line and, on the
    ///  Spectrum, the statement.
    /// </summary>
    public required int LoopSize { get; init; }

    /// <summary>
    ///  Gets how much more than the FOR's own line the line there is.
    /// </summary>
    public required int LoopLineOffset { get; init; }

    /// <summary>
    ///  Gets where the program is.
    /// </summary>
    public required int ProgramStart { get; init; }

    /// <summary>
    ///  Gets whether <see cref="ProgramStart"/> is a system variable, rather than the program's own address.
    /// </summary>
    public required bool ProgramStartIsPointer { get; init; }

    /// <summary>
    ///  Gets where the program is.
    /// </summary>
    /// <param name="memory">The memory.</param>
    /// <returns>Its first line's address.</returns>
    internal int Start(IBasicMemory memory) => ProgramStartIsPointer ? BasicProgram.Word(memory, ProgramStart) : ProgramStart;
}
