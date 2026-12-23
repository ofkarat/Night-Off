# Night Off

© 2026 Karat. All rights reserved.

## Using Night Off

- You may use the official builds of Night Off free of charge on any Mac, including at work.
- You may not change, distribute or sell the app.
- The name Night Off, the logo and the icons belong to Karat.

The source code is available under the PolyForm Strict License 1.0.0, see [LICENSE.md](LICENSE.md). The permission above to use the official builds at work is granted in addition to it.

## Privacy

Night Off has no accounts, ads, analytics or tracking. It connects to the internet for one purpose only: to check on GitHub, once a day, whether there is a new version. The check can be turned off in Settings → About. A new version is downloaded, also from GitHub, only when you choose to update.

## Permission for the closed lid

A MacBook falls asleep when its lid is closed. macOS lets only an administrator change that, so the option "Stay awake with the lid closed" needs a permission. It is off by default, and nothing is installed until you turn it on and enter the administrator password in the window of macOS.

Night Off then creates one file, `/etc/sudoers.d/night-off`. It belongs to the system (`root:wheel`, mode 0440) and lets your user account, and no other, run exactly two commands without a password:

```
/usr/bin/pmset -a disablesleep 1
/usr/bin/pmset -a disablesleep 0
```

The first turns off sleep for the whole Mac, the second allows it again. Any program that runs under your account could use these two commands as well, and nothing else. Night Off allows sleep again when Caffeine ends, when you turn the option off, when you quit the app, at a low charge and when the Mac overheats. If the app is closed by force, a small process that it leaves waiting does it, and the next launch checks once more. If sleep had already been turned off by someone else, Night Off leaves it as it was.

To remove the permission, open Settings → General, find "Permission for the closed lid" and click Remove. Do this before deleting the app, or run these commands in Terminal:

```
sudo rm /etc/sudoers.d/night-off
sudo pmset -a disablesleep 0
```

## Materials by others

### Lucide

The icon `Resources/ThirdParty/bluetooth-off.svg` is from [Lucide](https://lucide.dev), ISC License:

> Copyright (c) 2026 Lucide Icons and Contributors
>
> Permission to use, copy, modify, and/or distribute this software for any purpose with or without fee is hereby granted, provided that the above copyright notice and this permission notice appear in all copies.
>
> THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.

### Simple Icons

The icons `Resources/ThirdParty/telegram.svg` and `Resources/ThirdParty/instagram.svg` are from [Simple Icons](https://simpleicons.org), [CC0 1.0 Universal](https://creativecommons.org/publicdomain/zero/1.0/).

Telegram and Instagram are trademarks of their owners. Night Off is not affiliated with them.
