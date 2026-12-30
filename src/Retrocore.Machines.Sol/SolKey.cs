// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Sol;

/// <summary>
///  The physical keys on the Sol-20 (85 keys) and Sol-10 (70 main keys, no arithmetic keypad) capacitive keyboards
///  (<em>Sol Systems Manual</em>, 730000, 4th printing, Feb 1978, §I p. I-2, Table 7-4 pp. VII-18..21; schematic
///  <c>104002</c>, p. X-22). Values start at <c>0x100</c> so every key stays above <see cref="IKeyboard.MaximumCode"/>
///  and can be used directly with <see cref="IKeyMatrix"/>.
/// </summary>
public enum SolKey
{
    // Row 1 (15 keys)

    /// <summary>
    ///  The ESC key (<c>$1B</c>).
    /// </summary>
    Escape = 0x100,

    /// <summary>
    ///  The 1 / ! key.
    /// </summary>
    D1,

    /// <summary>
    ///  The 2 / " key.
    /// </summary>
    D2,

    /// <summary>
    ///  The 3 / # key.
    /// </summary>
    D3,

    /// <summary>
    ///  The 4 / $ key.
    /// </summary>
    D4,

    /// <summary>
    ///  The 5 / % key.
    /// </summary>
    D5,

    /// <summary>
    ///  The 6 / &amp; key.
    /// </summary>
    D6,

    /// <summary>
    ///  The 7 / ' key.
    /// </summary>
    D7,

    /// <summary>
    ///  The 8 / ( key.
    /// </summary>
    D8,

    /// <summary>
    ///  The 9 / ) key.
    /// </summary>
    D9,

    /// <summary>
    ///  The 0 key (produces <c>$20</c> when shifted, <c>$00</c> with CTRL).
    /// </summary>
    D0,

    /// <summary>
    ///  The - / = key.
    /// </summary>
    Minus,

    /// <summary>
    ///  The ^ / ~ key.
    /// </summary>
    Caret,

    /// <summary>
    ///  The \ / | key.
    /// </summary>
    Backslash,

    /// <summary>
    ///  The DEL / _ key.
    /// </summary>
    Delete,

    // Row 2 (17 keys)

    /// <summary>
    ///  The BREAK key (forces serial line break in hardware).
    /// </summary>
    Break,

    /// <summary>
    ///  The TAB key (<c>$09</c>).
    /// </summary>
    Tab,

    /// <summary>
    ///  The Q key.
    /// </summary>
    Q,

    /// <summary>
    ///  The W key.
    /// </summary>
    W,

    /// <summary>
    ///  The E key.
    /// </summary>
    E,

    /// <summary>
    ///  The R key.
    /// </summary>
    R,

    /// <summary>
    ///  The T key.
    /// </summary>
    T,

    /// <summary>
    ///  The Y key.
    /// </summary>
    Y,

    /// <summary>
    ///  The U key.
    /// </summary>
    U,

    /// <summary>
    ///  The I key.
    /// </summary>
    I,

    /// <summary>
    ///  The O key.
    /// </summary>
    O,

    /// <summary>
    ///  The P key.
    /// </summary>
    P,

    /// <summary>
    ///  The @ / ` key.
    /// </summary>
    At,

    /// <summary>
    ///  The [ / { key.
    /// </summary>
    LeftBracket,

    /// <summary>
    ///  The RETURN key (<c>$0D</c>).
    /// </summary>
    Return,

    /// <summary>
    ///  The LINE FEED key (<c>$0A</c>).
    /// </summary>
    LineFeed,

    /// <summary>
    ///  The LOAD key (<c>$8C</c>).
    /// </summary>
    Load,

    // Row 3 (16 keys)

    /// <summary>
    ///  The left CTRL modifier key.
    /// </summary>
    Control,

    /// <summary>
    ///  The latching SHIFT LOCK key (cleared by pressing either SHIFT key).
    /// </summary>
    ShiftLock,

    /// <summary>
    ///  The A key.
    /// </summary>
    A,

    /// <summary>
    ///  The S key.
    /// </summary>
    S,

    /// <summary>
    ///  The D key.
    /// </summary>
    D,

    /// <summary>
    ///  The F key.
    /// </summary>
    F,

    /// <summary>
    ///  The G key.
    /// </summary>
    G,

    /// <summary>
    ///  The H key.
    /// </summary>
    H,

    /// <summary>
    ///  The J key.
    /// </summary>
    J,

    /// <summary>
    ///  The K key.
    /// </summary>
    K,

    /// <summary>
    ///  The L key.
    /// </summary>
    L,

    /// <summary>
    ///  The ; / + key.
    /// </summary>
    Semicolon,

    /// <summary>
    ///  The : / * key.
    /// </summary>
    Colon,

    /// <summary>
    ///  The ] / } key.
    /// </summary>
    RightBracket,

    /// <summary>
    ///  The REPEAT key (~15 Hz auto-repeat; restarts the Sol when pressed with UPPER CASE).
    /// </summary>
    Repeat,

    /// <summary>
    ///  The right CTRL modifier key.
    /// </summary>
    RightControl,

    // Row 4 (14 keys)

    /// <summary>
    ///  The toggling UPPER CASE key (restarts the Sol when pressed with REPEAT).
    /// </summary>
    UpperCase,

    /// <summary>
    ///  The left SHIFT modifier key.
    /// </summary>
    Shift,

    /// <summary>
    ///  The Z key.
    /// </summary>
    Z,

    /// <summary>
    ///  The X key.
    /// </summary>
    X,

    /// <summary>
    ///  The C key.
    /// </summary>
    C,

    /// <summary>
    ///  The V key.
    /// </summary>
    V,

    /// <summary>
    ///  The B key.
    /// </summary>
    B,

    /// <summary>
    ///  The N key.
    /// </summary>
    N,

    /// <summary>
    ///  The M key.
    /// </summary>
    M,

    /// <summary>
    ///  The , / &lt; key.
    /// </summary>
    Comma,

    /// <summary>
    ///  The . / &gt; key.
    /// </summary>
    Period,

    /// <summary>
    ///  The / / ? key.
    /// </summary>
    Slash,

    /// <summary>
    ///  The right SHIFT modifier key.
    /// </summary>
    RightShift,

    /// <summary>
    ///  The MODE SELECT key (<c>$80</c>).
    /// </summary>
    ModeSelect,

    // Row 5 (8 keys)

    /// <summary>
    ///  The toggling LOCAL key.
    /// </summary>
    Local,

    /// <summary>
    ///  The cursor UP arrow key (<c>$97</c>).
    /// </summary>
    Up,

    /// <summary>
    ///  The cursor LEFT arrow key (<c>$81</c>).
    /// </summary>
    Left,

    /// <summary>
    ///  The SPACE bar (<c>$20</c>).
    /// </summary>
    Space,

    /// <summary>
    ///  The cursor RIGHT arrow key (<c>$93</c>).
    /// </summary>
    Right,

    /// <summary>
    ///  The cursor DOWN arrow key (<c>$9A</c>).
    /// </summary>
    Down,

    /// <summary>
    ///  The HOME key (<c>$8E</c>).
    /// </summary>
    Home,

    /// <summary>
    ///  The CLEAR key (<c>$8B</c>).
    /// </summary>
    Clear,

    // Sol-20 arithmetic keypad (15 keys)

    /// <summary>
    ///  The keypad minus key (<c>$2D</c>, Sol-20 only).
    /// </summary>
    KeypadMinus,

    /// <summary>
    ///  The keypad asterisk key (<c>$2A</c>, Sol-20 only).
    /// </summary>
    KeypadAsterisk,

    /// <summary>
    ///  The keypad slash key (<c>$2F</c>, Sol-20 only).
    /// </summary>
    KeypadSlash,

    /// <summary>
    ///  The keypad 7 key (<c>$37</c>, Sol-20 only).
    /// </summary>
    Keypad7,

    /// <summary>
    ///  The keypad 8 key (<c>$38</c>, Sol-20 only).
    /// </summary>
    Keypad8,

    /// <summary>
    ///  The keypad 9 key (<c>$39</c>, Sol-20 only).
    /// </summary>
    Keypad9,

    /// <summary>
    ///  The keypad 4 key (<c>$34</c>, Sol-20 only).
    /// </summary>
    Keypad4,

    /// <summary>
    ///  The keypad 5 key (<c>$35</c>, Sol-20 only).
    /// </summary>
    Keypad5,

    /// <summary>
    ///  The keypad 6 key (<c>$36</c>, Sol-20 only).
    /// </summary>
    Keypad6,

    /// <summary>
    ///  The keypad 1 key (<c>$31</c>, Sol-20 only).
    /// </summary>
    Keypad1,

    /// <summary>
    ///  The keypad 2 key (<c>$32</c>, Sol-20 only).
    /// </summary>
    Keypad2,

    /// <summary>
    ///  The keypad 3 key (<c>$33</c>, Sol-20 only).
    /// </summary>
    Keypad3,

    /// <summary>
    ///  The keypad 0 key (<c>$30</c>, Sol-20 only).
    /// </summary>
    Keypad0,

    /// <summary>
    ///  The keypad period key (<c>$2E</c>, Sol-20 only).
    /// </summary>
    KeypadPeriod,

    /// <summary>
    ///  The keypad plus key (<c>$2B</c>, Sol-20 only).
    /// </summary>
    KeypadPlus,
}
