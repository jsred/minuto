<p align="center">
  <img src="Assets/Minuto.png" width="112" height="112" alt="Minuto app icon">
</p>

<h1 align="center">Minuto</h1>

<p align="center">See your next meeting and join the call from your Mac’s menu bar.</p>

<p align="center">
  <a href="https://github.com/jsred/minuto/releases/latest"><strong>Download for macOS</strong></a>
  · Apple Silicon · macOS 14 or later · <a href="LICENSE">MIT license</a>
</p>

<p align="center">
  <a href="https://github.com/jsred/minuto/actions/workflows/ci.yml"><img src="https://github.com/jsred/minuto/actions/workflows/ci.yml/badge.svg?branch=main" alt="CI status"></a>
</p>

Minuto shows the time of your next meeting, then counts down the last hour. Click the calendar icon to see today’s agenda, browse the next six days or join a call. Hover over the icon to see the meeting title.

It reads the calendars already synced to your Mac. You can quit Apple Calendar and Notion Calendar. Minuto works independently of both apps.

## Get started

1. Download the **Minuto** ZIP ending in `-arm64.zip` from the [latest release](https://github.com/jsred/minuto/releases/latest). Unzip it and move **Minuto.app** to **Applications**.
2. For Google Calendar, open **System Settings → Internet Accounts**. Choose your Google account or add it, then enable **Calendars**. Check that your events appear in Apple Calendar.
3. Open Minuto. Allow **Full Access** to Calendars so it can read events. Look for the calendar icon in the menu bar.
4. Choose **Calendarios** and check the calendars you want to see. Minuto’s menus are in Spanish. You can also use calendars from iCloud or other accounts in Apple Calendar.

> Minuto is ad hoc signed and has not been notarized by Apple. If macOS blocks the download, review [Apple’s guidance](https://support.apple.com/en-us/102445) and proceed only if you trust the app.

## Everyday controls

| What you want to do | Where to find it |
| --- | --- |
| Join the next meeting | Click **Entrar a…** at the top of the menu. |
| Join an ongoing meeting or copy its link | Open the event under **Hoy** and choose **Entrar a…** or **Copiar enlace**. |
| See an event in the browser | Choose **Ver día en Google Calendar**. It opens the day in your browser’s default Google account. |
| Reread the Mac’s calendar data | Choose **Actualizar** or press ⌘R with the menu open. |
| Launch Minuto when you log in | Enable **Abrir al iniciar sesión**. |
| Check for a new version | Choose **Buscar actualizaciones…** to check GitHub and review the update. |

The next meeting stays at the top for its first five minutes. Events with guests or recognized call links take priority. When there are none, Minuto shows the next timed event. All-day events appear in the agenda. Canceled, declined and finished events are skipped.

Minuto looks for HTTPS links to Google Meet, Zoom, Teams, Webex, Whereby and Jitsi in each event’s URL, location, notes and title. If your calendar provider leaves the link out, open the day in Google Calendar.

## Calendar access and privacy

macOS requires full calendar access to read events. Minuto never creates or edits them. It reads events locally through EventKit and stores your calendar selection and aggregate counts in local preferences. It does not save meeting titles, meeting links or Google credentials to those preferences.

If you see an exclamation mark, check **System Settings → Privacy & Security → Calendars → Minuto**. If meetings are missing, check **Calendarios** and the account’s sync status in macOS. Minuto cannot read events that exist only in Notion databases.

Update checks are manual. [Sparkle](https://sparkle-project.org/) verifies the signed update feed and archive before installation.

## Build and test

On an Apple Silicon Mac with Xcode Command Line Tools, run these commands from the repository root.

```sh
./build.sh
./test.sh
```

The build verifies a pinned Sparkle download and creates `build/Minuto.app`. The tests use simulated calendar data, a separate preferences domain and a temporary pasteboard. They require no Google account or calendar permissions.

[GitHub Actions](https://github.com/jsred/minuto/actions/workflows/ci.yml) builds and tests every push and pull request on macOS. The suite requires 100% line, function and region coverage for all production Swift files. Open `build/coverage/html/index.html` or download the **coverage** artifact from CI.

Run `./release.sh prepare` to create a local archive. Publishing signed releases requires the maintainer’s signing key in Keychain.

## License

[MIT](LICENSE) © Julian Suarez
