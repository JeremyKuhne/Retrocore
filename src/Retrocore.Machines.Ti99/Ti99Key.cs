// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Ti99;

/// <summary>
///  A key of the TI-99/4A keyboard, by its place in the wiring matrix: the column the TMS 9901's P2-P4 select times 8,
///  plus the row, 0 to 7 for the 9901's INT3-INT10 (<see cref="Ti99Keyboard"/>).
/// </summary>
/// <remarks>
///  <para>
///   The wiring matrix labels three keys by their shifted characters: "&gt;" is <see cref="Period"/>, "&lt;"
///   <see cref="Comma"/> and ":" <see cref="Semicolon"/>. Alpha Lock is on the FCTN row too, but in a column of its
///   own driven by P5 (<see cref="Ti99Keyboard.AlphaLock"/>).
///  </para>
/// </remarks>
public enum Ti99Key : byte
{
    /// <summary>
    ///  "=".
    /// </summary>
    Equals = 0,

    /// <summary>
    ///  The space bar.
    /// </summary>
    Space = 1,

    /// <summary>
    ///  ENTER.
    /// </summary>
    Enter = 2,

    /// <summary>
    ///  FCTN.
    /// </summary>
    Function = 4,

    /// <summary>
    ///  SHIFT.
    /// </summary>
    Shift = 5,

    /// <summary>
    ///  CTRL.
    /// </summary>
    Control = 6,

    /// <summary>
    ///  ".", which the matrix labels "&gt;".
    /// </summary>
    Period = 8,

    /// <summary>
    ///  L.
    /// </summary>
    L = 9,

    /// <summary>
    ///  O.
    /// </summary>
    O = 10,

    /// <summary>
    ///  9.
    /// </summary>
    D9 = 11,

    /// <summary>
    ///  2.
    /// </summary>
    D2 = 12,

    /// <summary>
    ///  S.
    /// </summary>
    S = 13,

    /// <summary>
    ///  W.
    /// </summary>
    W = 14,

    /// <summary>
    ///  X.
    /// </summary>
    X = 15,

    /// <summary>
    ///  ",", which the matrix labels "&lt;".
    /// </summary>
    Comma = 16,

    /// <summary>
    ///  K.
    /// </summary>
    K = 17,

    /// <summary>
    ///  I.
    /// </summary>
    I = 18,

    /// <summary>
    ///  8.
    /// </summary>
    D8 = 19,

    /// <summary>
    ///  3.
    /// </summary>
    D3 = 20,

    /// <summary>
    ///  D.
    /// </summary>
    D = 21,

    /// <summary>
    ///  E.
    /// </summary>
    E = 22,

    /// <summary>
    ///  C.
    /// </summary>
    C = 23,

    /// <summary>
    ///  M.
    /// </summary>
    M = 24,

    /// <summary>
    ///  J.
    /// </summary>
    J = 25,

    /// <summary>
    ///  U.
    /// </summary>
    U = 26,

    /// <summary>
    ///  7.
    /// </summary>
    D7 = 27,

    /// <summary>
    ///  4.
    /// </summary>
    D4 = 28,

    /// <summary>
    ///  F.
    /// </summary>
    F = 29,

    /// <summary>
    ///  R.
    /// </summary>
    R = 30,

    /// <summary>
    ///  V.
    /// </summary>
    V = 31,

    /// <summary>
    ///  N.
    /// </summary>
    N = 32,

    /// <summary>
    ///  H.
    /// </summary>
    H = 33,

    /// <summary>
    ///  Y.
    /// </summary>
    Y = 34,

    /// <summary>
    ///  6.
    /// </summary>
    D6 = 35,

    /// <summary>
    ///  5.
    /// </summary>
    D5 = 36,

    /// <summary>
    ///  G.
    /// </summary>
    G = 37,

    /// <summary>
    ///  T.
    /// </summary>
    T = 38,

    /// <summary>
    ///  B.
    /// </summary>
    B = 39,

    /// <summary>
    ///  "/".
    /// </summary>
    Slash = 40,

    /// <summary>
    ///  ";", which the matrix labels ":".
    /// </summary>
    Semicolon = 41,

    /// <summary>
    ///  P.
    /// </summary>
    P = 42,

    /// <summary>
    ///  0.
    /// </summary>
    D0 = 43,

    /// <summary>
    ///  1.
    /// </summary>
    D1 = 44,

    /// <summary>
    ///  A.
    /// </summary>
    A = 45,

    /// <summary>
    ///  Q.
    /// </summary>
    Q = 46,

    /// <summary>
    ///  Z.
    /// </summary>
    Z = 47
}
