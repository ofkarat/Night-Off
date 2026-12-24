<p align="center">
  <img src="docs/images/banner.png" alt="Night Off: sleep timer and caffeine for your Mac" width="100%">
</p>

<p align="center">
  <b>English</b> · <a href="#night-off-по-русски">Русский</a><br><br>
  <a href="../../releases/latest"><b>Download for Mac</b></a> ·
  <a href="CHANGELOG.md">What's new</a> ·
  <a href="https://t.me/ofkarat">Telegram</a> ·
  <a href="https://www.instagram.com/ofkarat/">Instagram</a>
</p>

# Night Off: sleep timer and keep-awake app for Mac

I kept falling asleep to films, and my MacBook kept watching them without me. So I made Night Off, a free macOS app that does two opposite things well:

- **Sleep** puts the Mac to sleep at the time you choose.
- **Caffeine** keeps the Mac awake for as long as you need.

<p align="center">
  <img src="docs/images/demo.gif" alt="Setting a sleep timer on a Mac with Night Off" width="384">
</p>

## Sleep timer for Mac

Press **+30 min**, press **Start**, close your eyes. When the time is up, Night Off can:

- put the Mac to sleep and lock the screen;
- pause the film or the music and turn off the sound;
- turn off Wi-Fi and Bluetooth, and turn them back on after the Mac wakes up;
- quit apps: all of them, all except the ones you choose, or only the ones you choose. Apps with unsaved documents stay open.

You can also type an exact time or choose a date up to 30 days ahead. If the battery runs low, the Mac can go to sleep by itself.

## Caffeine: keep your Mac awake

A download, a long render, a presentation, a call: switch on **Caffeine** and the Mac will not fall asleep on its own. For half an hour, for eight hours, or until you say so. The display can stay on too.

On a MacBook, Night Off can keep working even with the lid closed. This is a separate option, off by default. It asks for your Mac password once, because macOS does not let ordinary apps do it.

## In the menu bar

Click the icon and choose when to sleep, or switch on Caffeine, without opening the window. Under every button you see the time the Mac will be asleep by.

What is in that menu is up to you. Take a ready-made layout or put it together from blocks, change their order, choose the icon, the countdown next to it and even a theme just for the menu. Or hide the icon altogether.

<p align="center">
  <img src="docs/images/main.png" alt="Night Off sleep timer window on macOS" width="32%">
  <img src="docs/images/caffeine.png" alt="Caffeine section that keeps the Mac awake" width="32%">
  <img src="docs/images/menu.png" alt="Night Off menu in the macOS menu bar" width="32%">
</p>

<p align="center">
  <img src="docs/images/settings.png" alt="Settings of the Night Off menu in the menu bar: icon, layouts and blocks" width="82%">
</p>

## Five themes

Night Off, Light, Dark, Aurora and Fairy Tale, with a forest at night and fireflies. Take one for the day and another for the night if you like. Each has an app icon to match.

<p align="center">
  <img src="docs/images/themes.png" alt="Five themes of Night Off: Night Off, Light, Dark, Aurora and Fairy Tale" width="100%">
</p>

## And also

- Your own quick buttons and your own set of actions.
- You decide what the red button does: the app goes up into the menu bar and leaves the Dock, stays in the Dock, or quits.
- Opens together with the Mac, so that the timer is always at hand. You can turn it off in Settings.
- 40 languages. The app speaks the language of your Mac, or any other you choose.
- Built with Swift for macOS. No subscriptions, ads, accounts or tracking.

## Install

Requires macOS 14.2 or later. Works on Apple silicon and Intel.

1. Download `Night-Off-<version>.dmg` from the [latest release](../../releases/latest).
2. Open it and drag Night Off to Applications.
3. Open Night Off. The app is not notarized by Apple, so macOS will block the first launch. Go to **System Settings → Privacy & Security**, scroll down and click **Open Anyway**.

You only need to do this once. New versions are installed from inside the app.

## Questions

**How do I set a sleep timer on a Mac?**
Open Night Off, press a quick button such as +30 min or type a time, and press Start. The Mac will warn you a minute before it goes to sleep, and you can cancel or add 15 minutes.

**How do I stop my MacBook from going to sleep?**
Open the Caffeine section, choose how long, and press the cup.

**Will it stay awake with the lid closed?**
Yes, if you turn that option on. Do not put a working MacBook in a bag: it gets hot. Night Off ends this mode by itself when the battery is low or the Mac overheats.

**I used Caffeine, KeepingYouAwake or Amphetamine. Is this similar?**
The Caffeine section does the same basic job. The difference is that Night Off can also do the opposite and put the Mac to sleep on a timer.

**Can I keep some apps open when the Mac goes to sleep?**
Yes. In Settings → Actions, choose the apps to leave alone, or choose the only ones to quit. Quitting apps is off until you turn it on.

**Does it slow the Mac down?**
No. It is a small native app, and with the window closed and no timer running it simply waits.

## Privacy

Night Off connects to the internet for updates only: once a day it asks GitHub whether there is a new version, and downloads it if you agree. You can turn the daily check off in Settings → About. macOS asks for permission to use Bluetooth only if you choose to turn Bluetooth off with the timer.

## Support the project

Night Off is free, and I want to keep it that way. If it helps you sleep, or not sleep, you can buy me a coffee. One cup is roughly three bugs fixed and one new one.

| Network | Coins | Address |
| --- | --- | --- |
| Bitcoin | BTC | `bc1qpf6652uylwk0uxdnpel9dv8mfka5kmygxsgz7a` |
| TRON (TRC-20) | USDT | `TXtfWdscD8mvumh8SzhXg8zQvtg5biB7jR` |
| BNB Smart Chain (BEP-20) | BNB, USDT, USDC | `0x7377C8F47a56203Da955e5f089F87524CCDE9479` |
| Ethereum (ERC-20) | ETH, USDT, USDC | `0x7377C8F47a56203Da955e5f089F87524CCDE9479` |
| Solana (SPL) | SOL, USDC, USDT | `BLSXYZVqeC4nM7Wr4wiaKUnCPbZqSo7PooWaiLE8pbJC` |
| TON | GRAM, USDT | `UQAh6CJCNZZ-1WiuQBYbqWzjlsU2wlkD-NPeQn6f_TdBQ2_Q` |

Please check the network before sending: a transfer over another network cannot be returned. A star on GitHub costs nothing and makes me happy too.

Found a bug or have an idea? Open an [issue](../../issues) or write to me on [Telegram](https://t.me/ofkarat).

---

# Night Off по-русски

**Таймер сна для Mac и кофеин, с которым Мак не засыпает.**

Я засыпал под фильмы, а мой MacBook досматривал их без меня. Поэтому я сделал Night Off, бесплатную программу для macOS, которая хорошо умеет две противоположные вещи:

- **Сон** усыпляет Мак в то время, которое ты выбрал.
- **Кофеин** не даёт Маку уснуть столько, сколько нужно.

[**Скачать для Mac**](../../releases/latest)

## Таймер сна на Мак

Нажми **+30 мин**, нажми **«Запустить»**, закрой глаза. Когда время выйдет, Night Off может:

- усыпить Мак и заблокировать экран;
- поставить фильм или музыку на паузу и выключить звук;
- отключить Wi-Fi и Bluetooth, а после пробуждения включить их обратно;
- закрыть программы: все, все кроме выбранных или только выбранные. Те, где есть несохранённые документы, останутся открытыми.

Можно ввести точное время или выбрать дату до 30 дней вперёд. А при низком заряде Мак может уснуть сам.

## Кофеин: антислип для Мака

Нужно, чтобы Мак не засыпал? Загрузка, долгий рендер, презентация, созвон: включи **«Кофеин»**, и он сам не уйдёт в сон. На полчаса, на восемь часов или пока ты не скажешь «хватит». Экран тоже может не гаснуть.

MacBook может не спать даже с закрытой крышкой. Это отдельная настройка, по умолчанию она выключена. Один раз она попросит пароль Мака: обычным программам macOS такого не разрешает.

## В строке меню

Нажми на значок и выбери, когда уснуть, или включи кофеин, не открывая окно. Под каждой кнопкой видно, во сколько Мак уснёт.

Что будет в этом меню, решаешь ты. Возьми готовую схему или собери своё из блоков, поменяй порядок, выбери значок, отсчёт рядом с ним и даже отдельную тему для меню. А можно и совсем убрать значок.

## Пять тем

Night Off, Светлая, Тёмная, Сияние и Сказка: ночной лес со светлячками. Можно взять одну на день, другую на ночь. К каждой есть свой значок программы.

## И ещё

- Свои быстрые кнопки и свой набор действий.
- Ты решаешь, что делает красная кнопка: программа уходит в строку меню и не занимает место в Dock, остаётся в Dock или закрывается совсем.
- Программа открывается вместе с Маком, чтобы таймер был под рукой. Это можно выключить.
- 40 языков. Программа говорит на языке твоего Мака или на любом другом, который ты выберешь.
- Без подписок, рекламы, аккаунтов и слежки.

## Как установить

Нужна macOS 14.2 или новее, подходит для Apple Silicon и Intel.

1. Скачай `Night-Off-<версия>.dmg` из [последнего выпуска](../../releases/latest).
2. Открой его и перетащи Night Off в «Программы».
3. Открой Night Off. Программа не заверена в Apple, поэтому первый запуск macOS остановит. Зайди в **Системные настройки → Конфиденциальность и безопасность**, прокрути вниз и нажми **«Все равно открыть»**.

Это нужно сделать один раз. Новые версии ставятся прямо из программы.

## Вопросы

**Как поставить таймер сна на MacBook?**
Открой Night Off, нажми быструю кнопку, например «+30 мин», или введи время и нажми «Запустить». За минуту до сна Мак предупредит: можно отменить или добавить 15 минут.

**Как сделать, чтобы Мак не уходил в сон?**
Открой раздел «Кофеин», выбери срок и нажми на чашку. Это и есть антисон, он же антислип.

**А с закрытой крышкой?**
Можно, если включить эту настройку. Не клади работающий MacBook в сумку: он греется. При низком заряде и перегреве Night Off сам выключит этот режим.

**Можно, чтобы некоторые программы не закрывались?**
Да. В настройках, в разделе «Действия», выбери программы, которые трогать нельзя, или наоборот, только те, которые нужно закрыть. Пока ты сам не включишь это действие, программы не закрываются.

**Я пользовался Caffeine, KeepingYouAwake или Amphetamine. Это похоже?**
Раздел «Кофеин» делает то же основное дело. Разница в том, что Night Off умеет и наоборот: усыплять Мак по таймеру.

**Программа следит за мной?**
Нет. Раз в сутки она спрашивает у GitHub, нет ли новой версии, и это можно выключить. Аккаунтов, рекламы и слежки нет.

**Поддержать меня** можно по адресам из [таблицы выше](#support-the-project). Одна чашка кофе равна примерно трём исправленным ошибкам и одной новой. Нашёл ошибку или есть идея, пиши в [Telegram](https://t.me/ofkarat).

---

## License

© 2026 Karat. All rights reserved.

You may use Night Off free of charge on any Mac, including at work. The source code is published so that you can see what the app does. You may not change, redistribute or sell it. See [LICENSE.md](LICENSE.md) and [NOTICE.md](NOTICE.md).

Night Off is not affiliated with Apple or with the authors of Caffeine, KeepingYouAwake and Amphetamine. Mac, MacBook and macOS are trademarks of Apple Inc.
