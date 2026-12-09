// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines;

/// <summary>
///  Holding down keys for as long as the caller decides: keys that type no character, such as the Atari's console keys
///  or the VIC-20's RESTORE, or, on the Model II, any key of its matrix, as REPEAT needs.
/// </summary>
public interface IKeyMatrix
{
    /// <summary>
    ///  Holds a key down.
    /// </summary>
    /// <param name="key">The machine's own code for the key, above <see cref="IKeyboard.MaximumCode"/>.</param>
    /// <returns>Whether the machine has the key.</returns>
    bool Press(int key);

    /// <summary>
    ///  Lets go of a key <see cref="Press"/> held.
    /// </summary>
    /// <param name="key">The key's code.</param>
    void Release(int key);
}
