// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Roland;

public sealed partial class La32
{
    /// <summary>
    ///  A level that moves to another at a steady speed.
    /// </summary>
    private struct Ramp
    {
        private int _level;
        private int _target;
        private int _step;

        /// <summary>
        ///  Gets the level, 0 to 255.
        /// </summary>
        public readonly float Level => _level * (1f / (1 << RampShift));

        /// <summary>
        ///  Starts moving.
        /// </summary>
        /// <param name="speed">
        ///  The speed, in eighths of a doubling, with bit 7 set to go down. At 0 it arrives at once.
        /// </param>
        /// <param name="target">The level to end at.</param>
        public void Start(byte speed, byte target)
        {
            _target = target << RampShift;
            _step = s_rampSpeed[speed & 0x7F];
            if (_step == 0)
            {
                _level = _target;
            }
            else if ((speed & 0x80) != 0)
            {
                _step = -_step;
            }
        }

        /// <summary>
        ///  Moves the level by a sample's time.
        /// </summary>
        /// <returns>Whether it has now reached its end.</returns>
        public bool Advance()
        {
            if (_step == 0) { return false; }
            _level += _step;
            if (_step > 0 ? _level < _target : _level > _target) { return false; }
            _level = _target;
            _step = 0;
            return true;
        }
    }
}
