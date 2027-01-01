// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  A key of the IBM PC's 83-key keyboard, by its position's number, which is the code it sends, or one that only the PC XT's
///  101-key keyboard has. Of those, the ones from <see cref="KeypadEnter"/> on but
///  <see cref="Pause"/> send the code without bit 7, after <c>E0h</c>, or with Alt
///  <see cref="PrintScreenKey"/> one of its own.
/// </summary>
public enum PcKey : byte
{
    /// <summary>
    ///  Esc.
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
    ///  "-".
    /// </summary>
    Minus = 0x0C,

    /// <summary>
    ///  "=".
    /// </summary>
    Equals = 0x0D,

    /// <summary>
    ///  Backspace, the arrow left.
    /// </summary>
    Backspace = 0x0E,

    /// <summary>
    ///  Tab.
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
    ///  "[".
    /// </summary>
    LeftBracket = 0x1A,

    /// <summary>
    ///  "]".
    /// </summary>
    RightBracket = 0x1B,

    /// <summary>
    ///  Enter.
    /// </summary>
    Enter = 0x1C,

    /// <summary>
    ///  Ctrl.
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
    ///  ";".
    /// </summary>
    Semicolon = 0x27,

    /// <summary>
    ///  "'".
    /// </summary>
    Quote = 0x28,

    /// <summary>
    ///  "`".
    /// </summary>
    Backquote = 0x29,

    /// <summary>
    ///  The left Shift.
    /// </summary>
    LeftShift = 0x2A,

    /// <summary>
    ///  "\".
    /// </summary>
    Backslash = 0x2B,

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
    ///  ",".
    /// </summary>
    Comma = 0x33,

    /// <summary>
    ///  ".".
    /// </summary>
    Period = 0x34,

    /// <summary>
    ///  "/".
    /// </summary>
    Slash = 0x35,

    /// <summary>
    ///  The right Shift.
    /// </summary>
    RightShift = 0x36,

    /// <summary>
    ///  "*" on the keypad, PrtSc with Shift.
    /// </summary>
    PrintScreen = 0x37,

    /// <summary>
    ///  Alt.
    /// </summary>
    Alt = 0x38,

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
    ///  Num Lock, Pause with Ctrl.
    /// </summary>
    NumLock = 0x45,

    /// <summary>
    ///  Scroll Lock, Break with Ctrl.
    /// </summary>
    ScrollLock = 0x46,

    /// <summary>
    ///  "7" on the keypad, Home.
    /// </summary>
    Keypad7 = 0x47,

    /// <summary>
    ///  "8" on the keypad, up.
    /// </summary>
    Keypad8 = 0x48,

    /// <summary>
    ///  "9" on the keypad, PgUp.
    /// </summary>
    Keypad9 = 0x49,

    /// <summary>
    ///  "-" on the keypad.
    /// </summary>
    KeypadMinus = 0x4A,

    /// <summary>
    ///  "4" on the keypad, left.
    /// </summary>
    Keypad4 = 0x4B,

    /// <summary>
    ///  "5" on the keypad.
    /// </summary>
    Keypad5 = 0x4C,

    /// <summary>
    ///  "6" on the keypad, right.
    /// </summary>
    Keypad6 = 0x4D,

    /// <summary>
    ///  "+" on the keypad.
    /// </summary>
    KeypadPlus = 0x4E,

    /// <summary>
    ///  "1" on the keypad, End.
    /// </summary>
    Keypad1 = 0x4F,

    /// <summary>
    ///  "2" on the keypad, down.
    /// </summary>
    Keypad2 = 0x50,

    /// <summary>
    ///  "3" on the keypad, PgDn.
    /// </summary>
    Keypad3 = 0x51,

    /// <summary>
    ///  "0" on the keypad, Ins.
    /// </summary>
    Keypad0 = 0x52,

    /// <summary>
    ///  "." on the keypad, Del.
    /// </summary>
    KeypadPeriod = 0x53,

    /// <summary>
    ///  F11, on the 101-key keyboard.
    /// </summary>
    F11 = 0x57,

    /// <summary>
    ///  F12, on the 101-key keyboard.
    /// </summary>
    F12 = 0x58,

    /// <summary>
    ///  The keypad's Enter, on the 101-key keyboard, as the rest are.
    /// </summary>
    KeypadEnter = 0x9C,

    /// <summary>
    ///  The right Ctrl.
    /// </summary>
    RightControl = 0x9D,

    /// <summary>
    ///  The keypad's slash.
    /// </summary>
    KeypadSlash = 0xB5,

    /// <summary>
    ///  Print Screen. <see cref="PrintScreen"/> is the keypad's asterisk there.
    /// </summary>
    PrintScreenKey = 0xB7,

    /// <summary>
    ///  The right Alt.
    /// </summary>
    RightAlt = 0xB8,

    /// <summary>
    ///  Pause.
    /// </summary>
    Pause = 0xC5,

    /// <summary>
    ///  Home.
    /// </summary>
    Home = 0xC7,

    /// <summary>
    ///  The cursor up.
    /// </summary>
    Up = 0xC8,

    /// <summary>
    ///  Page Up.
    /// </summary>
    PageUp = 0xC9,

    /// <summary>
    ///  The cursor left.
    /// </summary>
    Left = 0xCB,

    /// <summary>
    ///  The cursor right.
    /// </summary>
    Right = 0xCD,

    /// <summary>
    ///  End.
    /// </summary>
    End = 0xCF,

    /// <summary>
    ///  The cursor down.
    /// </summary>
    Down = 0xD0,

    /// <summary>
    ///  Page Down.
    /// </summary>
    PageDown = 0xD1,

    /// <summary>
    ///  Insert.
    /// </summary>
    Insert = 0xD2,

    /// <summary>
    ///  Delete.
    /// </summary>
    Delete = 0xD3
}
