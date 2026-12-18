// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Basic;

/// <summary>
///  The steps a statement's tokens are checked and made by, the routines its SYNTAX_TABLE entry lists.
/// </summary>
internal enum SmartBasicStep
{
    /// <summary>
    ///  SYNTAX_LET: a variable, <c>=</c> and a value of its type.
    /// </summary>
    Let,

    /// <summary>
    ///  SYNTAX_LINE_NUMBER: a line number.
    /// </summary>
    LineNumber,

    /// <summary>
    ///  SYNTAX_RUN: an optional line number.
    /// </summary>
    Run,

    /// <summary>
    ///  SYNTAX_DEL: a line range.
    /// </summary>
    Del,

    /// <summary>
    ///  SYNTAX_LIST: an optional line range.
    /// </summary>
    List,

    /// <summary>
    ///  SYNTAX_REM: the rest of the line as text.
    /// </summary>
    Rem,

    /// <summary>
    ///  SYNTAX_DATA: text to a colon outside quotes.
    /// </summary>
    Data,

    /// <summary>
    ///  SYNTAX_FOR_VARIABLE: a number variable, <c>=</c> and a number.
    /// </summary>
    ForVariable,

    /// <summary>
    ///  SYNTAX_TO: <c>TO</c>.
    /// </summary>
    To,

    /// <summary>
    ///  SYNTAX_NUMBER: a number expression.
    /// </summary>
    Number,

    /// <summary>
    ///  SYNTAX_STEP: an optional <c>STEP</c> and number.
    /// </summary>
    StepNumber,

    /// <summary>
    ///  SYNTAX_EXPRESSION: an expression of either type.
    /// </summary>
    Expression,

    /// <summary>
    ///  SYNTAX_THEN: <c>THEN</c> and a line number or a statement, or <c>GOTO</c> and a line number.
    /// </summary>
    Then,

    /// <summary>
    ///  SYNTAX_DEF: <c>FN</c>, a name, <c>=</c> and a number.
    /// </summary>
    Def,

    /// <summary>
    ///  SYNTAX_NEXT: optional variables.
    /// </summary>
    Next,

    /// <summary>
    ///  SYNTAX_VARIABLES: variables, separated by commas.
    /// </summary>
    Variables,

    /// <summary>
    ///  SYNTAX_INPUT: an optional prompt and <c>;</c>, then variables.
    /// </summary>
    Input,

    /// <summary>
    ///  SYNTAX_ON: <c>GOTO</c> or <c>GOSUB</c> and line numbers.
    /// </summary>
    On,

    /// <summary>
    ///  SYNTAX_GOTO: <c>GOTO</c>.
    /// </summary>
    GoTo,

    /// <summary>
    ///  SYNTAX_PRINT: expressions and separators.
    /// </summary>
    Print,

    /// <summary>
    ///  SYNTAX_VARIABLE: a variable.
    /// </summary>
    Variable,

    /// <summary>
    ///  SYNTAX_COMMA: a comma.
    /// </summary>
    Comma,

    /// <summary>
    ///  SYNTAX_OPTIONAL_NUMBER: an optional comma and number.
    /// </summary>
    OptionalNumber,

    /// <summary>
    ///  SYNTAX_HPLOT: an optional <c>TO</c>, then points separated by <c>TO</c>.
    /// </summary>
    Hplot,

    /// <summary>
    ///  SYNTAX_AT: an optional <c>AT</c> and two numbers.
    /// </summary>
    At,

    /// <summary>
    ///  SYNTAX_AT_WORD: <c>AT</c>.
    /// </summary>
    AtWord,

    /// <summary>
    ///  SYNTAX_EQUAL: <c>=</c>.
    /// </summary>
    Equal,

    /// <summary>
    ///  SYNTAX_NUMBER_SIGN: <c>#</c>.
    /// </summary>
    NumberSign,

    /// <summary>
    ///  SYNTAX_COLON: a colon, stored as its own token.
    /// </summary>
    Colon,
}
