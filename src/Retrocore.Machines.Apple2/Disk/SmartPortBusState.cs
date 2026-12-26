// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Apple2;

/// <summary>
///  Where a <see cref="SmartPortBus"/> is in its handshake.
/// </summary>
internal enum SmartPortBusState
{
    /// <summary>
    ///  A packet can come. ACK is high.
    /// </summary>
    Ready,

    /// <summary>
    ///  REQ is high, and a packet comes.
    /// </summary>
    Receiving,

    /// <summary>
    ///  The packet came. ACK is low until REQ falls.
    /// </summary>
    Taken,

    /// <summary>
    ///  The device does the call, with ACK low.
    /// </summary>
    Busy,

    /// <summary>
    ///  The answer waits for REQ, with ACK high.
    /// </summary>
    Answering,

    /// <summary>
    ///  The answer goes out.
    /// </summary>
    Sending,

    /// <summary>
    ///  The answer went out. ACK is low until REQ falls.
    /// </summary>
    Sent
}
