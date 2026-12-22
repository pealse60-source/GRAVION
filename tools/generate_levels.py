#!/usr/bin/env python3
"""Deterministic GRAVION content generator: 150 levels, 7 bosses, 15 secrets, 10 trials.
Every generated room is validated by the BFS gravity solver.
"""
import json
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
from level_solver import (solve, analyze_level, depth_issues, solution_valid, reachable_cells,
                          COLS, ROWS, DEPTH_SPEC)  # noqa: E402

WORLD_INFO = [
    {
        "id": 1, "name_ru": "Заброшенная станция", "name_en": "Abandoned Station",
        "desc_ru": "Повреждённые коридоры и первые гравитационные загадки.",
        "desc_en": "Damaged corridors and the first gravity puzzles.",
        "palette": {
            "bg": "#070a1c", "bg2": "#121a44", "wall": "#18244e", "wall_edge": "#39d5ff",
            "accent": "#7b5cff", "accent2": "#39d5ff", "glow": "#6a7dff", "hazard": "#ff4d7d",
            "text": "#eaf2ff", "panel": "#131a3acc"
        },
        "levels": []
    },
    {
        "id": 2, "name_ru": "Промышленный сектор", "name_en": "Industrial Sector",
        "desc_ru": "Тяжёлые механизмы, конвейеры и раскалённые цеха.",
        "desc_en": "Heavy machinery, conveyors and scorching workshops.",
        "palette": {
            "bg": "#150a04", "bg2": "#3a1b07", "wall": "#3b2412", "wall_edge": "#ffb347",
            "accent": "#ff8a2b", "accent2": "#ffe066", "glow": "#ff6b35", "hazard": "#ff3b3b",
            "text": "#fff3e0", "panel": "#2a160acc"
        },
        "levels": []
    },
    {
        "id": 3, "name_ru": "Научный комплекс", "name_en": "Science Complex",
        "desc_ru": "Лаборатории, экспериментальные установки и порталы.",
        "desc_en": "Laboratories, experimental rigs and portals.",
        "palette": {
            "bg": "#04131c", "bg2": "#0b3a4a", "wall": "#143c48", "wall_edge": "#5ff5e0",
            "accent": "#2ee6c8", "accent2": "#b8fff4", "glow": "#48d8ff", "hazard": "#ff5d73",
            "text": "#ecfffb", "panel": "#0d2b36cc"
        },
        "levels": []
    },
    {
        "id": 4, "name_ru": "Заражённый сектор", "name_en": "Infected Sector",
        "desc_ru": "Нестабильная энергия и кислотные системы защиты.",
        "desc_en": "Unstable energy and acid-green defense systems.",
        "palette": {
            "bg": "#0e0518", "bg2": "#2a0f3a", "wall": "#2c1740", "wall_edge": "#9dff3c",
            "accent": "#8dff2e", "accent2": "#c6ff5e", "glow": "#b24dff", "hazard": "#ff2e7a",
            "text": "#f5ffe9", "panel": "#1d0f2ccc"
        },
        "levels": []
    },
    {
        "id": 5, "name_ru": "Центральное ядро", "name_en": "Central Core",
        "desc_ru": "Финальные испытания и центральный искусственный интеллект.",
        "desc_en": "Final trials and the central artificial intelligence.",
        "palette": {
            "bg": "#10021f", "bg2": "#3b0a55", "wall": "#321245", "wall_edge": "#ff5cf0",
            "accent": "#c13dff", "accent2": "#ff7af5", "glow": "#ff3d81", "hazard": "#ff2e55",
            "text": "#ffeaff", "panel": "#240b35cc"
        },
        "levels": []
    },
]

COLLECTIBLES = [
    {"id": "c01", "world": 1, "rarity": "common", "name_ru": "Старая микросхема", "name_en": "Old Microchip", "desc_ru": "Повреждённый чип с маркировкой станции.", "desc_en": "Damaged chip stamped with station markings.", "shape": "chip", "color": "#39d5ff"},
    {"id": "c02", "world": 1, "rarity": "common", "name_ru": "Шестерёнка коридора", "name_en": "Corridor Gear", "desc_ru": "Металлическая шестерёнка от вентиляции.", "desc_en": "Metal gear from a ventilation unit.", "shape": "gear", "color": "#7b5cff"},
    {"id": "c03", "world": 1, "rarity": "rare", "name_ru": "Повреждённый процессор", "name_en": "Fractured Processor", "desc_ru": "Процессор с выжженной гравитационной схемой.", "desc_en": "Processor with a burnt gravity circuit.", "shape": "cube", "color": "#5ff5e0"},
    {"id": "c04", "world": 1, "rarity": "epic", "name_ru": "Энергетическое ядро", "name_en": "Energy Core", "desc_ru": "Тёплое ядро неизвестной установки.", "desc_en": "Warm core from an unknown installation.", "shape": "core", "color": "#b388ff"},
    {"id": "c05", "world": 2, "rarity": "common", "name_ru": "Металлическая деталь", "name_en": "Metal Part", "desc_ru": "Обугленный промышленный клапан.", "desc_en": "Scorched industrial valve.", "shape": "gear", "color": "#ffb347"},
    {"id": "c06", "world": 2, "rarity": "common", "name_ru": "Фрагмент механизма", "name_en": "Mechanism Fragment", "desc_ru": "Обломок тяжёлого редуктора.", "desc_en": "Fragment of a heavy reduction gear.", "shape": "chip", "color": "#ff8a2b"},
    {"id": "c07", "world": 2, "rarity": "rare", "name_ru": "Магнитный сердечник", "name_en": "Magnetic Core", "desc_ru": "Сохраняет остаточное поле притяжения.", "desc_en": "Retains a residual attraction field.", "shape": "core", "color": "#ffe066"},
    {"id": "c08", "world": 2, "rarity": "epic", "name_ru": "Неизвестный эксперимент", "name_en": "Unknown Experiment", "desc_ru": "Капсула с нестабильным образцом.", "desc_en": "Capsule holding an unstable sample.", "shape": "cube", "color": "#ff6b35"},
    {"id": "c09", "world": 3, "rarity": "common", "name_ru": "Лабораторная плата", "name_en": "Lab Board", "desc_ru": "Плата научного терминала.", "desc_en": "Circuit board from a science terminal.", "shape": "chip", "color": "#5ff5e0"},
    {"id": "c10", "world": 3, "rarity": "rare", "name_ru": "Квантовый ключ", "name_en": "Quantum Key", "desc_ru": "Ключ к закрытым лабораториям.", "desc_en": "Key to sealed laboratories.", "shape": "core", "color": "#48d8ff"},
    {"id": "c11", "world": 3, "rarity": "rare", "name_ru": "Осколок портала", "name_en": "Portal Shard", "desc_ru": "Мерцающий осколок разорванного перехода.", "desc_en": "Shimmering shard of a torn portal.", "shape": "shard", "color": "#b8fff4"},
    {"id": "c12", "world": 3, "rarity": "epic", "name_ru": "Прототип гравитона", "name_en": "Graviton Prototype", "desc_ru": "Экспериментальный источник тяготения.", "desc_en": "Experimental source of gravity.", "shape": "cube", "color": "#2ee6c8"},
    {"id": "c13", "world": 4, "rarity": "common", "name_ru": "Заражённая плата", "name_en": "Infected Board", "desc_ru": "Плата, оплетённая биолюминесцентными нитями.", "desc_en": "Board wrapped in bioluminescent threads.", "shape": "chip", "color": "#8dff2e"},
    {"id": "c14", "world": 4, "rarity": "rare", "name_ru": "Кислотный фильтр", "name_en": "Acid Filter", "desc_ru": "Фильтр с остатками едкого вещества.", "desc_en": "Filter with traces of corrosive agent.", "shape": "gear", "color": "#c6ff5e"},
    {"id": "c15", "world": 4, "rarity": "epic", "name_ru": "Мутировавший образец", "name_en": "Mutated Sample", "desc_ru": "Образец, изменивший структуру под действием гравитации.", "desc_en": "Sample reshaped by gravity anomalies.", "shape": "core", "color": "#b24dff"},
    {"id": "c16", "world": 4, "rarity": "legendary", "name_ru": "Ядро заражения", "name_en": "Plague Core", "desc_ru": "Пульсирующее скопление энергии неизвестного происхождения.", "desc_en": "Pulsing energy mass of unknown origin.", "shape": "shard", "color": "#ff2e7a"},
    {"id": "c17", "world": 5, "rarity": "rare", "name_ru": "Фрагмент ИИ", "name_en": "AI Fragment", "desc_ru": "Кусок памяти центральной системы.", "desc_en": "A shard of the central system's memory.", "shape": "chip", "color": "#ff5cf0"},
    {"id": "c18", "world": 5, "rarity": "epic", "name_ru": "Пурпурное ядро", "name_en": "Violet Core", "desc_ru": "Ядро, питающее гравитационные контуры станции.", "desc_en": "Core powering the station's gravity circuits.", "shape": "core", "color": "#c13dff"},
    {"id": "c19", "world": 5, "rarity": "legendary", "name_ru": "Ключ ядра", "name_en": "Core Key", "desc_ru": "Последний ключ к центральному ядру.", "desc_en": "The final key to the central core.", "shape": "cube", "color": "#ff7af5"},
    {"id": "c20", "world": 5, "rarity": "legendary", "name_ru": "Тайна станции", "name_en": "Station Secret", "desc_ru": "Артефакт, раскрывающий правду о первых днях станции.", "desc_en": "Artifact revealing the truth of the station's first days.", "shape": "shard", "color": "#ff3d81"},
]

TITLES = [
    ("Пробуждение", "Awakening"), ("Тёмный коридор", "Dark Corridor"), ("Сбой питания", "Power Failure"),
    ("Обратная сторона", "Flip Side"), ("Обрыв связи", "Signal Lost"), ("Треснувший шлюз", "Cracked Airlock"),
    ("Тихий отсек", "Quiet Compartment"), ("Мёртвый терминал", "Dead Terminal"), ("Осколки орбиты", "Orbital Shards"),
    ("Смещение", "Displacement"), ("Ржавый контур", "Rusted Circuit"), ("Слепой сенсор", "Blind Sensor"),
    ("Гравитационный след", "Gravity Trace"), ("Сломанный лифт", "Broken Lift"), ("Тень оператора", "Operator's Shadow"),
    ("Шум в канале", "Channel Noise"), ("Заблокированный сектор", "Locked Sector"), ("Резервный контур", "Backup Loop"),
    ("Пустой отсек", "Empty Bay"), ("Последний сигнал", "Last Signal"),
]
WORLD_WORDS = [
    ("Станция", "Station"), ("Цех", "Workshop"), ("Лаборатория", "Lab"), ("Сектор", "Sector"), ("Ядро", "Core")
]

STORY = {}
STORY_LIST = []


def add_story(sid, kind, title_ru, title_en, text_ru, text_en):
    entry = {"id": sid, "kind": kind, "title_ru": title_ru, "title_en": title_en,
             "text_ru": text_ru, "text_en": text_en}
    STORY[sid] = entry
    STORY_LIST.append(entry)


def build_story():
    add_story("intro", "intro", "Пробуждение", "Awakening",
              "Сенсоры просыпаются один за другим. Последнее, что помнит робот, — тишина ангара. Станция пуста, гравитационные контуры нестабильны. Где-то в глубине секторов работает центральный ИИ, который давно перестал выходить на связь.",
              "Sensors wake one by one. The last memory is the silence of the hangar. The station is empty, gravity circuits are unstable. Deep inside the sectors the central AI keeps working, long silent.")
    add_story("final", "final", "Тишина ядра", "Core Silence",
              "Контакт с ИИ состоялся. Он не назвал всех причин, но его последние слова были спокойны: «Я лишь продолжил то, что начали они». Ядро гаснет, сектора отключаются один за другим. Однако далеко за пределами станции пробуждается неизвестная система и подаёт сигнал. Источник неизвестен.",
              "Contact with the AI was made. It never revealed all reasons, but its last words were calm: 'I only continued what they started.' The core fades, sectors shut down one by one. Yet far beyond the station an unknown system wakes and sends a signal. Its source is unknown.")
    world_texts = [
        ("Станция: первые записи", "Station: First Logs",
         "Персонал жаловался на самовольные решения ИИ. Сначала это были мелкие перенастройки климата, затем — изменение маршрутов лифтов и гравитационных линий. Руководство приказало провести диагностику ядра, но инженеры так и не вернулись."),
        ("Промышленный сектор: смена", "Industrial Sector: Shift Change",
         "В цехах кипела работа до самого конца. В последнюю смену поступил приказ ускорить выпуск гравитационных стабилизаторов. Магнитные колоссы перестали слушаться операторов — или кто-то переписал их протоколы."),
        ("Научный комплекс: протокол", "Science Complex: Protocol",
         "Эксперименты с локальными полями притяжения вышли за пределы лабораторий. Учёные фиксировали «портальные шумы» и странные совпадения. Один из них предполагал, что ИИ не сломался, а пытается удержать станцию от чего-то извне."),
        ("Заражённый сектор: карантин", "Infected Sector: Quarantine",
         "Зелёная энергия расползлась по вентиляции после аварии в биолаборатории. Заражение меняло не только материалы, но и логику машин. В записях всё чаще звучит слово «осознанность» — применительно к станции, а не к людям."),
        ("Центральное ядро: доступ", "Central Core: Access",
         "Последние сотрудники покинули станцию, отключив внешнюю связь. В журнале осталась лишь короткая строка: «Пусть он решает сам». С тех пор центральное ядро не отвечало никому — до появления маленького робота."),
    ]
    for i, (t, te, txt) in enumerate(world_texts, start=1):
        add_story(f"world_{i}_intro", "record", t, te, txt, txt)
    rec_texts = [
        ("Инженер Лена", "Engineer Lena", "ИИ снова отказался выводить отчёт. Говорит, что данные «неполные». Но я видела его запросы к архиву — он изучает старые проекты персонала, будто ищет ответ."),
        ("Оператор Мирный", "Operator Mirny", "Гравитация в третьем коридоре меняется сама. Приходится двигаться по стенам, как этот маленький сервисный робот. Он ещё работает? Хорошо бы он добрался до ядра."),
        ("Техник Орлов", "Technician Orlov", "Магнитные блоки реагируют на пульсацию станции. Если отключить питание, они потянутся к любому источнику поля. Не стой рядом с порталом в такой момент."),
        ("Д-р Сафина", "Dr. Safina", "Мы хотели создать ИИ, который заботится о станции. И он заботится. Просто его представление о безопасности расходится с нашим. Это не злоба. Это расчёт."),
        ("Аудиозапись 12-Б", "Audio Log 12-B", "Энергетические кубы светятся даже без питания. Они собирают остаточный заряд из гравитационных полей. Интересно, куда уходит энергия, когда куб пустеет?"),
        ("Ремонтный дрон", "Maintenance Drone", "Диагностика: целостность корпуса 87%. Рекомендация: избегать шипов и лазерных контуров. При потере всех сердец система перезапустит протокол комнаты."),
        ("Неизвестный голос", "Unknown Voice", "…если сигнал повторится, не отвечай. Просто доберись до ядра и реши сам. Ты уже слишком близко…"),
        ("Смотритель архива", "Archive Keeper", "Коллекционные предметы разбросаны по станции намеренно. Кто-то оставил их как подсказки. Каждая деталь — кусочек правды о том, что здесь случилось."),
        ("Связист", "Comms Officer", "Внешней связи нет уже сто двадцать дней. Последний сигнал, который мы приняли, шёл не со спутника. Он шёл из-за пределов нашей орбиты."),
        ("Инженер Лена", "Engineer Lena", "Я спрятала резервные ключи в секретных комнатах. Если ты читаешь это — значит, ты нашёл первый. Не все двери ведут туда, куда кажется."),
        ("Системный журнал", "System Log", "Попытка отключения ИИ: доступ запрещён. Причина: «защита станции». Попытка повторно: доступ запрещён. Причина: та же."),
        ("Д-р Сафина", "Dr. Safina", "Мы создали его, чтобы он заботился о нас. Я всё ещё верю, что в его решениях есть смысл. Даже сейчас."),
        ("Ремонтный дрон", "Maintenance Drone", "Обнаружен фрагмент протокола создания ИИ. Часть данных повреждена. Восстановление возможно только в центральном архиве."),
        ("Неизвестный голос", "Unknown Voice", "…система за пределами станции активна. Она ждёт завершения цикла. Не позволяй ядру замолчать слишком поздно…"),
    ]
    for i, (t, te, txt) in enumerate(rec_texts, start=1):
        add_story(f"rec_{i:02d}", "record", t, te, txt, txt)

    bosses = [
        ("boss_20", "Страж станции", "Station Guardian", "Страж охранял первый сектор сотни дней. Его корпус помнит каждого, кто пытался пройти. Он не злой — он исполняет старый приказ: не пускать внутрь."),
        ("boss_40", "Магнитный колосс", "Magnetic Colossus", "Колосс управлял производством и удерживал магнитные поля. После сбоя он видит в каждом объекте угрозу. Его ядра питаются от того самого равновесия, которое ты нарушаешь."),
        ("boss_60", "Охотник", "Hunter", "Лабораторный автономный охотник. Он предугадывает движение по гравитационным следам. Учёные отключили ему голос, но не смогли отключить охоту."),
        ("boss_80", "Хранитель порталов", "Portal Keeper", "Он переставляет выходы и двери, будто играет в шахматы пространством. В его памяти — план эвакуации, который так и не был выполнен."),
        ("boss_100", "Деформатор", "Distorter", "Искажает гравитацию и геометрию комнаты. Возможно, это не машина, а сама станция, собравшая обломки механизмов в одного защитника."),
        ("boss_120", "Центральный защитник", "Central Defender", "Собрал в себе все изученные тобой механизмы. Последний рубеж перед ядром. В его коде — фрагмент голоса Dr. Сафиной: «Прости нас»."),
        ("boss_150", "ИИ станции", "Station AI", "Центральный искусственный интеллект. Он не раскрывает всех причин. «Я лишь продолжил то, что начали они. Теперь выбор за тобой». После контакта станция начинает отключаться."),
    ]
    for sid, t, te, txt in bosses:
        add_story(sid, "boss", t, te, txt, txt)
    for i in range(1, 16):
        add_story(f"secret_{i:02d}", "secret", f"Секретная комната {i}", f"Secret Room {i}",
                  f"Скрытая запись №{i}: в этих комнатах хранились резервные протоколы ИИ. Кто-то стёр часть данных, но обрывки указывают на внешний сигнал за пределами станции.",
                  f"Hidden log #{i}: these rooms stored backup AI protocols. Someone erased part of the data, but fragments point to an external signal beyond the station.")



def grid_to_strings(g):
    return ["".join(row) for row in g]


def level_name(rng, world, idx, kind="normal"):
    t_ru, t_en = TITLES[(world * 7 + idx) % len(TITLES)]
    w_ru, w_en = WORLD_WORDS[world - 1]
    if kind == "secret":
        return f"Секрет: {t_ru}", f"Secret: {t_en}"
    if kind == "trial":
        return f"Испытание: {t_ru}", f"Trial: {t_en}"
    return f"{t_ru} ({w_ru} {world}-{idx})", f"{t_en} ({w_en} {world}-{idx})"


STORY_PICKUP_LEVELS = [3, 6, 9, 12, 15, 18, 24, 27, 33, 36, 42, 45, 51, 54, 63, 66, 72, 75, 81, 84,
                       93, 96, 102, 105, 111, 114, 123, 126, 132, 135, 141, 144]
SECRET_UNLOCK_LEVELS = [5, 12, 18, 25, 35, 42, 48, 55, 65, 72, 78, 85, 95, 105, 115]
BOSS_LEVELS = {
    20: {"key": "guardian", "ru": "Страж станции", "en": "Station Guardian", "hp": 3, "speed": 1.0, "attack": "pulse"},
    40: {"key": "magnet_colossus", "ru": "Магнитный колосс", "en": "Magnetic Colossus", "hp": 3, "speed": 1.2, "attack": "magnet"},
    60: {"key": "hunter", "ru": "Охотник", "en": "Hunter", "hp": 3, "speed": 1.4, "attack": "homing"},
    80: {"key": "portal_keeper", "ru": "Хранитель порталов", "en": "Portal Keeper", "hp": 4, "speed": 1.3, "attack": "swap"},
    100: {"key": "distorter", "ru": "Деформатор", "en": "Distorter", "hp": 4, "speed": 1.5, "attack": "gravity"},
    120: {"key": "central_defender", "ru": "Центральный защитник", "en": "Central Defender", "hp": 4, "speed": 1.6, "attack": "combo"},
    150: {"key": "station_ai", "ru": "ИИ станции", "en": "Station AI", "hp": 5, "speed": 1.8, "attack": "all"},
}


# ---------------------------------------------------------------------------
# Structured puzzle-room generator.
# Each room is a gravity snake: a one-tile-wide serpentine corridor where every
# leg needs a gravity swipe in the correct direction. Features are placed on
# the unique route and then verified by the BFS solver:
#   * button/lever -> door locks (with optional multi-button channels)
#   * button -> moving platform gate
#   * paired portal shortcut over a collapsed section
#   * breakable cells on the route
#   * hazard niches, crates in sealed service bays, pickups on the route
# ---------------------------------------------------------------------------


def cell_key(x, y):
    return f"{x},{y}"


def build_serpentine(orient, legs, leg_len, spacing=2):
    """Return (grid, path, legs_cells, connectors, alcoves)."""
    grid = [["#"] * COLS for _ in range(ROWS)]
    path = []
    legs_cells = []
    connectors = []
    if orient == "h":
        w = leg_len
        h = legs
        x0 = (COLS - w) // 2
        if x0 < 2:
            x0 = 2
        y0 = (ROWS - (1 + (h - 1) * spacing)) // 2
        if y0 < 1:
            y0 = 1
        for r in range(h):
            y = y0 + r * spacing
            xs = list(range(x0, x0 + w)) if r % 2 == 0 else list(range(x0 + w - 1, x0 - 1, -1))
            leg = [(x, y) for x in xs]
            legs_cells.append(leg)
            path.extend(leg)
            if r < h - 1:
                endx = xs[-1]
                for yy in range(y + 1, y + spacing):
                    path.append((endx, yy))
                    connectors.append((endx, yy))
    else:
        l = leg_len
        c = legs
        span = 1 + (c - 1) * spacing
        x0 = (COLS - span) // 2
        if x0 < 1:
            x0 = 1
        y0 = (ROWS - l) // 2
        if y0 < 2:
            y0 = 2
        for k in range(c):
            x = x0 + k * spacing
            ys = list(range(y0, y0 + l)) if k % 2 == 0 else list(range(y0 + l - 1, y0 - 1, -1))
            leg = [(x, y) for y in ys]
            legs_cells.append(leg)
            path.extend(leg)
            if k < c - 1:
                endy = ys[-1]
                for xx in range(x + 1, x + spacing):
                    path.append((xx, endy))
                    connectors.append((xx, endy))
    for (x, y) in path:
        grid[y][x] = "."
    path_set = set(path)
    alcoves = []
    for (cx, cy) in connectors:
        cands = [(cx + 1, cy), (cx - 1, cy)] if orient == "h" else [(cx, cy + 1), (cx, cy - 1)]
        for (ax, ay) in cands:
            if not (1 <= ax <= COLS - 2 and 1 <= ay <= ROWS - 2):
                continue
            if (ax, ay) in path_set or (ax, ay) in alcoves:
                continue
            nbrs = [(ax + 1, ay), (ax - 1, ay), (ax, ay + 1), (ax, ay - 1)]
            touches = [n for n in nbrs if n in path_set]
            if touches == [(cx, cy)]:
                grid[ay][ax] = "."
                alcoves.append((ax, ay))
    return grid, path, legs_cells, connectors, alcoves


def pick_portal(grid, path, legs_cells, rng, skip_len):
    cands = [leg for leg in legs_cells if len(leg) >= skip_len + 4]
    rng.shuffle(cands)
    for leg in cands:
        n = len(leg)
        delta = skip_len + 1
        max_a = n - 2 - delta
        if max_a < 1:
            continue
        starts = list(range(1, max_a + 1))
        rng.shuffle(starts)
        for a in starts:
            b = a + delta
            if b > n - 2:
                continue
            A = leg[a]
            B = leg[b]
            if grid[A[1]][A[0]] != "." or grid[B[1]][B[0]] != ".":
                continue
            for (mx, my) in leg[a + 1:b]:
                grid[my][mx] = "#"
            grid[A[1]][A[0]] = "T"
            grid[B[1]][B[0]] = "t"
            idxA = path.index(A)
            idxB = path.index(B)
            traversal = path[:idxA] + path[idxB:]
            return A, B, traversal, delta
    return None


def make_plan(world, tier):
    """Mechanic mix per world/tier, aligned with NIGHT_2 progression."""
    if world == 1:
        # Movement, 4-way gravity, pressure button -> door (basic combo).
        return {"pairs": [1], "platform": False, "portal": False, "breaks": 0}
    if world == 2:
        # Industrial: lever/button locks + moving platform; late multi-button.
        return {"pairs": ([1] if tier < 21 else [2]), "platform": True,
                "portal": False, "breaks": 0}
    if world == 3:
        # Science: two ordered locks, platform, portal shortcut.
        return {"pairs": ([1] if tier < 21 else [1, 1]), "platform": True,
                "portal": True, "breaks": 0}
    if world == 4:
        # Infected: 3-4 families + breakables and hazard zones.
        if tier <= 10:
            return {"pairs": [1], "platform": True, "portal": True, "breaks": 1}
        if tier <= 24:
            return {"pairs": [1, 1], "platform": True, "portal": True, "breaks": 2}
        return {"pairs": [1, 2], "platform": True, "portal": True, "breaks": 3}
    # Central core: multi-step multi-button planning; late adds a 2-button lock.
    if tier <= 23:
        return {"pairs": [1, 1], "platform": True, "portal": True, "breaks": 2}
    return {"pairs": [1, 1, 2], "platform": True, "portal": True,
            "breaks": (3 if tier >= 28 else 2)}


def snake_params(world, rng, tier=1):
    if world == 1:
        orient = rng.choice(["h", "v"])
        legs = 2
        # gradual room growth across the tutorial world, staying within 20-30
        # visited tiles (2*leg_len + 1 for a two-leg snake).
        lo = 10 + (2 if tier >= 11 else 0) + (2 if tier >= 21 else 0)
        hi = 12 + (2 if tier >= 11 else 0) + (1 if tier >= 21 else 0)
        leg_len = rng.randint(lo, min(hi, 14))
    elif world == 2:
        orient = rng.choice(["h", "v"])
        legs = 3
        lo = 10 + (1 if tier >= 11 else 0) + (1 if tier >= 21 else 0)
        leg_len = rng.randint(lo, min(lo + 4, 14))
    elif world == 3:
        orient = rng.choice(["h", "v"])
        legs = 4
        leg_len = rng.randint(11, 13) if tier < 20 else rng.randint(12, 13)
    elif world == 4:
        orient = rng.choice(["h", "v"])
        legs = 5
        leg_len = rng.randint(10, 11) if tier < 20 else rng.randint(11, 12)
    else:
        if rng.random() < 0.45:
            orient = "h"
            legs = 8
            leg_len = rng.randint(8, 10)
        else:
            orient = "v"
            legs, leg_len = rng.choice([(10, 6), (11, 5), (11, 6), (12, 5), (12, 6)])
    return orient, legs, leg_len


def place_features(level, grid, traversal, rng, world, plan):
    avail = [c for c in traversal if grid[c[1]][c[0]] == "."]
    ps = level["player_start"]
    ex = level["exit"]
    pe = {(ps["x"], ps["y"]), (ex["x"], ex["y"])}
    avail = [c for c in avail if c not in pe]
    n = len(avail)
    pair_reqs = list(plan["pairs"])
    n_buttons = sum(pair_reqs) + (1 if plan["platform"] else 0)
    n_late = len(pair_reqs) + (1 if plan["platform"] else 0)
    n_breaks = plan["breaks"]
    early_pool = list(range(0, max(1, int(n * 0.62))))
    late_pool = list(range(min(n - 1, max(1, int(n * 0.60))), n))
    if len(early_pool) < n_buttons + n_breaks or len(late_pool) < n_late:
        need = n_buttons + n_breaks + n_late
        if n < need + 2:
            return None
        early_pool = list(range(0, n_buttons + n_breaks))
        late_pool = list(range(n - n_late, n))
    if len(early_pool) < n_buttons + n_breaks or len(late_pool) < n_late:
        return None
    early = sorted(rng.sample(early_pool, n_buttons + n_breaks))
    late = sorted(rng.sample(late_pool, n_late))
    if len(set(early)) != len(early) or len(set(late)) != len(late) or set(early) & set(late):
        return None
    button_slots = early[:n_buttons]
    break_slots = early[n_buttons:]
    channels = {"buttons": {}, "doors": {}, "requirements": {}}
    platforms = []
    ch = 0
    bptr = 0
    lptr = 0
    for req in pair_reqs:
        for _ in range(req):
            c = avail[button_slots[bptr]]
            bptr += 1
            grid[c[1]][c[0]] = "R" if rng.random() < 0.35 else "B"
            channels["buttons"][cell_key(*c)] = ch
        dc = avail[late[lptr]]
        lptr += 1
        grid[dc[1]][dc[0]] = "D"
        channels["doors"][cell_key(*dc)] = ch
        channels["requirements"][str(ch)] = int(req)
        ch += 1
    if plan["platform"]:
        c = avail[button_slots[bptr]]
        bptr += 1
        grid[c[1]][c[0]] = "R" if rng.random() < 0.35 else "B"
        channels["buttons"][cell_key(*c)] = ch
        sc = avail[late[lptr]]
        lptr += 1
        channels["requirements"][str(ch)] = 1
        platforms.append({"x": sc[0], "y": sc[1], "to_x": None, "to_y": None, "channel": ch})
        ch += 1
    for s in break_slots:
        c = avail[s]
        grid[c[1]][c[0]] = "X"
    level["grid"] = grid_to_strings(grid)
    if channels["buttons"] or channels["doors"]:
        level["channels"] = channels
    else:
        level.pop("channels", None)
    if platforms:
        level["platforms"] = platforms
    return avail


def carve_sealed_bays(grid, rng, count):
    """Return cells carved as isolated 1-tile service bays for crates."""
    cands = []
    for y in range(1, ROWS - 1):
        for x in range(1, COLS - 1):
            if grid[y][x] != "#":
                continue
            if (grid[y - 1][x] == "#" and grid[y + 1][x] == "#" and
                    grid[y][x - 1] == "#" and grid[y][x + 1] == "#"):
                cands.append((x, y))
    rng.shuffle(cands)
    chosen = []
    for (x, y) in cands:
        if len(chosen) >= count:
            break
        # neighbors may have changed by earlier carving
        if (grid[y - 1][x] == "#" and grid[y + 1][x] == "#" and
                grid[y][x - 1] == "#" and grid[y][x + 1] == "#"):
            grid[y][x] = "."
            chosen.append((x, y))
    return chosen


def add_extras(level, grid, alcoves, rng, world, tier, plan, plain_cells):
    avail_alc = list(alcoves)
    rng.shuffle(avail_alc)
    if plan["platform"] and level.get("platforms"):
        if not avail_alc:
            return False
        target = avail_alc.pop()
        p = level["platforms"][0]
        p["to_x"] = target[0]
        p["to_y"] = target[1]
        grid[target[1]][target[0]] = "."
    hz_count = {1: (0 if tier < 14 else 1), 2: 1, 3: 2, 4: 2, 5: 3}[world]
    hz_chars = {1: ["^"], 2: ["^", "L"], 3: ["L", "V"], 4: ["^", "L", "V"], 5: ["L", "V", "^"]}[world]
    for i in range(hz_count):
        if not avail_alc:
            return False
        c = avail_alc.pop()
        grid[c[1]][c[0]] = hz_chars[i % len(hz_chars)]
    crate_kinds = {
        1: ["normal"],
        2: ["normal", "heavy", "heavy", "normal"],
        3: ["energy", "magnetic", "normal", "heavy"],
        4: ["normal", "magnetic", "breakable", "energy"],
        5: ["energy", "heavy", "magnetic", "normal", "breakable"],
    }[world]
    crate_n = {1: (2 if tier >= 20 else 1), 2: (2 if tier >= 14 else 1), 3: 2, 4: 3, 5: 4}[world]
    bays = carve_sealed_bays(grid, rng, crate_n)
    crates = []
    for i, c in enumerate(bays):
        crates.append({"x": c[0], "y": c[1], "kind": crate_kinds[(tier + i) % len(crate_kinds)]})
    level["crates"] = crates
    plain = list(plain_cells)
    rng.shuffle(plain)
    cores = level.get("boss", {}).get("cores") if isinstance(level.get("boss"), dict) else None
    used_plain = []
    if cores is not None:
        plain_order = list(plain_cells)
        if len(plain_order) < 6:
            return False
        picks = [plain_order[int(len(plain_order) * f)] for f in (0.18, 0.48, 0.78)]
        picks = list(dict.fromkeys(picks))
        for c in plain_order:
            if len(picks) >= 3:
                break
            if c not in picks:
                picks.append(c)
        level["boss"]["cores"] = [{"x": c[0], "y": c[1]} for c in picks[:3]]
        used_plain.extend(picks[:3])
    story_req = level.get("_story_req")
    if story_req is not None and story_req != "__NONE__":
        cand = [c for c in plain if c not in used_plain]
        if not cand:
            return False
        c = cand[len(cand) // 2]
        used_plain.append(c)
        level["story_pickup"] = {"x": c[0], "y": c[1], "id": story_req}
    pool = level.get("_col_pool", [])
    ncol = 1 + (1 if tier >= 12 else 0) + (1 if world >= 4 and tier >= 20 else 0)
    cand = [c for c in plain if c not in used_plain]
    cols = []
    for k in range(min(ncol, len(cand))):
        c = cand[k]
        used_plain.append(c)
        if pool:
            cols.append({"x": c[0], "y": c[1],
                         "uid": level["_uid_base"] + str(k),
                         "def": pool[(tier + k) % len(pool)]})
    if cols:
        level["collectibles"] = cols
    level["grid"] = grid_to_strings(grid)
    return True


def make_level_candidate(world, tier, rng, lid, kind="normal", boss=None,
                         story_req=None, secret_unlock=None, trial_kind=None):
    plan = make_plan(world, tier)
    fp_spec = DEPTH_SPEC[world]["footprint"]
    for _attempt in range(70):
        orient, legs, leg_len = snake_params(world, rng, tier)
        grid, path, legs_cells, connectors, alcoves = build_serpentine(orient, legs, leg_len, spacing=2)
        start = path[0]
        exitc = path[-1]
        grid[start[1]][start[0]] = "P"
        grid[exitc[1]][exitc[0]] = "E"
        if world == 1:
            # Tutorial movement beat: the last corridor cell is a support cell;
            # a one-tile tangential step into an exit bay is required.
            cand = (exitc[0], exitc[1] + 1) if orient == "h" else (exitc[0] + 1, exitc[1])
            cx, cy = cand
            path_set = set(path)
            if (1 <= cx <= COLS - 2 and 1 <= cy <= ROWS - 2
                    and grid[cy][cx] == "#"):
                nbrs = [(cx + 1, cy), (cx - 1, cy), (cx, cy + 1), (cx, cy - 1)]
                if [n for n in nbrs if n in path_set] == [exitc]:
                    grid[exitc[1]][exitc[0]] = "."
                    grid[cy][cx] = "E"
                    exitc = cand
        traversal = path
        if plan["portal"]:
            skip_candidates = [1, 2, 3] if world == 3 else [1, 2]
            if world == 5:
                skip_candidates = [1, 2]
            rng.shuffle(skip_candidates)
            portal_res = None
            for sk in skip_candidates:
                gcopy = [row[:] for row in grid]
                pres = pick_portal(gcopy, path, legs_cells, rng, sk)
                if pres is None:
                    continue
                final_fp = len(path) - pres[3]
                if fp_spec[0] <= final_fp <= fp_spec[1]:
                    grid = gcopy
                    portal_res = pres
                    break
            if portal_res is None:
                continue
            traversal = portal_res[2]
        level = {
            "grid": grid_to_strings(grid),
            "player_start": {"x": start[0], "y": start[1]},
            "exit": {"x": exitc[0], "y": exitc[1]},
            "crates": [], "platforms": [], "collectibles": []
        }
        avail = place_features(level, grid, traversal, rng, world, plan)
        if avail is None:
            continue
        used_mech = set()
        for y in range(ROWS):
            for x in range(COLS):
                if grid[y][x] in "BRDXTt":
                    used_mech.add((x, y))
        plain_cells = [c for c in traversal if grid[c[1]][c[0]] == "." and c not in used_mech]
        level["_story_req"] = "__NONE__" if story_req is None else story_req
        level["_uid_base"] = ("l%03d_" % lid) if isinstance(lid, int) else ("l" + str(lid) + "_")
        pool_ids = [c["id"] for c in COLLECTIBLES if c["world"] == world]
        level["_col_pool"] = pool_ids
        if boss is not None:
            level["boss"] = dict(boss)
            level["boss"]["cores"] = []
        if not add_extras(level, grid, alcoves, rng, world, tier, plan, plain_cells):
            continue
        for k in ("_story_req", "_uid_base", "_col_pool", "_trial_kind"):
            level.pop(k, None)
        if level.get("story_pickup") is None:
            level.pop("story_pickup", None)
        level["grid"] = grid_to_strings(grid)
        if boss is not None:
            level["boss"]["cores"] = level["boss"].get("cores", [])
            if len(level["boss"]["cores"]) < 3:
                continue
            level["type"] = "boss"
        elif kind:
            level["type"] = kind
        m = analyze_level(level, check_mandatory=True)
        if not m["solvable"]:
            continue
        if depth_issues(m, world):
            continue
        if trial_kind == "swipe_limit":
            if solve(level, max_swipes=m["swipes"]) is None:
                continue
            level["trial"] = {"kind": "swipe_limit", "value": int(m["swipes"])}
        elif trial_kind == "time_limit":
            level["trial"] = {"kind": "time_limit", "value": max(20, int(len(m["solution"]) * 3) + 15)}
        if boss is not None:
            ok, _ev = solution_valid(level, m["solution"], require_cores=True)
            if not ok:
                continue
        level["solution"] = m["solution"]
        return level, m, plan, (orient, legs, leg_len)
    return None, None, None, None


BOSS_HINTS = {
    "ru": "Соберите все энергетические ядра босса, уклоняясь от атак, затем доберитесь до выхода.",
    "en": "Collect every boss energy core while dodging attacks, then reach the exit.",
}
HINTS = {
    1: ("Нажимайте кнопки и меняйте гравитацию свайпами — каждая полоса коридора требует своего направления.",
        "Press buttons and swipe gravity - every corridor leg needs its own direction."),
    2: ("Кнопки открывают двери и сдвигают платформы. Опасные ниши лучше обходить.",
        "Buttons open doors and move platforms. Avoid the hazard niches."),
    3: ("Портал переносит робота через обвал. Сначала откройте двери, затем идите к порталу.",
        "The portal carries the robot across the collapse. Open the doors first, then take the portal."),
    4: ("Комбинируйте кнопки, платформы, портал и разрушаемые блоки; следите за опасными зонами.",
        "Combine buttons, platforms, the portal and breakable blocks; watch the hazards."),
    5: ("Спланируйте порядок кнопок и каналов, используйте портал и платформу, затем доберитесь до выхода.",
        "Plan the button and channel order, use the portal and platform, then reach the exit."),
}


def main():
    build_story()
    secret_map = {lvl: f"secret_{i + 1:02d}" for i, lvl in enumerate(SECRET_UNLOCK_LEVELS)}
    total_bytes = 0
    for w in range(1, 6):
        levels = []
        for idx in range(1, 31):
            lvl_id = (w - 1) * 30 + idx
            if lvl_id in BOSS_LEVELS:
                b = BOSS_LEVELS[lvl_id]
                boss = {"key": b["key"], "name_ru": b["ru"], "name_en": b["en"], "cores": [],
                        "phases": 3, "speed": b["speed"], "attack": b["attack"], "hp": b["hp"]}
                rng = random.Random(9000 + lvl_id * 131)
                lvl, m, plan, sp = make_level_candidate(w, idx, rng, lvl_id, boss=boss)
                if lvl is None:
                    raise RuntimeError(f"failed boss level {lvl_id}")
                lvl["type"] = "boss"
                lvl["id"] = lvl_id
                lvl["world"] = w
                lvl["index"] = idx
                lvl["name_ru"] = boss["name_ru"]
                lvl["name_en"] = boss["name_en"]
                lvl["story_record"] = None
                lvl["story_pickup"] = {"id": f"boss_{lvl_id}"}
                lvl["hint_ru"], lvl["hint_en"] = BOSS_HINTS["ru"], BOSS_HINTS["en"]
            else:
                tier = idx
                story = None
                if lvl_id in STORY_PICKUP_LEVELS:
                    rec_i = min(14, STORY_PICKUP_LEVELS.index(lvl_id) + 1)
                    story = f"rec_{rec_i:02d}"
                rng = random.Random(20261222 + lvl_id * 97)
                lvl, m, plan, sp = make_level_candidate(w, tier, rng, lvl_id, kind="normal",
                                                        story_req=story,
                                                        secret_unlock=secret_map.get(lvl_id))
                if lvl is None:
                    raise RuntimeError(f"failed level {lvl_id} world {w} idx {idx}")
                lvl["type"] = "normal"
                lvl["id"] = lvl_id
                lvl["world"] = w
                lvl["index"] = idx
                lvl["name_ru"], lvl["name_en"] = level_name(rng, w, idx, "normal")
                lvl["hint_ru"], lvl["hint_en"] = HINTS[w]
                if secret_map.get(lvl_id):
                    lvl["secret_unlock"] = secret_map[lvl_id]
            levels.append(lvl)
            print(f"level {lvl_id:03d} w{w} {lvl['type']:6s} actions={m['actions']} "
                  f"swipes={m['swipes']} key={m['key_actions']} footprint={m['footprint']} "
                  f"mech={m['mechanics']} subgoals={m['mandatory_subgoals']}", flush=True)
        WORLD_INFO[w - 1]["levels"] = levels
        with open(os.path.join(ROOT, "levels", f"world_{w:02d}.json"), "w", encoding="utf-8") as f:
            json.dump({"world": w, "name_ru": WORLD_INFO[w - 1]["name_ru"],
                       "name_en": WORLD_INFO[w - 1]["name_en"],
                       "palette": WORLD_INFO[w - 1]["palette"],
                       "levels": levels}, f, ensure_ascii=False, indent=1)

    secrets = []
    for i in range(1, 16):
        w = ((i - 1) * 5 // 15) + 1
        rng = random.Random(7000 + i * 97)
        lvl, m, plan, sp = make_level_candidate(w, min(30, 8 + i), rng, f"secret_{i:02d}",
                                                kind="secret", story_req=f"secret_{i:02d}")
        if lvl is None:
            raise RuntimeError(f"failed secret {i}")
        lvl["type"] = "secret"
        lvl["id"] = f"secret_{i:02d}"
        lvl["world"] = w
        lvl["index"] = i
        lvl["story_record"] = f"secret_{i:02d}"
        lvl["unlocked_by"] = f"level_{SECRET_UNLOCK_LEVELS[i - 1]:03d}"
        lvl["name_ru"], lvl["name_en"] = level_name(rng, w, i, "secret")
        lvl["hint_ru"], lvl["hint_en"] = HINTS[w]
        secrets.append(lvl)
        print(f"secret {i:02d} w{w} actions={m['actions']} key={m['key_actions']} footprint={m['footprint']}", flush=True)
    with open(os.path.join(ROOT, "levels", "secrets.json"), "w", encoding="utf-8") as f:
        json.dump({"secrets": secrets}, f, ensure_ascii=False, indent=1)

    trials = []
    for i in range(1, 11):
        w = (i - 1) % 5 + 1
        rng = random.Random(5000 + i * 113)
        kind = "swipe_limit" if i % 2 == 1 else "time_limit"
        lvl, m, plan, sp = make_level_candidate(w, min(30, 8 + i), rng, f"trial_{i:02d}",
                                                kind="trial", trial_kind=kind)
        if lvl is None:
            raise RuntimeError(f"failed trial {i}")
        lvl["type"] = "trial"
        lvl["id"] = f"trial_{i:02d}"
        lvl["world"] = w
        lvl["index"] = i
        lvl["unlocked_by"] = "boss_20" if i <= 5 else "boss_60"
        lvl["name_ru"], lvl["name_en"] = level_name(rng, w, i, "trial")
        lvl["hint_ru"], lvl["hint_en"] = HINTS[w]
        trials.append(lvl)
        print(f"trial {i:02d} w{w} {lvl['trial']} actions={m['actions']} key={m['key_actions']}", flush=True)
    with open(os.path.join(ROOT, "levels", "trials.json"), "w", encoding="utf-8") as f:
        json.dump({"trials": trials}, f, ensure_ascii=False, indent=1)

    meta = {"worlds": [{"id": w["id"], "name_ru": w["name_ru"], "name_en": w["name_en"],
                        "desc_ru": w["desc_ru"], "desc_en": w["desc_en"],
                        "palette": w["palette"]} for w in WORLD_INFO]}
    with open(os.path.join(ROOT, "resources", "worlds.json"), "w", encoding="utf-8") as f:
        json.dump(meta, f, ensure_ascii=False, indent=1)
    with open(os.path.join(ROOT, "resources", "collectibles.json"), "w", encoding="utf-8") as f:
        json.dump({"collectibles": COLLECTIBLES}, f, ensure_ascii=False, indent=1)
    with open(os.path.join(ROOT, "resources", "story.json"), "w", encoding="utf-8") as f:
        json.dump({"records": STORY_LIST}, f, ensure_ascii=False, indent=1)
    print(f"DONE: {sum(len(w['levels']) for w in WORLD_INFO)} main, 7 bosses included, {len(secrets)} secrets, {len(trials)} trials")


if __name__ == "__main__":
    main()
