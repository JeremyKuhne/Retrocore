// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Cpc;

/// <summary>
///  The keys of a CPC, and the switches of the first joystick, by their key numbers: a key's row times 8 plus its
///  column (SOFT 968, Appendix I).
/// </summary>
public enum CpcKey
{
    /// <summary>
    ///  The up arrow.
    /// </summary>
    CursorUp = 0,

    /// <summary>
    ///  The right arrow.
    /// </summary>
    CursorRight,

    /// <summary>
    ///  The down arrow.
    /// </summary>
    CursorDown,

    /// <summary>
    ///  Function key 9, on the keypad.
    /// </summary>
    F9,

    /// <summary>
    ///  Function key 6.
    /// </summary>
    F6,

    /// <summary>
    ///  Function key 3.
    /// </summary>
    F3,

    /// <summary>
    ///  The small ENTER key.
    /// </summary>
    KeypadEnter,

    /// <summary>
    ///  The keypad's point.
    /// </summary>
    KeypadPeriod,

    /// <summary>
    ///  The left arrow.
    /// </summary>
    CursorLeft,

    /// <summary>
    ///  COPY.
    /// </summary>
    Copy,

    /// <summary>
    ///  Function key 7.
    /// </summary>
    F7,

    /// <summary>
    ///  Function key 8.
    /// </summary>
    F8,

    /// <summary>
    ///  Function key 5.
    /// </summary>
    F5,

    /// <summary>
    ///  Function key 1.
    /// </summary>
    F1,

    /// <summary>
    ///  Function key 2.
    /// </summary>
    F2,

    /// <summary>
    ///  Function key 0.
    /// </summary>
    F0,

    /// <summary>
    ///  CLR.
    /// </summary>
    Clr,

    /// <summary>
    ///  <c>[</c>, and <c>{</c> with SHIFT.
    /// </summary>
    OpenBracket,

    /// <summary>
    ///  The large ENTER key, RETURN on the 6128.
    /// </summary>
    Return,

    /// <summary>
    ///  <c>]</c>, and <c>}</c> with SHIFT.
    /// </summary>
    CloseBracket,

    /// <summary>
    ///  Function key 4.
    /// </summary>
    F4,

    /// <summary>
    ///  SHIFT, of which there are two.
    /// </summary>
    Shift,

    /// <summary>
    ///  The backslash, and the grave accent with SHIFT.
    /// </summary>
    Backslash,

    /// <summary>
    ///  CTRL.
    /// </summary>
    Control,

    /// <summary>
    ///  The up arrow character, ASCII's <c>^</c>, and the pound sign with SHIFT.
    /// </summary>
    Caret,

    /// <summary>
    ///  <c>-</c>, and <c>=</c> with SHIFT.
    /// </summary>
    Minus,

    /// <summary>
    ///  <c>@</c>, and <c>|</c> with SHIFT.
    /// </summary>
    At,

    /// <summary>
    ///  P.
    /// </summary>
    P,

    /// <summary>
    ///  <c>;</c>, and <c>+</c> with SHIFT.
    /// </summary>
    Semicolon,

    /// <summary>
    ///  <c>:</c>, and <c>*</c> with SHIFT.
    /// </summary>
    Colon,

    /// <summary>
    ///  <c>/</c>, and <c>?</c> with SHIFT.
    /// </summary>
    Slash,

    /// <summary>
    ///  <c>.</c>, and <c>&gt;</c> with SHIFT.
    /// </summary>
    Period,

    /// <summary>
    ///  0, and <c>_</c> with SHIFT.
    /// </summary>
    D0,

    /// <summary>
    ///  9, and <c>)</c> with SHIFT.
    /// </summary>
    D9,

    /// <summary>
    ///  O.
    /// </summary>
    O,

    /// <summary>
    ///  I.
    /// </summary>
    I,

    /// <summary>
    ///  L.
    /// </summary>
    L,

    /// <summary>
    ///  K.
    /// </summary>
    K,

    /// <summary>
    ///  M.
    /// </summary>
    M,

    /// <summary>
    ///  <c>,</c>, and <c>&lt;</c> with SHIFT.
    /// </summary>
    Comma,

    /// <summary>
    ///  8, and <c>(</c> with SHIFT.
    /// </summary>
    D8,

    /// <summary>
    ///  7, and <c>'</c> with SHIFT.
    /// </summary>
    D7,

    /// <summary>
    ///  U.
    /// </summary>
    U,

    /// <summary>
    ///  Y.
    /// </summary>
    Y,

    /// <summary>
    ///  H.
    /// </summary>
    H,

    /// <summary>
    ///  J.
    /// </summary>
    J,

    /// <summary>
    ///  N.
    /// </summary>
    N,

    /// <summary>
    ///  The space bar.
    /// </summary>
    Space,

    /// <summary>
    ///  6, and <c>&amp;</c> with SHIFT, and the second joystick's up.
    /// </summary>
    D6,

    /// <summary>
    ///  5, and <c>%</c> with SHIFT, and its down.
    /// </summary>
    D5,

    /// <summary>
    ///  R, and its left.
    /// </summary>
    R,

    /// <summary>
    ///  T, and its right.
    /// </summary>
    T,

    /// <summary>
    ///  G, and its fire 2.
    /// </summary>
    G,

    /// <summary>
    ///  F, and its fire 1.
    /// </summary>
    F,

    /// <summary>
    ///  B, and its spare switch.
    /// </summary>
    B,

    /// <summary>
    ///  V.
    /// </summary>
    V,

    /// <summary>
    ///  4, and <c>$</c> with SHIFT.
    /// </summary>
    D4,

    /// <summary>
    ///  3, and <c>#</c> with SHIFT.
    /// </summary>
    D3,

    /// <summary>
    ///  E.
    /// </summary>
    E,

    /// <summary>
    ///  W.
    /// </summary>
    W,

    /// <summary>
    ///  S.
    /// </summary>
    S,

    /// <summary>
    ///  D.
    /// </summary>
    D,

    /// <summary>
    ///  C.
    /// </summary>
    C,

    /// <summary>
    ///  X.
    /// </summary>
    X,

    /// <summary>
    ///  1, and <c>!</c> with SHIFT.
    /// </summary>
    D1,

    /// <summary>
    ///  2, and the quotation mark with SHIFT.
    /// </summary>
    D2,

    /// <summary>
    ///  ESC, which breaks a program.
    /// </summary>
    Escape,

    /// <summary>
    ///  Q.
    /// </summary>
    Q,

    /// <summary>
    ///  TAB.
    /// </summary>
    Tab,

    /// <summary>
    ///  A.
    /// </summary>
    A,

    /// <summary>
    ///  CAPS LOCK.
    /// </summary>
    CapsLock,

    /// <summary>
    ///  Z.
    /// </summary>
    Z,

    /// <summary>
    ///  The first joystick's up.
    /// </summary>
    Joystick1Up,

    /// <summary>
    ///  Its down.
    /// </summary>
    Joystick1Down,

    /// <summary>
    ///  Its left.
    /// </summary>
    Joystick1Left,

    /// <summary>
    ///  Its right.
    /// </summary>
    Joystick1Right,

    /// <summary>
    ///  Its fire 2.
    /// </summary>
    Joystick1Fire2,

    /// <summary>
    ///  Its fire 1.
    /// </summary>
    Joystick1Fire1,

    /// <summary>
    ///  Its spare switch.
    /// </summary>
    Joystick1Spare,

    /// <summary>
    ///  DEL.
    /// </summary>
    Delete
}
