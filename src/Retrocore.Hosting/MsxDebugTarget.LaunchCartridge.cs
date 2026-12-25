// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Machines.Msx;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal sealed partial class MsxDebugTarget
{
    /// <summary>
    ///  The cartridge a launch put in a slot, by its image's hash, with its board and its RAM's file.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The file is that cartridge's alone: another put in its place has RAM of its own, which lasts until it comes out.
    ///  </para>
    /// </remarks>
    /// <param name="slot">The slot.</param>
    /// <param name="option">The launch's option for it, which its board's and its RAM file's start with.</param>
    /// <param name="launched">The option that a restored session names the launch's own cartridge with.</param>
    private sealed class LaunchCartridge(ICartridgeSlot<MsxCartridge> slot, string option, string launched)
    {
        private const string AutoBoard = "auto";

        private string? _hash;
        private MsxCartridgeBoard _board;
        private BatteryRamFile? _ram;

        /// <summary>
        ///  Gets the slot.
        /// </summary>
        public ICartridgeSlot<MsxCartridge> Slot => slot;

        /// <summary>
        ///  Gets the RAM file's path, or null for none.
        /// </summary>
        public string? RamPath => _ram?.Path;

        /// <summary>
        ///  Saves the RAM, while the launch's cartridge is in the slot.
        /// </summary>
        /// <param name="onlyChanged">Whether to save only when it has changed since the last save.</param>
        public void SaveRam(bool onlyChanged)
        {
            if (_ram is { } file && slot.Cartridge is { } cartridge && slot.SourceHash == _hash)
            {
                file.Save(cartridge.Ram, onlyChanged);
            }
        }

        /// <summary>
        ///  Reads the slot's options.
        /// </summary>
        /// <param name="args">The launch's arguments.</param>
        /// <returns>What goes in the slot, or null for nothing.</returns>
        public CartridgeMount<MsxCartridge>? Mount(JsonObject args)
        {
            string name = args.String($"{option}Board") ?? AutoBoard;
            MsxCartridgeBoard? named = MsxCartridgeBoards.Find(name);
            if (named is null && name != AutoBoard)
            {
                throw new ArgumentException(
                    $"{option}Board is {AutoBoard} or one of {string.Join(", ", MsxCartridgeBoards.Names)}, not {name}.");
            }

            string? ram = args.FullPath($"{option}Ram");
            string? inserted = args.String(option);
            if (args.FullPath(launched) is { } own)
            {
                // A restored session's slot has another cartridge, or none. The launch's own may be gone by now.
                if (File.Exists(own)) { SetOwn(own, named, ram); }
            }
            else if (inserted is not null) { SetOwn(inserted, named, ram); }
            else if (ram is not null)
            {
                throw new ArgumentException($"{option}Ram keeps a cartridge's RAM, and the launch has no {option}.");
            }

            if (inserted is null) { return null; }
            (string full, byte[] bytes, string format, string hash) =
                MediaActions.CartridgeImage(inserted, expectedHash: null);

            MsxCartridge cartridge = CartridgeOf(bytes, hash);
            return new(cartridge, full, format, MsxCartridgeBoards.NameOf(cartridge.Board), full, hash);
        }

        /// <summary>
        ///  Makes a cartridge of an image: the launch's own with its board, and its RAM as the file has it, or another with
        ///  the board that its bytes tell.
        /// </summary>
        /// <param name="bytes">The image.</param>
        /// <param name="hash">Its hash.</param>
        /// <returns>The cartridge.</returns>
        public MsxCartridge CartridgeOf(byte[] bytes, string hash)
        {
            if (hash != _hash) { return new(bytes); }
            MsxCartridge cartridge = new(bytes, _board);
            if (_ram is { } file && file.Load(cartridge.Ram, $"{option}Ram file", "the cartridge's RAM"))
            {
                file.MarkSaved(cartridge.Ram);
            }

            return cartridge;
        }

        private void SetOwn(string path, MsxCartridgeBoard? named, string? ram)
        {
            (_, byte[] bytes, _, string hash) = MediaActions.CartridgeImage(path, expectedHash: null);
            MsxCartridge cartridge = new(bytes, named ?? MsxCartridgeBoards.Guess(bytes));
            if (ram is not null && cartridge.Ram.IsEmpty)
            {
                string board = MsxCartridgeBoards.NameOf(cartridge.Board);
                throw new ArgumentException(
                    $"{option}Ram keeps a cartridge's RAM, and this one's board, {board}, has none: leave it out, or name "
                        + $"the board with {option}Board.");
            }

            _hash = hash;
            _board = cartridge.Board;
            if (ram is not null) { _ram = new(ram); }
        }
    }
}
