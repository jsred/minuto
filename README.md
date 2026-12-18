<p align="right"><strong>English</strong> · <a href="README.es.md">Español</a></p>

<p align="center"><img src="Assets/Minuto.png" width="88" height="88" alt="Minuto"></p>
<h1 align="center">Minuto</h1>
<p align="center">See when your next meeting starts and join it from your Mac’s menu bar.</p>
<p align="center">
  <a href="https://github.com/jsred/minuto/releases/latest"><strong>Download for macOS</strong></a>
  · Apple Silicon · macOS 14 or later · <a href="LICENSE">MIT</a>
</p>

<p align="center">
  <img src="Assets/Agenda.svg" width="720" alt="Example agenda in Spanish. A design review starts in eight minutes. Its menu lets you join Google Meet, copy the link or open the day in Google Calendar.">
</p>

Hover over the calendar icon for the meeting title. Click for a seven-day agenda. The start time turns into a countdown an hour before the meeting.

Minuto reads calendars synced to macOS, so you can quit Apple Calendar and Notion Calendar.

Minuto follows your macOS language preference. To switch between English and Spanish, open **Language** (or **Idioma**) and choose **English** or **Español**. Choose **System Default** to follow macOS again.

## Get started

1. **Sync your calendar.** If Google events are missing from Apple Calendar, open **System Settings → Internet Accounts**, add or select your Google account and enable **Calendars**.
2. **Install Minuto.** Download the ZIP ending in `-arm64.zip` from the [latest release](https://github.com/jsred/minuto/releases/latest). Unzip it, move **Minuto.app** to **Applications** and open it.
3. **Allow Full Access to Calendars** when macOS asks. Minuto needs this permission to read events. It never creates, edits or deletes them.
4. **Pick your calendars.** Click the menu bar icon and open **Calendars**. Select any combination of Google, iCloud and other calendars on your Mac.

> [!NOTE]
> Minuto is ad hoc signed and hasn’t been notarized by Apple. If macOS blocks it, read [Apple’s guidance on opening downloaded apps](https://support.apple.com/en-us/102445) before deciding whether to open it.

## Join a meeting

Choose **Join Google Meet** at the top of the menu. The label changes to match the service. Minuto also supports **Zoom, Microsoft Teams, Webex, Whereby and Jitsi**.

**Running late?** After five minutes, the next meeting takes priority. Find the one in progress under **Today** and open its submenu to join or copy the link with **Copy Link**.

**Which event appears first?** Meetings with guests or a call link take priority, followed by other timed events. All-day events appear only in the agenda. Minuto skips canceled, declined and finished events.

## Menu shortcuts

| Action | Menu item |
| --- | --- |
| Open a date in your browser | **View Day in Google Calendar** in an event’s submenu. This uses your browser’s default Google account. |
| Restore automatic calendar selection | **Calendars → Restore Automatic Selection** |
| Refresh events from your Mac | **Refresh** or press <kbd>⌘</kbd> <kbd>R</kbd> with the menu open |
| Start Minuto when you log in | **Open at Login** |
| Check for a new version of Minuto | **Check for Updates…** |

## Troubleshooting

**There’s a `!` beside the calendar icon.** Open **System Settings → Privacy & Security → Calendars** and give Minuto **Full Access**.

**A meeting is missing.** If it appears in Apple Calendar, select its calendar in **Calendars** and choose **Refresh**. Otherwise check **Calendars → Internet Accounts…**. Minuto can’t read events stored only in Notion databases.

**There’s no join button.** Minuto looks for a supported HTTPS link in the event’s URL, location, notes and title. If the link didn’t sync, choose **View Day in Google Calendar** and open the original invitation.

## Privacy and updates

Minuto reads events locally through EventKit. It saves your language preference, calendar selection and aggregate counts in local preferences. It doesn’t store event titles, call links or Google credentials in those preferences.

Minuto checks GitHub for updates only when you ask. [Sparkle](https://sparkle-project.org/) verifies the signed update feed and archive before installation.

## Build and test

[![macOS CI](https://github.com/jsred/minuto/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/jsred/minuto/actions/workflows/ci.yml)

Minuto uses Swift, AppKit and EventKit. Install Xcode Command Line Tools, then run these commands from the repository root.

```sh
./build.sh
./test.sh
```

The build verifies a pinned Sparkle download and creates `build/Minuto.app`. Tests use simulated events, isolated preferences and a temporary clipboard. They require no Google account or calendar permissions.

[GitHub Actions](https://github.com/jsred/minuto/actions/workflows/ci.yml) runs both commands on every push and pull request. Tests require 100% line, function and region coverage across the app’s Swift files. Open `build/coverage/html/index.html` locally or download the **coverage** artifact from CI.

Run `./release.sh prepare` to package a local ZIP. Publishing a signed release requires the maintainer’s signing key in Keychain.

## License

[MIT](LICENSE) © Julian Suarez
