// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Alto;

/// <summary>
///  The keys of the Alto II's Microswitch keyboard: each value is the key's word in KBDAD (177034B-177037B) times 16
///  plus its bit, bit 0 the most significant (the <i>Alto Hardware Manual</i>, May 1979, section 5.1, figure 6).
/// </summary>
/// <remarks>
///  <para>
///   Figure 6 gives each key's top; the names say what the top shows. The three blank keys are named for the
///   figure's <c>&lt;blank-top&gt;</c>, <c>&lt;blank-middle&gt;</c> and <c>&lt;blank-bottom&gt;</c>.
///  </para>
/// </remarks>
public enum AltoKey
{
    /// <summary>
    ///  5 (KBDAD+0, bit 0).
    /// </summary>
    Five = 0x00,

    /// <summary>
    ///  4 (KBDAD+0, bit 1).
    /// </summary>
    Four = 0x01,

    /// <summary>
    ///  6 (KBDAD+0, bit 2).
    /// </summary>
    Six = 0x02,

    /// <summary>
    ///  E (KBDAD+0, bit 3).
    /// </summary>
    E = 0x03,

    /// <summary>
    ///  7 (KBDAD+0, bit 4).
    /// </summary>
    Seven = 0x04,

    /// <summary>
    ///  D (KBDAD+0, bit 5).
    /// </summary>
    D = 0x05,

    /// <summary>
    ///  U (KBDAD+0, bit 6).
    /// </summary>
    U = 0x06,

    /// <summary>
    ///  V (KBDAD+0, bit 7).
    /// </summary>
    V = 0x07,

    /// <summary>
    ///  0 (zero) (KBDAD+0, bit 8).
    /// </summary>
    Zero = 0x08,

    /// <summary>
    ///  K (KBDAD+0, bit 9).
    /// </summary>
    K = 0x09,

    /// <summary>
    ///  - (KBDAD+0, bit 10).
    /// </summary>
    Minus = 0x0A,

    /// <summary>
    ///  P (KBDAD+0, bit 11).
    /// </summary>
    P = 0x0B,

    /// <summary>
    ///  / (KBDAD+0, bit 12).
    /// </summary>
    Slash = 0x0C,

    /// <summary>
    ///  \ (KBDAD+0, bit 13).
    /// </summary>
    Backslash = 0x0D,

    /// <summary>
    ///  LF (KBDAD+0, bit 14).
    /// </summary>
    LineFeed = 0x0E,

    /// <summary>
    ///  BS (KBDAD+0, bit 15).
    /// </summary>
    Backspace = 0x0F,

    /// <summary>
    ///  3 (KBDAD+1, bit 0).
    /// </summary>
    Three = 0x10,

    /// <summary>
    ///  2 (KBDAD+1, bit 1).
    /// </summary>
    Two = 0x11,

    /// <summary>
    ///  W (KBDAD+1, bit 2).
    /// </summary>
    W = 0x12,

    /// <summary>
    ///  Q (KBDAD+1, bit 3).
    /// </summary>
    Q = 0x13,

    /// <summary>
    ///  S (KBDAD+1, bit 4).
    /// </summary>
    S = 0x14,

    /// <summary>
    ///  A (KBDAD+1, bit 5).
    /// </summary>
    A = 0x15,

    /// <summary>
    ///  9 (KBDAD+1, bit 6).
    /// </summary>
    Nine = 0x16,

    /// <summary>
    ///  I (KBDAD+1, bit 7).
    /// </summary>
    I = 0x17,

    /// <summary>
    ///  X (KBDAD+1, bit 8).
    /// </summary>
    X = 0x18,

    /// <summary>
    ///  O (KBDAD+1, bit 9).
    /// </summary>
    O = 0x19,

    /// <summary>
    ///  L (KBDAD+1, bit 10).
    /// </summary>
    L = 0x1A,

    /// <summary>
    ///  , (comma) (KBDAD+1, bit 11).
    /// </summary>
    Comma = 0x1B,

    /// <summary>
    ///  " (quote) (KBDAD+1, bit 12).
    /// </summary>
    Quote = 0x1C,

    /// <summary>
    ///  ] (KBDAD+1, bit 13).
    /// </summary>
    RightBracket = 0x1D,

    /// <summary>
    ///  &lt;blank-middle&gt; (KBDAD+1, bit 14).
    /// </summary>
    BlankMiddle = 0x1E,

    /// <summary>
    ///  &lt;blank-top&gt; (KBDAD+1, bit 15).
    /// </summary>
    BlankTop = 0x1F,

    /// <summary>
    ///  1 (KBDAD+2, bit 0).
    /// </summary>
    One = 0x20,

    /// <summary>
    ///  ESC (KBDAD+2, bit 1).
    /// </summary>
    Escape = 0x21,

    /// <summary>
    ///  TAB (KBDAD+2, bit 2).
    /// </summary>
    Tab = 0x22,

    /// <summary>
    ///  F (KBDAD+2, bit 3).
    /// </summary>
    F = 0x23,

    /// <summary>
    ///  CTRL (KBDAD+2, bit 4).
    /// </summary>
    Control = 0x24,

    /// <summary>
    ///  C (KBDAD+2, bit 5).
    /// </summary>
    C = 0x25,

    /// <summary>
    ///  J (KBDAD+2, bit 6).
    /// </summary>
    J = 0x26,

    /// <summary>
    ///  B (KBDAD+2, bit 7).
    /// </summary>
    B = 0x27,

    /// <summary>
    ///  Z (KBDAD+2, bit 8).
    /// </summary>
    Z = 0x28,

    /// <summary>
    ///  &lt;shift-left&gt; (KBDAD+2, bit 9).
    /// </summary>
    LeftShift = 0x29,

    /// <summary>
    ///  . (period) (KBDAD+2, bit 10).
    /// </summary>
    Period = 0x2A,

    /// <summary>
    ///  ; (KBDAD+2, bit 11).
    /// </summary>
    Semicolon = 0x2B,

    /// <summary>
    ///  RETURN (KBDAD+2, bit 12).
    /// </summary>
    Return = 0x2C,

    /// <summary>
    ///  &lt;- (left arrow) (KBDAD+2, bit 13).
    /// </summary>
    LeftArrow = 0x2D,

    /// <summary>
    ///  DEL (KBDAD+2, bit 14).
    /// </summary>
    Delete = 0x2E,

    /// <summary>
    ///  R (KBDAD+3, bit 0).
    /// </summary>
    R = 0x30,

    /// <summary>
    ///  T (KBDAD+3, bit 1).
    /// </summary>
    T = 0x31,

    /// <summary>
    ///  G (KBDAD+3, bit 2).
    /// </summary>
    G = 0x32,

    /// <summary>
    ///  Y (KBDAD+3, bit 3).
    /// </summary>
    Y = 0x33,

    /// <summary>
    ///  H (KBDAD+3, bit 4).
    /// </summary>
    H = 0x34,

    /// <summary>
    ///  8 (KBDAD+3, bit 5).
    /// </summary>
    Eight = 0x35,

    /// <summary>
    ///  N (KBDAD+3, bit 6).
    /// </summary>
    N = 0x36,

    /// <summary>
    ///  M (KBDAD+3, bit 7).
    /// </summary>
    M = 0x37,

    /// <summary>
    ///  LOCK (KBDAD+3, bit 8).
    /// </summary>
    Lock = 0x38,

    /// <summary>
    ///  SPACE (KBDAD+3, bit 9).
    /// </summary>
    Space = 0x39,

    /// <summary>
    ///  [ (KBDAD+3, bit 10).
    /// </summary>
    LeftBracket = 0x3A,

    /// <summary>
    ///  + (KBDAD+3, bit 11).
    /// </summary>
    Plus = 0x3B,

    /// <summary>
    ///  &lt;shift-right&gt; (KBDAD+3, bit 12).
    /// </summary>
    RightShift = 0x3C,

    /// <summary>
    ///  &lt;blank-bottom&gt; (KBDAD+3, bit 13).
    /// </summary>
    BlankBottom = 0x3D,
}
