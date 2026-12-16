// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Lisa;

/// <summary>
///  The Lisa's keys, by the code the keyboard sends for each: the key's place in the matrix the keyboard's COP scans,
///  its bit in bits 5-6 (1-3) and its line in bits 0-4. A key going down sends the code with bit 7 set, going up the
///  code alone (the Hardware Reference Manual's page 2-21 and figure 2-15).
/// </summary>
/// <remarks>
///  <para>
///   The codes are those of the LisaKeys project, which talks to real Lisa keyboards, and of LisaEm. MAME's matrix
///   agrees but for the US keyboard's <c>\ |</c>, which it puts at <c>$43</c>, the place of the key the European
///   keyboards add; it is <c>$42</c> here. Bit 0 of each line has no key, as in MAME.
///  </para>
/// </remarks>
public enum LisaKey : byte
{
    /// <summary>
    ///  The keypad's Clear.
    /// </summary>
    Clear = 0x20,

    /// <summary>
    ///  The keypad's -.
    /// </summary>
    KeypadMinus = 0x21,

    /// <summary>
    ///  The keypad's +.
    /// </summary>
    KeypadPlus = 0x22,

    /// <summary>
    ///  The keypad's *.
    /// </summary>
    KeypadMultiply = 0x23,

    /// <summary>
    ///  The keypad's 7.
    /// </summary>
    Keypad7 = 0x24,

    /// <summary>
    ///  The keypad's 8.
    /// </summary>
    Keypad8 = 0x25,

    /// <summary>
    ///  The keypad's 9.
    /// </summary>
    Keypad9 = 0x26,

    /// <summary>
    ///  The keypad's /.
    /// </summary>
    KeypadDivide = 0x27,

    /// <summary>
    ///  The keypad's 4.
    /// </summary>
    Keypad4 = 0x28,

    /// <summary>
    ///  The keypad's 5.
    /// </summary>
    Keypad5 = 0x29,

    /// <summary>
    ///  The keypad's 6.
    /// </summary>
    Keypad6 = 0x2A,

    /// <summary>
    ///  The keypad's ,.
    /// </summary>
    KeypadComma = 0x2B,

    /// <summary>
    ///  The keypad's ..
    /// </summary>
    KeypadPeriod = 0x2C,

    /// <summary>
    ///  The keypad's 2.
    /// </summary>
    Keypad2 = 0x2D,

    /// <summary>
    ///  The keypad's 3.
    /// </summary>
    Keypad3 = 0x2E,

    /// <summary>
    ///  The keypad's Enter.
    /// </summary>
    KeypadEnter = 0x2F,

    /// <summary>
    ///  - _.
    /// </summary>
    Minus = 0x40,

    /// <summary>
    ///  = +.
    /// </summary>
    Equals = 0x41,

    /// <summary>
    ///  \ |.
    /// </summary>
    Backslash = 0x42,

    /// <summary>
    ///  &lt; &gt;, on keyboards outside the US only.
    /// </summary>
    LessGreater = 0x43,

    /// <summary>
    ///  P.
    /// </summary>
    P = 0x44,

    /// <summary>
    ///  Backspace.
    /// </summary>
    Backspace = 0x45,

    /// <summary>
    ///  Enter, on the main keyboard.
    /// </summary>
    Enter = 0x46,

    /// <summary>
    ///  Return.
    /// </summary>
    Return = 0x48,

    /// <summary>
    ///  The keypad's 0.
    /// </summary>
    Keypad0 = 0x49,

    /// <summary>
    ///  / ?.
    /// </summary>
    Slash = 0x4C,

    /// <summary>
    ///  The keypad's 1.
    /// </summary>
    Keypad1 = 0x4D,

    /// <summary>
    ///  The right Option.
    /// </summary>
    RightOption = 0x4E,

    /// <summary>
    ///  9 (.
    /// </summary>
    D9 = 0x50,

    /// <summary>
    ///  0 ).
    /// </summary>
    D0 = 0x51,

    /// <summary>
    ///  U.
    /// </summary>
    U = 0x52,

    /// <summary>
    ///  I.
    /// </summary>
    I = 0x53,

    /// <summary>
    ///  J.
    /// </summary>
    J = 0x54,

    /// <summary>
    ///  K.
    /// </summary>
    K = 0x55,

    /// <summary>
    ///  [ {.
    /// </summary>
    LeftBracket = 0x56,

    /// <summary>
    ///  ] }.
    /// </summary>
    RightBracket = 0x57,

    /// <summary>
    ///  M.
    /// </summary>
    M = 0x58,

    /// <summary>
    ///  L.
    /// </summary>
    L = 0x59,

    /// <summary>
    ///  ; :.
    /// </summary>
    Semicolon = 0x5A,

    /// <summary>
    ///  ' ".
    /// </summary>
    Quote = 0x5B,

    /// <summary>
    ///  The space bar.
    /// </summary>
    Space = 0x5C,

    /// <summary>
    ///  , &lt;.
    /// </summary>
    Comma = 0x5D,

    /// <summary>
    ///  . &gt;.
    /// </summary>
    Period = 0x5E,

    /// <summary>
    ///  O.
    /// </summary>
    O = 0x5F,

    /// <summary>
    ///  E.
    /// </summary>
    E = 0x60,

    /// <summary>
    ///  6 ^.
    /// </summary>
    D6 = 0x61,

    /// <summary>
    ///  7 &amp;.
    /// </summary>
    D7 = 0x62,

    /// <summary>
    ///  8 *.
    /// </summary>
    D8 = 0x63,

    /// <summary>
    ///  5 %.
    /// </summary>
    D5 = 0x64,

    /// <summary>
    ///  R.
    /// </summary>
    R = 0x65,

    /// <summary>
    ///  T.
    /// </summary>
    T = 0x66,

    /// <summary>
    ///  Y.
    /// </summary>
    Y = 0x67,

    /// <summary>
    ///  ` ~.
    /// </summary>
    Grave = 0x68,

    /// <summary>
    ///  F.
    /// </summary>
    F = 0x69,

    /// <summary>
    ///  G.
    /// </summary>
    G = 0x6A,

    /// <summary>
    ///  H.
    /// </summary>
    H = 0x6B,

    /// <summary>
    ///  V.
    /// </summary>
    V = 0x6C,

    /// <summary>
    ///  C.
    /// </summary>
    C = 0x6D,

    /// <summary>
    ///  B.
    /// </summary>
    B = 0x6E,

    /// <summary>
    ///  N.
    /// </summary>
    N = 0x6F,

    /// <summary>
    ///  A.
    /// </summary>
    A = 0x70,

    /// <summary>
    ///  2 @.
    /// </summary>
    D2 = 0x71,

    /// <summary>
    ///  3 #.
    /// </summary>
    D3 = 0x72,

    /// <summary>
    ///  4 $.
    /// </summary>
    D4 = 0x73,

    /// <summary>
    ///  1 !.
    /// </summary>
    D1 = 0x74,

    /// <summary>
    ///  Q.
    /// </summary>
    Q = 0x75,

    /// <summary>
    ///  S.
    /// </summary>
    S = 0x76,

    /// <summary>
    ///  W.
    /// </summary>
    W = 0x77,

    /// <summary>
    ///  Tab.
    /// </summary>
    Tab = 0x78,

    /// <summary>
    ///  Z.
    /// </summary>
    Z = 0x79,

    /// <summary>
    ///  X.
    /// </summary>
    X = 0x7A,

    /// <summary>
    ///  D.
    /// </summary>
    D = 0x7B,

    /// <summary>
    ///  The left Option.
    /// </summary>
    LeftOption = 0x7C,

    /// <summary>
    ///  Alpha Lock, which locks down.
    /// </summary>
    AlphaLock = 0x7D,

    /// <summary>
    ///  Shift.
    /// </summary>
    Shift = 0x7E,

    /// <summary>
    ///  The Apple (command) key.
    /// </summary>
    Command = 0x7F
}
