// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Atari;

/// <summary>
///  What the Atari models differ in.
/// </summary>
public static class AtariModelExtensions
{
    /// <summary>
    ///  What a model has.
    /// </summary>
    /// <param name="model">The model.</param>
    extension(AtariModel model)
    {
        /// <summary>
        ///  Gets whether the model is an XL or XE: the 16 KB OS and the PIA's port B switching its memory.
        /// </summary>
        public bool IsXl => model is not (AtariModel.Atari400 or AtariModel.Atari800);

        /// <summary>
        ///  Gets whether Atari BASIC is built in.
        /// </summary>
        public bool HasBuiltInBasic => model.IsXl && model != AtariModel.Atari1200XL;

        /// <summary>
        ///  Gets the controller ports: four on the 400 and 800, two on the others.
        /// </summary>
        public int ControllerPorts => model.IsXl ? 2 : 4;

        /// <summary>
        ///  Gets the RAM the model was sold with, in bytes; the 800's is full.
        /// </summary>
        public int DefaultRamSize => model switch
        {
            AtariModel.Atari400 or AtariModel.Atari600XL => 0x4000,
            AtariModel.Atari800 => 0xC000,
            AtariModel.Atari130XE => 0x20000,
            _ => 0x10000
        };
    }
}
