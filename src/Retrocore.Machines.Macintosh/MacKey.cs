// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Macintosh;

/// <summary>
///  A key of the U.S. keyboard or, with <see cref="MacKeyboard.KeypadKey"/> set, of the numeric keypad, by the byte it
///  sends as it goes down, from figure 9 of <em>Inside Macintosh</em>'s "The Macintosh Hardware" (February 1985 draft).
///  The built-in keypad's <c>+</c>, <c>*</c>, <c>/</c> and <c>=</c> are from figure 7-6 of the <em>Guide to the
///  Macintosh Family Hardware</em>. The two that only the Macintosh SE's keyboard has are its codes, from figure 8-9,
///  put as such bytes: shifted left, with the low bit set.
/// </summary>
/// <remarks>
///  <para>
///   The figure gives <see cref="Y"/> the byte of <see cref="V"/>, <c>$13</c>, on the U.S. keyboard; the <em>Macintosh
///   Keyboard Specification</em> (Apple, revision B, November 1983) has its byte, <c>$21</c>.
///  </para>
/// </remarks>
public enum MacKey
{
    /// <summary>
    ///  A.
    /// </summary>
    A = 0x01,

    /// <summary>
    ///  S.
    /// </summary>
    S = 0x03,

    /// <summary>
    ///  D.
    /// </summary>
    D = 0x05,

    /// <summary>
    ///  F.
    /// </summary>
    F = 0x07,

    /// <summary>
    ///  H.
    /// </summary>
    H = 0x09,

    /// <summary>
    ///  G.
    /// </summary>
    G = 0x0B,

    /// <summary>
    ///  Z.
    /// </summary>
    Z = 0x0D,

    /// <summary>
    ///  X.
    /// </summary>
    X = 0x0F,

    /// <summary>
    ///  C.
    /// </summary>
    C = 0x11,

    /// <summary>
    ///  V.
    /// </summary>
    V = 0x13,

    /// <summary>
    ///  B.
    /// </summary>
    B = 0x17,

    /// <summary>
    ///  Q.
    /// </summary>
    Q = 0x19,

    /// <summary>
    ///  W.
    /// </summary>
    W = 0x1B,

    /// <summary>
    ///  E.
    /// </summary>
    E = 0x1D,

    /// <summary>
    ///  R.
    /// </summary>
    R = 0x1F,

    /// <summary>
    ///  Y.
    /// </summary>
    Y = 0x21,

    /// <summary>
    ///  T.
    /// </summary>
    T = 0x23,

    /// <summary>
    ///  1.
    /// </summary>
    D1 = 0x25,

    /// <summary>
    ///  2.
    /// </summary>
    D2 = 0x27,

    /// <summary>
    ///  3.
    /// </summary>
    D3 = 0x29,

    /// <summary>
    ///  4.
    /// </summary>
    D4 = 0x2B,

    /// <summary>
    ///  6.
    /// </summary>
    D6 = 0x2D,

    /// <summary>
    ///  5.
    /// </summary>
    D5 = 0x2F,

    /// <summary>
    ///  =.
    /// </summary>
    Equals = 0x31,

    /// <summary>
    ///  9.
    /// </summary>
    D9 = 0x33,

    /// <summary>
    ///  7.
    /// </summary>
    D7 = 0x35,

    /// <summary>
    ///  -.
    /// </summary>
    Minus = 0x37,

    /// <summary>
    ///  8.
    /// </summary>
    D8 = 0x39,

    /// <summary>
    ///  0.
    /// </summary>
    D0 = 0x3B,

    /// <summary>
    ///  ].
    /// </summary>
    RightBracket = 0x3D,

    /// <summary>
    ///  O.
    /// </summary>
    O = 0x3F,

    /// <summary>
    ///  U.
    /// </summary>
    U = 0x41,

    /// <summary>
    ///  [.
    /// </summary>
    LeftBracket = 0x43,

    /// <summary>
    ///  I.
    /// </summary>
    I = 0x45,

    /// <summary>
    ///  P.
    /// </summary>
    P = 0x47,

    /// <summary>
    ///  Return.
    /// </summary>
    Return = 0x49,

    /// <summary>
    ///  L.
    /// </summary>
    L = 0x4B,

    /// <summary>
    ///  J.
    /// </summary>
    J = 0x4D,

    /// <summary>
    ///  '.
    /// </summary>
    Quote = 0x4F,

    /// <summary>
    ///  K.
    /// </summary>
    K = 0x51,

    /// <summary>
    ///  ;.
    /// </summary>
    Semicolon = 0x53,

    /// <summary>
    ///  \.
    /// </summary>
    Backslash = 0x55,

    /// <summary>
    ///  ,.
    /// </summary>
    Comma = 0x57,

    /// <summary>
    ///  /.
    /// </summary>
    Slash = 0x59,

    /// <summary>
    ///  N.
    /// </summary>
    N = 0x5B,

    /// <summary>
    ///  M.
    /// </summary>
    M = 0x5D,

    /// <summary>
    ///  The period.
    /// </summary>
    Period = 0x5F,

    /// <summary>
    ///  Tab.
    /// </summary>
    Tab = 0x61,

    /// <summary>
    ///  The space bar.
    /// </summary>
    Space = 0x63,

    /// <summary>
    ///  `.
    /// </summary>
    Grave = 0x65,

    /// <summary>
    ///  Backspace.
    /// </summary>
    Backspace = 0x67,

    /// <summary>
    ///  Enter, right of the space bar.
    /// </summary>
    Enter = 0x69,

    /// <summary>
    ///  The Command key.
    /// </summary>
    Command = 0x6F,

    /// <summary>
    ///  Either Shift key.
    /// </summary>
    Shift = 0x71,

    /// <summary>
    ///  Caps Lock, which stays down until it is pressed again.
    /// </summary>
    CapsLock = 0x73,

    /// <summary>
    ///  Either Option key.
    /// </summary>
    Option = 0x75,

    /// <summary>
    ///  The keypad's period.
    /// </summary>
    KeypadPeriod = MacKeyboard.KeypadKey | 0x03,

    /// <summary>
    ///  The right arrow, on the separate keypad or the Plus's keyboard.
    /// </summary>
    KeypadRight = MacKeyboard.KeypadKey | 0x05,

    /// <summary>
    ///  The left arrow, on the separate keypad or the Plus's keyboard.
    /// </summary>
    KeypadLeft = MacKeyboard.KeypadKey | 0x0D,

    /// <summary>
    ///  The keypad's Clear.
    /// </summary>
    KeypadClear = MacKeyboard.KeypadKey | 0x0F,

    /// <summary>
    ///  The down arrow, on the separate keypad or the Plus's keyboard.
    /// </summary>
    KeypadDown = MacKeyboard.KeypadKey | 0x11,

    /// <summary>
    ///  The keypad's Enter.
    /// </summary>
    KeypadEnter = MacKeyboard.KeypadKey | 0x19,

    /// <summary>
    ///  The up arrow, on the separate keypad or the Plus's keyboard.
    /// </summary>
    KeypadUp = MacKeyboard.KeypadKey | 0x1B,

    /// <summary>
    ///  The keypad's -.
    /// </summary>
    KeypadMinus = MacKeyboard.KeypadKey | 0x1D,

    /// <summary>
    ///  The keypad's 0.
    /// </summary>
    Keypad0 = MacKeyboard.KeypadKey | 0x25,

    /// <summary>
    ///  The keypad's 1.
    /// </summary>
    Keypad1 = MacKeyboard.KeypadKey | 0x27,

    /// <summary>
    ///  The keypad's 2.
    /// </summary>
    Keypad2 = MacKeyboard.KeypadKey | 0x29,

    /// <summary>
    ///  The keypad's 3.
    /// </summary>
    Keypad3 = MacKeyboard.KeypadKey | 0x2B,

    /// <summary>
    ///  The keypad's 4.
    /// </summary>
    Keypad4 = MacKeyboard.KeypadKey | 0x2D,

    /// <summary>
    ///  The keypad's 5.
    /// </summary>
    Keypad5 = MacKeyboard.KeypadKey | 0x2F,

    /// <summary>
    ///  The keypad's 6.
    /// </summary>
    Keypad6 = MacKeyboard.KeypadKey | 0x31,

    /// <summary>
    ///  The keypad's 7.
    /// </summary>
    Keypad7 = MacKeyboard.KeypadKey | 0x33,

    /// <summary>
    ///  The keypad's 8.
    /// </summary>
    Keypad8 = MacKeyboard.KeypadKey | 0x37,

    /// <summary>
    ///  The keypad's 9.
    /// </summary>
    Keypad9 = MacKeyboard.KeypadKey | 0x39,

    /// <summary>
    ///  The * of the Plus's keypad.
    /// </summary>
    KeypadMultiply = MacKeyboard.ShiftedKey | KeypadRight,

    /// <summary>
    ///  The + of the Plus's keypad.
    /// </summary>
    KeypadPlus = MacKeyboard.ShiftedKey | KeypadLeft,

    /// <summary>
    ///  The = of the Plus's keypad.
    /// </summary>
    KeypadEquals = MacKeyboard.ShiftedKey | KeypadDown,

    /// <summary>
    ///  The / of the Plus's keypad.
    /// </summary>
    KeypadDivide = MacKeyboard.ShiftedKey | KeypadUp,

    /// <summary>
    ///  Control, on the Macintosh SE's keyboard.
    /// </summary>
    Control = MacKeyboard.AdbKey | 0x6D,

    /// <summary>
    ///  Escape, on the Macintosh SE's keyboard.
    /// </summary>
    Escape = MacKeyboard.AdbKey | 0x6B
}
