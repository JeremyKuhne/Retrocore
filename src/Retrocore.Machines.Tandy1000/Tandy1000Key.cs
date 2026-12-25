// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Tandy1000;

/// <summary>
///  A key of the Tandy 1000's 90-key keyboard, by the scan code it makes; its break code is <c>80h</c> more.
/// </summary>
/// <remarks>
///  <para>
///   From the "Key Code Chart" and keyboard layout of the <i>Tandy 1000 SX Technical Reference Manual</i>. Codes up to
///   <c>53h</c> are mostly the IBM PC's, but not all: the arrows are keys of their own, with codes that are other keys
///   on a PC, and some keypad keys are too.
///  </para>
/// </remarks>
public enum Tandy1000Key : byte
{
    /// <summary>
    ///  ESC.
    /// </summary>
    Escape = 0x01,

    /// <summary>
    ///  "1".
    /// </summary>
    D1 = 0x02,

    /// <summary>
    ///  "2".
    /// </summary>
    D2 = 0x03,

    /// <summary>
    ///  "3".
    /// </summary>
    D3 = 0x04,

    /// <summary>
    ///  "4".
    /// </summary>
    D4 = 0x05,

    /// <summary>
    ///  "5".
    /// </summary>
    D5 = 0x06,

    /// <summary>
    ///  "6".
    /// </summary>
    D6 = 0x07,

    /// <summary>
    ///  "7".
    /// </summary>
    D7 = 0x08,

    /// <summary>
    ///  "8".
    /// </summary>
    D8 = 0x09,

    /// <summary>
    ///  "9".
    /// </summary>
    D9 = 0x0A,

    /// <summary>
    ///  "0".
    /// </summary>
    D0 = 0x0B,

    /// <summary>
    ///  "-" and "_".
    /// </summary>
    Minus = 0x0C,

    /// <summary>
    ///  "=" and "+".
    /// </summary>
    EqualSign = 0x0D,

    /// <summary>
    ///  BACK SPACE.
    /// </summary>
    Backspace = 0x0E,

    /// <summary>
    ///  TAB.
    /// </summary>
    Tab = 0x0F,

    /// <summary>
    ///  "Q".
    /// </summary>
    Q = 0x10,

    /// <summary>
    ///  "W".
    /// </summary>
    W = 0x11,

    /// <summary>
    ///  "E".
    /// </summary>
    E = 0x12,

    /// <summary>
    ///  "R".
    /// </summary>
    R = 0x13,

    /// <summary>
    ///  "T".
    /// </summary>
    T = 0x14,

    /// <summary>
    ///  "Y".
    /// </summary>
    Y = 0x15,

    /// <summary>
    ///  "U".
    /// </summary>
    U = 0x16,

    /// <summary>
    ///  "I".
    /// </summary>
    I = 0x17,

    /// <summary>
    ///  "O".
    /// </summary>
    O = 0x18,

    /// <summary>
    ///  "P".
    /// </summary>
    P = 0x19,

    /// <summary>
    ///  "[" and "{".
    /// </summary>
    LeftBracket = 0x1A,

    /// <summary>
    ///  "]" and "}".
    /// </summary>
    RightBracket = 0x1B,

    /// <summary>
    ///  ENTER.
    /// </summary>
    Enter = 0x1C,

    /// <summary>
    ///  CTRL.
    /// </summary>
    Control = 0x1D,

    /// <summary>
    ///  "A".
    /// </summary>
    A = 0x1E,

    /// <summary>
    ///  "S".
    /// </summary>
    S = 0x1F,

    /// <summary>
    ///  "D".
    /// </summary>
    D = 0x20,

    /// <summary>
    ///  "F".
    /// </summary>
    F = 0x21,

    /// <summary>
    ///  "G".
    /// </summary>
    G = 0x22,

    /// <summary>
    ///  "H".
    /// </summary>
    H = 0x23,

    /// <summary>
    ///  "J".
    /// </summary>
    J = 0x24,

    /// <summary>
    ///  "K".
    /// </summary>
    K = 0x25,

    /// <summary>
    ///  "L".
    /// </summary>
    L = 0x26,

    /// <summary>
    ///  ";" and ":".
    /// </summary>
    Semicolon = 0x27,

    /// <summary>
    ///  "'" and '"'.
    /// </summary>
    Quote = 0x28,

    /// <summary>
    ///  The up arrow, whose code is the accent key's on a PC.
    /// </summary>
    Up = 0x29,

    /// <summary>
    ///  The left SHIFT.
    /// </summary>
    LeftShift = 0x2A,

    /// <summary>
    ///  The left arrow, whose code is the backslash's on a PC.
    /// </summary>
    Left = 0x2B,

    /// <summary>
    ///  "Z".
    /// </summary>
    Z = 0x2C,

    /// <summary>
    ///  "X".
    /// </summary>
    X = 0x2D,

    /// <summary>
    ///  "C".
    /// </summary>
    C = 0x2E,

    /// <summary>
    ///  "V".
    /// </summary>
    V = 0x2F,

    /// <summary>
    ///  "B".
    /// </summary>
    B = 0x30,

    /// <summary>
    ///  "N".
    /// </summary>
    N = 0x31,

    /// <summary>
    ///  "M".
    /// </summary>
    M = 0x32,

    /// <summary>
    ///  "," and "&lt;".
    /// </summary>
    Comma = 0x33,

    /// <summary>
    ///  "." and "&gt;".
    /// </summary>
    Period = 0x34,

    /// <summary>
    ///  "/" and "?".
    /// </summary>
    Slash = 0x35,

    /// <summary>
    ///  The right SHIFT.
    /// </summary>
    RightShift = 0x36,

    /// <summary>
    ///  PRINT.
    /// </summary>
    Print = 0x37,

    /// <summary>
    ///  ALT.
    /// </summary>
    Alt = 0x38,

    /// <summary>
    ///  The space bar, which the chart gives no code for: a PC's.
    /// </summary>
    Space = 0x39,

    /// <summary>
    ///  CAPS.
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
    ///  NUM LOCK.
    /// </summary>
    NumLock = 0x45,

    /// <summary>
    ///  HOLD.
    /// </summary>
    Hold = 0x46,

    /// <summary>
    ///  The keypad's 7, and the backslash.
    /// </summary>
    Keypad7 = 0x47,

    /// <summary>
    ///  The keypad's 8, and the tilde.
    /// </summary>
    Keypad8 = 0x48,

    /// <summary>
    ///  The keypad's 9, and PG UP.
    /// </summary>
    Keypad9 = 0x49,

    /// <summary>
    ///  The down arrow, whose code is the keypad minus's on a PC.
    /// </summary>
    Down = 0x4A,

    /// <summary>
    ///  The keypad's 4, and the vertical bar.
    /// </summary>
    Keypad4 = 0x4B,

    /// <summary>
    ///  The keypad's 5.
    /// </summary>
    Keypad5 = 0x4C,

    /// <summary>
    ///  The keypad's 6.
    /// </summary>
    Keypad6 = 0x4D,

    /// <summary>
    ///  The right arrow, whose code is the keypad plus's on a PC.
    /// </summary>
    Right = 0x4E,

    /// <summary>
    ///  The keypad's 1, and END.
    /// </summary>
    Keypad1 = 0x4F,

    /// <summary>
    ///  The keypad's 2, and the grave accent.
    /// </summary>
    Keypad2 = 0x50,

    /// <summary>
    ///  The keypad's 3, and PG DN.
    /// </summary>
    Keypad3 = 0x51,

    /// <summary>
    ///  The keypad's 0.
    /// </summary>
    Keypad0 = 0x52,

    /// <summary>
    ///  DELETE, and the keypad's minus.
    /// </summary>
    Delete = 0x53,

    /// <summary>
    ///  BREAK.
    /// </summary>
    Break = 0x54,

    /// <summary>
    ///  INSERT, and the keypad's plus.
    /// </summary>
    Insert = 0x55,

    /// <summary>
    ///  The keypad's decimal point.
    /// </summary>
    KeypadPeriod = 0x56,

    /// <summary>
    ///  The keypad's ENTER.
    /// </summary>
    KeypadEnter = 0x57,

    /// <summary>
    ///  HOME.
    /// </summary>
    Home = 0x58,

    /// <summary>
    ///  F11.
    /// </summary>
    F11 = 0x59,

    /// <summary>
    ///  F12.
    /// </summary>
    F12 = 0x5A
}
