// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Collections.Concurrent;

namespace Retrocore.Debug;

/// <summary>
///  Runs callbacks in enqueue order on one thread-pool drain, without making the enqueueing thread wait.
/// </summary>
internal sealed class SerialActionQueue
{
    private readonly ConcurrentQueue<Action> _actions = [];
    private int _draining;

    /// <summary>
    ///  Queues a callback after those already taken.
    /// </summary>
    /// <param name="action">The callback.</param>
    internal void Enqueue(Action action)
    {
        _actions.Enqueue(action);
        if (Interlocked.CompareExchange(ref _draining, 1, 0) == 0)
        {
            ThreadPool.QueueUserWorkItem(_ => Drain());
        }
    }

    private void Drain()
    {
        while (true)
        {
            while (_actions.TryDequeue(out Action? action)) { action(); }
            Volatile.Write(ref _draining, 0);
            if (_actions.IsEmpty || Interlocked.CompareExchange(ref _draining, 1, 0) != 0) { return; }
        }
    }
}
