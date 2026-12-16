// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Coleco;

/// <summary>
///  The Adam keyboard's keys, each its place in the matrix: the row (Y0-Y12) times 8 plus the column (X0-X7).
/// </summary>
/// <remarks>
///  <para>
///   The matrix and the keys' names are MAME's <c>kb.cpp</c> (BSD-3-Clause, Curt Coder); a digit or symbol key is
///   named by its unshifted character and gives its shifted one with SHIFT.
///  </para>
/// </remarks>
public enum AdamKey
{
    /// <summary>
    ///  WILD CARD (Y0, X0).
    /// </summary>
    WildCard = 0,

    /// <summary>
    ///  smart key I (Y0, X1).
    /// </summary>
    SmartI = 1,

    /// <summary>
    ///  smart key II (Y0, X2).
    /// </summary>
    SmartII = 2,

    /// <summary>
    ///  smart key III (Y0, X3).
    /// </summary>
    SmartIII = 3,

    /// <summary>
    ///  smart key IV (Y0, X4).
    /// </summary>
    SmartIV = 4,

    /// <summary>
    ///  smart key V (Y0, X5).
    /// </summary>
    SmartV = 5,

    /// <summary>
    ///  smart key VI (Y0, X6).
    /// </summary>
    SmartVI = 6,

    /// <summary>
    ///  UNDO (Y0, X7).
    /// </summary>
    Undo = 7,

    /// <summary>
    ///  1 and ! (Y1, X0).
    /// </summary>
    D1 = 8,

    /// <summary>
    ///  2 and @ (Y1, X1).
    /// </summary>
    D2 = 9,

    /// <summary>
    ///  3 and # (Y1, X2).
    /// </summary>
    D3 = 10,

    /// <summary>
    ///  4 and $ (Y1, X3).
    /// </summary>
    D4 = 11,

    /// <summary>
    ///  5 and % (Y1, X4).
    /// </summary>
    D5 = 12,

    /// <summary>
    ///  6 and _ (Y1, X5).
    /// </summary>
    D6 = 13,

    /// <summary>
    ///  7 and &amp; (Y1, X6).
    /// </summary>
    D7 = 14,

    /// <summary>
    ///  8 and * (Y1, X7).
    /// </summary>
    D8 = 15,

    /// <summary>
    ///  TAB (Y2, X0).
    /// </summary>
    Tab = 16,

    /// <summary>
    ///  Q (Y2, X1).
    /// </summary>
    Q = 17,

    /// <summary>
    ///  W (Y2, X2).
    /// </summary>
    W = 18,

    /// <summary>
    ///  E (Y2, X3).
    /// </summary>
    E = 19,

    /// <summary>
    ///  R (Y2, X4).
    /// </summary>
    R = 20,

    /// <summary>
    ///  T (Y2, X5).
    /// </summary>
    T = 21,

    /// <summary>
    ///  Y (Y2, X6).
    /// </summary>
    Y = 22,

    /// <summary>
    ///  U (Y2, X7).
    /// </summary>
    U = 23,

    /// <summary>
    ///  A (Y3, X0).
    /// </summary>
    A = 24,

    /// <summary>
    ///  S (Y3, X1).
    /// </summary>
    S = 25,

    /// <summary>
    ///  D (Y3, X2).
    /// </summary>
    D = 26,

    /// <summary>
    ///  F (Y3, X3).
    /// </summary>
    F = 27,

    /// <summary>
    ///  G (Y3, X4).
    /// </summary>
    G = 28,

    /// <summary>
    ///  H (Y3, X5).
    /// </summary>
    H = 29,

    /// <summary>
    ///  J (Y3, X6).
    /// </summary>
    J = 30,

    /// <summary>
    ///  K (Y3, X7).
    /// </summary>
    K = 31,

    /// <summary>
    ///  Z (Y4, X0).
    /// </summary>
    Z = 32,

    /// <summary>
    ///  X (Y4, X1).
    /// </summary>
    X = 33,

    /// <summary>
    ///  C (Y4, X2).
    /// </summary>
    C = 34,

    /// <summary>
    ///  V (Y4, X3).
    /// </summary>
    V = 35,

    /// <summary>
    ///  B (Y4, X4).
    /// </summary>
    B = 36,

    /// <summary>
    ///  N (Y4, X5).
    /// </summary>
    N = 37,

    /// <summary>
    ///  M (Y4, X6).
    /// </summary>
    M = 38,

    /// <summary>
    ///  , and &lt; (Y4, X7).
    /// </summary>
    Comma = 39,

    /// <summary>
    ///  9 and ( (Y5, X0).
    /// </summary>
    D9 = 40,

    /// <summary>
    ///  0 and ) (Y5, X1).
    /// </summary>
    D0 = 41,

    /// <summary>
    ///  - and ` (Y5, X2).
    /// </summary>
    Minus = 42,

    /// <summary>
    ///  + and = (Y5, X3).
    /// </summary>
    Plus = 43,

    /// <summary>
    ///  ^ and ~ (Y5, X4).
    /// </summary>
    Caret = 44,

    /// <summary>
    ///  L (Y5, X5).
    /// </summary>
    L = 45,

    /// <summary>
    ///  ; and : (Y5, X6).
    /// </summary>
    Semicolon = 46,

    /// <summary>
    ///  ' and " (Y5, X7).
    /// </summary>
    Quote = 47,

    /// <summary>
    ///  I (Y6, X0).
    /// </summary>
    I = 48,

    /// <summary>
    ///  O (Y6, X1).
    /// </summary>
    O = 49,

    /// <summary>
    ///  P (Y6, X2).
    /// </summary>
    P = 50,

    /// <summary>
    ///  [ and { (Y6, X3).
    /// </summary>
    OpenBracket = 51,

    /// <summary>
    ///  ] and } (Y6, X4).
    /// </summary>
    CloseBracket = 52,

    /// <summary>
    ///  . and &gt; (Y6, X5).
    /// </summary>
    Period = 53,

    /// <summary>
    ///  / and ? (Y6, X6).
    /// </summary>
    Slash = 54,

    /// <summary>
    ///  RETURN (Y6, X7).
    /// </summary>
    Return = 55,

    /// <summary>
    ///  \ and | (Y7, X0).
    /// </summary>
    Backslash = 56,

    /// <summary>
    ///  ESCAPE/WP (Y7, X1).
    /// </summary>
    Escape = 57,

    /// <summary>
    ///  the space bar (Y7, X4).
    /// </summary>
    Space = 60,

    /// <summary>
    ///  MOVE/COPY (Y7, X5).
    /// </summary>
    MoveCopy = 61,

    /// <summary>
    ///  STORE/GET (Y7, X6).
    /// </summary>
    StoreGet = 62,

    /// <summary>
    ///  CLEAR (Y7, X7).
    /// </summary>
    Clear = 63,

    /// <summary>
    ///  the up arrow (Y8, X0).
    /// </summary>
    Up = 64,

    /// <summary>
    ///  the right arrow (Y8, X1).
    /// </summary>
    Right = 65,

    /// <summary>
    ///  the down arrow (Y8, X2).
    /// </summary>
    Down = 66,

    /// <summary>
    ///  the left arrow (Y8, X3).
    /// </summary>
    Left = 67,

    /// <summary>
    ///  BACKSPACE (Y8, X4).
    /// </summary>
    Backspace = 68,

    /// <summary>
    ///  INSERT (Y8, X5).
    /// </summary>
    Insert = 69,

    /// <summary>
    ///  PRINT (Y8, X6).
    /// </summary>
    Print = 70,

    /// <summary>
    ///  DELETE (Y8, X7).
    /// </summary>
    Delete = 71,

    /// <summary>
    ///  CONTROL (Y9, X0).
    /// </summary>
    Control = 72,

    /// <summary>
    ///  SHIFT (Y10, X0).
    /// </summary>
    Shift = 80,

    /// <summary>
    ///  LOCK (Y11, X0).
    /// </summary>
    Lock = 88,

    /// <summary>
    ///  HOME (Y12, X0).
    /// </summary>
    Home = 96
}
