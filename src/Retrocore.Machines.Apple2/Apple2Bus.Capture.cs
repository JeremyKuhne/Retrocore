// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Apple2;

public sealed partial class Apple2Bus
{
    /// <summary>
    ///  Captures the bus's state: memory, the soft switches and language card, the keyboard, the speaker, the cycle
    ///  count, the Retrocore Block Controller's status, and its video, game port, Disk II cards and Mockingboard.
    /// </summary>
    /// <returns>The snapshot.</returns>
    /// <remarks>
    ///  <para>
    ///   The ROMs are fixed, and the speaker's and the Mockingboard's sound is the host's output, so neither is
    ///   captured; the Mockingboard's sound chips' state is.
    ///  </para>
    /// </remarks>
    internal Snapshot CaptureState() => new(
        new State
        {
            Switches = Switches,
            LanguageCardRead = LanguageCardRead,
            LanguageCardWrite = LanguageCardWrite,
            LanguageCardBank2 = LanguageCardBank2,
            Prewrite = _prewrite,
            InternalC8 = _internalC8,
            Keyboard = _keyboard,
            Speaker = Speaker,
            CycleCount = CycleCount,
            ResetHoldEnd = _resetHoldEnd,
            DiskError = _diskError,
            HasLastBlock = _lastBlock.HasValue,
            LastBlock = _lastBlock ?? 0,
            LastBlockWrite = _lastBlockWrite,
            BlockWritten = _blockWritten,
            LastBlockCycle = _lastBlockCycle,
            CardChanges = CardChanges
        },
        [.. _main],
        [.. _auxiliary],
        [.. _mainBank1],
        [.. _auxiliaryBank1],
        [.. _blockControllerRom],
        [.. _keys],
        [.. _buttons],
        [.. _heldAtReset],
        Video.CaptureState(),
        GamePort.CaptureState(),
        [.. _diskCards.Select(card => card?.CaptureState())],
        Mockingboard.CaptureState());

    /// <summary>
    ///  Gets whether the bus has the cards in it that it had when a state was captured: none put in or taken out
    ///  since, and each Disk II card with the firmware it had.
    /// </summary>
    /// <param name="snapshot">The snapshot.</param>
    /// <returns>Whether the state can be restored.</returns>
    internal bool HasCardsOf(Snapshot snapshot)
    {
        if (CardChanges != snapshot.State.CardChanges) { return false; }
        for (int slot = 0; slot < _diskCards.Length; slot++)
        {
            bool same = (_diskCards[slot], snapshot.DiskCards[slot]) switch
            {
                (null, null) => true,
                ({ } card, { } captured) => card.HasFirmwareOf(captured),
                _ => false
            };

            if (!same) { return false; }
        }

        return true;
    }

    /// <summary>
    ///  Restores a state from <see cref="CaptureState"/>, with the same cards in.
    /// </summary>
    /// <param name="snapshot">The snapshot.</param>
    internal void RestoreState(Snapshot snapshot)
    {
        State state = snapshot.State;
        Switches = state.Switches;
        LanguageCardRead = state.LanguageCardRead;
        LanguageCardWrite = state.LanguageCardWrite;
        LanguageCardBank2 = state.LanguageCardBank2;
        _prewrite = state.Prewrite;
        _internalC8 = state.InternalC8;
        _keyboard = state.Keyboard;
        Speaker = state.Speaker;
        CycleCount = state.CycleCount;
        _resetHoldEnd = state.ResetHoldEnd;
        _diskError = state.DiskError;
        _lastBlock = state.HasLastBlock ? state.LastBlock : null;
        _lastBlockWrite = state.LastBlockWrite;
        _blockWritten = state.BlockWritten;
        _lastBlockCycle = state.LastBlockCycle;
        snapshot.Main.CopyTo(_main, 0);
        snapshot.Auxiliary.CopyTo(_auxiliary, 0);
        snapshot.MainBank1.CopyTo(_mainBank1, 0);
        snapshot.AuxiliaryBank1.CopyTo(_auxiliaryBank1, 0);
        snapshot.BlockControllerRom.CopyTo(_blockControllerRom, 0);
        _keys.Clear();
        foreach (byte key in snapshot.Keys)
        {
            _keys.Enqueue(key);
        }

        snapshot.Buttons.CopyTo(_buttons, 0);
        snapshot.HeldAtReset.CopyTo(_heldAtReset, 0);
        Video.RestoreState(snapshot.Video);
        GamePort.RestoreState(snapshot.GamePort);
        for (int slot = 0; slot < _diskCards.Length; slot++)
        {
            if (_diskCards[slot] is { } card && snapshot.DiskCards[slot] is { } cardSnapshot)
            {
                card.RestoreState(cardSnapshot);
            }
        }

        Mockingboard.RestoreState(snapshot.Mockingboard);
    }
}
