// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A target's keyboard and console, forwarding to the input members the target overrides on
///  <see cref="DebugTargetBase"/>.
/// </summary>
/// <param name="target">The machine.</param>
internal sealed class TargetInput(DebugTargetBase target) : IInputService
{
    /// <inheritdoc/>
    public bool Key(int code) => target.Key(code);

    /// <inheritdoc/>
    public int MaximumKey => target.MaximumKey;

    /// <inheritdoc/>
    public (ulong Key, ulong Line)? TypingPace => target.TypingPace;

    /// <inheritdoc/>
    public bool SupportsGuestInput => target.SupportsGuestInput;

    /// <inheritdoc/>
    public GuestInputPath? WaitingForInput() => target.WaitingForInput();

    /// <inheritdoc/>
    public int? PendingKeys => target.PendingKeys;

    /// <inheritdoc/>
    public bool SetConsoleSink(string name, Action<byte>? sink) => target.SetConsoleSink(name, sink);

    /// <inheritdoc/>
    public bool SetFastIo(bool enabled) => target.SetFastIo(enabled);
}
