// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import Foundation

/// What each version has brought. CHANGELOG.md says the same in English; a test compares them.
struct VersionNews: Identifiable {
    struct Story {
        let intro: String
        let points: [(title: String, text: String)]

        init(_ intro: String, _ points: [(title: String, text: String)]) {
            self.intro = intro
            self.points = points
        }
    }

    let version: String
    let en: Story
    let ru: Story
    let uk: Story
    var id: String { version }

    /// In Russian, Ukrainian and, for all the other languages, English.
    var story: Story { Loc.code == "ru" ? ru : Loc.code == "uk" ? uk : en }

    static let all = [
        VersionNews(version: "2.4", en: Story("There was only one way to say good night to the app. Now there are three.", [
            ("The red button is up to you.", "The app goes up into the menu bar, stays in the Dock or leaves for good. In the first two cases it is not asleep, it is only pretending."),
            ("Settings that do not crumple.", "Their window could be squeezed like a pillow. Now it stops while every button still fits."),
            ("Updates without the lecture.", "Their window used to read out the whole page from GitHub, instructions included. Now it only tells you what is new."),
        ]), ru: Story("Попрощаться с программой на ночь можно было только одним способом. Теперь их три.", [
            ("Красная кнопка слушается тебя.", "Программа уходит в строку меню, остаётся в Dock или закрывается совсем. В первых двух случаях она не спит, а только притворяется."),
            ("Настройки больше не мнутся.", "Их окно можно было сжать, как подушку. Теперь оно останавливается, пока все кнопки ещё помещаются."),
            ("Обновления без лекций.", "Раньше их окно зачитывало всю страницу с GitHub вместе с инструкцией. Теперь рассказывает только о новом."),
        ]), uk: Story("Попрощатися з програмою на ніч можна було лише одним способом. Тепер їх три.", [
            ("Червона кнопка слухається тебе.", "Програма йде в рядок меню, залишається в Dock або закривається зовсім. У перших двох випадках вона не спить, а лише прикидається."),
            ("Параметри більше не мнуться.", "Їхнє вікно можна було стиснути, як подушку. Тепер воно зупиняється, поки всі кнопки ще вміщаються."),
            ("Оновлення без лекцій.", "Раніше їхнє вікно зачитувало всю сторінку з GitHub разом з інструкцією. Тепер розповідає лише про нове."),
        ])),
        VersionNews(version: "2.3", en: Story("I tidied up all the settings. It took longer than falling asleep.", [
            ("Which apps to quit.", "Everybody except the chosen ones, or only the chosen ones. Guests can now be sent home selectively."),
            ("The menu in the menu bar has grown up.", "New blocks, an icon and a theme of its own, and under every button the time the Mac will be asleep by."),
            ("The Fairy Tale theme.", "A forest at night, fireflies and a castle. No princess: she has set the timer and is asleep."),
            ("Buttons in order.", "Minutes on top, hours below. No more maths at bedtime."),
            ("Opens together with the Mac.", "So that nobody forgets to go to bed. It can be turned off, no hard feelings."),
        ]), ru: Story("Я навёл порядок во всех настройках. Ушло больше времени, чем на то, чтобы уснуть.", [
            ("Кого закрывать на ночь.", "Всех, кроме избранных, или только избранных. Выгонять гостей теперь можно выборочно."),
            ("Меню в строке повзрослело.", "Новые блоки, свой значок и своя тема, а под каждой кнопкой время, когда Мак уже уснёт."),
            ("Тема «Сказка».", "Ночной лес, светлячки и замок. Принцессы нет: она поставила таймер и уснула."),
            ("Кнопки по порядку.", "Сверху минуты, снизу часы. Никакой математики перед сном."),
            ("Открывается вместе с Маком.", "Чтобы никто не забыл лечь спать. Можно выключить, я не обижусь."),
        ]), uk: Story("Я навів лад у всіх параметрах. Пішло більше часу, ніж на те, щоб заснути.", [
            ("Кого закривати на ніч.", "Усіх, крім обраних, або тільки обраних. Виганяти гостей тепер можна вибірково."),
            ("Меню в рядку подорослішало.", "Нові блоки, своя іконка і своя тема, а під кожною кнопкою час, коли Mac уже засне."),
            ("Тема «Казка».", "Нічний ліс, світлячки і замок. Принцеси немає: вона поставила таймер і заснула."),
            ("Кнопки по порядку.", "Зверху хвилини, знизу години. Ніякої математики перед сном."),
            ("Відкривається разом із Mac.", "Щоб ніхто не забув лягти спати. Можна вимкнути, я не ображуся."),
        ])),
        VersionNews(version: "2.2", en: Story("I drank so much coffee that I stopped sleeping. It seemed fair to teach the Mac the same trick.", [
            ("Caffeine.", "Not sleepy? Press it and the Mac stays up: for an hour, or until the coffee runs out."),
            ("One sleep screen instead of two.", "Two ways to go to bed only kept people from going to bed."),
            ("A menu in the menu bar.", "Falling asleep now takes one click. I timed it."),
            ("Build that menu yourself.", "I could not decide what you need most, so I left it to you."),
            ("The Aurora theme.", "The real northern lights are far from me, so I drew some."),
            ("Orange instead of yellow.", "The old one looked as if it had not slept either."),
        ]), ru: Story("Я пил столько кофе, что перестал спать. Решил, что Мак тоже должен так уметь.", [
            ("Кофеин.", "Не хочешь спать? Жми, и Мак не уснёт: хоть час, хоть пока кофе не кончится."),
            ("Один экран сна вместо двух.", "Два способа лечь спать только мешали лечь спать."),
            ("Меню в строке.", "Уснуть теперь можно в одно нажатие. Я засекал."),
            ("Конструктор этого меню.", "Я не смог решить, что тебе нужнее. Собери сам."),
            ("Тема «Сияние».", "До настоящего северного сияния мне далеко, пришлось нарисовать."),
            ("Оранжевый вместо жёлтого.", "Прежний выглядел так, будто тоже не выспался."),
        ]), uk: Story("Я пив стільки кави, що перестав спати. Вирішив, що Mac теж має так уміти.", [
            ("Кофеїн.", "Не хочеш спати? Тисни, і Mac не засне: хоч годину, хоч доки кава не скінчиться."),
            ("Один екран сну замість двох.", "Два способи лягти спати тільки заважали лягти спати."),
            ("Меню в рядку.", "Заснути тепер можна одним натисканням. Я засікав."),
            ("Конструктор цього меню.", "Я не зміг вирішити, що тобі потрібніше. Збери сам."),
            ("Тема «Сяйво».", "До справжнього північного сяйва мені далеко, довелося намалювати."),
            ("Помаранчевий замість жовтого.", "Попередній мав такий вигляд, ніби теж не виспався."),
        ])),
        VersionNews(version: "2.1", en: Story("The window was hiding behind the Dock. I found it and we had a talk.", [
            ("The window remembers its place.", "It opens where you left it."),
            ("The app does not leave.", "Close the window and it waits in the menu bar. Loyal."),
            ("Settings in a window of their own.", "They were cramped. Now they have their own room."),
            ("Updates inside the app.", "No need to go and get them: they come by themselves."),
        ]), ru: Story("Окно пряталось за Dock. Я его нашёл, мы поговорили.", [
            ("Окно помнит своё место.", "Открывается там, где ты его оставил."),
            ("Программа не уходит.", "Закрыл окно, а она ждёт в строке меню. Преданная."),
            ("Настройки в отдельном окне.", "Им было тесно, теперь у них своя комната."),
            ("Обновления прямо в программе.", "Ходить за ними больше не нужно, они приходят сами."),
        ]), uk: Story("Вікно ховалося за Dock. Я його знайшов, ми поговорили.", [
            ("Вікно пам’ятає своє місце.", "Відкривається там, де ти його залишив."),
            ("Програма не йде.", "Закрив вікно, а вона чекає в рядку меню. Віддана."),
            ("Параметри в окремому вікні.", "Їм було тісно, тепер у них своя кімната."),
            ("Оновлення просто в програмі.", "Ходити по них більше не треба, вони приходять самі."),
        ])),
        VersionNews(version: "2.0", en: Story("Just putting the Mac to sleep was not enough. Now it gets ready for bed better than I do.", [
            ("Seven things before bed.", "Pause, sound, apps, Wi-Fi, Bluetooth, screen lock and sleep itself. Brushing your teeth is still up to you."),
            ("Everything is back in the morning.", "Wi-Fi, Bluetooth and sound return as if nothing had happened."),
            ("Sleep on a low battery.", "The Mac dozes off by itself instead of falling face down on the keyboard."),
            ("40 languages.", "I do not speak all of them. The app does."),
        ]), ru: Story("Просто усыпить Мак оказалось мало. Теперь он готовится ко сну лучше, чем я.", [
            ("Семь дел перед сном.", "Пауза, звук, программы, Wi-Fi, Bluetooth, блокировка и сам сон. Зубы пока чистишь сам."),
            ("Утром всё возвращается.", "Wi-Fi, Bluetooth и звук включаются обратно, как будто ничего не было."),
            ("Сон при низком заряде.", "Мак засыпает сам, а не падает лицом в клавиатуру."),
            ("40 языков.", "Я говорю не на всех, зато программа говорит."),
        ]), uk: Story("Просто приспати Mac виявилося мало. Тепер він готується до сну краще, ніж я.", [
            ("Сім справ перед сном.", "Пауза, звук, програми, Wi-Fi, Bluetooth, блокування і сам сон. Зуби поки чистиш сам."),
            ("Вранці все повертається.", "Wi-Fi, Bluetooth і звук вмикаються знову, ніби нічого й не було."),
            ("Сон за низького заряду.", "Mac засинає сам, а не падає обличчям у клавіатуру."),
            ("40 мов.", "Я розмовляю не всіма, зате програма розмовляє."),
        ])),
        VersionNews(version: "1.0", en: Story("I fell asleep to a film, and the Mac finished it without me. And the next one too.", [
            ("Sleep timer.", "Pauses the film, locks the screen and puts the Mac to sleep. No more spoilers."),
        ]), ru: Story("Я уснул под фильм, а Мак досмотрел его без меня. И следующий тоже.", [
            ("Таймер сна.", "Ставит фильм на паузу, блокирует экран и усыпляет Мак. Больше никаких спойлеров."),
        ]), uk: Story("Я заснув під фільм, а Mac додивився його без мене. І наступний теж.", [
            ("Таймер сну.", "Ставить фільм на паузу, блокує екран і присипляє Mac. Більше ніяких спойлерів."),
        ])),
    ]
}
