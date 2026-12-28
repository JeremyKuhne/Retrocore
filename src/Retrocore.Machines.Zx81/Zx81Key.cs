// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Zx81;

/// <summary>
///  The 40 keys of the ZX80 and ZX81: the half-row in bits 3 to 5, numbered by the address line that selects it, A8 to
///  A15, and the bit that reads it in bits 0 to 2, from the outside key (the circuit diagram in the ZX80's
///  <i>Assembly Instructions</i>).
/// </summary>
public enum Zx81Key
{
    /// <summary>
    ///  SHIFT.
    /// </summary>
    Shift = 0x00,

    /// <summary>
    ///  Z.
    /// </summary>
    Z,

    /// <summary>
    ///  X.
    /// </summary>
    X,

    /// <summary>
    ///  C.
    /// </summary>
    C,

    /// <summary>
    ///  V.
    /// </summary>
    V,

    /// <summary>
    ///  A.
    /// </summary>
    A = 0x08,

    /// <summary>
    ///  S.
    /// </summary>
    S,

    /// <summary>
    ///  D.
    /// </summary>
    D,

    /// <summary>
    ///  F.
    /// </summary>
    F,

    /// <summary>
    ///  G.
    /// </summary>
    G,

    /// <summary>
    ///  Q.
    /// </summary>
    Q = 0x10,

    /// <summary>
    ///  W.
    /// </summary>
    W,

    /// <summary>
    ///  E.
    /// </summary>
    E,

    /// <summary>
    ///  R.
    /// </summary>
    R,

    /// <summary>
    ///  T.
    /// </summary>
    T,

    /// <summary>
    ///  1.
    /// </summary>
    D1 = 0x18,

    /// <summary>
    ///  2.
    /// </summary>
    D2,

    /// <summary>
    ///  3.
    /// </summary>
    D3,

    /// <summary>
    ///  4.
    /// </summary>
    D4,

    /// <summary>
    ///  5.
    /// </summary>
    D5,

    /// <summary>
    ///  0.
    /// </summary>
    D0 = 0x20,

    /// <summary>
    ///  9.
    /// </summary>
    D9,

    /// <summary>
    ///  8.
    /// </summary>
    D8,

    /// <summary>
    ///  7.
    /// </summary>
    D7,

    /// <summary>
    ///  6.
    /// </summary>
    D6,

    /// <summary>
    ///  P.
    /// </summary>
    P = 0x28,

    /// <summary>
    ///  O.
    /// </summary>
    O,

    /// <summary>
    ///  I.
    /// </summary>
    I,

    /// <summary>
    ///  U.
    /// </summary>
    U,

    /// <summary>
    ///  Y.
    /// </summary>
    Y,

    /// <summary>
    ///  NEWLINE.
    /// </summary>
    NewLine = 0x30,

    /// <summary>
    ///  L.
    /// </summary>
    L,

    /// <summary>
    ///  K.
    /// </summary>
    K,

    /// <summary>
    ///  J.
    /// </summary>
    J,

    /// <summary>
    ///  H.
    /// </summary>
    H,

    /// <summary>
    ///  SPACE, which is BREAK too.
    /// </summary>
    Space = 0x38,

    /// <summary>
    ///  The full stop.
    /// </summary>
    Period,

    /// <summary>
    ///  M.
    /// </summary>
    M,

    /// <summary>
    ///  N.
    /// </summary>
    N,

    /// <summary>
    ///  B.
    /// </summary>
    B
}
