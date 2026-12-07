-- Install-time defaults. The installer rewrites this file from its options ([addon] save_reminder_minutes,
-- --remind, --goonberg); an in-game `/scribe remind <min>|off` or `/scribe goonberg on|off` overrides it.
ForeverScribe_Defaults = {
	saveReminderMinutes = 0, -- 0 = off
	goonbergExport = false, -- 0.12: save Goonberg Terminal's prices for your agent
}
