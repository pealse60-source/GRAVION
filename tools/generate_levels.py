#!/usr/bin/env python3
"""Deterministic GRAVION content generator: 150 levels, 7 bosses, 15 secrets, 10 trials.

Levels are built as multi-room gravity puzzles laid out on a 3x2 slot grid:
rooms are joined by narrow corridors, mechanic gates sit on corridor choke
points with buttons hidden on forced detours, energy barriers Y / hard-light
bridges H / collapsing supports F / conveyor-flow tiles l/r/u/d add the world
mechanics, portals bridge a physically cut main corridor, hazards guard real
solver-verified shortcuts, and crates, collectibles and story pickups sit on
reachable off-route cells. Every candidate is accepted only when the shared BFS
solver proves it optimal and inside its world's depth bands.
"""
import copy
import json
import os
import random
import sys
import tempfile
import time
import traceback

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
from level_solver import (solve, analyze_level, depth_issues, solution_valid, reachable_cells,
                          count_char, _make_runtime, _search, _trace, _mutate_grid,
                          parse_level, _reflect_dir,
                          COLS, ROWS, DEPTH_SPEC, BELT_CHARS, BELT_DIRS, DIRS,
                          MAGNET_CHARS, HAZARD_CHARS, PUSH_CRATE_CHAR,
                          LASER_EMITTER_CHAR, ORB_EMITTER_CHAR, MIRROR_CHAR,
                          RECEIVER_CHAR, TURRET_CHAR, WALL_SEGMENT_CHAR,
                          VISCOUS_CHAR)  # noqa: E402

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



COL_STARTS = (2, 12, 22)
ROW_STARTS = (2, 11)
SLOT_W = 7
SLOT_H = 5


def cell_key(x, y):
    return f"{x},{y}"


gkey = cell_key


def grid_lists(level):
    return [list(r) for r in level["grid"]]


def grid_strings(g):
    return ["".join(r) for r in g]


def set_grid(level, g):
    level["grid"] = grid_strings(g)


def set_cell(level, x, y, ch):
    g = grid_lists(level)
    g[y][x] = ch
    level["grid"] = grid_strings(g)


def cells_of_grid(level, chars):
    return [(x, y) for y in range(ROWS) for x in range(COLS)
            if level["grid"][y][x] in chars]


def used_cells(level):
    used = set(cells_of_grid(level, "PEDBX^LVTtBRYHFSlrudGMNcKAWOemQJIv"))
    for p in level.get("platforms", []):
        used.add((int(p["x"]), int(p["y"])))
        used.add((int(p["to_x"]), int(p["to_y"])))
    for c in level.get("crates", []):
        used.add((int(c["x"]), int(c["y"])))
    for c in level.get("collectibles", []):
        used.add((int(c["x"]), int(c["y"])))
    sp = level.get("story_pickup")
    if isinstance(sp, dict) and "x" in sp:
        used.add((int(sp["x"]), int(sp["y"])))
    if isinstance(level.get("boss"), dict):
        for c in level["boss"].get("cores", []):
            used.add((int(c["x"]), int(c["y"])))
    try:
        parsed = parse_level(level)
        used.update(parsed.get("beam_hazard", ()))
        for t in parsed.get("turrets", ()):
            used.update(t.get("beam", ()))
    except Exception:
        pass
    return used


# ---------------------------------------------------------------------------
# Base layout: rooms live in a 3x2 macro-grid of 7x5 slots separated by
# 3-4 tile gaps. The main path is a self-avoiding walk over slot nodes and side
# rooms branch off it. Straight 1-tile corridors join adjacent slots. Portals
# are created by cutting one main corridor into two physical components and
# bridging them with a paired portal, making the pair strictly mandatory.
# ---------------------------------------------------------------------------

def make_base(rng, n_main, n_side, wrange, hrange):
    nodes = [(c, r) for c in range(3) for r in range(2)]
    for _ in range(80):
        start = rng.choice(nodes)
        path = [start]
        ok = True
        for _step in range(n_main - 1):
            c, r = path[-1]
            cands = []
            for dc, dr in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nb = (c + dc, r + dr)
                if nb in nodes and nb not in path:
                    cands.append(nb)
            if not cands:
                ok = False
                break
            path.append(rng.choice(cands))
        if not ok:
            continue
        present = list(path)
        sides = []
        good = True
        for _ in range(n_side):
            cands = [n for n in nodes if n not in present and
                     any(abs(n[0] - p[0]) + abs(n[1] - p[1]) == 1 for p in present)]
            if not cands:
                good = False
                break
            s = rng.choice(cands)
            sides.append(s)
            present.append(s)
        if not good:
            continue
        g = [["#"] * COLS for _ in range(ROWS)]
        rooms = {}
        for node in path + sides:
            c, r = node
            w = rng.randint(*wrange)
            h = rng.randint(*hrange)
            sx0, sy0 = COL_STARTS[c], ROW_STARTS[r]
            x0 = rng.randint(sx0, sx0 + SLOT_W - w)
            y0 = rng.randint(sy0, sy0 + SLOT_H - h)
            rooms[node] = (x0, y0, x0 + w - 1, y0 + h - 1)
            for y in range(y0, y0 + h):
                for x in range(x0, x0 + w):
                    g[y][x] = "."
        conns = []

        def connect(a, b):
            ra, rb = rooms[a], rooms[b]
            cells = []
            if a[1] == b[1] and abs(a[0] - b[0]) == 1:
                ylo, yhi = max(ra[1], rb[1]), min(ra[3], rb[3])
                if ylo > yhi:
                    return None
                y = rng.randint(ylo, yhi)
                if a[0] < b[0]:
                    xs = range(ra[2] + 1, rb[0])
                else:
                    xs = range(ra[0] - 1, rb[2], -1)
                cells = [(x, y) for x in xs]
            elif a[0] == b[0] and abs(a[1] - b[1]) == 1:
                xlo, xhi = max(ra[0], rb[0]), min(ra[2], rb[2])
                if xlo > xhi:
                    return None
                x = rng.randint(xlo, xhi)
                if a[1] < b[1]:
                    ys = range(ra[3] + 1, rb[1])
                else:
                    ys = range(ra[1] - 1, rb[3], -1)
                cells = [(x, y) for y in ys]
            else:
                return None
            if len(cells) < 2:
                return None
            for (x, y) in cells:
                if not (1 <= x < COLS - 1 and 1 <= y < ROWS - 1) or g[y][x] not in "#.":
                    return None
            for (x, y) in cells:
                g[y][x] = "."
            return cells

        valid = True
        for a, b in zip(path, path[1:]):
            cells = connect(a, b)
            if cells is None:
                valid = False
                break
            conns.append({"a": a, "b": b, "cells": cells, "main": True})
        if not valid:
            continue
        for s in sides:
            cands = [p for p in present if p != s and
                     abs(p[0] - s[0]) + abs(p[1] - s[1]) == 1]
            pref = [p for p in cands if p in path]
            if not (pref if pref else cands):
                valid = False
                break
            a = rng.choice(pref if pref else cands)
            cells = connect(a, s)
            if cells is None:
                valid = False
                break
            conns.append({"a": a, "b": s, "cells": cells, "main": False})
        if not valid:
            continue
        return {"grid": g, "rooms": rooms, "path": path, "sides": sides, "connections": conns}
    return None


def physical_component(level, start_cell, blocked=None, through_portals=False, block_doors=False):
    from collections import deque
    g = grid_lists(level)
    if blocked is not None:
        g[blocked[1]][blocked[0]] = "#"
    portals = {}
    for y in range(ROWS):
        for x in range(COLS):
            if g[y][x] in "Tt":
                portals[g[y][x]] = (x, y)
    blocked_chars = "#" + HAZARD_CHARS + ("DY" if block_doors else "")
    seen = {start_cell}
    q = deque([start_cell])
    while q:
        x, y = q.popleft()
        nbrs = [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]
        if through_portals and g[y][x] in "Tt" and len(portals) == 2:
            nbrs.append(portals["t" if g[y][x] == "T" else "T"])
        for nx, ny in nbrs:
            if not (0 <= nx < COLS and 0 <= ny < ROWS) or (nx, ny) in seen:
                continue
            if g[ny][nx] in blocked_chars:
                continue
            seen.add((nx, ny))
            q.append((nx, ny))
    return seen


def build_base_level(base, rng, portal):
    g = [row[:] for row in base["grid"]]
    rooms = base["rooms"]
    path = base["path"]
    conns = base["connections"]
    r0 = rooms[path[0]]
    rE = rooms[path[-1]]
    pcands = [(r0[0], r0[1]), (r0[2], r0[1]), (r0[0], r0[3]), (r0[2], r0[3])]
    ecands = [(rE[0], rE[1]), (rE[2], rE[1]), (rE[0], rE[3]), (rE[2], rE[3])]
    rng.shuffle(pcands)
    rng.shuffle(ecands)
    P = pcands[0]
    E = ecands[0]
    if P == E:
        return None, None
    g[P[1]][P[0]] = "P"
    g[E[1]][E[0]] = "E"
    level = {
        "grid": grid_strings(g),
        "player_start": {"x": P[0], "y": P[1]},
        "exit": {"x": E[0], "y": E[1]},
        "crates": [], "platforms": [], "collectibles": [],
    }
    corridor_cells = set()
    for c in conns:
        for cell in c["cells"]:
            corridor_cells.add(cell)
    if portal:
        main_conns = [c for c in conns if c["main"]]
        # Cut the shortest main corridor, preserving the longest ones for locks.
        shortest = min(len(c["cells"]) for c in main_conns)
        cut = rng.choice([c for c in main_conns if len(c["cells"]) == shortest])
        for (x, y) in cut["cells"]:
            g[y][x] = "#"
        set_grid(level, g)
        compA = physical_component(level, P)
        compB = physical_component(level, E)
        if E in compA or P in compB:
            return None, None
        first_c, last_c = cut["cells"][0], cut["cells"][-1]
        nearA = []
        for (nx, ny) in ((first_c[0] + 1, first_c[1]), (first_c[0] - 1, first_c[1]),
                         (first_c[0], first_c[1] + 1), (first_c[0], first_c[1] - 1)):
            if (nx, ny) in compA and g[ny][nx] == ".":
                nearA.append((nx, ny))
        nearB = []
        for (nx, ny) in ((last_c[0] + 1, last_c[1]), (last_c[0] - 1, last_c[1]),
                         (last_c[0], last_c[1] + 1), (last_c[0], last_c[1] - 1)):
            if (nx, ny) in compB and g[ny][nx] == ".":
                nearB.append((nx, ny))
        rng.shuffle(nearA)
        rng.shuffle(nearB)
        candA = nearA + [c for c in sorted(compA) if c != P and c not in nearA]
        candB = nearB + [c for c in sorted(compB) if c != E and c not in nearB]
        rng.shuffle(candA)
        rng.shuffle(candB)
        pairs = [(a, b) for a in nearA[:4] for b in nearB[:4]]
        rng.shuffle(pairs)
        pairs.extend([(a, b) for a in candA[:8] for b in candB[:8]])
        found = None
        tried = set()
        for (T, tc) in pairs:
            if T == tc or T in (P, E) or tc in (P, E) or (T, tc) in tried:
                continue
            tried.add((T, tc))
            gg = grid_lists(level)
            gg[T[1]][T[0]] = "T"
            gg[tc[1]][tc[0]] = "t"
            trial = dict(level)
            trial["grid"] = grid_strings(gg)
            sol, ev, m = light_solve(trial, require_cores=False, max_states=20000)
            if sol is not None and m["portals"] >= 1:
                found = (T, tc)
                break
        if found is None:
            return None, None
        T, tc = found
        set_cell(level, T[0], T[1], "T")
        set_cell(level, tc[0], tc[1], "t")
        for (x, y) in cut["cells"]:
            corridor_cells.discard((x, y))
    else:
        sol, ev, m = light_solve(level, require_cores=False, max_states=20000)
        if sol is None:
            return None, None
    return level, corridor_cells


# ---------------------------------------------------------------------------
# Light solver helper (traced optimal solution + derived counts)
# ---------------------------------------------------------------------------

def light_solve(level, require_cores=False, max_states=20000):
    rt = _make_runtime(level)
    grid = rt["grid"]
    start = exit_cell = None
    for y in range(ROWS):
        for x in range(COLS):
            if grid[y][x] == "P":
                start = (x, y)
            elif grid[y][x] == "E" and exit_cell is None:
                exit_cell = (x, y)
    if start is None or exit_cell is None:
        return None, None, None
    sol, _states = _search(rt, bool(require_cores), max_states)
    if sol is None:
        return None, None, None
    ncores = rt["parsed"]["ncores"]
    ev = _trace(rt, sol, start, exit_cell, ncores, bool(require_cores))
    if not ev["solved_exit"] or not ev["cores_ok"]:
        return None, None, None
    return sol, ev, metrics_from(ev, sol)


def metrics_from(ev, sol):
    btns = len(ev["buttons"])
    doors = len(ev["doors"])
    portals = ev["portals"]
    plats = len(ev["platforms"])
    breaks = len(ev["breakables"])
    barriers = len(ev.get("barriers", ()))
    bridges = len(ev.get("bridges", ()))
    belts = len(ev.get("belts", ()))
    fragiles = len(ev.get("fragiles", ()))
    magnets = len(ev.get("magnets", ()))
    slides = len(ev.get("slides", ()))
    gzs = len(ev.get("gravity_zones", ()))
    lasers = len(ev.get("lasers", ()))
    orbs = len(ev.get("energy_balls", ()))
    drones = len(ev.get("drones", ()))
    viscous = len(ev.get("viscous", ()))
    walls = len(ev.get("walls", ()))
    mswitches = len(ev.get("magnet_switches", ()))
    logic = len(ev.get("logic_gates", ()))
    mirrors = len(ev.get("mirrors", ()))
    crates = 1 if ev.get("crate_used") else 0
    swipes = ev["swipes"]
    moves = ev["moves"]
    mech = sum(1 for v in (btns, doors, portals, plats, breaks,
                           barriers, bridges, belts, fragiles,
                           magnets, slides, gzs, crates,
                           lasers, orbs, drones, viscous, walls,
                           mswitches, logic) if v > 0)
    return {
        "solvable": True, "actions": len(sol), "moves": moves, "swipes": swipes,
        "key_actions": swipes + btns + doors + portals + plats + breaks + barriers,
        "footprint": len(ev["visited"]), "buttons": btns, "doors": doors,
        "portals": portals, "platforms": plats, "breakables": breaks,
        "barriers": barriers, "bridges": bridges, "belts": belts,
        "fragiles": fragiles, "magnets": magnets, "slides": slides,
        "gravity_zones": gzs, "crates": crates,
        "lasers": lasers, "energy_balls": orbs, "drones": drones,
        "viscous": viscous, "walls": walls, "magnet_switches": mswitches,
        "logic_gates": logic, "mirrors": mirrors, "mechanics": mech,
        "visited": ev["visited"], "order": ev["order"],
        "rests": ev.get("rests", []), "supports": ev.get("supports", set()),
        "solution": sol,
    }


def in_range(v, rngv):
    return rngv[0] <= v <= rngv[1]


def target_for(world):
    sp = DEPTH_SPEC[world]
    return {"key": sp["key"], "actions": sp["actions"], "swipes": sp["swipes"],
            "foot": sp["footprint"], "mech": sp["mechanics"]}


def target_reason(m, target):
    for label, mkey, tkey in (("key", "key_actions", "key"), ("act", "actions", "actions"),
                              ("sw", "swipes", "swipes"), ("foot", "footprint", "foot"),
                              ("mech", "mechanics", "mech")):
        if not in_range(m[mkey], target[tkey]):
            return label
    return None


def target_ok(m, target):
    return target_reason(m, target) is None


def try_add_gate(level, rng, kind, req, corridor_cells, require_cores=False, max_dist=None,
                 platform_kind="platform"):
    sol, ev, base_m = light_solve(level, require_cores=require_cores)
    if sol is None:
        return False
    route_set = set(ev["visited"])
    used = used_cells(level)
    cand = [c for c in corridor_cells
            if c in route_set and level["grid"][c[1]][c[0]] == "." and c not in used]
    if not cand:
        if os.environ.get("PROTO_GATE_DEBUG"): print("GATE fail nocand", kind, flush=True)
        return False
    rng.shuffle(cand)
    gate = None
    before_reach = None
    P = (level["player_start"]["x"], level["player_start"]["y"])
    if os.environ.get("PROTO_GATE_DEBUG"): print("GATE try", kind, "cand", len(cand), "corr", len(corridor_cells), flush=True)
    for gcell in cand[:4]:
        mod = copy.deepcopy(level)
        set_cell(mod, gcell[0], gcell[1], "#")
        reach = physical_component(mod, P, through_portals=True, block_doors=True)
        if len(reach - route_set) >= req:
            gate = gcell
            before_reach = reach
            break
    if gate is None:
        gate = cand[0]
        mod = copy.deepcopy(level)
        set_cell(mod, gate[0], gate[1], "#")
        before_reach = physical_component(mod, P, through_portals=True, block_doors=True)
    gx, gy = gate
    floor_reach = [c for c in before_reach
                   if level["grid"][c[1]][c[0]] == "." and c not in used
                   and c != (gx, gy) and c != (level["player_start"]["x"], level["player_start"]["y"])
                   and c != (level["exit"]["x"], level["exit"]["y"])]
    off = [c for c in floor_reach if c not in route_set]
    on = [c for c in floor_reach if c in route_set]
    # Prefer cells with solid support behind gravity so buttons/plates are
    # walked onto (and crate puzzles have a supported floor lane).
    sup_off = [c for c in off if c[1] + 1 < ROWS and level["grid"][c[1] + 1][c[0]] == "#"]
    sup_on = [c for c in on if c[1] + 1 < ROWS and level["grid"][c[1] + 1][c[0]] == "#"]
    if len(sup_off) >= req:
        off = sup_off
    elif sup_off:
        off = sup_off + [c for c in off if c not in sup_off]
    if len(sup_on) >= req:
        on = sup_on
    elif sup_on:
        on = sup_on + [c for c in on if c not in sup_on]
    if max_dist is not None and off:
        near = [c for c in off
                if min(abs(c[0] - r[0]) + abs(c[1] - r[1]) for r in route_set) <= max_dist]
        if len(near) >= req:
            off = near
    rng.shuffle(off)
    rng.shuffle(on)
    if off:
        button_cells = off[:req]
        if len(button_cells) < req:
            button_cells += on[:req - len(button_cells)]
    else:
        button_cells = on[:req]
    if len(button_cells) < req:
        if os.environ.get("PROTO_GATE_DEBUG"): print("GATE fail buttons_short", kind, gate, req, len(floor_reach), len(off), len(on), flush=True)
        return False
    trial = copy.deepcopy(level)
    channels = trial.setdefault("channels", {"buttons": {}, "doors": {}, "requirements": {}})
    channels.setdefault("buttons", {})
    channels.setdefault("doors", {})
    channels.setdefault("barriers", {})
    channels.setdefault("bridges", {})
    channels.setdefault("walls", {})
    channels.setdefault("requirements", {})
    ids = [int(v) for v in channels["buttons"].values()]
    ids += [int(v) for v in channels["doors"].values()]
    ids += [int(v) for v in channels.get("barriers", {}).values()]
    ids += [int(v) for v in channels.get("bridges", {}).values()]
    ids += [int(v) for v in channels.get("walls", {}).values()]
    ids += [int(p.get("channel", -1)) for p in trial.get("platforms", [])]
    ch = max(ids) + 1 if ids else 0
    channels["requirements"][str(ch)] = int(req)
    for (bx, by) in button_cells:
        chchar = "R" if rng.random() < 0.35 else "B"
        set_cell(trial, bx, by, chchar)
        channels["buttons"][cell_key(bx, by)] = ch
    if kind in ("door", "barrier", "bridge", "wall"):
        if kind == "door":
            set_cell(trial, gx, gy, "D")
            channels["doors"][cell_key(gx, gy)] = ch
        elif kind == "barrier":
            channels.setdefault("barriers", {})
            set_cell(trial, gx, gy, "Y")
            channels["barriers"][cell_key(gx, gy)] = ch
        elif kind == "bridge":
            set_cell(trial, gx, gy, "H")
            channels["bridges"][cell_key(gx, gy)] = ch
        else:
            set_cell(trial, gx, gy, "I")
            channels["walls"][cell_key(gx, gy)] = ch
        sol2, ev2, m2 = light_solve(trial, require_cores=require_cores)
        gdbg = bool(os.environ.get("PROTO_GATE_DEBUG"))
        if sol2 is None:
            if gdbg: print("GATE fail unsolv", kind, gate, button_cells, flush=True)
            return False
        if m2["buttons"] != len(channels["buttons"]):
            if gdbg: print("GATE fail buttons", kind, gate, button_cells, m2["buttons"], len(channels["buttons"]), flush=True)
            return False
        if m2["doors"] != len(channels["doors"]):
            if gdbg: print("GATE fail doors", kind, gate, m2["doors"], len(channels["doors"]), flush=True)
            return False
        if m2.get("barriers", 0) != len(channels.get("barriers", {})):
            if gdbg: print("GATE fail barriers", kind, gate, m2.get("barriers", 0), len(channels.get("barriers", {})), flush=True)
            return False
        if m2.get("bridges", 0) != len(channels.get("bridges", {})):
            if gdbg: print("GATE fail bridges", kind, gate, m2.get("bridges", 0), len(channels.get("bridges", {})), flush=True)
            return False
        if m2.get("walls", 0) != len(channels.get("walls", {})):
            if gdbg: print("GATE fail walls", kind, gate, m2.get("walls", 0), len(channels.get("walls", {})), flush=True)
            return False
        if m2["platforms"] != len(trial.get("platforms", [])):
            if gdbg: print("GATE fail platforms", kind, gate, m2["platforms"], len(trial.get("platforms", [])), flush=True)
            return False
        level.clear()
        level.update(trial)
        return True
    used2 = used_cells(trial)
    target_pool = []
    for (x, y) in before_reach:
        if trial["grid"][y][x] != "." or (x, y) in used2 or (x, y) in button_cells or (x, y) == gate:
            continue
        if (x, y) in route_set:
            continue
        if 1 <= abs(x - gx) + abs(y - gy) <= 4:
            target_pool.append((x, y))
    if not target_pool:
        for y in range(1, ROWS - 1):
            for x in range(1, COLS - 1):
                if trial["grid"][y][x] != "." or (x, y) in used2 or (x, y) in button_cells or (x, y) == gate:
                    continue
                if (x, y) in route_set:
                    continue
                if 1 <= abs(x - gx) + abs(y - gy) <= 4:
                    target_pool.append((x, y))
    if not target_pool:
        return False
    rng.shuffle(target_pool)
    for (tx, ty) in target_pool[:2]:
        t2 = copy.deepcopy(trial)
        t2.setdefault("platforms", []).append({
            "x": gx, "y": gy, "to_x": tx, "to_y": ty, "channel": ch,
            "kind": platform_kind})
        sol2, ev2, m2 = light_solve(t2, require_cores=require_cores)
        if sol2 is None:
            continue
        if not _counts_ok(t2, m2):
            continue
        level.clear()
        level.update(t2)
        return True
    return False


def try_add_combo_gate(level, rng, req, corridor_cells, require_cores=False,
                       platform_kind="platform"):
    """One channel opens both a door and a platform (two mechanics, one lock)."""
    sol, ev, base_m = light_solve(level, require_cores=require_cores)
    if sol is None:
        return False
    route_set = set(ev["visited"])
    used = used_cells(level)
    cand = [c for c in corridor_cells
            if c in route_set and level["grid"][c[1]][c[0]] == "." and c not in used]
    if len(cand) < 2:
        return False
    rng.shuffle(cand)
    gate1 = cand[0]
    gate2 = cand[1]
    trial_block = copy.deepcopy(level)
    set_cell(trial_block, gate1[0], gate1[1], "#")
    set_cell(trial_block, gate2[0], gate2[1], "#")
    P = (level["player_start"]["x"], level["player_start"]["y"])
    before_reach = physical_component(trial_block, P, through_portals=True, block_doors=True)
    floor_reach = [c for c in before_reach
                   if level["grid"][c[1]][c[0]] == "." and c not in used
                   and c not in (gate1, gate2)
                   and c != (level["player_start"]["x"], level["player_start"]["y"])
                   and c != (level["exit"]["x"], level["exit"]["y"])]
    off = [c for c in floor_reach if c not in route_set]
    on = [c for c in floor_reach if c in route_set]
    sup_off = [c for c in off if c[1] + 1 < ROWS and level["grid"][c[1] + 1][c[0]] == "#"]
    sup_on = [c for c in on if c[1] + 1 < ROWS and level["grid"][c[1] + 1][c[0]] == "#"]
    if sup_off:
        off = sup_off + [c for c in off if c not in sup_off]
    if sup_on:
        on = sup_on + [c for c in on if c not in sup_on]
    rng.shuffle(off)
    rng.shuffle(on)
    button_cells = off[:req] + on[:max(0, req - len(off))]
    if len(button_cells) < req:
        return False
    trial = copy.deepcopy(level)
    channels = trial.setdefault("channels", {"buttons": {}, "doors": {}, "requirements": {}})
    channels.setdefault("buttons", {})
    channels.setdefault("doors", {})
    channels.setdefault("barriers", {})
    channels.setdefault("bridges", {})
    channels.setdefault("requirements", {})
    ids = [int(v) for v in channels["buttons"].values()]
    ids += [int(v) for v in channels["doors"].values()]
    ids += [int(v) for v in channels["barriers"].values()]
    ids += [int(v) for v in channels["bridges"].values()]
    ids += [int(p.get("channel", -1)) for p in trial.get("platforms", [])]
    ch = max(ids) + 1 if ids else 0
    channels["requirements"][str(ch)] = int(req)
    for (bx, by) in button_cells:
        chchar = "R" if rng.random() < 0.35 else "B"
        set_cell(trial, bx, by, chchar)
        channels["buttons"][cell_key(bx, by)] = ch
    set_cell(trial, gate1[0], gate1[1], "D")
    channels["doors"][cell_key(gate1[0], gate1[1])] = ch
    used2 = used_cells(trial)
    target_pool = []
    for (x, y) in before_reach:
        if trial["grid"][y][x] != "." or (x, y) in used2 or (x, y) in button_cells:
            continue
        if (x, y) in route_set:
            continue
        if 1 <= abs(x - gate2[0]) + abs(y - gate2[1]) <= 4:
            target_pool.append((x, y))
    if not target_pool:
        for y in range(1, ROWS - 1):
            for x in range(1, COLS - 1):
                if trial["grid"][y][x] != "." or (x, y) in used2 or (x, y) in button_cells:
                    continue
                if (x, y) in route_set:
                    continue
                if 1 <= abs(x - gate2[0]) + abs(y - gate2[1]) <= 4:
                    target_pool.append((x, y))
    if not target_pool:
        return False
    rng.shuffle(target_pool)
    for (tx, ty) in target_pool[:2]:
        t2 = copy.deepcopy(trial)
        t2.setdefault("platforms", []).append({
            "x": gate2[0], "y": gate2[1], "to_x": tx, "to_y": ty, "channel": ch,
            "kind": platform_kind})
        sol2, ev2, m2 = light_solve(t2, require_cores=require_cores)
        if sol2 is None:
            continue
        if not _counts_ok(t2, m2):
            continue
        level.clear()
        level.update(t2)
        return True
    return False


def try_add_breakable(level, rng, corridor_cells, require_cores=False, route_set=None):
    """Place a breakable X on a corridor bridge cell of the current route.

    X is passable exactly like floor, so the optimal action sequence does not
    change; because the cell is on a corridor (a bridge of the room tree) every
    solution must cross it, which makes the breakable mandatory.
    """
    if route_set is None:
        sol, ev, m = light_solve(level, require_cores=require_cores)
        if sol is None:
            return False
        route_set = set(ev["visited"])
    used = used_cells(level)
    cand = [c for c in corridor_cells
            if c in route_set and level["grid"][c[1]][c[0]] == "." and c not in used]
    if not cand:
        return False
    rng.shuffle(cand)
    cell = cand[0]
    set_cell(level, cell[0], cell[1], "X")
    return True


def _counts_ok(trial, m2):
    ch = trial.get("channels", {})
    if m2["buttons"] != len(ch.get("buttons", {})):
        return False
    if m2["doors"] != len(ch.get("doors", {})):
        return False
    if m2.get("barriers", 0) != len(ch.get("barriers", {})):
        return False
    if m2.get("bridges", 0) != len(ch.get("bridges", {})):
        return False
    if m2.get("walls", 0) != len(ch.get("walls", {})):
        return False
    if m2["platforms"] != len(trial.get("platforms", [])):
        return False
    if m2.get("belts", 0) != count_char(trial, BELT_CHARS):
        return False
    if m2.get("fragiles", 0) != count_char(trial, "F"):
        return False
    if m2.get("breakables", 0) != count_char(trial, "X"):
        return False
    if count_char(trial, "Tt") == 2 and m2.get("portals", 0) < 1:
        return False
    if m2.get("magnets", 0) != count_char(trial, "MN"):
        return False
    if m2.get("slides", 0) != count_char(trial, "S"):
        return False
    if m2.get("gravity_zones", 0) != count_char(trial, "G"):
        return False
    if m2.get("crates", 0) != (1 if count_char(trial, PUSH_CRATE_CHAR) else 0):
        return False
    if m2.get("lasers", 0) != count_char(trial, LASER_EMITTER_CHAR):
        return False
    if m2.get("energy_balls", 0) != count_char(trial, ORB_EMITTER_CHAR):
        return False
    if m2.get("mirrors", 0) != count_char(trial, MIRROR_CHAR):
        return False
    if m2.get("drones", 0) != count_char(trial, TURRET_CHAR):
        return False
    if m2.get("viscous", 0) != count_char(trial, VISCOUS_CHAR):
        return False
    if m2.get("walls", 0) != count_char(trial, WALL_SEGMENT_CHAR):
        return False
    grid = trial.get("grid", [])
    mc = trial.get("magnet_channels", {})
    ms_expected = 0
    if isinstance(mc, dict):
        for key in mc:
            try:
                x, y = (int(v) for v in str(key).split(","))
            except Exception:
                continue
            if 0 <= x < COLS and 0 <= y < ROWS and grid[y][x] in MAGNET_CHARS:
                ms_expected += 1
    if m2.get("magnet_switches", 0) != ms_expected:
        return False
    modes = ch.get("modes", {}) if isinstance(ch, dict) else {}
    reqs = ch.get("requirements", {}) if isinstance(ch, dict) else {}
    btn_counts = {}
    if isinstance(ch, dict) and isinstance(ch.get("buttons"), dict):
        for val in ch["buttons"].values():
            try:
                cid = int(val)
            except Exception:
                continue
            btn_counts[cid] = btn_counts.get(cid, 0) + 1
    logic_expected = 0
    for cid, cnt in btn_counts.items():
        if cnt < 2:
            continue
        mode = str(modes.get(str(cid), modes.get(cid, ""))).lower()
        try:
            need = int(reqs.get(str(cid), reqs.get(cid, 1)))
        except Exception:
            need = 1
        if mode in ("or", "and") or need >= 2:
            logic_expected += 1
    if m2.get("logic_gates", 0) != logic_expected:
        return False
    return True


def try_add_bridge(level, rng, req, corridor_cells, require_cores=False):
    """Add a channel-gated hard-light bridge H across a corridor cell."""
    return try_add_gate(level, rng, "bridge", req, corridor_cells,
                        require_cores=require_cores)


def try_add_fragile(level, rng, require_cores=False, base=None):
    """Replace a wall support on the route with a collapsing fragile tile F."""
    if base is not None:
        sol, ev, _base_m = base
    else:
        sol, ev, _base_m = light_solve(level, require_cores=require_cores)
    if sol is None:
        return False
    used = used_cells(level)
    cand = []
    seen = set()
    for (cx, cy, sx, sy, _g) in ev.get("supports", ()):
        key = (cx, cy, sx, sy)
        if key in seen:
            continue
        seen.add(key)
        if level["grid"][sy][sx] != "#" or level["grid"][cy][cx] != ".":
            continue
        if (cx, cy) in used or (sx, sy) in used:
            continue
        cand.append((cx, cy, sx, sy))
    rng.shuffle(cand)
    for (_cx, _cy, sx, sy) in cand[:10]:
        trial = copy.deepcopy(level)
        set_cell(trial, sx, sy, "F")
        sol2, ev2, m2 = light_solve(trial, require_cores=require_cores)
        if sol2 is None or not _counts_ok(trial, m2):
            continue
        no_frag = _mutate_grid(trial, {"F": "."})
        sol_nf = solve(no_frag, max_states=30000, require_cores=require_cores)
        if sol_nf is not None and len(sol_nf) <= len(sol2):
            continue
        level.clear()
        level.update(trial)
        return True
    return False


def _route_move_candidates(ev, sol):
    """Rest cells first reached before a tangential move, with the move vector."""
    rests = ev.get("rests", [])
    out = []
    seen = set()
    for i, act in enumerate(sol):
        if i >= len(rests):
            break
        x, y, g = rests[i]
        if act.startswith("M:") and (x, y) not in seen:
            label = act[2:]
            sgn = 1 if label == "right" else -1
            tx, ty = level_tangent_right(g)
            out.append((x, y, g, tx * sgn, ty * sgn))
        seen.add((x, y))
    return out


def try_add_belt(level, rng, require_cores=False, base=None):
    """Place a conveyor/flow tile on the route so it is used and saves actions."""
    if base is not None:
        sol, ev, _base_m = base
    else:
        sol, ev, _base_m = light_solve(level, require_cores=require_cores)
    if sol is None:
        return False
    used = used_cells(level)
    P = (level["player_start"]["x"], level["player_start"]["y"])
    E = (level["exit"]["x"], level["exit"]["y"])
    vec_to_char = {v: k for k, v in BELT_DIRS.items()}
    expected = count_char(level, BELT_CHARS) + 1
    cands = []
    for (x, y, _g, wx, wy) in _route_move_candidates(ev, sol):
        if level["grid"][y][x] != "." or (x, y) in used or (x, y) in (P, E):
            continue
        ch = vec_to_char.get((wx, wy))
        if ch is not None:
            cands.append((x, y, ch))
    rng.shuffle(cands)
    for (x, y, ch) in cands[:12]:
        trial = copy.deepcopy(level)
        set_cell(trial, x, y, ch)
        sol2, ev2, m2 = light_solve(trial, require_cores=require_cores)
        if sol2 is None or not _counts_ok(trial, m2) or m2.get("belts", 0) != expected:
            continue
        if len(sol2) >= len(sol):
            continue
        level.clear()
        level.update(trial)
        return True
    return False


def _ensure_channels(trial):
    channels = trial.setdefault("channels", {"buttons": {}, "doors": {}, "requirements": {}})
    for key in ("buttons", "doors", "barriers", "bridges", "portals",
                "requirements", "receivers", "turrets", "walls", "modes"):
        channels.setdefault(key, {})
    return channels


def _next_channel(trial):
    channels = _ensure_channels(trial)
    ids = []
    for bucket in ("buttons", "doors", "barriers", "bridges", "portals",
                   "receivers", "turrets", "walls"):
        for v in channels.get(bucket, {}).values():
            try:
                ids.append(int(v))
            except Exception:
                pass
    for k in channels.get("requirements", {}).keys():
        try:
            ids.append(int(k))
        except Exception:
            pass
    for p in trial.get("platforms", []):
        try:
            ids.append(int(p.get("channel", -1)))
        except Exception:
            pass
    return (max(ids) + 1) if ids else 0


def _portal_cell_pair(grid):
    cells = {"T": None, "t": None}
    for y in range(ROWS):
        for x in range(COLS):
            if grid[y][x] in cells:
                cells[grid[y][x]] = (x, y)
    if cells["T"] is not None and cells["t"] is not None:
        return cells["T"], cells["t"]
    return None


def try_add_switchable_portal(level, rng, corridor_cells, require_cores=False, base=None):
    """Gate the mandatory portal pair behind a channel/lever."""
    pair = _portal_cell_pair(level["grid"])
    if pair is None:
        return False
    channels0 = level.get("channels", {})
    if isinstance(channels0, dict) and channels0.get("portals"):
        return False
    if base is not None:
        sol, ev, _m = base
    else:
        sol, ev, _m = light_solve(level, require_cores=require_cores)
    if sol is None or ev.get("portals", 0) < 1:
        return False
    used = used_cells(level)
    route_set = set(ev["visited"])
    P = (level["player_start"]["x"], level["player_start"]["y"])
    E = (level["exit"]["x"], level["exit"]["y"])
    compA = physical_component(level, P, through_portals=False, block_doors=True)
    order = list(dict.fromkeys(ev["order"]))
    off = [c for c in compA if c not in route_set and level["grid"][c[1]][c[0]] == "."
           and c not in used and c not in (P, E)]
    on = [c for c in order if c in compA and level["grid"][c[1]][c[0]] == "."
          and c not in used and c not in (P, E)]
    rng.shuffle(off)
    candidates = off[:12] + on[:12]
    for cell in candidates:
        trial = copy.deepcopy(level)
        channels = _ensure_channels(trial)
        ch = _next_channel(trial)
        T, tc = pair
        channels["portals"][cell_key(T[0], T[1])] = ch
        channels["portals"][cell_key(tc[0], tc[1])] = ch
        channels["buttons"][cell_key(cell[0], cell[1])] = ch
        channels["requirements"][str(ch)] = 1
        set_cell(trial, cell[0], cell[1], "R" if rng.random() < 0.65 else "B")
        sol2, ev2, m2 = light_solve(trial, require_cores=require_cores)
        if sol2 is None or ev2.get("portals", 0) < 1 or not _counts_ok(trial, m2):
            continue
        if m2.get("portals", 0) < 1:
            continue
        level.clear()
        level.update(trial)
        return True
    return False


def try_add_magnet(level, rng, require_cores=False, base=None):
    """Place a magnetic attract/repel field cell on the route so it saves a move."""
    if base is not None:
        sol, ev, _m = base
    else:
        sol, ev, _m = light_solve(level, require_cores=require_cores)
    if sol is None:
        return False
    used = used_cells(level)
    P = (level["player_start"]["x"], level["player_start"]["y"])
    E = (level["exit"]["x"], level["exit"]["y"])
    cands = []
    for (x, y, _g, wx, wy) in _route_move_candidates(ev, sol):
        if level["grid"][y][x] != "." or (x, y) in used or (x, y) in (P, E):
            continue
        cands.append((x, y, wx, wy))
    rng.shuffle(cands)
    names = {v: k for k, v in DIRS.items()}
    expected = count_char(level, MAGNET_CHARS) + 1
    for (x, y, wx, wy) in cands[:12]:
        ch = "M" if rng.random() < 0.5 else "N"
        field_vec = (wx, wy) if ch == "M" else (-wx, -wy)
        fdir = names.get(field_vec)
        if fdir is None:
            continue
        trial = copy.deepcopy(level)
        set_cell(trial, x, y, ch)
        mf = dict(trial.get("magnetic_fields", {}) or {})
        mf[cell_key(x, y)] = fdir
        trial["magnetic_fields"] = mf
        sol2, ev2, m2 = light_solve(trial, require_cores=require_cores)
        if sol2 is None or not _counts_ok(trial, m2) or m2.get("magnets", 0) != expected:
            continue
        if len(sol2) >= len(sol):
            continue
        level.clear()
        level.update(trial)
        return True
    return False


def level_tangent_right(gname):
    dx, dy = DIRS[gname]
    return (dy, -dx)


def try_add_gravity_zone(level, rng, require_cores=False, base=None):
    """Place a gravity-override zone on a rest cell before a swipe so the
    zone replaces that swipe and is mandatory."""
    if base is not None:
        sol, ev, _m = base
    else:
        sol, ev, _m = light_solve(level, require_cores=require_cores)
    if sol is None:
        return False
    used = used_cells(level)
    P = (level["player_start"]["x"], level["player_start"]["y"])
    E = (level["exit"]["x"], level["exit"]["y"])
    rests = ev.get("rests", [])
    cands = []
    seen = set()
    for i, act in enumerate(sol):
        if i >= len(rests):
            break
        x, y, _g = rests[i]
        if act.startswith("S:"):
            d = act[2:]
            if d in DIRS and (x, y) not in seen:
                if level["grid"][y][x] == "." and (x, y) not in used and (x, y) not in (P, E):
                    cands.append((x, y, d))
        seen.add((x, y))
    rng.shuffle(cands)
    expected = count_char(level, "G") + 1
    for (x, y, d) in cands[:12]:
        trial = copy.deepcopy(level)
        set_cell(trial, x, y, "G")
        gz = dict(trial.get("gravity_zones", {}) or {})
        gz[cell_key(x, y)] = d
        trial["gravity_zones"] = gz
        sol2, ev2, m2 = light_solve(trial, require_cores=require_cores)
        if sol2 is None or not _counts_ok(trial, m2) or m2.get("gravity_zones", 0) != expected:
            continue
        if len(sol2) >= len(sol):
            continue
        level.clear()
        level.update(trial)
        return True
    return False


def try_add_slide(level, rng, require_cores=False, base=None):
    """Place a frictionless slide zone on the destination cell of a move so the
    robot continues for free along the same axis."""
    if base is not None:
        sol, ev, _m = base
    else:
        sol, ev, _m = light_solve(level, require_cores=require_cores)
    if sol is None:
        return False
    used = used_cells(level)
    P = (level["player_start"]["x"], level["player_start"]["y"])
    E = (level["exit"]["x"], level["exit"]["y"])
    rests = ev.get("rests", [])
    cands = []
    for i in range(len(sol) - 1):
        act, act2 = sol[i], sol[i + 1]
        if not (act.startswith("M:") and act2.startswith("M:")):
            continue
        if act[2:] != act2[2:] or i >= len(rests):
            continue
        x, y, g = rests[i]
        sgn = 1 if act[2:] == "right" else -1
        tx, ty = level_tangent_right(g)
        tx2, ty2 = x + tx * sgn, y + ty * sgn
        if not (0 <= tx2 < COLS and 0 <= ty2 < ROWS):
            continue
        if level["grid"][ty2][tx2] != "." or (tx2, ty2) in used or (tx2, ty2) in (P, E):
            continue
        cands.append((tx2, ty2))
    rng.shuffle(cands)
    dbg = bool(os.environ.get("PROTO_SLIDE_DEBUG"))
    expected = count_char(level, "S") + 1
    for (x, y) in cands[:12]:
        trial = copy.deepcopy(level)
        set_cell(trial, x, y, "S")
        sol2, ev2, m2 = light_solve(trial, require_cores=require_cores)
        if sol2 is None or not _counts_ok(trial, m2) or m2.get("slides", 0) != expected:
            if dbg: print("SLIDE fail", x,y,"sol",None if sol2 is None else len(sol2),"slides",None if m2 is None else m2.get("slides"),"counts",None if m2 is None else _counts_ok(trial,m2),"base",len(sol),flush=True)
            continue
        if len(sol2) >= len(sol):
            if dbg: print("SLIDE not shorter",x,y,len(sol2),len(sol),flush=True)
            continue
        if dbg: print("SLIDE ok",x,y,len(sol2),len(sol),flush=True)
        level.clear()
        level.update(trial)
        return True
    if dbg: print("SLIDE fail none",len(cands),flush=True)
    return False


def try_add_crate_puzzle(level, rng, require_cores=False, crate_kind="normal",
                         base=None):
    """Convert one existing channel button into a crate-only pressure plate K
    and place a pushable crate c next to it: push crate -> K -> existing lock.

    Keeps the channel graph identical (same button count/channel/door) so depth
    bands stay balanced while the crate interaction is mandatory.
    """
    if base is not None:
        sol, ev, _m = base
    else:
        sol, ev, _m = light_solve(level, require_cores=require_cores)
    if sol is None:
        return False
    used = used_cells(level)
    route_set = set(ev["visited"])
    P = (level["player_start"]["x"], level["player_start"]["y"])
    E = (level["exit"]["x"], level["exit"]["y"])
    channels0 = level.get("channels", {}) if isinstance(level.get("channels"), dict) else {}
    btn_ch = channels0.get("buttons", {}) if isinstance(channels0.get("buttons"), dict) else {}
    grid = level["grid"]
    button_cells = [(x, y) for y in range(ROWS) for x in range(COLS) if grid[y][x] in ("B", "R")]
    rng.shuffle(button_cells)
    cands = []
    for (kx, ky) in button_cells:
        if cell_key(kx, ky) not in btn_ch:
            continue
        # K must sit on a solid floor lane so a pushed crate can rest on it.
        if ky + 1 >= ROWS or grid[ky + 1][kx] != "#":
            continue
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            cx, cy = kx + dx, ky + dy
            sx, sy = kx + dx * 2, ky + dy * 2
            if not (1 <= cx < COLS - 1 and 1 <= sy < ROWS - 1):
                continue
            if not (1 <= sx < COLS - 1 and 1 <= cy < ROWS - 1):
                continue
            if grid[cy][cx] != "." or grid[sy][sx] != ".":
                continue
            if (cx, cy) in used or (sx, sy) in used:
                continue
            if (cx, cy) in (P, E) or (sx, sy) in (P, E):
                continue
            # Crate settles down along initial gravity, so both its start and
            # the crate-only plate need solid floor support underneath.
            if grid[cy + 1][cx] != "#" or grid[sy + 1][sx] != "#":
                continue
            off_c = (cx, cy) not in route_set and (sx, sy) not in route_set
            cands.append((0 if off_c else 1, kx, ky, cx, cy))
    # Keep off-route candidates first but shuffle inside groups.
    off = [c for c in cands if c[0] == 0]
    on = [c for c in cands if c[0] == 1]
    rng.shuffle(off)
    rng.shuffle(on)
    ordered = off[:5] + on[:3]
    dbg = bool(os.environ.get("PROTO_CRATE_DEBUG"))
    for _rank, kx, ky, cx, cy in ordered:
        trial = copy.deepcopy(level)
        ch_map = trial.setdefault("channels", {})
        ch_map.setdefault("buttons", {})
        ch = int(btn_ch[cell_key(kx, ky)])
        set_cell(trial, kx, ky, "K")
        set_cell(trial, cx, cy, PUSH_CRATE_CHAR)
        trial["push_crate_kind"] = crate_kind
        sol2, ev2, m2 = light_solve(trial, require_cores=require_cores)
        if sol2 is None or m2.get("crates", 0) != 1:
            if dbg: print("CRATE fail sol/crates", kx,ky,cx,cy,sol2 is None, None if m2 is None else m2.get("crates"), flush=True)
            continue
        if not _counts_ok(trial, m2):
            if dbg: print("CRATE fail counts", kx,ky,cx,cy,{k:m2.get(k) for k in ('buttons','doors','barriers','bridges','platforms','breakables','belts','fragiles','magnets','slides','gravity_zones','crates')}, len(trial.get('channels',{}).get('buttons',{})), flush=True)
            continue
        if (kx, ky) not in ev2.get("buttons", {}):
            if dbg: print("CRATE fail K not pressed", kx,ky,cx,cy, sol2, flush=True)
            continue
        if dbg: print("CRATE ok", kx,ky,cx,cy, sol2, flush=True)
        level.clear()
        level.update(trial)
        return True
    if dbg: print("CRATE fail none ordered", len(ordered), len(cands), flush=True)
    return False


def try_add_crate_gate(level, rng, corridor_cells, require_cores=False,
                       crate_kind="normal"):
    """Add a crate->heavy plate->door lock: push a crate one cell off-route
    onto a crate-only pressure plate K to open a new corridor door D."""
    sol, ev, _m = light_solve(level, require_cores=require_cores)
    if sol is None:
        return False
    used = used_cells(level)
    route_set = set(ev["visited"])
    P = (level["player_start"]["x"], level["player_start"]["y"])
    E = (level["exit"]["x"], level["exit"]["y"])
    order = list(dict.fromkeys(ev["order"]))
    order_idx = {c: i for i, c in enumerate(order)}
    gates = [c for c in corridor_cells
             if c in route_set and level["grid"][c[1]][c[0]] == "." and c not in used
             and c not in (P, E)]
    rng.shuffle(gates)
    gates = gates[:6]
    if not gates:
        return False
    triples = []
    for c in order:
        if c not in route_set or level["grid"][c[1]][c[0]] != "." or c in used or c in (P, E):
            continue
        cx, cy = c
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            stand = (cx - dx, cy - dy)
            plate = (cx + dx, cy + dy)
            if stand not in route_set:
                continue
            if not (0 <= stand[0] < COLS and 0 <= stand[1] < ROWS):
                continue
            if not (0 <= plate[0] < COLS and 0 <= plate[1] < ROWS):
                continue
            if level["grid"][stand[1]][stand[0]] != ".":
                continue
            if level["grid"][plate[1]][plate[0]] != ".":
                continue
            if plate in used or plate in route_set or plate in (P, E):
                continue
            if order_idx.get(stand, 999999) > order_idx.get(c, 999999):
                continue
            triples.append((c, stand, plate))
    rng.shuffle(triples)
    attempts = 0
    for (c, stand, plate) in triples[:36]:
        c_order = order_idx.get(c, 0)
        for gate in gates:
            if gate in (c, stand, plate):
                continue
            if order_idx.get(gate, 999999) <= c_order:
                continue
            attempts += 1
            if attempts > 48:
                return False
            trial = copy.deepcopy(level)
            channels = _ensure_channels(trial)
            ch = _next_channel(trial)
            set_cell(trial, c[0], c[1], PUSH_CRATE_CHAR)
            set_cell(trial, plate[0], plate[1], "K")
            channels["buttons"][cell_key(plate[0], plate[1])] = ch
            set_cell(trial, gate[0], gate[1], "D")
            channels["doors"][cell_key(gate[0], gate[1])] = ch
            channels["requirements"][str(ch)] = 1
            trial["push_crate_kind"] = crate_kind
            sol2, ev2, m2 = light_solve(trial, require_cores=require_cores)
            if sol2 is None or not _counts_ok(trial, m2) or m2.get("crates", 0) != 1:
                continue
            if (plate[0], plate[1]) not in ev2.get("buttons", {}):
                continue
            no_crate = _mutate_grid(trial, {PUSH_CRATE_CHAR: "."})
            if solve(no_crate, max_states=50000, require_cores=require_cores) is not None:
                continue
            level.clear()
            level.update(trial)
            return True
    return False


def add_shortcut_hazards(level, rng, need_min, require_cores, max_rounds=32,
                         hazard_chars="^LV"):
    """Wall off real shortcuts with hazards: open a straight 2-4 tile tunnel
    between two route cells and let the solver confirm that opening it makes
    the optimal solution strictly shorter. The hazard cells then block that
    shortcut, so placing hazards is mandatory rather than decorative."""
    sol, ev, m = light_solve(level, require_cores=require_cores)
    if sol is None:
        return False, 0
    base_actions = len(sol)
    route_cells = list(dict.fromkeys(ev["order"]))
    g = grid_lists(level)
    hchars = hazard_chars if hazard_chars else "^LV"
    pair_cands = []

    def add_wall_tunnel(i, j, mids):
        if not mids or len(mids) > 7 or len(set(mids)) != len(mids):
            return
        if any(not (1 <= x < COLS - 1 and 1 <= y < ROWS - 1) for x, y in mids):
            return
        if any(g[y][x] != "#" for x, y in mids):
            return
        saving = (j - i) - (len(mids) + 1)
        if saving > 0:
            pair_cands.append((saving, i, j, mids))

    for i in range(len(route_cells)):
        a = route_cells[i]
        for j in range(i + 2, len(route_cells)):
            b = route_cells[j]
            dx, dy = b[0] - a[0], b[1] - a[1]
            man = abs(dx) + abs(dy)
            if dx == 0 and 2 <= man <= 4:
                ylo, yhi = sorted((a[1], b[1]))
                add_wall_tunnel(i, j, [(a[0], y) for y in range(ylo + 1, yhi)])
                continue
            if dy == 0 and 2 <= man <= 4:
                xlo, xhi = sorted((a[0], b[0]))
                add_wall_tunnel(i, j, [(x, a[1]) for x in range(xlo + 1, xhi)])
                continue
            # L-shaped wall tunnels between nearby non-aligned route cells:
            # both legs are opened for the shortcut test, then filled with
            # hazards, so the hazards guard a genuinely shorter route.
            if dx == 0 or dy == 0 or man > 8:
                continue
            for corner in ((b[0], a[1]), (a[0], b[1])):
                if corner in (a, b):
                    continue
                mids = []
                x0, y0 = a
                x1, y1 = corner
                if x0 != x1:
                    step = 1 if x1 > x0 else -1
                    mids.extend((x, y0) for x in range(x0 + step, x1 + step, step))
                if y0 != y1:
                    step = 1 if y1 > y0 else -1
                    mids.extend((x1, y) for y in range(y0 + step, y1 + step, step))
                x0, y0 = corner
                x1, y1 = b
                if x0 != x1:
                    step = 1 if x1 > x0 else -1
                    mids.extend((x, y0) for x in range(x0 + step, x1, step))
                if y0 != y1:
                    step = 1 if y1 > y0 else -1
                    mids.extend((x1, y) for y in range(y0 + step, y1, step))
                add_wall_tunnel(i, j, mids)
    pair_cands.sort(key=lambda t: (-t[0], t[1], t[2]))
    if pair_cands:
        top = pair_cands[:max(4, max_rounds // 2)]
        paired = [c for c in pair_cands if c not in top]
        rng.shuffle(paired)
        pair_cands = top + paired
    haz_added = 0
    placed = set()
    tested = 0
    for saving, i, j, mids in pair_cands:
        if haz_added >= need_min or tested >= max_rounds:
            break
        if any(c in placed for c in mids):
            continue
        gg2 = grid_lists(level)
        for (x, y) in mids:
            gg2[y][x] = "."
        mod = dict(level)
        mod["grid"] = grid_strings(gg2)
        sol_open = solve(mod, max_states=40000, require_cores=require_cores)
        tested += 1
        if sol_open is not None and len(sol_open) < base_actions:
            for k, (x, y) in enumerate(mids):
                g[y][x] = hchars[(haz_added + k) % len(hchars)]
                placed.add((x, y))
            haz_added = len(placed)
    hdbg = bool(os.environ.get("PROTO_HAZ_DEBUG"))
    if haz_added < need_min:
        if hdbg:
            print("HAZ fail need", need_min, "added", haz_added,
                  "pairs", len(pair_cands), "tested", tested,
                  "base", base_actions, flush=True)
        return False, haz_added
    if hdbg:
        print("HAZ ok added", haz_added, "pairs", len(pair_cands),
              "tested", tested, "base", base_actions, flush=True)
    set_grid(level, g)
    return True, haz_added


def _parse_cell_key(key):
    try:
        x, y = (int(v) for v in str(key).split(","))
        return (x, y)
    except Exception:
        return None


def _wall_cell_ok(grid, used, x, y, avoid):
    if not (1 <= x < COLS - 1 and 1 <= y < ROWS - 1):
        return False
    return grid[y][x] == "#" and (x, y) not in used and (x, y) not in avoid


def _beam_floor_ok(grid, used, route_set, corridor_cells, x, y, avoid):
    if not (0 <= x < COLS and 0 <= y < ROWS):
        return False
    if grid[y][x] != ".":
        return False
    return ((x, y) not in used and (x, y) not in route_set
            and (x, y) not in corridor_cells and (x, y) not in avoid)


def _beam_gate_candidates(level, ev, used, corridor_cells):
    grid = level["grid"]
    route_set = set(ev["visited"])
    P = (level["player_start"]["x"], level["player_start"]["y"])
    E = (level["exit"]["x"], level["exit"]["y"])
    gates = [c for c in corridor_cells
             if c in route_set and grid[c[1]][c[0]] == "."
             and c not in used and c not in (P, E)]
    return gates, route_set, P, E


def try_add_laser_gate(level, rng, corridor_cells, require_cores=False, base=None,
                       use_mirror=False, gate_char=None):
    """Add a laser/mirror emitter + receiver powering a corridor door/barrier."""
    if base is not None:
        sol, ev, _m = base
    else:
        sol, ev, _m = light_solve(level, require_cores=require_cores)
    if sol is None:
        return False
    used = used_cells(level)
    grid = level["grid"]
    expected_lasers = count_char(level, LASER_EMITTER_CHAR) + 1
    expected_mirrors = count_char(level, MIRROR_CHAR)
    gates, route_set, P, E = _beam_gate_candidates(level, ev, used, corridor_cells)
    if not gates:
        return False
    rng.shuffle(gates)
    dir_items = list(DIRS.items())
    for gate in gates[:4]:
        avoid = {gate, P, E}
        placements = []

        def floor_ok(x, y):
            return _beam_floor_ok(grid, used, route_set, corridor_cells, x, y, avoid)

        walls = [(x, y) for y in range(1, ROWS - 1) for x in range(1, COLS - 1)
                 if grid[y][x] == "#" and (x, y) not in used and (x, y) not in avoid]
        rng.shuffle(walls)
        dirs = list(dir_items)
        rng.shuffle(dirs)
        for (ex, ey) in walls[:90]:
            for dname, (dx, dy) in dirs:
                # Straight beam to a wall receiver.
                path = []
                x, y = ex, ey
                for _step in range(1, 6):
                    nx, ny = x + dx, y + dy
                    if not (1 <= nx < COLS - 1 and 1 <= ny < ROWS - 1):
                        break
                    ch = grid[ny][nx]
                    if ch == "." and floor_ok(nx, ny):
                        path.append((nx, ny))
                        x, y = nx, ny
                        continue
                    if ch == "#" and _wall_cell_ok(grid, used, nx, ny, avoid):
                        if 1 <= len(path) <= 4:
                            placements.append(((ex, ey), (nx, ny), dname, None, None,
                                               tuple(path)))
                    break
                if not use_mirror:
                    continue
                # Bent beam: emitter -> mirror -> receiver wall.
                seg = []
                x, y = ex, ey
                for _step in range(1, 6):
                    cx, cy = x + dx, y + dy
                    if not floor_ok(cx, cy):
                        break
                    seg.append((cx, cy))
                    x, y = cx, cy
                    for ndname, (ndx, ndy) in dirs:
                        if ndx * dx + ndy * dy != 0:
                            continue
                        path2 = []
                        mx, my = cx, cy
                        for _s2 in range(1, 6):
                            nx2, ny2 = mx + ndx, my + ndy
                            if not (1 <= nx2 < COLS - 1 and 1 <= ny2 < ROWS - 1):
                                break
                            ch2 = grid[ny2][nx2]
                            if ch2 == "." and floor_ok(nx2, ny2):
                                path2.append((nx2, ny2))
                                mx, my = nx2, ny2
                                continue
                            if ch2 == "#" and _wall_cell_ok(grid, used, nx2, ny2, avoid):
                                hazard = tuple(seg[:-1] + path2)
                                if len(hazard) >= 1:
                                    orient = "/" if _reflect_dir(dx, dy, "/") == (ndx, ndy) else "\\"
                                    placements.append(((ex, ey), (nx2, ny2), dname,
                                                       (cx, cy), orient, hazard))
                            break
        if not placements:
            continue
        rng.shuffle(placements)
        if use_mirror:
            placements.sort(key=lambda p: 0 if p[3] is not None else 1)
        for E_cell, R_cell, dname, mcell, orient, _haz in placements[:12]:
            trial = copy.deepcopy(level)
            channels = _ensure_channels(trial)
            ch = _next_channel(trial)
            gch = gate_char if gate_char in ("D", "Y") else ("D" if rng.random() < 0.5 else "Y")
            set_cell(trial, gate[0], gate[1], gch)
            if gch == "D":
                channels["doors"][cell_key(gate[0], gate[1])] = ch
            else:
                channels["barriers"][cell_key(gate[0], gate[1])] = ch
            channels["requirements"][str(ch)] = 1
            set_cell(trial, E_cell[0], E_cell[1], LASER_EMITTER_CHAR)
            emap = dict(trial.get("laser_emitters", {}) or {})
            emap[cell_key(E_cell[0], E_cell[1])] = dname
            trial["laser_emitters"] = emap
            set_cell(trial, R_cell[0], R_cell[1], RECEIVER_CHAR)
            channels["receivers"][cell_key(R_cell[0], R_cell[1])] = ch
            if mcell is not None:
                set_cell(trial, mcell[0], mcell[1], MIRROR_CHAR)
                mmap = dict(trial.get("mirrors", {}) or {})
                mmap[cell_key(mcell[0], mcell[1])] = orient
                trial["mirrors"] = mmap
            sol2, ev2, m2 = light_solve(trial, require_cores=require_cores)
            if sol2 is None or not _counts_ok(trial, m2):
                continue
            if m2.get("lasers", 0) != expected_lasers:
                continue
            if mcell is not None and m2.get("mirrors", 0) != expected_mirrors + 1:
                continue
            level.clear()
            level.update(trial)
            return True
    return False


def try_add_energy_ball_gate(level, rng, corridor_cells, require_cores=False, base=None,
                             gate_char=None):
    """Add a bouncing plasma-orbit emitter and receiver powering a corridor lock."""
    if base is not None:
        sol, ev, _m = base
    else:
        sol, ev, _m = light_solve(level, require_cores=require_cores)
    if sol is None:
        return False
    used = used_cells(level)
    grid = level["grid"]
    expected_orbs = count_char(level, ORB_EMITTER_CHAR) + 1
    gates, route_set, P, E = _beam_gate_candidates(level, ev, used, corridor_cells)
    if not gates:
        return False
    rng.shuffle(gates)
    dir_items = list(DIRS.items())
    for gate in gates[:4]:
        avoid = {gate, P, E}
        placements = []

        def floor_ok(x, y):
            return _beam_floor_ok(grid, used, route_set, corridor_cells, x, y, avoid)

        floors = [(x, y) for y in range(1, ROWS - 1) for x in range(1, COLS - 1)
                  if floor_ok(x, y)]
        rng.shuffle(floors)
        dirs = list(dir_items)
        rng.shuffle(dirs)
        for (ex, ey) in floors[:100]:
            for dname, (dx, dy) in dirs:
                bx, by = ex - dx, ey - dy
                if not _wall_cell_ok(grid, used, bx, by, avoid):
                    continue
                path = []
                x, y = ex, ey
                for _step in range(1, 6):
                    nx, ny = x + dx, y + dy
                    if not (1 <= nx < COLS - 1 and 1 <= ny < ROWS - 1):
                        break
                    ch = grid[ny][nx]
                    if ch == "#" and _wall_cell_ok(grid, used, nx, ny, avoid):
                        if 1 <= len(path) <= 4:
                            placements.append(((ex, ey), (bx, by), dname, tuple(path)))
                        break
                    if floor_ok(nx, ny):
                        path.append((nx, ny))
                        x, y = nx, ny
                        continue
                    break
        if not placements:
            continue
        rng.shuffle(placements)
        for E_cell, R_cell, dname, _haz in placements[:12]:
            trial = copy.deepcopy(level)
            channels = _ensure_channels(trial)
            ch = _next_channel(trial)
            gch = gate_char if gate_char in ("D", "Y") else ("D" if rng.random() < 0.5 else "Y")
            set_cell(trial, gate[0], gate[1], gch)
            if gch == "D":
                channels["doors"][cell_key(gate[0], gate[1])] = ch
            else:
                channels["barriers"][cell_key(gate[0], gate[1])] = ch
            channels["requirements"][str(ch)] = 1
            set_cell(trial, E_cell[0], E_cell[1], ORB_EMITTER_CHAR)
            emap = dict(trial.get("orb_emitters", {}) or {})
            emap[cell_key(E_cell[0], E_cell[1])] = dname
            trial["orb_emitters"] = emap
            set_cell(trial, R_cell[0], R_cell[1], RECEIVER_CHAR)
            channels["receivers"][cell_key(R_cell[0], R_cell[1])] = ch
            sol2, ev2, m2 = light_solve(trial, require_cores=require_cores)
            if sol2 is None or not _counts_ok(trial, m2):
                continue
            if m2.get("energy_balls", 0) != expected_orbs:
                continue
            level.clear()
            level.update(trial)
            return True
    return False


def try_add_switchable_magnet(level, rng, corridor_cells, require_cores=False, base=None):
    """Add a polarity-switching magnet: an early button flips it to push along
    the route, while without the switch it is blocked by the wall behind."""
    if base is not None:
        sol, ev, _m = base
    else:
        sol, ev, _m = light_solve(level, require_cores=require_cores)
    if sol is None:
        return False
    used = used_cells(level)
    grid = level["grid"]
    route_set = set(ev["visited"])
    P = (level["player_start"]["x"], level["player_start"]["y"])
    E = (level["exit"]["x"], level["exit"]["y"])
    order = list(dict.fromkeys(ev["order"]))
    order_idx = {c: i for i, c in enumerate(order)}
    names = {v: k for k, v in DIRS.items()}
    cands = []
    for (x, y, _g, wx, wy) in _route_move_candidates(ev, sol):
        if grid[y][x] != "." or (x, y) in used or (x, y) in (P, E):
            continue
        bx, by = x - wx, y - wy
        if not (0 <= bx < COLS and 0 <= by < ROWS) or grid[by][bx] != "#":
            continue
        cands.append((x, y, wx, wy))
    rng.shuffle(cands)
    expected_ms = sum(1 for k in (level.get("magnet_channels", {}) or {})
                      if _parse_cell_key(k) is not None) + 1
    for (x, y, wx, wy) in cands[:14]:
        ri = order_idx.get((x, y), 999999)
        bcands = [c for c in order
                  if order_idx.get(c, 999999) < ri
                  and grid[c[1]][c[0]] == "."
                  and c not in used and c not in (P, E) and c != (x, y)]
        if not bcands:
            continue
        rng.shuffle(bcands)
        for bcell in bcands[:4]:
            trial = copy.deepcopy(level)
            channels = _ensure_channels(trial)
            ch = _next_channel(trial)
            set_cell(trial, bcell[0], bcell[1], "R" if rng.random() < 0.45 else "B")
            channels["buttons"][cell_key(bcell[0], bcell[1])] = ch
            channels["requirements"][str(ch)] = 1
            mchar = "M" if rng.random() < 0.5 else "N"
            p0 = (-wx, -wy)
            fvec = p0 if mchar == "M" else (wx, wy)
            fdir = names.get(fvec)
            if fdir is None:
                continue
            set_cell(trial, x, y, mchar)
            mf = dict(trial.get("magnetic_fields", {}) or {})
            mf[cell_key(x, y)] = fdir
            trial["magnetic_fields"] = mf
            mc = dict(trial.get("magnet_channels", {}) or {})
            mc[cell_key(x, y)] = ch
            trial["magnet_channels"] = mc
            sol2, ev2, m2 = light_solve(trial, require_cores=require_cores)
            if sol2 is None or not _counts_ok(trial, m2):
                continue
            if m2.get("magnet_switches", 0) != expected_ms:
                continue
            if len(sol2) >= len(sol):
                continue
            no_switch = copy.deepcopy(trial)
            no_switch["magnet_channels"] = {}
            sol_no = solve(no_switch, max_states=30000, require_cores=require_cores)
            if sol_no is not None and len(sol_no) <= len(sol2):
                continue
            level.clear()
            level.update(trial)
            return True
    return False


def try_add_viscous(level, rng, corridor_cells, require_cores=False, base=None):
    """Place a viscous zone where a free tangential move used to work; the
    solver must detour (longer), so removing the zone shortens the solution."""
    if base is not None:
        sol, ev, _m = base
    else:
        sol, ev, _m = light_solve(level, require_cores=require_cores)
    if sol is None:
        return False
    used = used_cells(level)
    grid = level["grid"]
    P = (level["player_start"]["x"], level["player_start"]["y"])
    E = (level["exit"]["x"], level["exit"]["y"])
    cands = []
    for (x, y, _g, _wx, _wy) in _route_move_candidates(ev, sol):
        if grid[y][x] != "." or (x, y) in used or (x, y) in (P, E):
            continue
        cands.append((x, y))
    rng.shuffle(cands)
    expected = count_char(level, VISCOUS_CHAR) + 1
    for (x, y) in cands[:18]:
        trial = copy.deepcopy(level)
        set_cell(trial, x, y, VISCOUS_CHAR)
        sol2, ev2, m2 = light_solve(trial, require_cores=require_cores)
        if sol2 is None or not _counts_ok(trial, m2):
            continue
        if m2.get("viscous", 0) != expected:
            continue
        if len(sol2) <= len(sol):
            continue
        no_visc = _mutate_grid(trial, {VISCOUS_CHAR: "."})
        sol_relaxed = solve(no_visc, max_states=30000, require_cores=require_cores)
        if sol_relaxed is None or len(sol_relaxed) >= len(sol2):
            continue
        level.clear()
        level.update(trial)
        return True
    return False


def try_add_turret(level, rng, corridor_cells, require_cores=False, base=None):
    """Add a turret whose beam gated on a channel covers a mandatory corridor
    cell; an earlier button/lever switches the turret off before crossing."""
    if base is not None:
        sol, ev, _m = base
    else:
        sol, ev, _m = light_solve(level, require_cores=require_cores)
    if sol is None:
        return False
    used = used_cells(level)
    grid = level["grid"]
    route_set = set(ev["visited"])
    P = (level["player_start"]["x"], level["player_start"]["y"])
    E = (level["exit"]["x"], level["exit"]["y"])
    order = list(dict.fromkeys(ev["order"]))
    order_idx = {c: i for i, c in enumerate(order)}
    gates = [c for c in corridor_cells
             if c in route_set and grid[c[1]][c[0]] == "."
             and c not in used and c not in (P, E)]
    rng.shuffle(gates)
    channels0 = level.get("channels", {}) if isinstance(level.get("channels"), dict) else {}
    existing_buttons = channels0.get("buttons", {}) if isinstance(channels0.get("buttons"), dict) else {}
    for gate in gates[:5]:
        gi = order_idx.get(gate, 0)
        placements = []
        for dname, (dx, dy) in DIRS.items():
            # Turret sits in the wall behind the gate along -direction.
            x, y = gate
            found = None
            for _step in range(1, 6):
                nx, ny = x - dx, y - dy
                if not _wall_cell_ok(grid, used, nx, ny, {gate, P, E}):
                    if 0 <= nx < COLS and 0 <= ny < ROWS and grid[ny][nx] == ".":
                        x, y = nx, ny
                        continue
                    break
                found = (nx, ny)
                break
            if found is None:
                continue
            jcell = found
            beam = []
            bx, by = jcell
            ok = True
            for _st in range(60):
                bx, by = bx + dx, by + dy
                if not (0 <= bx < COLS and 0 <= by < ROWS):
                    break
                ch = grid[by][bx]
                if ch == "#":
                    break
                if ch == "." and (bx, by) not in used and (bx, by) not in (P, E):
                    beam.append((bx, by))
                    continue
                ok = False
                break
            if ok and gate in beam:
                placements.append((jcell, dname, tuple(beam)))
        if not placements:
            continue
        rng.shuffle(placements)
        for jcell, dname, beam in placements[:5]:
            beam_set = set(beam)
            reuse_ids = []
            for bkey, cid in existing_buttons.items():
                bcell = _parse_cell_key(bkey)
                if bcell is None or bcell in beam_set:
                    continue
                if bcell in order_idx and order_idx[bcell] < gi:
                    try:
                        cid_i = int(cid)
                    except Exception:
                        continue
                    if cid_i not in reuse_ids:
                        reuse_ids.append(cid_i)
            rng.shuffle(reuse_ids)
            # Try reusing existing early channel(s), then a fresh button channel.
            specs = [("reuse", cid) for cid in reuse_ids[:3]]
            bcands = [c for c in order
                      if order_idx.get(c, 999999) < gi
                      and grid[c[1]][c[0]] == "."
                      and c not in used and c not in (P, E)
                      and c not in beam_set and c != gate]
            rng.shuffle(bcands)
            specs += [("new", c) for c in bcands[:3]]
            for kind, payload in specs:
                trial = copy.deepcopy(level)
                channels = _ensure_channels(trial)
                if kind == "reuse":
                    ch = payload
                else:
                    ch = _next_channel(trial)
                    bcell = payload
                    set_cell(trial, bcell[0], bcell[1], "R" if rng.random() < 0.4 else "B")
                    channels["buttons"][cell_key(bcell[0], bcell[1])] = ch
                    channels["requirements"][str(ch)] = 1
                set_cell(trial, jcell[0], jcell[1], TURRET_CHAR)
                tdir = dict(trial.get("turrets", {}) or {})
                tdir[cell_key(jcell[0], jcell[1])] = dname
                trial["turrets"] = tdir
                channels["turrets"][cell_key(jcell[0], jcell[1])] = ch
                sol2, ev2, m2 = light_solve(trial, require_cores=require_cores)
                if sol2 is None or not _counts_ok(trial, m2):
                    continue
                if m2.get("drones", 0) != count_char(level, TURRET_CHAR) + 1:
                    continue
                level.clear()
                level.update(trial)
                return True
    return False


def try_add_logic_gate(level, rng, corridor_cells, require_cores=False, base=None,
                       mode="or", gate_char=None):
    """Add a two-button OR/AND logic lock on a mandatory corridor cell."""
    if base is not None:
        sol, ev, _m = base
    else:
        sol, ev, _m = light_solve(level, require_cores=require_cores)
    if sol is None:
        return False
    used = used_cells(level)
    grid = level["grid"]
    route_set = set(ev["visited"])
    P = (level["player_start"]["x"], level["player_start"]["y"])
    E = (level["exit"]["x"], level["exit"]["y"])
    order = list(dict.fromkeys(ev["order"]))
    order_idx = {c: i for i, c in enumerate(order)}
    gates = [c for c in corridor_cells
             if c in route_set and grid[c[1]][c[0]] == "."
             and c not in used and c not in (P, E)]
    gates.sort(key=lambda c: -order_idx.get(c, 0))
    for gate in gates[:6]:
        gi = order_idx.get(gate, 0)
        prefix = [c for c in order
                  if order_idx.get(c, 999999) < gi
                  and grid[c[1]][c[0]] == "."
                  and c not in used and c not in (P, E) and c != gate]
        if len(prefix) < 2:
            continue
        corr = [c for c in prefix if c in corridor_cells]
        other = [c for c in prefix if c not in corridor_cells]
        rng.shuffle(corr)
        rng.shuffle(other)
        bcands = corr + other
        pairs = []
        for _ in range(8):
            pair = rng.sample(bcands, 2)
            key = tuple(sorted(pair))
            if key not in pairs:
                pairs.append(key)
        for bpair in pairs[:4]:
            trial = copy.deepcopy(level)
            channels = _ensure_channels(trial)
            ch = _next_channel(trial)
            gch = gate_char if gate_char in ("D", "Y") else ("Y" if rng.random() < 0.5 else "D")
            set_cell(trial, gate[0], gate[1], gch)
            if gch == "D":
                channels["doors"][cell_key(gate[0], gate[1])] = ch
            else:
                channels["barriers"][cell_key(gate[0], gate[1])] = ch
            for (bx, by) in bpair:
                set_cell(trial, bx, by, "R" if rng.random() < 0.4 else "B")
                channels["buttons"][cell_key(bx, by)] = ch
            channels["requirements"][str(ch)] = 2 if mode == "and" else 1
            channels["modes"][str(ch)] = mode
            sol2, ev2, m2 = light_solve(trial, require_cores=require_cores)
            if sol2 is None or not _counts_ok(trial, m2):
                continue
            if ch not in ev2.get("logic_gates", ()):
                continue
            level.clear()
            level.update(trial)
            return True
    return False


def try_add_wall_gate(level, rng, corridor_cells, require_cores=False, base=None):
    return try_add_gate(level, rng, "wall", 1, corridor_cells, require_cores=require_cores)


def _world_config(world, tier):
    """Per-level mechanic schedule.

    Every world rotates its mechanic load across the 30 tiers instead of
    forcing the same gate/crate/gravity template onto every level.  Ranges are
    deterministic (tier-based) so generation stays reproducible.
    """
    t = ((max(1, int(tier)) - 1) % 30) + 1
    if world == 1:
        crate_tiers = {1, 2, 3, 4, 5, 6, 10, 13, 16, 23, 27}
        cfg = {"n_main": 2, "n_side": 0, "doors": [(1,)], "combo": [],
               "platforms": 0, "barriers": [], "bridges": 0, "fragiles": 0,
               "belts": 0, "portal": False, "breaks": 0, "haz_min": 0,
               "w": (4, 6), "h": (3, 4), "crate_n": 2 if t <= 6 else 1,
               "kinds": ["normal"], "crate_gate": 1 if t in (3, 6) else 0,
               "magnets": 0, "gravity_zones": 0, "slides": 0,
               "switch_portal": False, "hchars": "^",
               "push_kind": "normal", "new_pool": []}
        if t in crate_tiers:
            cfg["crate_n"] = 2 if t <= 6 else 1
        else:
            cfg["crate_n"] = 0
        if t <= 8:
            pass
        elif t <= 18:
            feat = ["lasers", "magnets", "platforms", "lasers", "magnets",
                    "platforms", "lasers", "magnets", "platforms", "lasers"][t - 9]
            if feat == "lasers":
                cfg["doors"] = []
                cfg["new_pool"] = ["lasers"]
            elif feat == "magnets":
                cfg["doors"] = [(1,)]
                cfg["magnets"] = 1
            else:
                cfg["doors"] = []
                cfg["platforms"] = 1
        else:
            combos = {
                19: ("lasers:straight", "magnet"),
                20: ("basic",),
                21: ("platform", "magnet"),
                22: ("lasers:straight", "belt"),
                23: ("platform", "slide"),
                24: ("lasers:straight", "magnet"),
                25: ("platform", "magnet"),
                26: ("lasers:straight", "belt"),
                27: ("platform", "slide"),
                28: ("lasers:straight", "magnet"),
                29: ("platform", "magnet"),
                30: ("lasers:straight", "belt"),
            }
            parts = combos.get(t, ("basic",))
            if parts == ("basic",):
                cfg["doors"] = [(1,)]
            else:
                cfg["doors"] = []
                for part in parts:
                    if part == "lasers:straight":
                        cfg["new_pool"].append("lasers:straight")
                    elif part == "magnet":
                        cfg["magnets"] += 1
                    elif part == "platform":
                        cfg["platforms"] += 1
                    elif part == "belt":
                        cfg["belts"] += 1
                    elif part == "slide":
                        cfg["slides"] += 1
        return cfg

    if world == 2:
        cfg = {"n_main": 2, "n_side": 1, "doors": [], "combo": [],
               "platforms": 0, "barriers": [], "bridges": 0, "fragiles": 0,
               "belts": 1 if t % 3 == 0 else 0, "portal": False, "breaks": 0,
               "haz_min": 1, "w": (5, 7), "h": (4, 5), "crate_n": 0,
               "kinds": ["normal", "heavy"], "crate_gate": 0,
               "magnets": 0, "gravity_zones": 0, "slides": 0,
               "switch_portal": False, "hchars": "^LV",
               "push_kind": "heavy" if t >= 16 else "normal", "new_pool": []}
        if t in {1, 4, 7, 11, 15, 19, 23, 27}:
            cfg["crate_n"] = 1
        if t in {1, 11, 23}:
            cfg["crate_gate"] = 1
        phase = (t - 1) % 6
        if phase in (0, 3):
            cfg["combo"] = [(1,)]
        elif phase in (1, 4):
            cfg["barriers"] = [(1,)]
        elif phase == 2:
            cfg["doors"] = [(1,)]
        else:
            cfg["bridges"] = 1
        if t in {2, 6, 10, 14, 18, 22, 26, 30}:
            cfg["magnets"] = 1
        feat_by_t = {
            1: "walls", 2: "drones", 3: "viscous", 4: "lasers",
            5: "energy_balls", 6: "logic_gates", 7: "lasers", 8: "lasers",
            9: "viscous", 10: "drones", 11: "energy_balls", 12: "lasers",
            13: "walls", 14: "logic_gates", 15: "magnet_switches",
            16: "lasers", 17: "energy_balls", 18: "drones", 19: "viscous",
            20: "lasers", 21: "logic_gates", 22: "walls",
            23: "energy_balls", 24: "lasers", 25: "logic_gates",
            26: "logic_gates", 27: "viscous", 28: "lasers",
            29: "drones", 30: "viscous",
        }
        cfg["new_pool"] = [feat_by_t[t]]
        return cfg

    if world == 3:
        cfg = {"n_main": 4, "n_side": 1, "doors": [(1,)] if t % 2 == 1 else [],
               "combo": [(1,)] if t % 3 == 0 else [],
               "platforms": 0,
               "barriers": [(1,)] if t % 3 == 1 else [], "bridges": 1 if t % 3 == 2 else 0,
               "fragiles": 0, "belts": 1 if t % 4 == 1 else 0,
               "portal": t % 2 == 0, "breaks": 1 if t in {4, 8, 12, 16, 20, 24, 28} else 0,
               "haz_min": 1, "w": (4, 5), "h": (3, 4), "crate_n": 0,
               "kinds": [], "crate_gate": 0,
               "magnets": 1 if t in {3, 7, 11, 15} else 0,
               "gravity_zones": 1 if t in {2, 6, 10, 14, 18, 22, 26, 30} else 0,
               "slides": 0, "switch_portal": t % 2 == 0, "hchars": "^LV",
               "push_kind": "magnetic", "new_pool": []}
        if t in {19, 23, 27, 29}:
            cfg["new_pool"] = ["magnet_switches"]
        else:
            cfg["new_pool"] = [["energy_balls", "drones", "viscous", "walls",
                               "lasers", "logic_gates"][(t - 1) % 6]]
        return cfg

    if world == 4:
        cfg = {"n_main": 4, "n_side": 1, "doors": [(1,)],
               "combo": [(2,)] if t % 3 == 0 else [],
               "platforms": 0,
               "barriers": [(1,)] if t % 3 != 2 else [],
               "bridges": 1 if t % 3 != 1 else 0,
               "fragiles": 1 if t in {4, 8, 12, 16, 20, 24, 28} else 0,
               "belts": 1 if t % 3 == 1 else 0,
               "portal": t % 3 != 0, "breaks": 1 if t % 4 == 0 else 0,
               "haz_min": 2, "w": (4, 6), "h": (4, 5), "bdist": 5, "crate_n": 0,
               "kinds": [], "crate_gate": 0,
               "magnets": 1 if t in {3, 5, 8, 11, 14} else 0,
               "gravity_zones": 1 if t in {2, 6, 10, 14, 18, 22, 26, 30} else 0,
               "slides": 1 if t % 3 == 0 else 0,
               "switch_portal": t % 3 != 0, "hchars": "^LVAW",
               "push_kind": "breakable", "new_pool": []}
        pool4 = ["drones", "energy_balls", "logic_gates", "viscous",
                 "walls", "lasers"]
        start4 = ((t - 1) * 2) % len(pool4)
        picked4 = [pool4[(start4 + i) % len(pool4)] for i in range(2)]
        if t in {16, 20, 22, 26, 28}:
            picked4 = ["magnet_switches"] + picked4[:1]
        cfg["new_pool"] = picked4
        return cfg

    cfg = {"n_main": 5, "n_side": 1,
           "doors": [(2,), (1,), (1,)] if t % 4 == 0 else [(2,), (1,)],
           "combo": [(2,)] if t in {4, 8, 12, 16, 20, 24, 28} else [],
           "platforms": 1 if t in {1, 5, 9, 13, 17} else 0,
           "barriers": [(1,)] if t % 3 in (1, 2) else [],
           "bridges": 1 if t % 3 in (0, 1) else 0,
           "fragiles": 1 if t in {1, 4, 7, 10, 13, 16, 19, 22} else 0,
           "belts": 1 if t % 3 == 1 else 0,
           "portal": t % 3 in (0, 1),
           "breaks": 2 if t in {2, 5, 8, 11, 14, 17, 20, 23, 26, 29} else 0,
           "haz_min": 2, "w": (4, 6), "h": (4, 5), "crate_n": 0,
           "kinds": [], "crate_gate": 0,
           "magnets": 1 if t in {3, 5, 8, 11, 14} else 0,
           "gravity_zones": 1 if t in {2, 6, 10, 14, 18, 22, 26, 30} else 0,
           "slides": 1 if t in {2, 6, 10, 14, 18, 22, 26, 30} else 0,
           "switch_portal": t % 3 in (0, 1), "hchars": "^LVAW",
           "push_kind": "energy", "new_pool": []}
    pool = ["energy_balls", "drones", "logic_gates", "walls", "viscous", "lasers"]
    start = ((t - 1) * 2) % len(pool)
    picked = [pool[(start + i) % len(pool)] for i in range(2)]
    if t in {16, 20, 22, 26, 28}:
        picked = ["magnet_switches"] + picked[:1]
    cfg["new_pool"] = picked
    return cfg

def _spread_cells(cells, n):
    cells = list(cells)
    if len(cells) <= n:
        return cells
    out = []
    for k in range(n):
        idx = min(len(cells) - 1, int((k + 0.5) * len(cells) / n))
        if cells[idx] not in out:
            out.append(cells[idx])
    for c in cells:
        if len(out) >= n:
            break
        if c not in out:
            out.append(c)
    return out[:n]


def _place_extras(level, rng, world, tier, lid, ev, corridor_cells, crate_n, kinds,
                  ncol, story_req):
    reach = reachable_cells(level)
    visited = ev["visited"]
    used = used_cells(level)
    P = (level["player_start"]["x"], level["player_start"]["y"])
    E = (level["exit"]["x"], level["exit"]["y"])
    g = grid_lists(level)
    off_floor = [c for c in reach
                 if c not in visited and g[c[1]][c[0]] == "."
                 and c not in used and c not in (P, E)]
    rng.shuffle(off_floor)
    crates = []
    crate_cells = set()
    for (x, y) in (off_floor if crate_n > 0 else []):
        if len(crates) >= crate_n:
            break
        c = (x, y)
        if c in corridor_cells:
            continue
        if y + 1 >= ROWS or g[y + 1][x] != "#":
            continue
        crates.append({"x": x, "y": y, "kind": kinds[len(crates) % len(kinds)]})
        crate_cells.add(c)
    if len(crates) < crate_n:
        return "crates", None
    remaining = [c for c in off_floor if c not in crate_cells]
    need = ncol + (1 if story_req is not None else 0)
    if len(remaining) < need:
        return "props", None
    pool_ids = [c["id"] for c in COLLECTIBLES if c["world"] == world]
    if not pool_ids:
        return "collectibles", None
    if isinstance(lid, int):
        uid_base = "l%03d_" % lid
    else:
        uid_base = "l" + str(lid) + "_"
    cols = []
    for k in range(ncol):
        c = remaining[k]
        cols.append({"x": c[0], "y": c[1], "uid": uid_base + str(k),
                     "def": pool_ids[(tier + k) % len(pool_ids)]})
    remaining = remaining[ncol:]
    level["crates"] = crates
    level["collectibles"] = cols
    if story_req is not None:
        c = remaining[len(remaining) // 2]
        level["story_pickup"] = {"x": c[0], "y": c[1], "id": story_req}
    return None, reach


def repair_boss_tail(level, rng):
    """Boss cores are placed after the early belt/slide features. The core
    detour can switch the optimal route so an earlier belt/slide stops being
    mandatory. Re-seat it under require_cores=True, where the shorter-route
    test guarantees it stays mandatory."""
    m = analyze_level(level, check_mandatory=True, require_cores=True)
    if not m.get("solvable"):
        return False
    mand = m.get("mandatory", {}) or {}
    need_slide = bool(m.get("slides", 0)) and not mand.get("slides", False)
    need_belt = bool(m.get("belts", 0)) and not mand.get("belts", False)
    if not (need_slide or need_belt):
        return True
    if need_slide:
        g = grid_lists(level)
        for y in range(ROWS):
            for x in range(COLS):
                if g[y][x] == "S":
                    g[y][x] = "."
        set_grid(level, g)
        base = light_solve(level, require_cores=True)
        if base[0] is None:
            return False
        if not try_add_slide(level, rng, require_cores=True, base=base):
            return False
    if need_belt:
        g = grid_lists(level)
        for y in range(ROWS):
            for x in range(COLS):
                if g[y][x] in BELT_CHARS:
                    g[y][x] = "."
        set_grid(level, g)
        base = light_solve(level, require_cores=True)
        if base[0] is None:
            return False
        if not try_add_belt(level, rng, require_cores=True, base=base):
            return False
    return True


def make_level_candidate(world, tier, rng, lid, kind="normal", boss=None,
                         story_req=None, secret_unlock=None, trial_kind=None):
    cfg = _world_config(world, tier)
    if cfg["n_main"] + cfg["n_side"] > 6:
        cfg["n_side"] = max(0, 6 - cfg["n_main"])
    TARGET = target_for(world)
    require_cores = boss is not None
    is_boss = boss is not None
    # W1 boss cores already fill the world-1 subgoal band (1-5); keep the
    # boss arena free of the late-world mandatory crate gate.
    if is_boss and world == 1:
        cfg["crate_gate"] = 0
    is_secret = kind == "secret"
    is_trial = kind == "trial"
    debug = os.environ.get("PROTO_DEBUG")
    stats = {}
    t_start = time.time()

    def fail(stage):
        stats[stage] = stats.get(stage, 0) + 1
        if debug and os.environ.get("PROTO_TRACE"):
            print(f"TRACE W{world} t{tier} lid={lid} attempt={attempt} stage={stage} "
                  f"dt={time.time()-t_start:.1f}s stats={stats}", flush=True)

    ncol = 1 + (1 if tier >= 12 else 0) + (1 if world >= 4 and tier >= 20 else 0)
    max_attempts = 320 if world >= 4 else 240
    cap_env = os.environ.get("GRAVION_MAX_ATTEMPTS")
    if cap_env:
        try:
            max_attempts = max(1, min(max_attempts, int(cap_env)))
        except ValueError:
            pass
    for attempt in range(max_attempts):
        base = make_base(rng, cfg["n_main"], cfg["n_side"], cfg["w"], cfg["h"])
        if base is None:
            fail("base")
            continue
        level, corridor_cells = build_base_level(base, rng, cfg["portal"])
        if level is None:
            fail("portal")
            continue
        sol, ev, m = light_solve(level, require_cores=False)
        if sol is None:
            fail("base_sol")
            continue
        # Cheap base-shape gate: reject rooms whose raw footprint cannot land in
        # the world's NIGHT_2 footprint band after detours/features.
        bfoot = m["footprint"]
        bmin, bmax = cfg.get("base_foot", {1: (10, 36), 2: (11, 34), 3: (27, 42),
                                           4: (35, 45), 5: (36, 82)}.get(world, (0, 999)))
        if not (bmin <= bfoot <= bmax):
            fail("base_foot")
            continue
        def _pkind():
            if world == 3:
                if tier % 3 == 0:
                    return "elevator"
                if tier % 2 == 0:
                    return "temporary"
                return "platform"
            if tier % 3 == 0:
                return "elevator"
            if world >= 4 and tier % 4 == 0:
                return "temporary"
            return "platform"
        okall = True
        for (req,) in cfg.get("combo", []):
            if not try_add_combo_gate(level, rng, req, corridor_cells, require_cores=False,
                                      platform_kind=_pkind()):
                okall = False
                break
        if not okall:
            fail("combo")
            continue
        for (req,) in cfg["doors"]:
            if not try_add_gate(level, rng, "door", req, corridor_cells,
                                require_cores=False, max_dist=cfg.get("bdist"),
                                platform_kind=_pkind()):
                okall = False
                break
        if not okall:
            fail("door")
            continue
        for (req,) in cfg.get("barriers", []):
            if not try_add_gate(level, rng, "barrier", req, corridor_cells,
                                require_cores=False, max_dist=cfg.get("bdist"),
                                platform_kind=_pkind()):
                okall = False
                break
        if not okall:
            fail("barrier")
            continue
        for _ in range(cfg["platforms"]):
            if not try_add_gate(level, rng, "platform", 1, corridor_cells,
                                require_cores=False, max_dist=cfg.get("bdist"),
                                platform_kind=_pkind()):
                okall = False
                break
        if not okall:
            fail("platform")
            continue
        sol, ev, m = light_solve(level, require_cores=False)
        if sol is None:
            fail("pre_break_unsolv")
            continue
        route_set = set(ev["visited"])
        okall = True
        for _ in range(cfg["breaks"]):
            if not try_add_breakable(level, rng, corridor_cells, require_cores=False,
                                     route_set=route_set):
                okall = False
                break
        if not okall:
            fail("break")
            continue
        if cfg["breaks"]:
            ev["breakables"] = set(cells_of_grid(level, "X"))
            m = metrics_from(ev, sol)
        for _ in range(cfg.get("bridges", 0)):
            if not try_add_bridge(level, rng, 1, corridor_cells, require_cores=False):
                okall = False
                break
        if not okall:
            fail("bridge")
            continue
        sol, ev, m = light_solve(level, require_cores=False)
        if sol is None:
            fail("pre_new_unsolv")
            continue
        rem_save = (cfg.get("belts", 0) + cfg.get("magnets", 0)
                    + cfg.get("gravity_zones", 0) + cfg.get("slides", 0))
        exp_act = m["actions"] - rem_save
        exp_key = m["key_actions"] - cfg.get("gravity_zones", 0)
        sp = DEPTH_SPEC[world]
        extra_new = len(cfg.get("new_pool", []))
        # New_pool beam/gate features are placed after this cheap base-shape
        # gate. Estimate the key/action events they will add (laser/orb gates
        # add one receiver door/barrier each; logic/drone/switch/wall helpers
        # add button-driven interactions) so beam-centric schedules are not
        # rejected before placement.
        est_new_key = 0
        est_new_act = 0
        for feat in cfg.get("new_pool", []):
            fname = str(feat).split(":")[0]
            if fname in ("lasers", "energy_balls"):
                est_new_key += 1
                est_new_act += 1
            elif fname == "logic_gates":
                est_new_key += 3
                est_new_act += 3
            elif fname in ("drones", "magnet_switches", "walls"):
                est_new_key += 1
                est_new_act += 1
            elif fname == "viscous":
                est_new_act += 1
        est_key = exp_key + est_new_key
        est_act = exp_act + est_new_act
        foot_ok = (sp["footprint"][0] - 4 <= m["footprint"] <= sp["footprint"][1] + 2 + extra_new)
        act_ok = (sp["actions"][0] - 4 <= est_act <= sp["actions"][1] + 2 + extra_new * 2)
        key_ok = (sp["key"][0] - 8 <= est_key <= sp["key"][1] + 2 + extra_new * 2)
        if not (foot_ok and act_ok and key_ok):
            if debug:
                stats.setdefault("pre_filter", []).append(
                    (m["footprint"], m["actions"], m["key_actions"], exp_act))
            fail("pre_band")
            continue
        cur_base = (sol, ev, m)
        for _ in range(cfg.get("crate_gate", 0)):
            if not try_add_crate_puzzle(level, rng, require_cores=False,
                                        crate_kind=cfg.get("push_kind", "normal"),
                                        base=cur_base):
                okall = False
                break
            cur_base = light_solve(level, require_cores=False)
            if cur_base[0] is None:
                okall = False
                break
        if not okall:
            fail("crate_gate")
            continue
        if cfg.get("switch_portal"):
            if not try_add_switchable_portal(level, rng, corridor_cells, require_cores=False,
                                             base=cur_base):
                fail("switch_portal")
                continue
            cur_base = light_solve(level, require_cores=False)
            if cur_base[0] is None:
                fail("switch_portal")
                continue
        for _ in range(cfg.get("magnets", 0)):
            if not try_add_magnet(level, rng, require_cores=False, base=cur_base):
                okall = False
                break
            cur_base = light_solve(level, require_cores=False)
            if cur_base[0] is None:
                okall = False
                break
        if not okall:
            fail("magnet")
            continue
        for _ in range(cfg.get("gravity_zones", 0)):
            if not try_add_gravity_zone(level, rng, require_cores=False, base=cur_base):
                okall = False
                break
            cur_base = light_solve(level, require_cores=False)
            if cur_base[0] is None:
                okall = False
                break
        if not okall:
            fail("gravity_zone")
            continue
        for _ in range(cfg.get("slides", 0)):
            if not try_add_slide(level, rng, require_cores=False, base=cur_base):
                okall = False
                break
            cur_base = light_solve(level, require_cores=False)
            if cur_base[0] is None:
                okall = False
                break
        if not okall:
            fail("slide")
            continue
        for _ in range(cfg.get("fragiles", 0)):
            if not try_add_fragile(level, rng, require_cores=False, base=cur_base):
                okall = False
                break
            cur_base = light_solve(level, require_cores=False)
            if cur_base[0] is None:
                okall = False
                break
        if not okall:
            fail("fragile")
            continue
        for _ in range(cfg.get("belts", 0)):
            if not try_add_belt(level, rng, require_cores=False, base=cur_base):
                okall = False
                break
            cur_base = light_solve(level, require_cores=False)
            if cur_base[0] is None:
                okall = False
                break
        if not okall:
            fail("belt")
            continue
        for feat in cfg.get("new_pool", []):
            okf = False
            fparts = str(feat).split(":")
            fname = fparts[0]
            farg = fparts[1] if len(fparts) > 1 else ""
            if fname == "lasers":
                # Try a mirror-reflected beam first; "lasers:straight" keeps
                # the beam straight so low-tier levels stay within narrow
                # mechanic-count bands.
                if farg == "straight":
                    okf = try_add_laser_gate(level, rng, corridor_cells,
                                             require_cores=False, base=cur_base,
                                             use_mirror=False, gate_char=None)
                else:
                    gate_ch = farg if farg in ("D", "Y") else None
                    okf = try_add_laser_gate(level, rng, corridor_cells, require_cores=False,
                                             base=cur_base, use_mirror=True, gate_char=gate_ch)
                    if not okf:
                        okf = try_add_laser_gate(level, rng, corridor_cells, require_cores=False,
                                                 base=cur_base, use_mirror=False, gate_char=gate_ch)
            elif fname == "energy_balls":
                gate_ch = farg if farg in ("D", "Y") else None
                okf = try_add_energy_ball_gate(level, rng, corridor_cells, require_cores=False,
                                               base=cur_base, gate_char=gate_ch)
            elif fname == "drones":
                okf = try_add_turret(level, rng, corridor_cells, require_cores=False,
                                     base=cur_base)
            elif fname == "logic_gates":
                mode = farg if farg in ("or", "and") else ("or" if (tier % 2 == 0) else "and")
                gate_ch = fparts[2] if len(fparts) > 2 and fparts[2] in ("D", "Y") else None
                okf = try_add_logic_gate(level, rng, corridor_cells, require_cores=False,
                                         base=cur_base, mode=mode, gate_char=gate_ch)
                if not okf:
                    okf = try_add_logic_gate(level, rng, corridor_cells, require_cores=False,
                                             base=cur_base,
                                             mode=("and" if mode == "or" else "or"),
                                             gate_char=gate_ch)
            elif fname == "viscous":
                okf = try_add_viscous(level, rng, corridor_cells, require_cores=False,
                                      base=cur_base)
            elif fname == "walls":
                okf = try_add_wall_gate(level, rng, corridor_cells, require_cores=False,
                                        base=cur_base)
            elif fname == "magnet_switches":
                okf = try_add_switchable_magnet(level, rng, corridor_cells, require_cores=False,
                                                base=cur_base)
            if not okf:
                okall = False
                break
            cur_base = light_solve(level, require_cores=False)
            if cur_base[0] is None:
                okall = False
                break
        if not okall:
            fail("new_feature")
            continue
        sol, ev, m = light_solve(level, require_cores=False)
        if sol is None:
            fail("post_new_unsolv")
            continue
        rsn = target_reason(m, TARGET)
        if rsn:
            if debug:
                stats.setdefault("vals_" + rsn, []).append(
                    (m["footprint"], m["key_actions"], m["actions"], m["swipes"], m["mechanics"]))
            fail("pre_" + rsn)
            continue
        if boss is not None:
            used = used_cells(level)
            P = (level["player_start"]["x"], level["player_start"]["y"])
            E = (level["exit"]["x"], level["exit"]["y"])
            route_cells = []
            seen_rc = set()
            for c in ev["order"]:
                if c in seen_rc:
                    continue
                seen_rc.add(c)
                if level["grid"][c[1]][c[0]] == "." and c not in used and c not in (P, E):
                    route_cells.append(c)
            if len(route_cells) >= 3:
                core_cells = _spread_cells(route_cells, 3)
            else:
                reach = reachable_cells(level)
                cand_off = [c for c in reach
                            if c not in ev["visited"] and level["grid"][c[1]][c[0]] == "."
                            and c not in used and c not in (P, E)]
                rng.shuffle(cand_off)
                pool = route_cells + cand_off
                if len(pool) < 3:
                    fail("core_cells")
                    continue
                core_cells = pool[:3]
            level["boss"] = copy.deepcopy(boss)
            level["boss"]["cores"] = [{"x": c[0], "y": c[1]} for c in core_cells[:3]]
            sol, ev, m = light_solve(level, require_cores=True)
            if sol is None:
                fail("post_core_unsolv")
                continue
            rsn = target_reason(m, TARGET)
            if rsn:
                fail("core_" + rsn)
                continue
        if cfg["haz_min"] > 0:
            okhaz, haz_n = add_shortcut_hazards(level, rng, cfg["haz_min"], require_cores,
                                                hazard_chars=cfg.get("hchars", "^LV"))
            if not okhaz:
                fail("hazard")
                continue
        sol, ev, m = light_solve(level, require_cores=require_cores)
        if sol is None:
            fail("post_haz_unsolv")
            continue
        rsn = target_reason(m, TARGET)
        if rsn:
            fail("haz_" + rsn)
            continue
        if require_cores:
            if not repair_boss_tail(level, rng):
                fail("repair_tail")
                continue
            sol, ev, m = light_solve(level, require_cores=require_cores)
            if sol is None:
                fail("post_repair_unsolv")
                continue
            rsn = target_reason(m, TARGET)
            if rsn:
                fail("repair_" + rsn)
                continue
        bad, reach_final = _place_extras(level, rng, world, tier, lid, ev, corridor_cells,
                                         cfg["crate_n"], cfg["kinds"], ncol, story_req)
        if bad is not None:
            fail(bad)
            continue
        m_full = analyze_level(level, check_mandatory=True, require_cores=require_cores,
                               precomputed_reach=reach_final)
        if not m_full.get("solvable"):
            fail("final_unsolv")
            continue
        issues = depth_issues(m_full, world, is_boss=is_boss,
                              is_secret=is_secret, is_trial=is_trial)
        if issues:
            fail("fin_depth")
            if debug:
                stats.setdefault("issues", []).append(issues[:3])
            continue
        if trial_kind == "swipe_limit":
            val = int(m_full["swipes"])
            if solve(level, max_swipes=val, require_cores=require_cores) is None:
                fail("trial_swipe")
                continue
            level["trial"] = {"kind": "swipe_limit", "value": val}
        elif trial_kind == "time_limit":
            level["trial"] = {"kind": "time_limit",
                              "value": max(20, int(len(m_full["solution"]) * 3) + 15)}
        level["solution"] = m_full["solution"]
        if debug:
            print(f"DEBUG W{world} t{tier} lid={lid} attempts={attempt+1} "
                  f"time={time.time()-t_start:.1f}s stats={stats} "
                  f"key={m_full['key_actions']} act={m_full['actions']} "
                  f"sw={m_full['swipes']} foot={m_full['footprint']} "
                  f"branch={m_full['branch_cells']} issues={issues}", flush=True)
        return level, m_full, cfg, None
    if debug:
        print(f"DEBUG W{world} t{tier} lid={lid} FAIL attempts={max_attempts} "
              f"time={time.time()-t_start:.1f}s stats={stats}", flush=True)
    return None, None, None, None


# ---------------------------------------------------------------------------
# Deterministic build pipeline (parallel per-level generation).
# Completed levels are cached under the temp directory so an interrupted run
# can resume without recomputing the expensive solver-verified candidates.
# ---------------------------------------------------------------------------
NIGHT2_GEN_CACHE_VERSION = "night2-v4"
NIGHT2_GEN_CACHE_DIR = os.environ.get(
    "GRAVION_GEN_CACHE", os.path.join(tempfile.gettempdir(), "gravion_gen_cache"))


def _task_cache_path(task):
    safe_id = str(task["id"]).replace("/", "_")
    name = f"{task['kind']}_{task['world']}_{task['index']}_{safe_id}.json"
    return os.path.join(NIGHT2_GEN_CACHE_DIR, name)


def _cached_build_task(task):
    path = _task_cache_path(task)
    try:
        with open(path, encoding="utf-8") as f:
            cached = json.load(f)
        if cached.get("version") == NIGHT2_GEN_CACHE_VERSION and cached.get("task") == task:
            return task, cached["level"], cached["line"]
    except Exception:
        pass
    result = _build_task(task)
    try:
        os.makedirs(NIGHT2_GEN_CACHE_DIR, exist_ok=True)
        tmp = path + ".tmp.%d" % os.getpid()
        with open(tmp, "w", encoding="utf-8") as f:
            json.dump({"version": NIGHT2_GEN_CACHE_VERSION, "task": task,
                       "line": result[2], "level": result[1]}, f,
                      ensure_ascii=False)
        os.replace(tmp, path)
    except Exception:
        pass
    return result


def _safe_build_task(task):
    try:
        return _cached_build_task(task)
    except Exception:
        return task, None, traceback.format_exc(limit=4)


def _build_task(task):
    kind = task["kind"]
    w = task["world"]
    idx = task["index"]
    lid = task["id"]
    if kind == "boss":
        b = BOSS_LEVELS[lid]
        boss = {"key": b["key"], "name_ru": b["ru"], "name_en": b["en"], "cores": [],
                "phases": 3, "speed": b["speed"], "attack": b["attack"], "hp": b["hp"]}
        rng = random.Random(9000 + lid * 131)
        lvl, m, cfg, _ = make_level_candidate(w, idx, rng, lid, kind="normal",
                                              boss=boss, story_req=None)
        if lvl is None:
            raise RuntimeError(f"failed boss level {lid}")
        lvl["type"] = "boss"
        lvl["id"] = lid
        lvl["world"] = w
        lvl["index"] = idx
        lvl["name_ru"] = boss["name_ru"]
        lvl["name_en"] = boss["name_en"]
        lvl["story_record"] = None
        lvl["story_pickup"] = {"id": f"boss_{lid}"}
        lvl["hint_ru"], lvl["hint_en"] = BOSS_HINTS["ru"], BOSS_HINTS["en"]
        line = (f"level {lid:03d} w{w} boss   actions={m['actions']} swipes={m['swipes']} "
                f"key={m['key_actions']} footprint={m['footprint']} branch={m['branch_cells']} "
                f"mech={m['mechanics']} subgoals={m['mandatory_subgoals']}")
    elif kind == "normal":
        rng = random.Random(20261222 + lid * 97)
        story = task.get("story")
        lvl, m, cfg, _ = make_level_candidate(w, idx, rng, lid, kind="normal",
                                              story_req=story)
        if lvl is None:
            raise RuntimeError(f"failed level {lid} world {w} idx {idx}")
        lvl["type"] = "normal"
        lvl["id"] = lid
        lvl["world"] = w
        lvl["index"] = idx
        lvl["name_ru"], lvl["name_en"] = level_name(rng, w, idx, "normal")
        lvl["hint_ru"], lvl["hint_en"] = HINTS[w]
        if task.get("secret_unlock"):
            lvl["secret_unlock"] = task["secret_unlock"]
        line = (f"level {lid:03d} w{w} normal actions={m['actions']} swipes={m['swipes']} "
                f"key={m['key_actions']} footprint={m['footprint']} branch={m['branch_cells']} "
                f"mech={m['mechanics']} subgoals={m['mandatory_subgoals']}")
    elif kind == "secret":
        sid = task["id"]
        lvl = m = cfg = None
        for salt in (1, 0, 2, 3):
            rng = random.Random(7000 + idx * 97 + salt)
            lvl, m, cfg, _ = make_level_candidate(w, min(30, 8 + idx), rng, sid,
                                                  kind="secret", story_req=sid)
            if lvl is not None:
                break
        if lvl is None:
            raise RuntimeError(f"failed secret {idx}")
        lvl["type"] = "secret"
        lvl["id"] = sid
        lvl["world"] = w
        lvl["index"] = idx
        lvl["story_record"] = sid
        lvl["unlocked_by"] = f"level_{SECRET_UNLOCK_LEVELS[idx - 1]:03d}"
        lvl["name_ru"], lvl["name_en"] = level_name(rng, w, idx, "secret")
        lvl["hint_ru"], lvl["hint_en"] = HINTS[w]
        line = (f"secret {idx:02d} w{w}       actions={m['actions']} key={m['key_actions']} "
                f"footprint={m['footprint']} branch={m['branch_cells']} "
                f"mech={m['mechanics']} subgoals={m['mandatory_subgoals']}")
    else:
        tid = task["id"]
        tkind = task["trial_kind"]
        lvl = m = cfg = None
        for salt in (0, 1, 2, 3):
            rng = random.Random(5000 + idx * 113 + salt)
            lvl, m, cfg, _ = make_level_candidate(w, min(30, 8 + idx), rng, tid,
                                                  kind="trial", story_req=None,
                                                  trial_kind=tkind)
            if lvl is not None:
                break
        if lvl is None:
            raise RuntimeError(f"failed trial {idx}")
        lvl["type"] = "trial"
        lvl["id"] = tid
        lvl["world"] = w
        lvl["index"] = idx
        lvl["unlocked_by"] = "boss_20" if idx <= 5 else "boss_60"
        lvl["name_ru"], lvl["name_en"] = level_name(rng, w, idx, "trial")
        lvl["hint_ru"], lvl["hint_en"] = HINTS[w]
        line = (f"trial {idx:02d} w{w} {lvl['trial']['kind']} "
                f"actions={m['actions']} key={m['key_actions']}")
    return task, lvl, line


def main():
    import multiprocessing as mp
    build_story()
    secret_map = {lvl: f"secret_{i + 1:02d}" for i, lvl in enumerate(SECRET_UNLOCK_LEVELS)}
    tasks = []
    for w in range(1, 6):
        for idx in range(1, 31):
            lvl_id = (w - 1) * 30 + idx
            if lvl_id in BOSS_LEVELS:
                tasks.append({"kind": "boss", "world": w, "index": idx, "id": lvl_id})
            else:
                story = None
                if lvl_id in STORY_PICKUP_LEVELS:
                    rec_i = min(14, STORY_PICKUP_LEVELS.index(lvl_id) + 1)
                    story = f"rec_{rec_i:02d}"
                tasks.append({"kind": "normal", "world": w, "index": idx, "id": lvl_id,
                              "story": story, "secret_unlock": secret_map.get(lvl_id)})
    for i in range(1, 16):
        w = ((i - 1) * 5 // 15) + 1
        tasks.append({"kind": "secret", "world": w, "index": i, "id": f"secret_{i:02d}"})
    for i in range(1, 11):
        w = (i - 1) % 5 + 1
        tkind = "swipe_limit" if i % 2 == 1 else "time_limit"
        tasks.append({"kind": "trial", "world": w, "index": i, "id": f"trial_{i:02d}",
                      "trial_kind": tkind})

    jobs = int(os.environ.get("GRAVION_JOBS", "0") or 0)
    if jobs <= 0:
        jobs = min(4, os.cpu_count() or 1)
    results = {}

    failures = []

    def handle(res):
        task, lvl, line = res
        if lvl is None:
            failures.append((task, line))
            print(f"FAIL task={task}: {line}", flush=True)
            return
        results[(task["kind"] if task["kind"] in ("secret", "trial") else "main",
                 task["world"], task["index"])] = lvl
        print(line, flush=True)

    if jobs <= 1:
        for t in tasks:
            handle(_safe_build_task(t))
    else:
        ctx = mp.get_context("fork")
        with ctx.Pool(processes=jobs) as pool:
            for res in pool.imap_unordered(_safe_build_task, tasks, chunksize=1):
                handle(res)
    if failures:
        raise RuntimeError(f"{len(failures)} level task(s) failed; successful results are cached")

    total_main = 0
    for w in range(1, 6):
        levels = []
        for idx in range(1, 31):
            lvl = results[("main", w, idx)]
            levels.append(lvl)
        total_main += len(levels)
        WORLD_INFO[w - 1]["levels"] = levels
        with open(os.path.join(ROOT, "levels", f"world_{w:02d}.json"), "w", encoding="utf-8") as f:
            json.dump({"world": w, "name_ru": WORLD_INFO[w - 1]["name_ru"],
                       "name_en": WORLD_INFO[w - 1]["name_en"],
                       "palette": WORLD_INFO[w - 1]["palette"],
                       "levels": levels}, f, ensure_ascii=False, indent=1)

    secrets = []
    for i in range(1, 16):
        w = ((i - 1) * 5 // 15) + 1
        secrets.append(results[("secret", w, i)])
    with open(os.path.join(ROOT, "levels", "secrets.json"), "w", encoding="utf-8") as f:
        json.dump({"secrets": secrets}, f, ensure_ascii=False, indent=1)

    trials = []
    for i in range(1, 11):
        w = (i - 1) % 5 + 1
        trials.append(results[("trial", w, i)])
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
    print(f"DONE: {total_main} main, 7 bosses included, {len(secrets)} secrets, "
          f"{len(trials)} trials", flush=True)


if __name__ == "__main__":
    main()
