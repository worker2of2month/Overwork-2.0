#pragma once
#include <cstring>
#include <string>
#include <vector>
#include <string_view>

namespace utpr {
struct Item {
    const char *name;
    int weapon, armor, price, recovery;
    const char *shortName, *description, *useText;
    const char *russianName, *russianDescription, *russianUseText;
    const char *russianShortName = nullptr;
    const char* displayName(bool russian) const { return russian ? russianName : name; }
    const char* menuLabel(bool russian) const {
        if(russian) return russianShortName ? russianShortName : russianName;
        return shortName ? shortName : name;
    }
};

inline constexpr Item catalogue[] = {
    {"HATE", 0, 0, 0, 45, nullptr,
        "Heals 45 HP. Lowers max HP by 5.", "You let HATE in.",
        "НЕНАВИСТЬ", "Лечит 45 ОЗ. Снижает максимум ОЗ на 5.", "Ты впускаешь в себя НЕНАВИСТЬ."},
    {"Testing Dog", 0, 0, 0, 0, "TestDog",
        "A dog that tests something.\rDon't ask me what, I don't know.", "This dog is testing something.\nI must leave it alone.",
        "Тестовый пёс", "Этот пёс что-то тестирует. Что именно? Без понятия.", "Пёс что-то тестирует.\nЛучше его не трогать."},
    {"Bandage", 0, 0, 5, 10, nullptr,
        "It has already been used\rseveral times.", "You re-applied the bandage.[w:10]\nStill kind of gooey.",
        "Бинт", "Его уже не раз использовали.", "Ты снова наложил бинт.[w:10]\nВсё ещё липкий."},
    {"Monster Candy", 0, 0, 5, 10, "MnstrCndy",
        "Has a distinct, non-licorice\rflavor.", "You ate the Monster Candy.[w:10]\nVery un-licorice-like.",
        "Конфета монстров", "У неё отчётливый вкус. И точно не лакричный.", "Ты съел конфету монстров.[w:10]\nНа лакрицу совсем не похоже.", "Конфета"},
    {"Spider Donut", 0, 0, 7, 12, "SpidrDont",
        "A donut made with Spider Cider\rin the batter.", "You ate the Spider Donut.[w:10]\nDon't worry, [w:5]spider didn't.",
        "Паучий пончик", "В тесто добавили паучий сидр.", "Ты съел паучий пончик.[w:10]\nПаук[w:5] остался цел.", "Пончик"},
    {"Spider Cider", 0, 0, 18, 24, "SpidrCidr",
        "Made with whole spiders, not just\rthe juice.", "You drank the Spider Cider.",
        "Паучий сидр", "Пауки пошли в сидр целиком.", "Ты выпил паучий сидр."},
    {"Butterscotch Pie", 0, 0, 900, 999, "ButtsPie",
        "Butterscotch-cinnamon pie,\rone slice.", "You ate the Butterscotch Pie.",
        "Ирисковый пирог", "Кусочек пирога с корицей и ириской.", "Ты съел ирисковый пирог.", "Ирис. пирог"},
    {"Snail Pie", 0, 0, 899, 0, nullptr,
        "Heals Some HP. An acquired taste.", "You ate the Snail Pie.[w:10]\nYour HP was maxed out.",
        "Улиточный пирог", "Лечит сколько-то ОЗ. Вкус на любителя.", "Ты съел улиточный пирог.[w:10]\nОЗ полностью восстановлены.", "Улит. пирог"},
    {"Snowman Piece", 0, 0, 300, 45, "SnowPiece",
        "Puts out Asgore's fire. Prevents burns and max HP loss from fire for one turn.", "You ate the Snowman Piece.",
        "Кусочек снеговика", "Гасит пламя Азгора. На ход защищает от ожогов и потери максимума ОЗ от огня.", "Ты съел кусочек снеговика.", "Снеговик"},
    {"Nice Cream", 0, 0, 15, 15, "NiceCream",
        "A kind message on the wrapper. Puts out Asgore's fire and prevents burns and max HP loss from fire for one turn.", nullptr,
        "Доброе мороженое", "На обёртке доброе послание. Гасит пламя Азгора. На ход защищает от ожогов и потери максимума ОЗ от огня.", nullptr, "Мороженое"},
    {"Bisicle", 0, 0, 15, 11, nullptr,
        "It's a two-pronged popsicle,\rso you can eat it twice.", "You ate one half of the\rBisicle.",
        "Двойной лёд", "У него две половинки. Можно съесть за два раза.", "Ты съел половинку двойного льда."},
    {"Unisicle", 0, 0, 8, 11, nullptr,
        "It's a SINGLE-pronged popsicle.\rWait, that's just normal...", "You ate the Unisicle.",
        "Одинарный лёд", "Мороженое на ОДНОЙ палочке. Так это же обычное...", "Ты съел оставшуюся половинку.", "Одинар. лёд"},
    {"Cinnamon Bunny", 0, 0, 25, 40, "CinnaBun",
        "Heals 40 HP. A cinnamon roll in the shape of a bunny.", "You ate the Cinnabon Bun.",
        "Булочка-зайчик", "Лечит 40 ОЗ. Булочка с корицей в форме зайчика.", "Ты съел булочку-зайчика.", "Булочка"},
    {"Astronaut Food", 0, 0, 25, 21, "AstroFood",
        "For feeding a pet astronaut.", "You ate the Astronaut Food.",
        "Еда космонавта", "Корм для ручного космонавта.", "Ты съел еду космонавта.", "Космоеда"},
    {"Crab Apple", 0, 0, 25, 18, "CrabApple",
        "An aquatic fruit that resembles\ra crustacean.", "You ate the Crab Apple.",
        "Краблоко", "Водяной фрукт, похожий на рачка.", "Ты съел краблоко."},
    {"Sea Tea", 0, 0, 18, 32, nullptr,
        "Heals 32 HP. Made from glowing marsh water. Increases SPEED for one battle.", "[sound:SeaTea]You drank the Sea Tea.",
        "Морской чай", "Лечит 32 ОЗ. Из светящейся болотной воды. Повышает скорость на один бой.", "[sound:SeaTea]Ты выпил морской чай."},
    {"Cave Cheese", 0, 0, 0, 55, "CaveCheese",
        "Heals 55 HP. A wedge of cheese aged in the castle cellars.", "You ate the Cave Cheese.",
        "Пещерный сыр", "Лечит 55 ОЗ. Ломтик сыра из замковых погребов.", "Ты съел пещерный сыр.", "Сыр"},
    {"Abandoned Quiche", 0, 0, 200, 34, "Ab Quiche",
        "A psychologically damaged\rspinach egg pie.", "You ate the quiche.",
        "Брошенный киш", "Шпинатный пирог с душевной травмой.", "Ты съел киш.", "Киш"},
    {"Temmie Flakes", 0, 0, 6, 2, "TemFlakes",
        "It's just torn up pieces of\rconstruction paper.", "You ate the Temmie Flakes.",
        "Хлопья Темми", "Кусочки рваной цветной бумаги.", "Ты съел хлопья Темми."},
    {"Dog Salad", 0, 0, 10, 0, nullptr,
        "Recovers HP (Hit Poodles)", nullptr,
        "Пёсий салат", "Восстанавливает ОП (очки пуделя).", nullptr},
    {"Instant Noodles", 0, 0, 30, 4, "InstaNood",
        "Comes with everything you need\rfor a quick meal!", nullptr,
        "Быстрая лапша", "Всё для быстрого обеда уже в пачке!", nullptr, "Лапша"},
    {"Hot Dog...?", 0, 0, 30, 20, "Hot Dog",
        "The \"meat\" is made of something\rcalled a \"water sausage.\"", "[sound:HotDog]You ate the Hot Dog.",
        "Хот-дог...?", "\"Мясо\" внутри называется \"водяной сосиской\".", "[sound:HotDog]Ты съел хот-дог."},
    {"Hot Cat", 0, 0, 30, 21, nullptr,
        "Like a hot dog, but with\rlittle cat ears on the end.", "[sound:HotCat]You ate the Hot Cat.",
        "Хот-кот", "Как хот-дог, только с кошачьими ушками.", "[sound:HotCat]Ты съел хот-кот."},
    {"Junk Food", 0, 0, 25, 17, nullptr,
        "Food that was probably once\rthrown away.", "You ate the Junk Food.",
        "Мусорная еда", "Кажется, её уже однажды выбросили.", "Ты съел мусорную еду."},
    {"Hush Puppy", 0, 0, 600, 65, "HushPupe",
        "This wonderful spell will stop\ra dog from casting magic.", "You ate the Hush Puppy.[w:10]\nDog-magic is neutralized.",
        "Тихий щенок", "Это чудо-заклинание мешает собаке колдовать.", "Ты съел тихого щенка.[w:10]\nСобачья магия рассеялась."},
    {"Starfait", 0, 0, 60, 14, nullptr,
        "A sweet treat made of sparkling stars.", "You ate the Starfait.",
        "Звёздное парфе", "Сладкий десерт из мерцающих звёзд.", "Ты съел звёздное парфе.", "Парфе"},
    {"Glamburger", 0, 0, 120, 27, "GlamBurg",
        "A hamburger made of edible\rglitter and sequins.", "You ate the Glamburger.",
        "Гламбургер", "Гамбургер со съедобными блёстками.", "Ты съел гламбургер."},
    {"Legendary Hero", 0, 0, 300, 40, "Leg.Hero",
        "A sword-shaped sandwich. Raises ATTACK by 4.", "[sound:LegHero]You ate the Legendary Hero.",
        "Легендарный герой", "Бутерброд в форме меча. Повышает атаку на 4.", "[sound:LegHero]Ты съел легендарного героя.", "Лег. герой"},
    {"Steak in the Shape of Mettaton's Face", 0, 0, 500, 60, "FaceSteak",
        "Huge steak in the shape of\rMettaton's face.You don't feel\rlike it's made of real meat...", "You ate the Face Steak.",
        "Стейк в форме лица Меттатона", "Огромный стейк в форме лица Меттатона. Мясо кажется ненастоящим.", "Ты съел стейк в форме лица.", "Стейк МТТ"},
    {"Popato Chisps", 0, 0, 25, 13, "PT Chisps",
        "Regular old popato chisps.", "You ate the Popato Chisps.",
        "Картохруст", "Самый обычный картохруст.", "Ты съел картохруст."},
    {"Bad Memory", 0, 0, 10, 0, "BadMemory",
        "?????", "You consume the Bad Memory.",
        "Дурное воспоминание", "?????", "Ты поглотил дурное воспоминание.", "Дурн. память"},
    {"Last Dream", 0, 0, 25, 17, "LastDream",
        "The goal of \"Determination\".", "Through DETERMINATION, the dream\rbecame true.",
        "Последняя мечта", "Цель \"Решимости\".", "Благодаря РЕШИМОСТИ мечта сбылась.", "Посл. мечта"},
    {"Stick", 0, 0, 50, 0, nullptr,
        "Its bark is worse than\rits bite.", "You throw the stick.[w:10]\nNothing happens.",
        "Палка", "Лает громче, чем кусает.", "Ты бросил палку.[w:10]\nНичего не произошло."},
    {"Toy Knife", 3, 0, 30, 0, nullptr,
        "Made of plastic. A rarity\rnowadays.", nullptr,
        "Игрушечный нож", "Сделан из пластика. По нынешним временам редкость.", nullptr, "Игруш. нож"},
    {"Tough Glove", 5, 0, 50, 0, "TuffGlove",
        "A worn pink leather glove.\rFor five-fingered folk.", nullptr,
        "Крепкая перчатка", "Потёртая розовая перчатка. Для тех, у кого пять пальцев.", nullptr, "Перчатка"},
    {"Ballet Shoes", 7, 0, 100, 0, "BallShoes",
        "These used shoes make you\rfeel incredibly dangerous.", nullptr,
        "Балетки", "В этих поношенных туфлях ты чувствуешь себя опасным.", nullptr},
    {"Torn Notebook", 2, 0, 55, 0, "TornNotbo",
        "Contains illegible scrawls.\rIncreases INV by 6.", nullptr,
        "Рваный блокнот", "Внутри каракули. Продлевает неуязвимость на 6.", nullptr, "Блокнот"},
    {"Burnt Pan", 10, 0, 200, 0, nullptr,
        "Damage is rather consistent.\rConsumable items heal four more HP.", nullptr,
        "Горелая сковорода", "Наносит ровный урон. Еда лечит на 4 ОЗ больше.", nullptr, "Сковорода"},
    {"Empty Gun", 12, 0, 350, 0, nullptr,
        "An antique revolver. It has no\rammo. Must be used precisely,\ror damage will be low.", nullptr,
        "Пустой револьвер", "Старинный револьвер без патронов. Целься точно, иначе урон будет мал.", nullptr, "Револьвер"},
    {"Worn Dagger", 15, 0, 500, 0, "WornDG",
        "Perfect for cutting plants\rand vines.", nullptr,
        "Старый кинжал", "Отлично подходит для срезания растений и лоз.", nullptr, "Кинжал"},
    {"Real Knife", 99, 0, 99999, 0, "RealKnife",
        "Here we are!", nullptr,
        "Настоящий нож", "Вот мы и здесь!", nullptr, "Наст. нож"},
    {"Faded Ribbon", 0, 3, 30, 0, "Ribbon",
        "If you're cuter, monsters\rwon't hit you as hard.", nullptr,
        "Выцветшая лента", "Может, монстры будут бить слабее, если выглядеть мило?", nullptr, "Лента"},
    {"Manly Bandanna", 0, 7, 50, 0, "Bandanna",
        "It has seen some wear.\rIt has abs drawn on it.", nullptr,
        "Крутая бандана", "Видала лучшие дни. На ней нарисованы кубики пресса.", nullptr, "Бандана"},
    {"Old Tutu", 0, 10, 100, 0, nullptr,
        "Finally, a protective piece\rof armor.", nullptr,
        "Старая пачка", "Наконец-то броня, которая защищает.", nullptr},
    {"Cloudy Glasses", 0, 6, 35, 0, "ClodGlass",
        "Glasses marred with wear.\rIncreases INV by 9.", nullptr,
        "Мутные очки", "Стёкла поцарапаны. Продлевают неуязвимость на 9.", nullptr},
    {"Temmie Armor", 0, 20, 9999, 0, "Temmie AR",
        "The things you can do with a\rcollege education! Raises ATTACK when\rworn. Recovers HP every other\rturn. INV up slightly.", nullptr,
        "Броня Темми", "Вот что даёт диплом! Повышает атаку и неуязвимость. Лечит через ход.", nullptr},
    {"Stained Apron", 0, 11, 200, 0, "StainApro",
        "Heals 1 HP every other turn.", nullptr,
        "Грязный фартук", "Восстанавливает 1 ОЗ через ход.", nullptr, "Фартук"},
    {"Cowboy Hat", 0, 12, 350, 0, "CowboyHat",
        "This battle-worn hat makes you\rwant to grow a beard. It also\rraises ATTACK by 5.", nullptr,
        "Ковбойская шляпа", "В этой потрёпанной шляпе хочется отрастить бороду. Добавляет 5 к атаке.", nullptr, "Ковб. шляпа"},
    {"Heart Locket", 0, 15, 500, 0, "<--Locket",
        "It says \"Best Friends Forever.\"", nullptr,
        "Медальон-сердце", "Надпись гласит \"Лучшие друзья навеки\".", nullptr, "Медальон"},
    {"The Locket", 0, 99, 99999, 0, "TheLocket",
        "You can feel it beating.", nullptr,
        "Тот медальон", "Ты чувствуешь, как он бьётся.", nullptr}
};

inline void migrateSavedItemName(std::string& name) {
    if(name=="Cold" || name=="Холодный") name="Snowman Piece";
}

inline const Item *item(const char *name) {
    for (const auto &entry : catalogue)
        if (std::strcmp(entry.name, name) == 0) return &entry;
    return nullptr;
}

// Stick and Bandage can only occupy their slots as the engine's initial equipment.
inline const Item* asgoreStartingGear(std::string_view equipped) {
    if(equipped=="Stick") return item("Real Knife");
    if(equipped=="Bandage") return item("The Locket");
    return nullptr;
}

struct ItemUse {
    int immediateHP = 0;
    int newMaxHP = 0;
    const Item* replacement = nullptr;
    std::vector<std::string> pages;
};

int itemRollCount(std::string_view name);
ItemUse useItem(const Item& entry, double hp, int maxHP, bool overworld, int roll, bool russian = false);
} // namespace utpr
