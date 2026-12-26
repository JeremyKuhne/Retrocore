// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Basic;

/// <summary>
///  Where a version of Locomotive BASIC keeps what it works with. They are words unless another size is given.
/// </summary>
/// <remarks>
///  <para>
///   No manual lists them: they are what the two ROMs' code uses, found through what the documents say of them, such as
///   the program's start at <c>$0170</c> and the stack for loops (<i>The Anatomy of the CPC's</i>, chapters 3.1 and 3.2).
///  </para>
/// </remarks>
internal sealed class LocomotiveLayout
{
    /// <summary>
    ///  Gets BASIC 1.0's, the 464's.
    /// </summary>
    internal static LocomotiveLayout Version10 { get; } = new()
    {
        ErrorLine = 0xADA6,
        ErrorText = 0xADA8,
        ErrorNumber = 0xADAA,
        ContinueText = 0xADAB,
        ContinueLine = 0xADAD,
        ErrorHandler = 0xADAF,
        InErrorHandler = 0xADB1,
        VariableLists = 0xADD0,
        FunctionList = 0xAE04,
        ArrayLists = 0xAE06,
        DefaultTypes = 0xAE0C,
        DataLine = 0xAE2E,
        DataText = 0xAE30,
        StatementStack = 0xAE32,
        StatementText = 0xAE34,
        CurrentLine = 0xAE36,
        LastByte = 0xAE7B,
        ProgramBase = 0xAE81,
        ProgramEnd = 0xAE83,
        Variables = 0xAE85,
        Arrays = 0xAE87,
        FreeStart = 0xAE89,
        Stack = 0xAE8B,
        StackPointer = 0xB08B,
        StringBottom = 0xB08D,
        StringTop = 0xB08F,
        AngleMode = 0xB8F7
    };

    /// <summary>
    ///  Gets BASIC 1.1's, the 664's and 6128's.
    /// </summary>
    internal static LocomotiveLayout Version11 { get; } = new()
    {
        ErrorLine = 0xAD8C,
        ErrorText = 0xAD8E,
        ErrorNumber = 0xAD90,
        ContinueText = 0xAD92,
        ContinueLine = 0xAD94,
        ErrorHandler = 0xAD96,
        InErrorHandler = 0xAD98,
        VariableLists = 0xADB7,
        FunctionList = 0xADEB,
        ArrayLists = 0xADED,
        DefaultTypes = 0xADF3,
        DataLine = 0xAE15,
        DataText = 0xAE17,
        StatementStack = 0xAE19,
        StatementText = 0xAE1B,
        CurrentLine = 0xAE1D,
        LastByte = 0xAE5E,
        ProgramBase = 0xAE64,
        ProgramEnd = 0xAE66,
        Variables = 0xAE68,
        Arrays = 0xAE6A,
        FreeStart = 0xAE6C,
        Stack = 0xAE6F,
        StackPointer = 0xB06F,
        StringBottom = 0xB071,
        StringTop = 0xB073,
        AngleMode = 0xB113
    };

    /// <summary>
    ///  Gets the line of the last error, as <see cref="CurrentLine"/> has it.
    /// </summary>
    internal required int ErrorLine { get; init; }

    /// <summary>
    ///  Gets the statement of the last error.
    /// </summary>
    internal required int ErrorText { get; init; }

    /// <summary>
    ///  Gets the last error's number, a byte.
    /// </summary>
    internal required int ErrorNumber { get; init; }

    /// <summary>
    ///  Gets where <c>CONT</c> goes on, or 0 if it can't.
    /// </summary>
    internal required int ContinueText { get; init; }

    /// <summary>
    ///  Gets the line that <c>CONT</c> goes on in.
    /// </summary>
    internal required int ContinueLine { get; init; }

    /// <summary>
    ///  Gets the line that <c>ON ERROR GOTO</c> gave, or 0.
    /// </summary>
    internal required int ErrorHandler { get; init; }

    /// <summary>
    ///  Gets whether an error is being handled, a byte.
    /// </summary>
    internal required int InErrorHandler { get; init; }

    /// <summary>
    ///  Gets the lists of variables, one for each letter that a name can start with. Each is the first one's place after
    ///  <see cref="Variables"/>, and 0 for none.
    /// </summary>
    internal required int VariableLists { get; init; }

    /// <summary>
    ///  Gets the list of functions that <c>DEF FN</c> made.
    /// </summary>
    internal required int FunctionList { get; init; }

    /// <summary>
    ///  Gets the lists of arrays: of reals, integers and strings. Each is the first one's place after <see cref="Arrays"/>.
    /// </summary>
    internal required int ArrayLists { get; init; }

    /// <summary>
    ///  Gets the types of names without a type's sign, a byte for each first letter.
    /// </summary>
    internal required int DefaultTypes { get; init; }

    /// <summary>
    ///  Gets the line of the last <c>DATA</c> that was read.
    /// </summary>
    internal required int DataLine { get; init; }

    /// <summary>
    ///  Gets where the last <c>READ</c> stopped.
    /// </summary>
    internal required int DataText { get; init; }

    /// <summary>
    ///  Gets the stack's pointer as the current statement started.
    /// </summary>
    internal required int StatementStack { get; init; }

    /// <summary>
    ///  Gets where the current statement starts: the byte before it.
    /// </summary>
    internal required int StatementText { get; init; }

    /// <summary>
    ///  Gets the line that runs: where its number is, or 0 for a line that was typed.
    /// </summary>
    internal required int CurrentLine { get; init; }

    /// <summary>
    ///  Gets <c>HIMEM</c>, the last byte that BASIC uses.
    /// </summary>
    internal required int LastByte { get; init; }

    /// <summary>
    ///  Gets the byte before the program.
    /// </summary>
    internal required int ProgramBase { get; init; }

    /// <summary>
    ///  Gets the first byte after the program.
    /// </summary>
    internal required int ProgramEnd { get; init; }

    /// <summary>
    ///  Gets the variables.
    /// </summary>
    internal required int Variables { get; init; }

    /// <summary>
    ///  Gets the arrays.
    /// </summary>
    internal required int Arrays { get; init; }

    /// <summary>
    ///  Gets the first byte after the arrays.
    /// </summary>
    internal required int FreeStart { get; init; }

    /// <summary>
    ///  Gets BASIC's own stack, for loops and subroutines, itself and not a pointer. It is 512 bytes.
    /// </summary>
    internal required int Stack { get; init; }

    /// <summary>
    ///  Gets the first free byte of the stack, which grows upward.
    /// </summary>
    internal required int StackPointer { get; init; }

    /// <summary>
    ///  Gets the byte before the lowest string.
    /// </summary>
    internal required int StringBottom { get; init; }

    /// <summary>
    ///  Gets the last byte of the strings.
    /// </summary>
    internal required int StringTop { get; init; }

    /// <summary>
    ///  Gets whether <c>DEG</c> has set angles in degrees, a byte that the firmware has.
    /// </summary>
    internal required int AngleMode { get; init; }
}
