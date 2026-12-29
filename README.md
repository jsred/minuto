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

## Settings

Open **Minuto** from Finder or Spotlight, or choose **Settings…** from the menu bar. You can also press **⌘,** with the menu open. Changes apply immediately. Closing the window leaves Minuto running in the menu bar. When Minuto starts at login, the window stays closed.

- **General** lets you choose English, Spanish or the system language, open Minuto at login and check for updates.
- **Calendars** shows calendars by account. Select the ones you want in your agenda.
- **Transcription** sets the default meeting language and whether to include Mac audio. You can change both before each meeting.
- **Granola** lets you manage the personal API key and decide whether to preselect sending transcripts for summaries.
- **Linear** lets you connect a read-only key to pick issues from Today’s Tasks.

## Get started

1. **Sync your calendar.** If Google events are missing from Apple Calendar, open **System Settings → Internet Accounts**, add or select your Google account and enable **Calendars**.
2. **Install Minuto.** Download the ZIP ending in `-arm64.zip` from the [latest release](https://github.com/jsred/minuto/releases/latest). Unzip it, move **Minuto.app** to **Applications** and open it.
3. **Allow Full Access to Calendars** when macOS asks. Minuto needs this permission to read events. It never creates, edits or deletes them.
4. **Pick your calendars.** Choose **Settings… → Calendars**. Select any combination of Google, iCloud and other calendars on your Mac.

> [!NOTE]
> Minuto is ad hoc signed and hasn’t been notarized by Apple. If macOS blocks it, read [Apple’s guidance on opening downloaded apps](https://support.apple.com/en-us/102445) before deciding whether to open it.

## Join a meeting

Choose **Join Google Meet** at the top of the menu. The label changes to match the service. Minuto also supports **Zoom, Microsoft Teams, Webex, Whereby and Jitsi**.

**Running late?** After five minutes, the next meeting takes priority. Find the one in progress under **Today** and open its submenu to join or copy the link with **Copy Link**.

**Which event appears first?** Meetings with guests or a call link take priority, followed by other timed events. All-day events appear only in the agenda. Minuto skips canceled, declined and finished events.

## Today’s Tasks

Choose **Today’s Tasks** or press <kbd>⌘</kbd> <kbd>T</kbd> while the Minuto menu is open. Type a task and press <kbd>Return</kbd> to add it. Check it off when you’re done. The menu shows how many tasks you’ve completed out of the total.

Click a title to edit it or the trash icon to delete the task. Use the arrows to review past days or plan ahead. Each day has its own list. Unfinished tasks stay on their original date.

### Add issues from Linear

1. In **Settings… → Linear → Linear API…**, choose **Create key in Linear**. Under [Security & Access](https://linear.app/settings/account/security), create a personal API key with just the **Read** permission. You can limit it to specific teams.
2. Paste the key into Minuto and choose **Save**. It stays in your Mac’s Keychain. **Disconnect** removes the local key and keeps tasks you’ve already added. Revoke the key in Linear if needed.
3. Open **Today’s Tasks → Linear…**. Minuto fetches open issues assigned to you. Search by title or identifier, check one or more issues and choose **Add**. They go on the day you’re viewing. Issues already added to that day appear checked to prevent duplicates.

Click a task’s identifier to open the issue in Linear. Minuto saves the title, identifiers and link for each issue you choose. Tasks are local copies. Editing, completing or deleting them leaves Linear unchanged. Later changes in Linear also leave the local copy unchanged.

## Transcribe and take notes

Transcription requires macOS 26 or later. The agenda and tasks work on macOS 14 and later.

1. Choose **Transcribe Event…** in the agenda or **New Transcription…** for an unscheduled meeting. Joining a call never starts capture.
2. Check the title and select Spanish or English for the meeting. First use may download an Apple speech model. Clear **Include all Mac audio** for microphone only. When checked, every app playing sound is included. Mute other apps and use headphones to avoid echoes.
3. Choose **Copy notice** to share the message yourself. Minuto never sends messages or joins the call. Inform everyone and confirm their consent before choosing **Start**. Allow microphone access and, if selected, system audio access.
4. Wait for **Transcribing** and a ● in the menu bar. Type your notes in the window. Closing the window keeps capture running. Reopen it from the menu. **Pause** stops both inputs and **Resume** restarts them. Finalized phrases appear with elapsed time and source. The Mac label groups all remote participants.
5. Choose **Finish** to see the summary. Open **Meeting History…** to search titles, notes, summaries and transcripts. Pick a meeting from the list to read it or choose **Delete…** to remove it from local history.

If remote speech is missing, check **System Settings → Privacy & Security → Screen & System Audio Recording** and **Microphone**. Choose system audio only if offered. Finish first if macOS asks you to restart Minuto. If recognition fails, keep taking notes and choose **Resume** to retry.

Minuto runs SpeechAnalyzer on device and releases inputs on pause or finish. Check names, numbers and commitments against the transcript. Automated summaries may miss or misinterpret details.

### Granola summaries

When you finish a meeting, Minuto saves local excerpts and highlights possible decisions, tasks and owners. This works offline without loading a language model. To get a Granola summary, connect a Business or Enterprise account with [Granola API](https://docs.granola.ai/introduction) access.

1. In Minuto, choose **Settings… → Granola → Granola API… → Create key in Granola**. Granola opens **Connect → Personal API keys**. Choose **Create new key**, select only **Personal notes** and generate the key.
2. Return to the open dialog in Minuto, paste the key and choose **Save**. It stays in your Mac’s Keychain. You can replace it or choose **Disconnect** later. Revoke the key in Granola if needed.
3. With a key saved, **Send to Granola when finished** follows your preference in **Settings… → Granola**. It starts out checked. Clear it to keep that meeting on your Mac. Choose your options before using **Copy notice** and get everyone’s consent. You can keep the Granola desktop app closed during the meeting.
4. If selected, Minuto sends the title, start time, a Minuto identifier and the transcript with timestamps and audio source labels when you finish. Granola creates a private note in your account. The summary replaces the excerpts in your history when ready. Deleting the meeting in Minuto leaves the Granola copy intact.

If the connection fails or you quit Minuto while waiting, the excerpts remain available. In history, confirm **Send to Granola** to retry with the same identifier. If Granola detects a similar meeting, Minuto keeps the local summary. Transcripts over 200,000 characters including labels and timestamps stay on your Mac.

## Menu shortcuts

| Action | Menu item |
| --- | --- |
| Open a date in your browser | **View Day in Google Calendar** in an event’s submenu. This uses your browser’s default Google account. |
| Restore automatic calendar selection | **Settings… → Calendars → Restore Automatic Selection** |
| Refresh events from your Mac | **Refresh** or press <kbd>⌘</kbd> <kbd>R</kbd> with the menu open |
| Start Minuto when you log in | **Settings… → General → Open at Login** |
| Check for a new version of Minuto | **Settings… → General → Check for Updates…** |

## Troubleshooting

**There’s a `!` beside the calendar icon.** Go to **Settings… → Calendars**, open macOS permissions and give Minuto **Full Access**. A new local build may ask for permission again.

**A meeting is missing.** If it appears in Apple Calendar, select its calendar in **Settings… → Calendars** and choose **Refresh**. Otherwise check **Settings… → Calendars → Internet Accounts…**. Minuto can’t read events stored only in Notion databases.

**There’s no join button.** Minuto looks for a supported HTTPS link in the event’s URL, location, notes and title. If the link didn’t sync, choose **View Day in Google Calendar** and open the original invitation.

## Privacy and updates

Minuto reads events locally through EventKit. It saves tasks, completion status, language, calendar selection, meeting defaults and aggregate counts in local preferences. Tasks stay on your Mac and work without calendar access. It doesn’t store event titles, call links or Google credentials in those preferences.

Starting a transcription saves the title, date, notes, finalized phrases and summary in `~/Library/Application Support/Minuto/meetings.sqlite`. The database stays in your account without additional app-level encryption. Meetings remain until deleted and may be included in Mac backups. Minuto processes audio in memory. It never saves audio files. It shares the transcript and meeting details with Granola only when you choose to send them. Audio and manual notes stay on your Mac.

Minuto checks GitHub for updates only when you ask. [Sparkle](https://sparkle-project.org/) verifies the signed update feed and archive before installation.

## Build and test

[![macOS CI](https://github.com/jsred/minuto/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/jsred/minuto/actions/workflows/ci.yml)

Minuto uses Swift, AppKit and EventKit. Install Xcode Command Line Tools, then run these commands from the repository root.

```sh
./build.sh
./test.sh
```

The build verifies a pinned Sparkle download and creates `build/Minuto.app`. Tests use simulated events, isolated preferences and a temporary clipboard. They require no Google account or calendar permissions.

Build with the macOS 26 SDK or later. The suite simulates devices, permissions, speech models, Keychain and the Granola and Linear APIs. It requires no keys and uploads no meetings. For a separate check on macOS 26 or later, `./Tests/speech.sh` uses the Paulina and Samantha system voices to exercise both channels with real SpeechAnalyzer models. It may download Apple language assets. It never opens the microphone or listens to other apps and removes temporary synthetic audio on exit.

[GitHub Actions](https://github.com/jsred/minuto/actions/workflows/ci.yml) runs both commands on every push and pull request. Tests require 100% line, function and region coverage across the app’s Swift files. Open `build/coverage/html/index.html` locally or download the **coverage** artifact from CI.

Run `./release.sh prepare` to package a local ZIP. Publishing a signed release requires the maintainer’s signing key in Keychain.

## License

[MIT](LICENSE) © Julian Suarez
