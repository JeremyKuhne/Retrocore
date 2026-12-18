// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Commodore.C128;

/// <summary>
///  The 24 keys the 128 adds to the 64's, on the three columns the VIC-IIe's K0-K2 lines drive: the value is the K
///  line times 8 plus the row (CIA 1's port B bit), as the guide's chapter 16 wires them ("The C128 keyboard table",
///  after table 16-26), and the order of the kernal's key table entries after the 64 matrix keys (318020, from
///  <c>$FAC0</c>).
/// </summary>
public enum C128Key
{
    /// <summary>
    ///  The HELP key.
    /// </summary>
    Help = 0,

    /// <summary>
    ///  The keypad's 8.
    /// </summary>
    Keypad8 = 1,

    /// <summary>
    ///  The keypad's 5.
    /// </summary>
    Keypad5 = 2,

    /// <summary>
    ///  The TAB key.
    /// </summary>
    Tab = 3,

    /// <summary>
    ///  The keypad's 2.
    /// </summary>
    Keypad2 = 4,

    /// <summary>
    ///  The keypad's 4.
    /// </summary>
    Keypad4 = 5,

    /// <summary>
    ///  The keypad's 7.
    /// </summary>
    Keypad7 = 6,

    /// <summary>
    ///  The keypad's 1.
    /// </summary>
    Keypad1 = 7,

    /// <summary>
    ///  The ESC key.
    /// </summary>
    Escape = 8,

    /// <summary>
    ///  The keypad's +.
    /// </summary>
    KeypadPlus = 9,

    /// <summary>
    ///  The keypad's -.
    /// </summary>
    KeypadMinus = 10,

    /// <summary>
    ///  The LINE FEED key.
    /// </summary>
    LineFeed = 11,

    /// <summary>
    ///  The keypad's ENTER.
    /// </summary>
    Enter = 12,

    /// <summary>
    ///  The keypad's 6.
    /// </summary>
    Keypad6 = 13,

    /// <summary>
    ///  The keypad's 9.
    /// </summary>
    Keypad9 = 14,

    /// <summary>
    ///  The keypad's 3.
    /// </summary>
    Keypad3 = 15,

    /// <summary>
    ///  The ALT key.
    /// </summary>
    Alt = 16,

    /// <summary>
    ///  The keypad's 0.
    /// </summary>
    Keypad0 = 17,

    /// <summary>
    ///  The keypad's period.
    /// </summary>
    KeypadPeriod = 18,

    /// <summary>
    ///  The top row's cursor up key.
    /// </summary>
    Up = 19,

    /// <summary>
    ///  The top row's cursor down key.
    /// </summary>
    Down = 20,

    /// <summary>
    ///  The top row's cursor left key.
    /// </summary>
    Left = 21,

    /// <summary>
    ///  The top row's cursor right key.
    /// </summary>
    Right = 22,

    /// <summary>
    ///  The NO SCROLL key.
    /// </summary>
    NoScroll = 23
}
