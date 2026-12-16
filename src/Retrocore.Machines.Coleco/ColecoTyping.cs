// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Coleco;

/// <summary>
///  Types keys on a controller's keypad, one T-state at a time on the machine's thread: each is held for
///  <see cref="HoldCycles"/> T-states, then let go for as long, in the order typed.
/// </summary>
/// <remarks>
///  <para>
///   Games read the keypad once a frame and many wait for a key to be let go before taking the next, so each key is
///   held and then let go for about a tenth of a second each, on either standard. The key is the
///   controller's <see cref="ColecoController.TypedKey"/>, apart from the buttons it holds otherwise.
///  </para>
/// </remarks>
/// <param name="controller">The controller whose keypad the keys go to.</param>
public sealed class ColecoTyping(ColecoController controller)
{
    /// <summary>
    ///  The T-states a typed key is held, and then let go before the next: six NTSC frames.
    /// </summary>
    public const int HoldCycles = 6 * 59_736;

    private readonly Queue<ColecoButton> _keys = new();
    private ColecoButton? _held;
    private int _remaining;

    /// <summary>
    ///  Gets the keys typed that have not yet been let go, the one held among them.
    /// </summary>
    public int Pending => _keys.Count + (_held is null ? 0 : 1);

    /// <summary>
    ///  Gets whether a key is held, let go or waiting, so <see cref="Tick"/> has something to do.
    /// </summary>
    public bool IsActive => _remaining > 0 || _keys.Count > 0;

    /// <summary>
    ///  Queues a keypad key.
    /// </summary>
    /// <param name="code">The key's character: <c>0</c>-<c>9</c>, <c>*</c> or <c>#</c>.</param>
    /// <returns>Whether the keypad has the key; one it lacks is left out.</returns>
    public bool Type(int code)
    {
        if (Key(code) is not { } key) { return false; }
        _keys.Enqueue(key);
        return true;
    }

    /// <summary>
    ///  Runs one T-state: presses the next key when the last has been let go long enough, and lets go of the one held
    ///  when its time is up.
    /// </summary>
    public void Tick()
    {
        if (_remaining > 0 && --_remaining > 0) { return; }
        if (_held is not null)
        {
            controller.TypedKey = null;
            _held = null;
            _remaining = HoldCycles;
            return;
        }

        if (_keys.TryDequeue(out ColecoButton next))
        {
            _held = next;
            controller.TypedKey = next;
            _remaining = HoldCycles;
        }
    }

    /// <summary>
    ///  Gets the keypad key for a character.
    /// </summary>
    /// <param name="code">The character.</param>
    /// <returns>The key, or null for a character the keypad has none for.</returns>
    public static ColecoButton? Key(int code) => code switch
    {
        >= '0' and <= '9' => ColecoButton.Key0 + (code - '0'),
        '*' => ColecoButton.Star,
        '#' => ColecoButton.Pound,
        _ => null
    };
}
