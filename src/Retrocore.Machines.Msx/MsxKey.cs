// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Msx;

/// <summary>
///  A key of the MSX's keyboard, by its place in the SVI-728's matrix: the row that the 8255's port C selects times 16,
///  plus the column, the bit of port B it pulls low. The keypad's keys are elsewhere on the other
///  models.
/// </summary>
/// <remarks>
///  <para>
///   From the keyboard's schematic (STM-728-009) in the <i>SVI-728 Service &amp; Technical Manual</i>. The keypad's
///   digits, comma, point and ENTER are wired in parallel with the main keyboard's. The other rows are the standard's,
///   the same on every international MSX. The FS-A1WX's Japanese keyboard has other characters on some keys, listed
///   with <see cref="MsxTyping.Key"/>.
///  </para>
/// </remarks>
public enum MsxKey : byte
{
    /// <summary>
    ///  "0".
    /// </summary>
    D0 = 0x00,

    /// <summary>
    ///  "1".
    /// </summary>
    D1 = 0x01,

    /// <summary>
    ///  "2".
    /// </summary>
    D2 = 0x02,

    /// <summary>
    ///  "3".
    /// </summary>
    D3 = 0x03,

    /// <summary>
    ///  "4".
    /// </summary>
    D4 = 0x04,

    /// <summary>
    ///  "5".
    /// </summary>
    D5 = 0x05,

    /// <summary>
    ///  "6".
    /// </summary>
    D6 = 0x06,

    /// <summary>
    ///  "7".
    /// </summary>
    D7 = 0x07,

    /// <summary>
    ///  "8".
    /// </summary>
    D8 = 0x10,

    /// <summary>
    ///  "9".
    /// </summary>
    D9 = 0x11,

    /// <summary>
    ///  "-".
    /// </summary>
    Minus = 0x12,

    /// <summary>
    ///  "=".
    /// </summary>
    Equals = 0x13,

    /// <summary>
    ///  "\".
    /// </summary>
    Backslash = 0x14,

    /// <summary>
    ///  "[".
    /// </summary>
    OpenBracket = 0x15,

    /// <summary>
    ///  "]".
    /// </summary>
    CloseBracket = 0x16,

    /// <summary>
    ///  ";".
    /// </summary>
    Semicolon = 0x17,

    /// <summary>
    ///  "'".
    /// </summary>
    Quote = 0x20,

    /// <summary>
    ///  "`".
    /// </summary>
    Grave = 0x21,

    /// <summary>
    ///  ",".
    /// </summary>
    Comma = 0x22,

    /// <summary>
    ///  ".".
    /// </summary>
    Period = 0x23,

    /// <summary>
    ///  "/".
    /// </summary>
    Slash = 0x24,

    /// <summary>
    ///  The dead key, which puts an accent on the next letter.
    /// </summary>
    DeadAccent = 0x25,

    /// <summary>
    ///  A.
    /// </summary>
    A = 0x26,

    /// <summary>
    ///  B.
    /// </summary>
    B = 0x27,

    /// <summary>
    ///  C.
    /// </summary>
    C = 0x30,

    /// <summary>
    ///  D.
    /// </summary>
    D = 0x31,

    /// <summary>
    ///  E.
    /// </summary>
    E = 0x32,

    /// <summary>
    ///  F.
    /// </summary>
    F = 0x33,

    /// <summary>
    ///  G.
    /// </summary>
    G = 0x34,

    /// <summary>
    ///  H.
    /// </summary>
    H = 0x35,

    /// <summary>
    ///  I.
    /// </summary>
    I = 0x36,

    /// <summary>
    ///  J.
    /// </summary>
    J = 0x37,

    /// <summary>
    ///  K.
    /// </summary>
    K = 0x40,

    /// <summary>
    ///  L.
    /// </summary>
    L = 0x41,

    /// <summary>
    ///  M.
    /// </summary>
    M = 0x42,

    /// <summary>
    ///  N.
    /// </summary>
    N = 0x43,

    /// <summary>
    ///  O.
    /// </summary>
    O = 0x44,

    /// <summary>
    ///  P.
    /// </summary>
    P = 0x45,

    /// <summary>
    ///  Q.
    /// </summary>
    Q = 0x46,

    /// <summary>
    ///  R.
    /// </summary>
    R = 0x47,

    /// <summary>
    ///  S.
    /// </summary>
    S = 0x50,

    /// <summary>
    ///  T.
    /// </summary>
    T = 0x51,

    /// <summary>
    ///  U.
    /// </summary>
    U = 0x52,

    /// <summary>
    ///  V.
    /// </summary>
    V = 0x53,

    /// <summary>
    ///  W.
    /// </summary>
    W = 0x54,

    /// <summary>
    ///  X.
    /// </summary>
    X = 0x55,

    /// <summary>
    ///  Y.
    /// </summary>
    Y = 0x56,

    /// <summary>
    ///  Z.
    /// </summary>
    Z = 0x57,

    /// <summary>
    ///  SHIFT.
    /// </summary>
    Shift = 0x60,

    /// <summary>
    ///  CTRL.
    /// </summary>
    Control = 0x61,

    /// <summary>
    ///  GRAPH.
    /// </summary>
    Graph = 0x62,

    /// <summary>
    ///  CAPS LOCK.
    /// </summary>
    Caps = 0x63,

    /// <summary>
    ///  CODE.
    /// </summary>
    Code = 0x64,

    /// <summary>
    ///  F1, and with SHIFT F6.
    /// </summary>
    F1 = 0x65,

    /// <summary>
    ///  F2, and with SHIFT F7.
    /// </summary>
    F2 = 0x66,

    /// <summary>
    ///  F3, and with SHIFT F8.
    /// </summary>
    F3 = 0x67,

    /// <summary>
    ///  F4, and with SHIFT F9.
    /// </summary>
    F4 = 0x70,

    /// <summary>
    ///  F5, and with SHIFT F10.
    /// </summary>
    F5 = 0x71,

    /// <summary>
    ///  ESC.
    /// </summary>
    Escape = 0x72,

    /// <summary>
    ///  TAB.
    /// </summary>
    Tab = 0x73,

    /// <summary>
    ///  STOP.
    /// </summary>
    Stop = 0x74,

    /// <summary>
    ///  BS.
    /// </summary>
    Backspace = 0x75,

    /// <summary>
    ///  SELECT.
    /// </summary>
    Select = 0x76,

    /// <summary>
    ///  RETURN.
    /// </summary>
    Return = 0x77,

    /// <summary>
    ///  The space bar.
    /// </summary>
    Space = 0x80,

    /// <summary>
    ///  HOME, and with SHIFT CLS.
    /// </summary>
    Home = 0x81,

    /// <summary>
    ///  INS.
    /// </summary>
    Insert = 0x82,

    /// <summary>
    ///  DEL.
    /// </summary>
    Delete = 0x83,

    /// <summary>
    ///  The left arrow.
    /// </summary>
    Left = 0x84,

    /// <summary>
    ///  The up arrow.
    /// </summary>
    Up = 0x85,

    /// <summary>
    ///  The down arrow.
    /// </summary>
    Down = 0x86,

    /// <summary>
    ///  The right arrow.
    /// </summary>
    Right = 0x87,

    /// <summary>
    ///  "+" on the keypad.
    /// </summary>
    KeypadPlus = 0x90,

    /// <summary>
    ///  "-" on the keypad.
    /// </summary>
    KeypadMinus = 0x91,

    /// <summary>
    ///  "*" on the keypad.
    /// </summary>
    KeypadMultiply = 0x92,

    /// <summary>
    ///  "/" on the keypad.
    /// </summary>
    KeypadDivide = 0x93,

    /// <summary>
    ///  "0" on the keypad. The codes from here on aren't places in the matrix: <see cref="MsxKeyboard"/> finds them.
    /// </summary>
    Keypad0 = 0xB0,

    /// <summary>
    ///  "1" on the keypad.
    /// </summary>
    Keypad1 = 0xB1,

    /// <summary>
    ///  "2" on the keypad.
    /// </summary>
    Keypad2 = 0xB2,

    /// <summary>
    ///  "3" on the keypad.
    /// </summary>
    Keypad3 = 0xB3,

    /// <summary>
    ///  "4" on the keypad.
    /// </summary>
    Keypad4 = 0xB4,

    /// <summary>
    ///  "5" on the keypad.
    /// </summary>
    Keypad5 = 0xB5,

    /// <summary>
    ///  "6" on the keypad.
    /// </summary>
    Keypad6 = 0xB6,

    /// <summary>
    ///  "7" on the keypad.
    /// </summary>
    Keypad7 = 0xB7,

    /// <summary>
    ///  "8" on the keypad.
    /// </summary>
    Keypad8 = 0xB8,

    /// <summary>
    ///  "9" on the keypad.
    /// </summary>
    Keypad9 = 0xB9,

    /// <summary>
    ///  "," on the keypad.
    /// </summary>
    KeypadComma = 0xBA,

    /// <summary>
    ///  "." on the keypad.
    /// </summary>
    KeypadPeriod = 0xBB,

    /// <summary>
    ///  実行, "execute", which only the Panasonics have.
    /// </summary>
    Execute = 0xBC,

    /// <summary>
    ///  取消, "cancel", which only the Panasonics have.
    /// </summary>
    Cancel = 0xBD
}
