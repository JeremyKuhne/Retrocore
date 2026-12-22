// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Macintosh;

/// <summary>
///  Where a <see cref="MacKeyboard"/> is in its talk with the computer.
/// </summary>
internal enum MacKeyboardState
{
    /// <summary>
    ///  Waiting for the computer to pull the data low.
    /// </summary>
    Idle,

    /// <summary>
    ///  Waiting for the data to have been low for a bit's time.
    /// </summary>
    Attention,

    /// <summary>
    ///  The clock is low for a bit of a command.
    /// </summary>
    CommandLow,

    /// <summary>
    ///  The clock is high for a bit of a command.
    /// </summary>
    CommandHigh,

    /// <summary>
    ///  Has the command, and waits for the computer to let the data go high, or for a time to listen again.
    /// </summary>
    Ready,

    /// <summary>
    ///  Has a command it doesn't know, and waits to listen again.
    /// </summary>
    Unanswered,

    /// <summary>
    ///  Waiting to start the answer: for a bit's time, or for a key transition.
    /// </summary>
    Answering,

    /// <summary>
    ///  A bit of the answer is on the data, and the clock is still high.
    /// </summary>
    AnswerData,

    /// <summary>
    ///  The clock is low for a bit of the answer.
    /// </summary>
    AnswerLow,

    /// <summary>
    ///  The clock is high for a bit of the answer.
    /// </summary>
    AnswerHigh
}
