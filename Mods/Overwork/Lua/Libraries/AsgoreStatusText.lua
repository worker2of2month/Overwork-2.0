-- Russian / English pairs. Each group starts at the given number of landed hits.
return {
    openings = {
        {"Азгор ждёт твоего хода.", "Asgore waits for you to move."},
        {"Тишина. Вы снова вдвоём.", "Silence. It's just the two of you again."},
        {"Ты снова стоишь перед Азгором.", "Once again, you stand before Asgore."},
        {"На этот раз Азгор первым поднимает взгляд.", "This time Asgore looks up first."},
        {"Азгор упирается каблуком в пол.", "Asgore plants his heel."},
        {"Азгор крепче берётся за трезубец.", "Asgore tightens his grip on the trident."}
    },
    deathReminders = {
        {"Первая смерть ещё свежа в памяти.", "That first death still feels close."},
        {"Твоё сердце уже дважды разбивалось.", "Twice you've heard your heart crack."},
        {"Три смерти. Ладони снова вспотели.", "Three deaths. Your palms are damp."},
        {"Четвёртая смерть тебя разозлила.", "The fourth death made you angry."},
        {"Пять смертей. По одной на каждый палец.", "Five deaths. One for each finger."},
        {"Шестая смерть застала тебя врасплох.", "The sixth death took you by surprise."},
        {"Семь смертей. А голос у него всё тот же.", "Seven deaths. His voice is the same."},
        {"После восьмой смерти ты стал терпеливее.", "Eight deaths have taught you patience."},
        {"Ты помнишь все девять смертей. А он?", "You remember all nine deaths. Does he?"},
        {"Десять раз ты погиб. И ты снова здесь.", "Ten deaths, and here you are again."}
    },
    -- Phase two, by confirmed hits: early 2.0, late 2.0 (SOULs still in their
    -- vessels), then the first and second halves of 2.5's sixteen duets.
    sixSouls = {
        {from = 0, lines = {
            {"Свет шести душ ложится на порванный плащ Азгора.", "The light of six SOULs falls on Asgore's torn cloak."},
            {"Из щели между плитами выглядывает Флауи.", "Flowey peeks out from a crack between the flagstones."},
            {"В тронном зале пахнет сырой землёй.", "The throne room smells of damp earth."},
            {"Отблеск пламени скользит по стеклу капсул.", "Firelight flickers across the glass vessels."},
            {"Азгор смотрит на тебя. Флауи смотрит на Азгора.", "Asgore watches you. Flowey watches Asgore."},
            {"Трезубец скребёт по камню.", "The trident scrapes against the stone."},
            {"На одном из лепестков Флауи осел пепел.", "Ash has settled on one of Flowey's petals."}
        }},
        {from = 3, lines = {
            {"Азгор переводит дух. Флауи всё это время смотрит на тебя.", "Asgore catches his breath. Flowey watches you the whole time."},
            {"Ты видишь своё отражение в стекле ближайшей капсулы.", "You see your reflection in the nearest vessel."},
            {"Из-под края королевского плаща тянется тонкий корень.", "A thin root creeps out from under the king's cloak."},
            {"В бороде Азгора блестит капля пота.", "A bead of sweat glistens in Asgore's beard."},
            {"В тишине слышно, как по полу катится камешек.", "In the hush, you hear a pebble roll across the floor."},
            {"Азгор оглядывается на капсулы. Все души на месте.", "Asgore glances back at the vessels. Every SOUL is still there."},
            {"Флауи глядит на сломанный рог короля.", "Flowey eyes the king's broken horn."}
        }},
        {from = 6, lines = {
            {"Азгор выпрямляется. За его спиной по-прежнему горят шесть огней.", "Asgore stands tall. Behind him, six lights still shine."},
            {"В стекле за плечом Азгора отражается улыбка Флауи.", "Flowey's smile is reflected in the glass behind Asgore."},
            {"Искра догорает в складке рваного плаща.", "An ember fades in a fold of the tattered cloak."},
            {"Корни Флауи уже оплели подножие трона.", "Flowey's roots have wound around the foot of the throne."},
            {"По залу тянет гарью.", "The smell of smoke drifts through the hall."},
            {"Флауи то и дело косится на Азгора.", "Flowey keeps glancing sideways at Asgore."}
        }},
        {from = 14, lines = {
            {"Азгор всем весом опирается на трезубец.", "Asgore rests his full weight on his trident."},
            {"Теперь ты слышишь каждый вдох короля.", "You can hear every breath the king takes now."},
            {"Рука Азгора дрожит. Он крепче сжимает трезубец.", "Asgore's hand trembles. He tightens his grip on the trident."},
            {"Флауи больше не улыбается.", "Flowey isn't smiling anymore."},
            {"Плиты под ногами в пепле и обрывках лоз.", "The flagstones are covered in ash and torn vines."},
            {"Азгор не сводит с тебя глаз.", "Asgore never takes his eyes off you."}
        }}
    },
    phases = {
        {from = 0, lines = {
            {"Ты следишь за трезубцем.", "You keep your eyes on the trident."},
            {"Азгор молчит. Ты слышишь своё дыхание.", "Asgore is quiet. You can hear yourself breathe."},
            {"После атаки у тебя колотится сердце.", "Your heart is racing after the attack."},
            {"Плащ Азгора слегка колышется.", "Asgore's cloak sways."},
            {"Азгор держит трезубец обеими руками.", "Asgore holds his trident in both hands."},
            {"У тебя есть секунда перевести дух.", "You have a second to catch your breath."},
            {"Ты смотришь Азгору в глаза.", "You look Asgore in the eye."},
            {"Ты ждёшь, когда Азгор двинется.", "You wait for Asgore to move."},
            {"Под плащом едва видно его руки.", "You can barely see his hands beneath his cloak."},
            {"Ты медленно выдыхаешь.", "You let out a slow breath."}
        }},
        {from = 7, lines = {
            {"Ты узнаёшь этот взгляд.", "You know that look."},
            {"Азгор сдвигает руку ближе к острию трезубца.", "Asgore slides one hand up the shaft of his trident."},
            {"Теперь ты успеваешь разглядеть его лицо.", "Now you have time to study his face."},
            {"Ты всё ещё слышишь в голове его вопрос.", "His question is still on your mind."},
            {"Азгор смотрит на тебя поверх трезубца.", "Asgore looks at you over his trident."},
            {"У тебя дрожат руки после удара.", "Your hands are shaking after the blow."},
            {"Ты пытаешься угадать следующий удар.", "You try to read his next strike."},
            {"Азгор чуть наклоняет голову, словно ждёт ответа.", "Asgore tilts his head as if waiting for an answer."}
        }},
        {from = 14, lines = {
            {"Азгор сбивается на полуслове.", "Asgore breaks off mid-sentence."},
            {"Ты вспоминаешь, что он сказал о детях.", "You remember what he said about the children."},
            {"Азгор ненадолго отводит взгляд.", "Asgore looks away for a moment."},
            {"Ты ждёшь, что он ещё что-нибудь скажет.", "You wait for him to say something more."},
            {"Король начинает что-то говорить и смыкает губы.", "The king starts to speak, then closes his mouth."},
            {"Ты уже различаешь усталость в его голосе.", "You can hear the strain in his voice now."},
            {"Тебе всё труднее смотреть Азгору в глаза.", "It's getting harder to meet Asgore's eyes."},
            {"Азгор умолкает. Теперь твой ход.", "Asgore falls silent. It's your turn."}
        }},
        {from = 20, lines = {
            {"Азгор тяжело дышит.", "Asgore is breathing hard."},
            {"Теперь Азгору трудно поднять трезубец.", "Now Asgore struggles to lift his trident."},
            {"На вдохе плечи Азгора вздрагивают.", "Asgore's shoulders tremble as he breathes in."},
            {"Азгор опускает голову.", "Asgore lowers his head."},
            {"Ты слышишь каждый его вдох.", "You can hear each breath he takes."},
            {"Азгор обеими руками держится за трезубец.", "Asgore clings to the trident with both hands."},
            {"Азгору нужно время, чтобы отдышаться.", "Asgore needs a moment to catch his breath."},
            {"Король бережёт дыхание.", "The king saves his breath."}
        }},
        {from = 26, lines = {
            {"Ты тоже устал.", "You're tired too."},
            {"Даже сейчас Азгор держит трезубец.", "Even now, Asgore holds on to his trident."},
            {"Азгор с трудом выпрямляется.", "Asgore struggles to stand straight."},
            {"Азгор приподнимает подбородок. Взгляд у него ясный.", "Asgore lifts his chin. His eyes are clear."},
            {"В этот раз ты даёшь ему отдышаться.", "This time you let him catch his breath."},
            {"Его руки дрожат от усталости.", "His hands shake with exhaustion."},
            {"Азгор ждёт. Решение за тобой.", "Asgore waits. It's up to you."}
        }},
        {from = 33, lines = {
            {"На плитах у твоих ног чернеют подпалины.", "Scorch marks blacken the tiles at your feet."},
            {"С трезубца сыплется каменная крошка.", "Bits of stone fall from the trident."},
            {"Ты слышишь звон своей цепочки.", "You hear your chain rattle."},
            {"Зубец трезубца высекает искру из плиты.", "A tine strikes a spark off the floor."},
            {"Азгор стирает с лица пыль рукавом.", "Asgore wipes the dust from his face with his sleeve."},
            {"Между вами оседает пепел.", "Ash settles between you."},
            {"Азгор на миг ослабляет хватку.", "Asgore loosens his grip for a moment."}
        }}
    }
}
