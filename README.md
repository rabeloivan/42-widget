# 42 Widget

An app and widget for iPhone and Mac that shows 42 students their milestone deadline, hours on campus, evaluations, events
and marks, without opening the intra:

- **[Your milestone deadline](#the-deadline):** the days left in your pace, with your extra days included, in a
  [color](#widget-colors) that warns you a week before.
- **Your intra at a glance:** hours on campus, next evaluations and events, last marks, level, current project and evaluation
  points.
- **[Three widget sizes](#widget-sizes):** from just the deadline to all of the above.
- **Works offline:** the countdown keeps moving for a week without a connection.
- **Your data stays with you:** the app talks only to the intra, with your own API application.

> Unofficial, not affiliated with 42.

**Status:** there is no download yet. You build it in Xcode with your own Apple account, which can be a free one.

![The small, medium and large widgets, each with 17 days left in Milestone 1; the large one also shows the hours on campus, what is next and the finished projects](assets/widget-sizes.png)

## Table of Contents

- [Install](#install)
- [Usage](#usage)
- [The Deadline](#the-deadline)
- [Limits](#limits)
- [Update and Uninstall](#update-and-uninstall)
- [Development](#development)
- [Help](#help)
- [License](#license)

## Install

1. Get the code and choose your own identifier, because Apple ties it to one account. Use something unique instead of
   `com.yourname`:

   ```bash
   git clone https://github.com/rabeloivan/42-widget.git
   cd 42-widget
   echo 'ID_PREFIX = com.yourname' > Config/Local.xcconfig
   open Widget42.xcodeproj
   ```

2. In Xcode, open **Signing & Capabilities** and choose your team for both targets, `Widget42` and `PaceWidget`.
3. Choose your Mac or iPhone as the destination and press **Run**. The iPhone needs Developer Mode.
4. On the intra, [create an application](https://profile.intra.42.fr/oauth/applications/new) with the redirect URI
   `widget42://callback` and the `public` scope.
5. In the app, paste the UID and the secret of that application and press **Log in to the intra**.

It needs Xcode with Swift 6, and iOS 17, macOS 14 or newer.

<details>
<summary><b>Can I use it without the intra login?</b></summary>

Yes. Skip steps 4 and 5: the deadline does not need the intra. The large widget then lists the deadlines of all the
milestones.

</details>

<details>
<summary><b>The iPhone says "Untrusted Developer".</b></summary>

On the iPhone, open **Settings > General > VPN & Device Management**, choose your Apple account under **Developer App** and
trust it. The iPhone needs an internet connection. It may ask again after a new install.

</details>

<details>
<summary><b>Where is the app on my Mac?</b></summary>

**Run** leaves it in the build folder of Xcode, which can be deleted at any time. To have it in `/Applications`, as
`42 Widget.app`, quit it and run `scripts/install-mac.sh`.

</details>

<details>
<summary><b>It stopped opening after a week.</b></summary>

With a free Apple account, the signature expires after 7 days. [Install it again](#update-and-uninstall): your settings stay.

</details>

<details>
<summary><b>It keeps asking me to log in.</b></summary>

Create a separate intra application for each device, with its own UID and secret. When two devices share one, the first to
renew its session can end the other's, about every two hours.

</details>

<details>
<summary><b>Where is my data kept?</b></summary>

The UID, the secret and the session are in the Keychain of that device, and are not copied to your other devices. The app
saves only what it shows: never your email, phone or photo, although the intra sends them. **Log out** deletes the
login and the intra data.

</details>

## Usage

1. In the app, under **Plan**, set your kickoff date, your pace and your current milestone.
2. Compare **Deadline** with the deadline on the intra. If they differ, see [The Deadline](#the-deadline).
3. Add **42 Widget**: on the Mac, right-click the desktop and choose **Edit Widgets**; on the iPhone, touch and
   hold the Home Screen and add it from the widget gallery.

When you move to the next milestone, change it in the app: the intra API does not say which one you are in.

### Language

The app and the widget are in English and European Portuguese. They follow the language of your device: Portuguese if it is
Portuguese, from any country, and English for the rest. Dates are always day first, with a 24-hour clock.

<details>
<summary><b>Can I use another language only for this app?</b></summary>

Yes, in the system settings. On the Mac: **System Settings > General > Language & Region > Applications**. On the iPhone:
**Settings > Apps > 42 Widget > Language** (**Settings > 42 Widget > Language** on iOS 17), which appears when the iPhone has
more than one preferred language.

</details>

### Widget Sizes

| Size | What it shows |
| --- | --- |
| Small | Days left, milestone, deadline and pace |
| Medium | The same, plus level, current project, evaluation points and hours on campus this week |
| Large | The same as medium, plus the hours of each day, your next evaluations and events, and up to 2 finished projects with their marks |

In the large widget, evaluations and events share one list, by date. The events you registered for are white, with a check on
the calendar; the other campus events are grey. The week starts on Monday.

The app shows the same under **Intra**, with room for more: up to 6 evaluations and events, and your last 5
finished projects.

The widget asks the intra for new data about every 45 minutes, but the system decides the exact moment. Data over 6 hours
old is marked with its date.

### Widget Colors

The color tells you how close the deadline is, in all three sizes:

| Days left | Color |
| --- | --- |
| 8 or more | Teal |
| 4 to 7 | Orange |
| 3 or fewer, and the deadline day | Red |

![The small, medium and large widgets on three days of the same milestone: teal with 17 days left, orange with 5 days left, and red with 2 days left](assets/widget-colors.png)

It changes at midnight, Lisbon time, even without a connection. A missed deadline
[moves you to the next pace](#the-deadline), and the color follows the new deadline. In pace 24 there is no next one: the
widget stays red and shows "Blackhole". If you set when the milestone started, the ring also shows how much of it has
passed.

## The Deadline

The intra API does not give the milestone deadline, so the app computes it:

```text
kickoff + days of the pace + extra days + calibration
```

![The settings in the app: kickoff, pace and milestone, the deadline on the intra, and two extra days of compensation](assets/settings.png)

| In the app | What it does |
| --- | --- |
| **Plan** | Sets the kickoff, the pace (8, 12, 15, 18, 22 or 24 months) and the current milestone |
| **Calibration** | Enter the deadline the intra shows, and the app keeps the difference |
| **Extra days** | Adds days you were given: compensation, event, bonus, freeze or other. They stay if you change the pace |

The day after a missed deadline, the app and the widget move to the next pace by themselves: from 18 to 22, for example.
Extra days and calibration stay. The app tells you when you open it, so you can check the new deadline on the intra. Pace 24
has no next one: missing its deadline is the blackhole.

<details>
<summary><b>It changed my pace, but I finished the milestone in time.</b></summary>

Press **I finished the milestone in time** in the notice: you get your pace back and move to the next milestone. The app does
not know when you finish a milestone, so change **Current milestone** yourself each time.

</details>

<details>
<summary><b>I calibrated and then got more days. What do I do?</b></summary>

Either add them in **Extra days** or calibrate again with the new date, not both. Add only the days that the intra deadline
did not include when you calibrated.

</details>

<details>
<summary><b>Is <code>blackholed_at</code> the deadline?</b></summary>

No. The API gives that date, but it is not the milestone deadline. The app shows it under **API dates** only for
reference.

</details>

## Limits

- Dates and times follow Lisbon, whatever your campus or the time zone of your device.
- It covers the Common Core with paces, milestones 0 to 6.
- It does not show exams or your open evaluation slots: the intra API refuses them to an application with the `public` scope.

## Update and Uninstall

To update, or to renew the signature, run `git pull --autostash`, which keeps the team you chose in Xcode, and press **Run**
again. With a free account, do it after the signature expires: before that, Xcode may keep the old one.

To uninstall, press **Log out** in the app, so the login leaves the Keychain, and delete the app. On the Mac, it is in
`/Applications` if you used the script below; if you only pressed **Run**, choose **Product > Clean Build Folder** in Xcode.

<details>
<summary><b>Can I install it without opening Xcode?</b></summary>

Yes, once you have chosen your team. Run one of these:

```bash
scripts/install-mac.sh
scripts/install-iphone.sh
```

The first replaces `/Applications/42 Widget.app`; quit the app before. The second needs `jq`, which recent versions
of macOS include, and a paired and unlocked iPhone: if you have more than one, add its name or UDID. Both register the device
with your Apple team if needed, print the date the signature expires, and build in the folder that Xcode uses; set
`DERIVED_DATA` to use another one.

</details>

## Development

```text
App/        # app window: deadline, intra data, login and settings
Widget/     # small, medium and large widgets
Shared/     # code used by both: shared files, Keychain, refresh, cards
PaceCore/   # Swift package: deadline calculation (PaceCore) and API v2 client (IntraAPI)
Config/     # Info.plist, entitlements and signing values
scripts/    # check everything, install on the Mac and on the iPhone, draw the app icon
```

Run the tests of the package:

```bash
(cd PaceCore && swift test)
```

Check everything: the format of the code, the tests and an unsigned build for each system. It needs no Apple account:

```bash
scripts/check.sh
```

The [42 API v2](https://api.intra.42.fr/apidoc) allows 2 requests per second and 1200 per hour.

## Help

Found a bug? [Open an issue](https://github.com/rabeloivan/42-widget/issues/new).

## License

MIT. See [LICENSE](LICENSE).
