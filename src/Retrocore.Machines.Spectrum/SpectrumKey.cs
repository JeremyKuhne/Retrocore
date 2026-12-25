// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Spectrum;

/// <summary>
///  The Spectrum's 40 keys: the half-row in bits 3 to 5, numbered by the address line that selects it, A8 to A15, and
///  the bit that reads it in bits 0 to 2, from the outside key (<i>ZX Spectrum BASIC Programming</i>, chapter 23).
/// </summary>
/// <remarks>
///  <para>
///   From <see cref="Edit"/> are the keys that the Spectrum+ and the later models add, each of which closes two of the
///   40's contacts: one of the shifts and another (<i>Spectrum 128 Service Manual</i>, 5.4.5 to 5.4.7).
///  </para>
/// </remarks>
public enum SpectrumKey
{
    /// <summary>
    ///  CAPS SHIFT.
    /// </summary>
    CapsShift = 0x00,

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
    ///  ENTER.
    /// </summary>
    Enter = 0x30,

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
    ///  SPACE.
    /// </summary>
    Space = 0x38,

    /// <summary>
    ///  SYMBOL SHIFT.
    /// </summary>
    SymbolShift,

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
    B,

    /// <summary>
    ///  EDIT: CAPS SHIFT and 1.
    /// </summary>
    Edit = 0x40,

    /// <summary>
    ///  CAPS LOCK: CAPS SHIFT and 2.
    /// </summary>
    CapsLock,

    /// <summary>
    ///  TRUE VIDEO: CAPS SHIFT and 3.
    /// </summary>
    TrueVideo,

    /// <summary>
    ///  INV. VIDEO: CAPS SHIFT and 4.
    /// </summary>
    InverseVideo,

    /// <summary>
    ///  Cursor left: CAPS SHIFT and 5.
    /// </summary>
    Left,

    /// <summary>
    ///  Cursor down: CAPS SHIFT and 6.
    /// </summary>
    Down,

    /// <summary>
    ///  Cursor up: CAPS SHIFT and 7.
    /// </summary>
    Up,

    /// <summary>
    ///  Cursor right: CAPS SHIFT and 8.
    /// </summary>
    Right,

    /// <summary>
    ///  GRAPH: CAPS SHIFT and 9.
    /// </summary>
    Graphics,

    /// <summary>
    ///  DELETE: CAPS SHIFT and 0.
    /// </summary>
    Delete,

    /// <summary>
    ///  BREAK: CAPS SHIFT and SPACE.
    /// </summary>
    Break,

    /// <summary>
    ///  EXTEND MODE: CAPS SHIFT and SYMBOL SHIFT.
    /// </summary>
    ExtendMode,

    /// <summary>
    ///  The semicolon: SYMBOL SHIFT and O.
    /// </summary>
    Semicolon,

    /// <summary>
    ///  The quotation mark: SYMBOL SHIFT and P.
    /// </summary>
    Quote,

    /// <summary>
    ///  The comma: SYMBOL SHIFT and N.
    /// </summary>
    Comma,

    /// <summary>
    ///  The full stop: SYMBOL SHIFT and M.
    /// </summary>
    Period
}
