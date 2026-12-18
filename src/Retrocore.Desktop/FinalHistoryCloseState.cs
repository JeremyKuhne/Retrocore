// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  The final history close's durable warning and acknowledgement state.
/// </summary>
internal sealed class FinalHistoryCloseState
{
    private long _attempt;
    private long _shownAttempt;
    private object? _host;

    /// <summary>
    ///  Gets whether closing has completed or the final warning has been acknowledged.
    /// </summary>
    internal bool Closed { get; private set; }

    /// <summary>
    ///  Gets the warning that must remain acknowledged before close, or null.
    /// </summary>
    internal string? Warning { get; private set; }

    /// <summary>
    ///  Gets whether the warning can be fixed while the window stays open.
    /// </summary>
    internal bool CanKeepOpen { get; private set; }

    /// <summary>
    ///  Gets whether a final warning is waiting for acknowledgement and close must not start preflight again.
    /// </summary>
    internal bool Pending => Warning is not null;

    /// <summary>
    ///  Gets the identity of the current close-warning actions.
    /// </summary>
    internal long Attempt => _attempt;

    /// <summary>
    ///  Claims the current warning's one display slot.
    /// </summary>
    /// <param name="attempt">The close attempt.</param>
    /// <returns>Whether this is the first display for the attempt.</returns>
    internal bool TryShowWarning(long attempt)
    {
        if (attempt != _attempt || Warning is null || _shownAttempt == attempt) { return false; }
        _shownAttempt = attempt;
        return true;
    }

    /// <summary>
    ///  Allows a dismissed warning to be shown again on the next close request.
    /// </summary>
    /// <param name="attempt">The close attempt.</param>
    internal void ReleaseWarningDisplay(long attempt)
    {
        if (attempt == _attempt && Warning is not null && _shownAttempt == attempt) { _shownAttempt = 0; }
    }

    /// <summary>
    ///  Finishes a close that had no history failure.
    /// </summary>
    internal void Complete() => Closed = Warning is null;

    /// <summary>
    ///  Retains a final failure until its action is acknowledged.
    /// </summary>
    /// <param name="warning">The warning to retain.</param>
    /// <param name="canKeepOpen">Whether the action can be fixed and retried without closing.</param>
    /// <param name="host">The host whose close was preflighted.</param>
    /// <returns>The identity of the actions for this close attempt.</returns>
    internal long Fail(string warning, bool canKeepOpen = false, object? host = null)
    {
        if (Warning is not null) { return _attempt; }
        _attempt++;
        _host = host;
        Warning = warning;
        CanKeepOpen = canKeepOpen;
        Closed = false;
        return _attempt;
    }

    /// <summary>
    ///  Acknowledges the retained warning and allows close.
    /// </summary>
    /// <param name="attempt">The close attempt that showed the action.</param>
    /// <param name="host">The host the action would authorize.</param>
    /// <returns>Whether the action still belongs to the current close attempt.</returns>
    internal bool Acknowledge(long attempt, object? host = null)
    {
        if (attempt != _attempt || Warning is null || !ReferenceEquals(_host, host)) { return false; }
        Warning = null;
        CanKeepOpen = false;
        Closed = true;
        return true;
    }

    /// <summary>
    ///  Keeps the window open so a recoverable failure can be corrected and close tried again.
    /// </summary>
    /// <param name="attempt">The close attempt that showed the action.</param>
    /// <param name="host">The host the action belongs to.</param>
    /// <returns>Whether the action still belongs to the current close attempt.</returns>
    internal bool KeepOpen(long attempt, object? host = null)
    {
        if (attempt != _attempt || Warning is null || !ReferenceEquals(_host, host)) { return false; }
        Warning = null;
        CanKeepOpen = false;
        _attempt++;
        return true;
    }

    /// <summary>
    ///  Invalidates close work that was authorized for another host.
    /// </summary>
    /// <param name="host">The host now shown.</param>
    /// <returns>Whether stale work was invalidated.</returns>
    internal bool InvalidateFor(object host)
    {
        if (Warning is null || ReferenceEquals(_host, host)) { return false; }
        Warning = null;
        CanKeepOpen = false;
        Closed = false;
        _host = null;
        _attempt++;
        return true;
    }
}
