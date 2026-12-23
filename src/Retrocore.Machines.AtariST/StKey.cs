// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.AtariST;

/// <summary>
///  The Atari ST keyboard's keys, each with the scan code the keyboard sends for it (<em>Intelligent Keyboard
///  Protocol</em>, Atari, 26 February 1985, appendix A), named for a United States keyboard.
/// </summary>
public enum StKey : byte
{
    /// <summary>
    ///  Esc.
    /// </summary>
    Escape = 0x01,

    /// <summary>
    ///  1.
    /// </summary>
    D1 = 0x02,

    /// <summary>
    ///  2.
    /// </summary>
    D2 = 0x03,

    /// <summary>
    ///  3.
    /// </summary>
    D3 = 0x04,

    /// <summary>
    ///  4.
    /// </summary>
    D4 = 0x05,

    /// <summary>
    ///  5.
    /// </summary>
    D5 = 0x06,

    /// <summary>
    ///  6.
    /// </summary>
    D6 = 0x07,

    /// <summary>
    ///  7.
    /// </summary>
    D7 = 0x08,

    /// <summary>
    ///  8.
    /// </summary>
    D8 = 0x09,

    /// <summary>
    ///  9.
    /// </summary>
    D9 = 0x0A,

    /// <summary>
    ///  0.
    /// </summary>
    D0 = 0x0B,

    /// <summary>
    ///  -.
    /// </summary>
    Minus = 0x0C,

    /// <summary>
    ///  =.
    /// </summary>
    Equals = 0x0D,

    /// <summary>
    ///  Backspace.
    /// </summary>
    Backspace = 0x0E,

    /// <summary>
    ///  Tab.
    /// </summary>
    Tab = 0x0F,

    /// <summary>
    ///  Q.
    /// </summary>
    Q = 0x10,

    /// <summary>
    ///  W.
    /// </summary>
    W = 0x11,

    /// <summary>
    ///  E.
    /// </summary>
    E = 0x12,

    /// <summary>
    ///  R.
    /// </summary>
    R = 0x13,

    /// <summary>
    ///  T.
    /// </summary>
    T = 0x14,

    /// <summary>
    ///  Y.
    /// </summary>
    Y = 0x15,

    /// <summary>
    ///  U.
    /// </summary>
    U = 0x16,

    /// <summary>
    ///  I.
    /// </summary>
    I = 0x17,

    /// <summary>
    ///  O.
    /// </summary>
    O = 0x18,

    /// <summary>
    ///  P.
    /// </summary>
    P = 0x19,

    /// <summary>
    ///  [.
    /// </summary>
    LeftBracket = 0x1A,

    /// <summary>
    ///  ].
    /// </summary>
    RightBracket = 0x1B,

    /// <summary>
    ///  Return.
    /// </summary>
    Return = 0x1C,

    /// <summary>
    ///  Control.
    /// </summary>
    Control = 0x1D,

    /// <summary>
    ///  A.
    /// </summary>
    A = 0x1E,

    /// <summary>
    ///  S.
    /// </summary>
    S = 0x1F,

    /// <summary>
    ///  D.
    /// </summary>
    D = 0x20,

    /// <summary>
    ///  F.
    /// </summary>
    F = 0x21,

    /// <summary>
    ///  G.
    /// </summary>
    G = 0x22,

    /// <summary>
    ///  H.
    /// </summary>
    H = 0x23,

    /// <summary>
    ///  J.
    /// </summary>
    J = 0x24,

    /// <summary>
    ///  K.
    /// </summary>
    K = 0x25,

    /// <summary>
    ///  L.
    /// </summary>
    L = 0x26,

    /// <summary>
    ///  ;.
    /// </summary>
    Semicolon = 0x27,

    /// <summary>
    ///  '.
    /// </summary>
    Apostrophe = 0x28,

    /// <summary>
    ///  `.
    /// </summary>
    Backquote = 0x29,

    /// <summary>
    ///  The left Shift.
    /// </summary>
    LeftShift = 0x2A,

    /// <summary>
    ///  \.
    /// </summary>
    Backslash = 0x2B,

    /// <summary>
    ///  Z.
    /// </summary>
    Z = 0x2C,

    /// <summary>
    ///  X.
    /// </summary>
    X = 0x2D,

    /// <summary>
    ///  C.
    /// </summary>
    C = 0x2E,

    /// <summary>
    ///  V.
    /// </summary>
    V = 0x2F,

    /// <summary>
    ///  B.
    /// </summary>
    B = 0x30,

    /// <summary>
    ///  N.
    /// </summary>
    N = 0x31,

    /// <summary>
    ///  M.
    /// </summary>
    M = 0x32,

    /// <summary>
    ///  ,.
    /// </summary>
    Comma = 0x33,

    /// <summary>
    ///  ..
    /// </summary>
    Period = 0x34,

    /// <summary>
    ///  /.
    /// </summary>
    Slash = 0x35,

    /// <summary>
    ///  The right Shift.
    /// </summary>
    RightShift = 0x36,

    /// <summary>
    ///  Alternate.
    /// </summary>
    Alternate = 0x38,

    /// <summary>
    ///  The space bar.
    /// </summary>
    Space = 0x39,

    /// <summary>
    ///  Caps Lock.
    /// </summary>
    CapsLock = 0x3A,

    /// <summary>
    ///  F1.
    /// </summary>
    F1 = 0x3B,

    /// <summary>
    ///  F2.
    /// </summary>
    F2 = 0x3C,

    /// <summary>
    ///  F3.
    /// </summary>
    F3 = 0x3D,

    /// <summary>
    ///  F4.
    /// </summary>
    F4 = 0x3E,

    /// <summary>
    ///  F5.
    /// </summary>
    F5 = 0x3F,

    /// <summary>
    ///  F6.
    /// </summary>
    F6 = 0x40,

    /// <summary>
    ///  F7.
    /// </summary>
    F7 = 0x41,

    /// <summary>
    ///  F8.
    /// </summary>
    F8 = 0x42,

    /// <summary>
    ///  F9.
    /// </summary>
    F9 = 0x43,

    /// <summary>
    ///  F10.
    /// </summary>
    F10 = 0x44,

    /// <summary>
    ///  Clr Home.
    /// </summary>
    Home = 0x47,

    /// <summary>
    ///  The up arrow.
    /// </summary>
    Up = 0x48,

    /// <summary>
    ///  - on the keypad.
    /// </summary>
    KeypadMinus = 0x4A,

    /// <summary>
    ///  The left arrow.
    /// </summary>
    Left = 0x4B,

    /// <summary>
    ///  The right arrow.
    /// </summary>
    Right = 0x4D,

    /// <summary>
    ///  + on the keypad.
    /// </summary>
    KeypadPlus = 0x4E,

    /// <summary>
    ///  The down arrow.
    /// </summary>
    Down = 0x50,

    /// <summary>
    ///  Insert.
    /// </summary>
    Insert = 0x52,

    /// <summary>
    ///  Delete.
    /// </summary>
    Delete = 0x53,

    /// <summary>
    ///  The key beside the left Shift that only some countries' keyboards have.
    /// </summary>
    International = 0x60,

    /// <summary>
    ///  Undo.
    /// </summary>
    Undo = 0x61,

    /// <summary>
    ///  Help.
    /// </summary>
    Help = 0x62,

    /// <summary>
    ///  ( on the keypad.
    /// </summary>
    KeypadLeftParenthesis = 0x63,

    /// <summary>
    ///  ) on the keypad.
    /// </summary>
    KeypadRightParenthesis = 0x64,

    /// <summary>
    ///  / on the keypad.
    /// </summary>
    KeypadSlash = 0x65,

    /// <summary>
    ///  * on the keypad.
    /// </summary>
    KeypadMultiply = 0x66,

    /// <summary>
    ///  7 on the keypad.
    /// </summary>
    Keypad7 = 0x67,

    /// <summary>
    ///  8 on the keypad.
    /// </summary>
    Keypad8 = 0x68,

    /// <summary>
    ///  9 on the keypad.
    /// </summary>
    Keypad9 = 0x69,

    /// <summary>
    ///  4 on the keypad.
    /// </summary>
    Keypad4 = 0x6A,

    /// <summary>
    ///  5 on the keypad.
    /// </summary>
    Keypad5 = 0x6B,

    /// <summary>
    ///  6 on the keypad.
    /// </summary>
    Keypad6 = 0x6C,

    /// <summary>
    ///  1 on the keypad.
    /// </summary>
    Keypad1 = 0x6D,

    /// <summary>
    ///  2 on the keypad.
    /// </summary>
    Keypad2 = 0x6E,

    /// <summary>
    ///  3 on the keypad.
    /// </summary>
    Keypad3 = 0x6F,

    /// <summary>
    ///  0 on the keypad.
    /// </summary>
    Keypad0 = 0x70,

    /// <summary>
    ///  . on the keypad.
    /// </summary>
    KeypadPeriod = 0x71,

    /// <summary>
    ///  Enter.
    /// </summary>
    KeypadEnter = 0x72
}
