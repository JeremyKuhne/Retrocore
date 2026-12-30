-- Copyright (c) 2025 Jeremy W Kuhne
-- SPDX-License-Identifier: MIT
-- See LICENSE file in the project root for full license information
--
-- MAME autoboot script for the Sol-20 screen oracle (SolOracleTests). Optionally posts text via natural keyboard at
-- RETRO_POST_TIME, then captures a video snapshot and exits at RETRO_END.
--
-- RETRO_END: the emulated second to capture and exit at (default 1.5).
-- RETRO_POST: optional text to post via manager.machine.natkeyboard:post.
-- RETRO_POST_TIME: the emulated second to post RETRO_POST at (default 0.5).

local finish = emu.attotime.from_double(tonumber(os.getenv("RETRO_END") or "1.5"))
local post = os.getenv("RETRO_POST")
local post_time = emu.attotime.from_double(tonumber(os.getenv("RETRO_POST_TIME") or "0.5"))
local posted = false

subscription = emu.add_machine_frame_notifier(function()
  if not posted and post ~= nil and post ~= "" and manager.machine.time >= post_time then
    posted = true
    manager.machine.natkeyboard:post(post)
  end

  if manager.machine.time >= finish then
    manager.machine.video:snapshot()
    manager.machine:exit()
  end
end)
