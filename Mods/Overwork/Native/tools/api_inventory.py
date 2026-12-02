"""Build the UTPRmaster Lua API index from the local 0.6.6 LTS 1 manual."""

import argparse
from collections import defaultdict
from html import escape
from html.parser import HTMLParser
import os
from pathlib import Path
import re
import string
from urllib.parse import quote


NATIVE = Path(__file__).resolve().parents[1]
MANUAL_PATTERN = "Documentation * 0.6.6 LTS 1/pages"
CHAPTERS = {
    "Боевые скрипты": {
        "api-events": "Обработчики событий",
        "variables": "Глобальные переменные",
        "api-functions-main": "Функции и состояния боя",
        "api-functions-script": "Ссылки на скрипты",
        "api-functions-player": "Игрок",
        "api-functions-waves": "Арена",
        "api-projectile": "Снаряды",
        "cyf-ppcollision": "Попиксельные столкновения",
        "cyf-inventory": "Инвентарь в бою",
    },
    "Графика и текст": {
        "api-animation": "Спрайты, анимация и слои",
        "api-functions-ui": "Интерфейс боя и полосы",
        "cyf-text": "Текстовые объекты",
        "api-text": "Команды внутри текста",
        "shaders-object": "Шейдеры и матрицы",
    },
    "Звук, ввод и системные функции": {
        "api-functions-audio": "Музыка и звуки",
        "api-functions-newaudio": "Аудиоканалы",
        "api-functions-input": "Ввод",
        "api-keys": "Идентификаторы клавиш и мыши",
        "api-functions-time": "Время",
        "api-functions-misc": "Окно, камера и файлы",
        "api-functions-discord": "Присутствие в Discord",
    },
    "Overworld": {
        "overworld": "Общие функции и переменные",
        "overworld-howto-event": "Страницы и триггеры событий",
        "overworld-object-general": "Диалоги, звук и смена сцен",
        "overworld-object-event": "Объект события",
        "overworld-object-player": "Игрок на карте",
        "overworld-object-map": "Карты и сохранённые параметры",
        "overworld-object-screen": "Экран и камера",
        "overworld-object-inventory": "Инвентарь на карте",
        "overworld-howto-shop": "Магазины",
    },
    "Настройка и справочные материалы": {
        "howtoread": "Обозначения и области доступности API",
        "basic": "Структура мода и каталоги ресурсов",
        "controls": "Управление движком",
        "terms": "Термины",
        "unity": "Настройка Unity и сборка оригинального движка",
        "overworld-howto-map": "Создание карты",
        "overworld-howto-animevent": "Анимация события в Unity",
        "shaders": "Подключение пакетов шейдеров",
        "shaders-coding": "Свойства, ключевые слова и шаблон шейдера",
    },
}

SCOPES = {
    "All-script": "Все боевые скрипты",
    "Encounter script": "Сценарий боя",
    "Monster script": "Монстр",
    "Wave script": "Волна",
}


class ChapterParser(HTMLParser):
    """Keep only declaration, list, table and section boundaries used by this manual."""

    def __init__(self):
        super().__init__()
        self.parts = []
        self.spans = []
        self.hidden = 0
        self.active = False

    def handle_starttag(self, tag, attrs):
        classes = dict(attrs).get("class", "").split()
        if tag == "div" and "tab-pane" in classes:
            self.active = "active" in classes
        if not self.active:
            return
        if tag == "span":
            if self.hidden or {"userdata", "luatable"}.intersection(classes):
                marker = "hidden"
                self.hidden += 1
            elif "function" in classes and "ref" not in classes:
                marker = "f"
            elif "term" in classes:
                marker = "t"
            else:
                marker = ""
            self.spans.append(marker)
            if marker in ("f", "t"):
                self.parts.append(f"<{marker}>")
        elif tag in ("h2", "h3", "h4", "li", "p", "tr", "td"):
            self.parts.append(f"<{tag}>")
        elif tag == "br":
            self.parts.append(" ")

    def handle_endtag(self, tag):
        if not self.active:
            return
        if tag == "span" and self.spans:
            marker = self.spans.pop()
            if marker == "hidden":
                self.hidden -= 1
            elif marker:
                self.parts.append(f"</{marker}>")
        elif tag in ("h2", "h3", "h4", "li", "p", "tr", "td"):
            self.parts.append(f"</{tag}>")

    def handle_data(self, data):
        if self.active and not self.hidden:
            self.parts.append(escape(data, quote=False))


def read_page(path):
    parser = ChapterParser()
    parser.feed(path.read_text(encoding="utf-8-sig"))
    parser.close()
    return re.sub(r"\s+", " ", "".join(parser.parts))


NAME = r"[A-Za-z_]\w*(?:\.[A-Za-z_]\w*)*"


def declarations(signature):
    """Return lookup names. Overloads share an entry. A call marker omits arguments."""
    signature = re.sub("<[^>]+>", "", signature).strip()
    if signature.startswith(("The ", "Freezing states")):
        return []
    if signature.startswith("["):
        return re.findall(r"\[[^\]]+\]", signature)
    if re.match(rf"{NAME}\[", signature):
        return [signature.split("[")[0] + "[имя]"]
    if match := re.match(rf"({NAME})\(", signature):
        result = [match[1] + "()"]
        if alias := re.search(rf"\bor ({NAME})$", signature):
            result.append(alias[1] + "()")
        return result
    # The manual sometimes puts several property names in a single heading.
    if "." in signature:
        return re.findall(r"\b[A-Za-z_]\w*\.\w+", signature)
    match = re.match(NAME, signature)
    return [match[0]] if match else []


def section_scope(page, heading):
    if page in ("variables", "api-events"):
        for prefix, label in SCOPES.items():
            if heading.startswith(prefix):
                return label
    if page == "api-text":
        return {"Instant commands": "Мгновенные", "Inline commands": "При выводе",
                "Command tags": "Метки команд"}.get(heading)
    if page == "overworld-howto-shop" and heading == "Shop events":
        return "События магазина"
    return None


SHARED = "Audio NewAudio Inventory Input Misc Time RealGlobals AlMightyGlobals".split()
EXTRAS = {
    "api-functions-main": {"Состояния": ["PAUSE"]},
    "api-functions-script": {"Глобальная ссылка": ["Encounter"]},
    "api-animation": {
        "Слои боя": "Bottom BelowUI BelowArena BasisNewest BelowPlayer BelowBullet Top".split(),
        "Позиции для нового слоя": ["VeryHighest", "VeryLowest"],
        "Режимы анимации": ["LOOP", "ONESHOT", "ONESHOTEMPTY"],
        "Режимы маски": "off box sprite stencil invertedsprite invertedstencil".split(),
    },
    "cyf-text": {"Режимы показа текста": ["auto", "manual", "none"]},
    "overworld": {"Общие объекты и хранилища": SHARED,
                  "Общие вызовы и события": ["CreateSprite()", "CreateLayer()", "CreateText()", "OnTextAdvance()"]},
    "overworld-howto-shop": {"Общие объекты и хранилища": SHARED,
                             "Общие переменные": ["isCYF", "safe", "windows", "CYFversion"],
                             "Общие вызовы и события": ["CreateSprite()", "CreateLayer()", "CreateText()", "OnTextAdvance()"],
                             "Слои магазина": ["Bottom", "BelowUI", "BelowPlayer", "Top"]},
    "overworld-object-general": {"Результат выбора": ["lastChoice"]},
    "overworld-object-event": {"Специальные имена": ["Player", "thisevent"]},
    "overworld-howto-event": {"Обработчики страниц": ["EventPage0()", "EventPage1()", "EventPage2()"],
                              "Типы триггеров (0–3)": ["Confirm Button", "Touch", "Automatic", "Parallel Process"]},
    "shaders-object": {"Индексация матрицы (строка, столбец)": ["matrix[1, 2]"]},
}


def symbol_category(page, symbol, signature, scope):
    if page == "api-functions-main":
        for tag, group in {"[E/M/W]": "Все боевые скрипты", "[E]": "Сценарий боя",
                           "[M]": "Монстр", "[W]": "Волна"}.items():
            if tag in signature:
                return group
    if page == "overworld-howto-shop" and symbol == "Interrupt()":
        return "Вызовы"
    if page == "overworld" and not symbol.endswith("()"):
        return "Переменные"
    return scope or ("Вызовы" if symbol.endswith("()") else "Поля и индексация")


def index_page(page, body):
    groups = defaultdict(list)
    parts = re.split(r"<h[234]>(.*?)</h[234]>", body)
    scope = None
    for heading, section in zip([""] + parts[1::2], parts[::2]):
        heading = re.sub("<[^>]+>", "", heading).strip()
        if new_scope := section_scope(page, heading):
            scope = new_scope
        for signature in re.findall(r"<f>(.*?)</f>", section):
            for symbol in declarations(signature):
                groups[symbol_category(page, symbol, signature, scope)].append(symbol)
        # Earlier chapters declare members at the start of a list item or paragraph.
        # Read only the opening term(s), so examples and references do not add members.
        for block in re.split(r"<(?:li|p)>", section)[1:]:
            block = block.lstrip()
            term = re.match(r"<t>[^<]*</t>(?:(?: or |, )<t>[^<]*</t>)*", block)
            if not term:
                continue
            for signature in re.findall(r"<t>(.*?)</t>", term[0]):
                if page == "variables" and re.fullmatch(NAME, signature):
                    groups[scope or "Переменные"].append(signature)
                elif page == "overworld-howto-shop" and heading == "Shop variables" and re.fullmatch(NAME, signature):
                    groups["Переменные магазина"].append(signature)
                elif page in ("api-functions-main", "overworld-howto-shop") and re.fullmatch("[A-Z]+", signature):
                    if signature != "RESETTING":  # Removed before this release.
                        groups["Состояния"].append(signature)
                elif page.startswith("api-functions-") and re.match(r"[a-zA-Z]+[.\[]", signature):
                    for symbol in declarations(signature):
                        groups[symbol_category(page, symbol, signature, scope)].append(symbol)
    for label, items in EXTRAS.get(page, {}).items():
        for item in items:
            if item.removesuffix("()") not in body:
                raise ValueError(f"{page}: missing documented name {item}")
        groups[label].extend(items)
    if page == "api-keys":
        keys = list(string.ascii_uppercase) + [f"F{i}" for i in range(1, 16)]
        keys += re.findall(r"<tr>\s*<td>.*?</td>\s*<td>(.*?)</td>\s*</tr>", body)
        groups["Коды для Input.GetKey()"].extend(keys)
    return {label: list(dict.fromkeys(items)) for label, items in groups.items()}


def generate(pages, output):
    expected = {slug for chapters in CHAPTERS.values() for slug in chapters}
    found = {path.stem for path in pages.glob("*.html")}
    if expected != found:
        raise ValueError(f"Chapter list differs: {sorted(expected ^ found)}")
    lines = ["# UTPRmaster - указатель Lua API 0.6.6 LTS 1", "",
             "Источник указателя - локальное руководство версии 0.6.6 LTS 1. Статус реализации в C++ проверяется отдельно.",
             "Ищите точное имя с учётом регистра. Скобки обозначают вызов или обработчик. Аргументы, перегрузки, типы и условия доступности приведены по ссылке на главу.", ""]
    for title, chapters in CHAPTERS.items():
        lines.extend([f"## {title}", ""])
        for slug, name in chapters.items():
            path = pages / (slug + ".html")
            relative = Path(os.path.relpath(path, output.parent))
            # Encode the external manual directory as a single URL component.
            url = "/".join("".join(f"%{b:02X}" for b in part.encode()) if part == pages.parent.name
                           else quote(part) for part in relative.parts)
            link = f"[{name}]({url})"
            if title == "Настройка и справочные материалы":
                lines.append("- " + link)
                continue
            groups = index_page(slug, read_page(path))
            if not groups:
                raise ValueError(f"No declarations in {slug}")
            lines.extend([f"### {link}", ""])
            for label, symbols in groups.items():
                rendered = ", ".join(f"`{symbol}`" for symbol in symbols)
                lines.append(f"- **{label}** - {rendered}")
            if slug == "overworld-howto-event":
                lines.append("- Номер после `EventPage` соответствует странице события. При загрузке карты вызывается `EventPage0()`.")
            lines.append("")
    return "\n".join(lines) + "\n"


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--pages", type=Path, help="Path to the local manual's pages directory")
    cli.add_argument("--output", type=Path, default=NATIVE / "API.md")
    cli.add_argument("--check", action="store_true", help="Verify without editing the index")
    args = cli.parse_args()
    pages = args.pages
    if pages is None:
        directories = list(NATIVE.parents[2].glob(MANUAL_PATTERN))
        if len(directories) != 1:
            cli.error("Specify the local manual directory with --pages")
        pages = directories[0]
    result = generate(pages.resolve(), args.output.resolve())
    if args.check:
        if not args.output.exists() or args.output.read_text(encoding="utf-8") != result:
            cli.exit(1, "Index is out of date. Run without --check.\n")
    else:
        args.output.write_bytes(result.encode("utf-8"))


if __name__ == "__main__":
    main()
