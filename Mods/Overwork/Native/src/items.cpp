#include "items.hpp"
#include <algorithm>

namespace utpr {
int itemRollCount(std::string_view name) {
    if(name=="Dog Salad") return 4;
    if(name=="Nice Cream") return 8;
    return 1;
}

ItemUse useItem(const Item& entry,double hp,int maxHP,bool overworld,int roll,bool russian) {
    ItemUse result;
    std::string_view name=entry.name;
    if(entry.weapon || entry.armor) {
        result.pages.push_back(russian ? std::string("Теперь надето: ")+entry.russianName+"." :
                                         "You equipped the "+std::string(name)+".");
        return result;
    }
    int amount=entry.recovery;
    const char* useText=russian ? entry.russianUseText : entry.useText;
    std::string message=useText ? useText : "";
    if(name=="HATE") {
        maxHP=std::max(1,maxHP-5);
        result.newMaxHP=maxHP;
        message+=(russian ? "\nМаксимум ОЗ: " : "\nMax HP: ")+std::to_string(maxHP)+".";
    }
    if(name=="Testing Dog" || name=="Stick") {
        result.pages.push_back(message);
        return result;
    }
    if(name=="Snail Pie") {
        result.immediateHP=maxHP-static_cast<int>(hp)-1;
        result.pages.push_back(message);
        return result;
    }
    if(name=="Bisicle") result.replacement=item("Unisicle");
    if(name=="Bad Memory") amount=hp<=3 ? 999 : -1;
    if(name=="Nice Cream") {
        constexpr const char* replies[]={"You're super spiffy!","Are those claws natural?","Love yourself! I love you!",
            "You look nice today!","(An illustration of a hug)","Have a wonderful day!","Is this as sweet as you?","You're just great!"};
        constexpr const char* russianReplies[]={"Ты просто чудо!","У тебя свои когти?","Люби себя! Я тебя люблю!",
            "Прекрасно выглядишь!","(Рисунок объятий)","Чудесного дня!","Кто из вас слаще?","Ты лучше всех!"};
        message=russian ? std::string("Ты съел доброе мороженое.[w:10]\n")+russianReplies[roll] :
                          std::string("You ate the Nice Cream.[w:10]\n")+replies[roll];
    } else if(name=="Dog Salad") {
        constexpr int amounts[]={2,10,30,999};
        constexpr const char* replies[]={"Oh. These are bones...","Oh. Fried tennis ball...","Oh. Tastes yappy...","It's literally garbage???"};
        constexpr const char* russianReplies[]={"Ой. Это кости...","Ой. Жареный теннисный мяч...",
            "Ой. На вкус как лай...","Да это же просто мусор???"};
        message=russian ? russianReplies[roll] : replies[roll];
        amount=amounts[roll];
    } else if(name=="Instant Noodles") {
        if(russian) result.pages={
            "Ты достаёшь лапшу из пачки.",
            "Ты наливаешь воду в кастрюлю и ставишь её на огонь.",
            "Ты ждёшь, пока вода закипит...",
            "[noskip][music:pause]...[w:30]\n...[w:30]\n...",
            "[noskip]Вода[w:30] закипела.",
            "[noskip]Ты кладёшь лапшу[w:30] в кастрюлю.",
            "[noskip]До готовности[w:30] осталось[w:30] 4 минуты.",
            "[noskip]До готовности[w:30] осталось[w:30] 3 минуты.",
            "[noskip]До готовности[w:30] осталось[w:30] 2 минуты.",
            "[noskip]До готовности[w:30] осталась[w:30] 1 минута.",
            "[noskip]Лапша[w:30] готова.",
            "...на вкус так себе.",
            "Ты высыпаешь приправу из пакетика.",
            "Так лучше.",
            "Далеко не идеально,[w:5] но всё же лучше."
        };
        else result.pages={
            "You remove the Instant\rNoodles from their\rpackaging.",
            "You put some water in\rthe pot and place it\ron the heat.",
            "You wait for the water\rto boil...",
            "[noskip][music:pause]...[w:30]\n...[w:30]\n...",
            "[noskip]It's[w:30] boiling.",
            "[noskip]You place the noodles[w:30]\rinto the pot.",
            "[noskip]4[w:30] minutes left[w:30] until\rthe noodles[w:30] are finished.",
            "[noskip]3[w:30] minutes left[w:30] until\rthe noodles[w:30] are finished.",
            "[noskip]2[w:30] minutes left[w:30] until\rthe noodles[w:30] are finished.",
            "[noskip]1[w:30] minute left[w:30] until\rthe noodles[w:30] are finished.",
            "[noskip]The noodles[w:30] are finished.",
            "...they don't taste very\rgood.",
            "You add the flavor packet.",
            "That's better.",
            "Not great,[w:5] but better."
        };
        amount=overworld ? 15 : 4;
        message="[music:unpause][health:"+std::to_string(amount)+"]"+
                (russian ? "Ты съел лапшу." : "You ate the Instant Noodles.");
    }
    if(name!="Instant Noodles") result.immediateHP=amount;
    message+="[w:10]\n";
    if(amount<0) message+=russian ? "Потеряно "+std::to_string(-amount)+" ОЗ." : "You lost "+std::to_string(-amount)+" HP.";
    else if(hp+amount>=maxHP) message+=russian ? "ОЗ полностью восстановлены." : "Your HP was maxed out.";
    else message+=russian ? "Восстановлено "+std::to_string(amount)+" ОЗ!" : "You recovered "+std::to_string(amount)+" HP!";
    result.pages.push_back(message);
    return result;
}
} // namespace utpr
