// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;

namespace Retrocore.Tests;

public sealed partial class CartridgeSlotTests
{
    /// <summary>
    ///  A cartridge slot whose fake validator rejects one candidate without touching the current mount.
    /// </summary>
    private sealed class FakeSlot : CartridgeSlot<string>
    {
        /// <summary>
        ///  Creates a fake slot.
        /// </summary>
        /// <param name="id">The slot identifier.</param>
        /// <param name="capabilities">The runtime capabilities.</param>
        /// <param name="initial">The launch-time cartridge, or null.</param>
        /// <param name="resetRequired">Whether the slot is selected and needs reset, or null.</param>
        public FakeSlot(
            string id = CartridgeSlotIds.Cartridge,
            CartridgeSlotCapabilities capabilities = HotSwap,
            CartridgeMount<string>? initial = null,
            Func<bool>? resetRequired = null)
            : base(id, Info(), capabilities, initial, Validate, resetRequired)
        {
        }

        private static void Validate(string cartridge)
        {
            if (cartridge == "bad") { throw new ArgumentException("A bad cartridge cannot replace the current one."); }
        }
    }
}
