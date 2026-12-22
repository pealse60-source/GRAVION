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
from level_solver import solve, reachable_cells, trace_positions, COLS, ROWS, DIR_LIST  # noqa: E402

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


def empty_grid():
    g = [["." for _ in range(COLS)] for _ in range(ROWS)]
    for x in range(COLS):
        g[0][x] = "#"
        g[ROWS - 1][x] = "#"
    for y in range(ROWS):
        g[y][0] = "#"
        g[y][COLS - 1] = "#"
    return g


def grid_to_strings(g):
    return ["".join(row) for row in g]


def random_layout(rng, world, tier):
    g = empty_grid()
    style = rng.choice(["platforms", "pillars", "chambers", "stairs", "mixed"])
    n_blocks = 7 + tier // 4 + world + rng.randint(0, 4)

    def add_rect(x, y, w, h, ch="#"):
        for yy in range(y, min(y + h, ROWS - 1)):
            for xx in range(x, min(x + w, COLS - 1)):
                if 1 <= yy < ROWS - 1 and 1 <= xx < COLS - 1:
                    g[yy][xx] = ch

    for _ in range(n_blocks):
        kind = style
        if style == "mixed":
            kind = rng.choice(["platforms", "pillars", "chambers", "stairs"])
        if kind == "platforms":
            w = rng.randint(3, 8)
            x = rng.randint(1, COLS - 2 - w)
            y = rng.randint(2, ROWS - 4)
            add_rect(x, y, w, 1)
        elif kind == "pillars":
            x = rng.randint(3, COLS - 4)
            h = rng.randint(2, 7)
            if rng.random() < 0.5:
                y = rng.randint(1, ROWS - 2 - h)
            else:
                y = ROWS - 2 - h
            if rng.random() < 0.25:
                add_rect(x, y, 2, h)
            else:
                add_rect(x, y, 1, h)
        elif kind == "chambers":
            w = rng.randint(2, 5)
            h = rng.randint(2, 3)
            x = rng.randint(1, COLS - 2 - w)
            y = rng.randint(2, ROWS - 3 - h)
            add_rect(x, y, w, h)
        else:  # stairs
            x = rng.randint(2, 12)
            y = rng.randint(4, 12)
            step = rng.choice([1, -1])
            for k in range(rng.randint(3, 5)):
                add_rect(x + k * 3, y + k * step, 3, 1)
    # keep a guaranteed pocket around start
    clear = [(2, 16), (3, 16), (2, 15), (3, 15), (2, 14)]
    for (x, y) in clear:
        g[y][x] = "."
    return g


def pick_exit(rng, g, start):
    candidates = []
    for y in range(1, ROWS - 1):
        for x in range(1, COLS - 1):
            if g[y][x] != ".":
                continue
            if abs(x - start[0]) + abs(y - start[1]) < 12:
                continue
            supported = False
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < COLS and 0 <= ny < ROWS and g[ny][nx] == "#":
                    supported = True
                    break
            if supported:
                candidates.append((x, y))
    if not candidates:
        return None
    # bias to horizontally far cells
    candidates.sort(key=lambda c: abs(c[0] - start[0]), reverse=True)
    top = candidates[:max(6, len(candidates) // 3)]
    return rng.choice(top)


def make_base_room(rng, world, tier, need_swipes):
    for attempt in range(160):
        g = random_layout(rng, world, tier)
        start = (2, 16)
        # ensure start pocket free
        for (cx, cy) in ((2, 16), (3, 16), (2, 15), (3, 15), (2, 14), (3, 14)):
            g[cy][cx] = "."
        ex = pick_exit(rng, g, start)
        if ex is None:
            continue
        g[16][2] = "P"
        g[ex[1]][ex[0]] = "E"
        level = {
            "grid": grid_to_strings(g),
            "player_start": {"x": start[0], "y": start[1]},
            "exit": {"x": ex[0], "y": ex[1]},
        }
        sol = solve(level)
        if sol is None:
            continue
        sw = sum(1 for a in sol if a.startswith("S:"))
        if sw < need_swipes:
            continue
        if len(sol) > 110 or len(sol) < 3:
            continue
        return g, level, sol
    return None, None, None


def mark_path(level, sol):
    try:
        return trace_positions(level, sol)
    except Exception:
        return set()


def add_door_button(level, sol, rng):
    g = [list(r) for r in level["grid"]]
    visited = mark_path(level, sol)
    visited = {v for v in visited if g[v[1]][v[0]] in (".", "P", "E")}
    visited.discard((level["player_start"]["x"], level["player_start"]["y"]))
    visited.discard((level["exit"]["x"], level["exit"]["y"]))
    cand = [v for v in visited if g[v[1]][v[0]] == "."]
    rng.shuffle(cand)
    for (dx, dy) in cand[:10]:
        g2 = [row[:] for row in g]
        g2[dy][dx] = "D"
        lvl2 = dict(level)
        lvl2["grid"] = grid_to_strings(g2)
        # cells reachable before buttons
        reach = reachable_cells(lvl2)
        bc = [(x, y) for (x, y) in reach if g2[y][x] == "."]
        rng.shuffle(bc)
        for (bx, by) in bc[:12]:
            g3 = [row[:] for row in g2]
            g3[by][bx] = "B"
            lvl3 = dict(lvl2)
            lvl3["grid"] = grid_to_strings(g3)
            s3 = solve(lvl3)
            if s3 is None:
                continue
            # essential check: door never opens (replace D with #)
            g4 = [row[:] for row in g3]
            g4[dy][dx] = "#"
            lvl4 = dict(lvl2)
            lvl4["grid"] = grid_to_strings(g4)
            if solve(lvl4) is not None:
                continue
            return g3, lvl3, s3
    return None


def add_breakables(level, sol, rng, count):
    g = [list(r) for r in level["grid"]]
    visited = mark_path(level, sol)
    cand = [v for v in visited if g[v[1]][v[0]] == "." and
            v != (level["player_start"]["x"], level["player_start"]["y"]) and
            v != (level["exit"]["x"], level["exit"]["y"])]
    rng.shuffle(cand)
    added = 0
    for (x, y) in cand:
        if added >= count:
            break
        g[y][x] = "X"
        added += 1
    if added:
        level = dict(level)
        level["grid"] = grid_to_strings(g)
        # X is passable for solver; solution remains valid
    return level


def add_portals(level, sol, rng):
    g = [list(r) for r in level["grid"]]
    visited = mark_path(level, sol)
    free = [(x, y) for y in range(1, ROWS - 1) for x in range(1, COLS - 1)
            if g[y][x] == "." and (x, y) not in visited]
    if len(free) < 2:
        return level
    a, b = rng.sample(free, 2)
    g2 = [row[:] for row in g]
    g2[a[1]][a[0]] = "T"
    g2[b[1]][b[0]] = "t"
    lvl2 = dict(level)
    lvl2["grid"] = grid_to_strings(g2)
    if solve(lvl2) is not None:
        return lvl2
    return level


def add_hazards(level, sol, rng, count):
    g = [list(r) for r in level["grid"]]
    visited = mark_path(level, sol)
    start = (level["player_start"]["x"], level["player_start"]["y"])
    ex = (level["exit"]["x"], level["exit"]["y"])
    free = [(x, y) for y in range(1, ROWS - 1) for x in range(1, COLS - 1)
            if g[y][x] == "." and (x, y) not in visited and
            abs(x - start[0]) + abs(y - start[1]) > 4 and
            abs(x - ex[0]) + abs(y - ex[1]) > 3]
    rng.shuffle(free)
    added = 0
    cur_sol = sol
    for (x, y) in free:
        if added >= count:
            break
        old = g[y][x]
        g[y][x] = "^"
        lvl2 = dict(level)
        lvl2["grid"] = grid_to_strings(g)
        s2 = solve(lvl2)
        if s2 is not None:
            level = lvl2
            cur_sol = s2
            added += 1
        else:
            g[y][x] = old
    return level, cur_sol


def add_platforms(level, sol, rng):
    g = [list(r) for r in level["grid"]]
    visited = mark_path(level, sol)
    free = [(x, y) for y in range(1, ROWS - 1) for x in range(1, COLS - 1)
            if g[y][x] == "." and (x, y) not in visited]
    if len(free) < 2:
        return level
    x1, y1 = rng.choice(free)
    cands = [(x, y) for (x, y) in free if abs(x - x1) + abs(y - y1) >= 4]
    if not cands:
        return level
    x2, y2 = rng.randrange(1, COLS - 1), rng.randrange(1, ROWS - 1)
    # choose target on free non-visited cell
    cands = [c for c in free if abs(c[0] - x1) + abs(c[1] - y1) >= 3]
    if not cands:
        return level
    x2, y2 = rng.choice(cands)
    lvl2 = dict(level)
    lvl2["platforms"] = [{"x": x1, "y": y1, "to_x": x2, "to_y": y2, "channel": -1}]
    if solve(lvl2) is not None:
        return lvl2
    return level


def populate_extras(level, sol, rng, world, tier, lvl_id, has_door):
    used = set()
    g = [list(r) for r in level["grid"]]
    for y in range(ROWS):
        for x in range(COLS):
            if g[y][x] != ".":
                used.add((x, y))
    visited = mark_path(level, sol)

    # platform bridges
    if rng.random() < 0.35 and not has_door:
        lvl2 = add_platforms(level, sol, rng)
        if lvl2 is not level:
            level = lvl2
            for p in level.get("platforms", []):
                used.add((p["x"], p["y"]))
                used.add((p["to_x"], p["to_y"]))

    # crates (off critical path)
    crates = []
    crate_kinds = ["normal"]
    if world == 2:
        crate_kinds = ["normal", "heavy", "normal", "heavy"]
    elif world == 3:
        crate_kinds = ["normal", "energy", "normal"]
    elif world == 4:
        crate_kinds = ["normal", "magnetic", "breakable", "energy"]
    elif world == 5:
        crate_kinds = ["energy", "heavy", "magnetic", "normal"]
    n_crates = 1 + (1 if tier > 6 and rng.random() < 0.55 else 0) + (1 if tier > 16 and rng.random() < 0.35 else 0)
    reach_all = reachable_cells(level)
    crate_cands = [(x, y) for (x, y) in reach_all
                   if (x, y) not in visited and (x, y) not in used and
                   g[y][x] == "."]
    rng.shuffle(crate_cands)
    for (x, y) in crate_cands[:n_crates]:
        crates.append({"x": x, "y": y, "kind": rng.choice(crate_kinds)})
        used.add((x, y))
    if crates:
        level["crates"] = crates

    # hazards
    if world >= 1 and tier >= (3 if world == 1 else 1) and rng.random() < 0.7:
        count = 1 + (1 if tier > 12 else 0) + (1 if world >= 4 else 0)
        level, sol = add_hazards(level, sol, rng, count)

    # breakables on path (passable for solver)
    if tier >= (5 if world == 1 else 3) and rng.random() < 0.5:
        level = add_breakables(level, sol, rng, 1 + (1 if tier > 15 else 0))

    # portals in scientific world and later
    if world >= 3 and rng.random() < 0.45:
        lvl2 = add_portals(level, sol, rng)
        if lvl2 is not level:
            level = lvl2

    # recompute reachable for collectibles
    reach = reachable_cells(level)
    g = [list(r) for r in level["grid"]]
    for (x, y) in ((level["player_start"]["x"], level["player_start"]["y"]),
                   (level["exit"]["x"], level["exit"]["y"])):
        used.add((x, y))
    for p in level.get("platforms", []):
        used.add((p["x"], p["y"]))
        used.add((p["to_x"], p["to_y"]))
    for c in level.get("crates", []):
        used.add((c["x"], c["y"]))
    cols = []
    pool = [c["id"] for c in COLLECTIBLES if c["world"] == world]
    n_col = 1 + (1 if tier > 8 else 0) + (1 if tier > 18 and rng.random() < 0.5 else 0)
    col_cands = [(x, y) for (x, y) in reach
                 if (x, y) not in used and g[y][x] == "."]
    # prefer off-path cells first
    col_cands.sort(key=lambda c: (c in visited, c[0], c[1]))
    rng.shuffle(col_cands[:max(1, len(col_cands) // 2)])
    for k, (x, y) in enumerate(col_cands[:n_col]):
        cols.append({"x": x, "y": y, "uid": f"l{lvl_id if isinstance(lvl_id, str) else f'{lvl_id:03d}'}_{k}",
                     "def": pool[(tier + k) % len(pool)]})
        used.add((x, y))
    if cols:
        level["collectibles"] = cols
    level["_used_cells"] = sorted(used)
    level["_solution"] = sol
    return level


def level_name(rng, world, idx, kind="normal"):
    t_ru, t_en = TITLES[(world * 7 + idx) % len(TITLES)]
    w_ru, w_en = WORLD_WORDS[world - 1]
    if kind == "secret":
        return f"Секрет: {t_ru}", f"Secret: {t_en}"
    if kind == "trial":
        return f"Испытание: {t_ru}", f"Trial: {t_en}"
    return f"{t_ru} ({w_ru} {world}-{idx})", f"{t_en} ({w_en} {world}-{idx})"


STORY_PICKUP_LEVELS = [3, 6, 9, 12, 15, 18, 24, 27, 33, 36, 42, 45, 51, 54, 63, 66, 72, 75, 81, 84, 93, 96, 102, 105, 111, 114, 123, 126, 132, 135, 141, 144]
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


def make_boss_level(lvl_id):
    world = (lvl_id - 1) // 30 + 1
    idx = (lvl_id - 1) % 30 + 1
    boss = BOSS_LEVELS[lvl_id]
    rng = random.Random(9000 + lvl_id * 131)
    for attempt in range(200):
        g = empty_grid()
        # arena platforms
        for _ in range(10 + world):
            w = rng.randint(3, 8)
            x = rng.randint(2, COLS - 2 - w)
            y = rng.randint(3, ROWS - 5)
            for xx in range(x, x + w):
                g[y][xx] = "#"
        # vertical pillars
        for _ in range(3 + world // 2):
            x = rng.randint(4, COLS - 5)
            h = rng.randint(2, 4)
            y = rng.randint(2, ROWS - 3 - h)
            for yy in range(y, y + h):
                g[yy][x] = "#"
        start = (2, 16)
        for (cx, cy) in ((2, 16), (3, 16), (2, 15), (3, 15), (2, 14), (3, 14)):
            g[cy][cx] = "."
        g[16][2] = "P"
        ex = pick_exit(rng, g, start)
        if ex is None:
            continue
        g[ex[1]][ex[0]] = "E"
        # core positions: spread out, free, adjacent to wall
        cores = []
        tries = 0
        while len(cores) < 3 and tries < 300:
            tries += 1
            x = rng.randint(5, COLS - 6)
            y = rng.randint(2, ROWS - 3)
            if g[y][x] != "." or (x, y) in [(c["x"], c["y"]) for c in cores]:
                continue
            if abs(x - start[0]) + abs(y - start[1]) < 8:
                continue
            if abs(x - ex[0]) + abs(y - ex[1]) < 3:
                continue
            near_wall = any(0 <= x + dx < COLS and 0 <= y + dy < ROWS and g[y + dy][x + dx] == "#"
                            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
            if not near_wall:
                continue
            if all(abs(x - c["x"]) + abs(y - c["y"]) >= 7 for c in cores):
                cores.append({"x": x, "y": y})
        if len(cores) < 3:
            continue
        base = {
            "grid": grid_to_strings(g),
            "player_start": {"x": start[0], "y": start[1]},
            "exit": {"x": ex[0], "y": ex[1]},
            "boss": {
                "key": boss["key"], "name_ru": boss["ru"], "name_en": boss["en"],
                "cores": cores, "phases": 3, "speed": boss["speed"], "attack": boss["attack"],
                "hp": boss["hp"]
            }
        }
        sol = solve(base, require_cores=True)
        if sol is None:
            continue
        # features
        rng2 = random.Random(lvl_id * 17 + 5)
        level = populate_extras(base, sol, rng2, world, min(30, idx), lvl_id, False)
        if solve(level, require_cores=True) is None:
            continue
        level["type"] = "boss"
        level["id"] = lvl_id
        level["world"] = world
        level["index"] = idx
        level["name_ru"], level["name_en"] = boss["ru"], boss["en"]
        level["story_record"] = None
        level["story_pickup"] = {"id": f"boss_{lvl_id}"}
        level["hint_ru"] = "Коснитесь всех энергетических ядер босса, уклоняясь от атак, затем доберитесь до выхода."
        level["hint_en"] = "Touch all boss energy cores while dodging attacks, then reach the exit."
        level["solution"] = level.pop("_solution")
        level.pop("_used_cells", None)
        return level
    raise RuntimeError(f"failed boss level {lvl_id}")


def make_level(lvl_id, world, idx, rng, kind="normal", need_swipes=2, secret_unlock=None, story_pickup=None):
    tier = idx if kind == "normal" else min(30, idx + 8)
    for outer in range(60):
        g, level, sol = make_base_room(rng, world, tier, need_swipes)
        if level is None:
            continue
        has_door = False
        if kind == "normal" and idx >= (4 if world == 1 else 2) and rng.random() < 0.55:
            res = add_door_button(level, sol, rng)
            if res is not None:
                g, level, sol = res
                has_door = True
        if has_door:
            # doors in grid; used cells computed in populate_extras
            pass
        level = populate_extras(level, sol, rng, world, tier, lvl_id, has_door)
        sol = level.pop("_solution")
        used = set(tuple(c) for c in level.pop("_used_cells", []))
        g = [list(r) for r in level["grid"]]
        # story pickup placement
        if story_pickup:
            reach = reachable_cells(level)
            cand = [c for c in reach if g[c[1]][c[0]] == "." and c not in used]
            if cand:
                rng.shuffle(cand)
                x, y = cand[0]
                level["story_pickup"] = {"x": x, "y": y, "id": story_pickup}
                used.add((x, y))
            else:
                level["story_pickup"] = {"id": story_pickup}
        level["type"] = kind
        level["id"] = lvl_id
        level["world"] = world
        level["index"] = idx
        level["name_ru"], level["name_en"] = level_name(rng, world, idx, kind)
        hint_ru = rng.choice([
            "Смените гравитацию свайпом, чтобы добраться до новой поверхности.",
            "Кнопки открывают двери навсегда. Ящики тоже нажимают на кнопки.",
            "Порталы мгновенно переносят робота и объекты.",
            "Трещины на блоках означают, что их можно разрушить.",
            "Используйте стены и потолок — гравитация работает в четырёх направлениях.",
        ])
        hint_en = rng.choice([
            "Swipe to change gravity and reach a new surface.",
            "Buttons permanently open doors. Crates can press them too.",
            "Portals instantly move the robot and objects.",
            "Cracked blocks can be destroyed on contact.",
            "Walls and ceilings are walkable - gravity works in four directions.",
        ])
        level["hint_ru"] = hint_ru
        level["hint_en"] = hint_en
        level["solution"] = sol
        if secret_unlock:
            level["secret_unlock"] = secret_unlock
        if kind == "trial":
            sw = sum(1 for a in sol if a.startswith("S:"))
            if idx % 2 == 1:
                level["trial"] = {"kind": "swipe_limit", "value": sw + 1}
                if solve(level, max_swipes=sw + 1) is None:
                    continue
            else:
                secs = int(len(sol) * 0.55) + 18
                level["trial"] = {"kind": "time_limit", "value": secs}
        return level
    raise RuntimeError(f"failed level {lvl_id} world {world} idx {idx}")


def main():
    build_story()
    rng = random.Random(20261222)
    args = set(sys.argv[1:])
    target_worlds = {int(a[1:]) for a in args if a.startswith("w") and a[1:].isdigit()}
    do_all = len(args) == 0
    secret_counter = 0
    secret_map = {lvl: f"secret_{i + 1:02d}" for i, lvl in enumerate(SECRET_UNLOCK_LEVELS)}

    for w in range(1, 6):
        if not do_all and target_worlds and w not in target_worlds:
            continue
        if not do_all and not target_worlds:
            continue
        levels = []
        for idx in range(1, 31):
            lvl_id = (w - 1) * 30 + idx
            if lvl_id in BOSS_LEVELS:
                lvl = make_boss_level(lvl_id)
            else:
                need_swipes = max(1, min(6, 1 + idx // 6 + (w - 1)))
                sp = None
                if lvl_id in STORY_PICKUP_LEVELS:
                    rec_idx = STORY_PICKUP_LEVELS.index(lvl_id) + 1
                    rec_idx = min(rec_idx, 14)
                    sp = f"rec_{rec_idx:02d}"
                lvl = make_level(lvl_id, w, idx, rng, "normal", need_swipes,
                                 secret_map.get(lvl_id), sp)
            levels.append(lvl)
            print(f"level {lvl_id:03d} w{w} {lvl['type']:6s} actions={len(lvl.get('solution', []))} "
                  f"swipes={sum(1 for a in lvl.get('solution', []) if a.startswith('S:'))} "
                  f"collect={len(lvl.get('collectibles', []))}")
        WORLD_INFO[w - 1]["levels"] = levels
        with open(os.path.join(ROOT, "levels", f"world_{w:02d}.json"), "w", encoding="utf-8") as f:
            json.dump({"world": w, "name_ru": WORLD_INFO[w - 1]["name_ru"],
                       "name_en": WORLD_INFO[w - 1]["name_en"],
                       "palette": WORLD_INFO[w - 1]["palette"],
                       "levels": levels}, f, ensure_ascii=False, indent=1)

    # Secrets
    secrets = []
    if do_all or "secrets" in args:
        for i in range(1, 16):
            w = ((i - 1) * 5 // 15) + 1
            r = random.Random(7000 + i * 97)
            kind = "secret"
            lvl = make_level(f"secret_{i:02d}", w, i, r, kind, min(6, 3 + i // 4),
                             story_pickup=f"secret_{i:02d}")
            lvl["story_record"] = f"secret_{i:02d}"
            lvl["unlocked_by"] = f"level_{SECRET_UNLOCK_LEVELS[i - 1]:03d}"
            secrets.append(lvl)
            print(f"secret {i:02d} solved actions={len(lvl['solution'])}", flush=True)
        with open(os.path.join(ROOT, "levels", "secrets.json"), "w", encoding="utf-8") as f:
            json.dump({"secrets": secrets}, f, ensure_ascii=False, indent=1)

    # Trials
    trials = []
    if do_all or "trials" in args:
        for i in range(1, 11):
            w = (i - 1) % 5 + 1
            r = random.Random(5000 + i * 113)
            lvl = make_level(f"trial_{i:02d}", w, i, r, "trial", min(7, 3 + i // 2))
            lvl["unlocked_by"] = "boss_20" if i <= 5 else "boss_60"
            trials.append(lvl)
            print(f"trial {i:02d} kind={lvl['trial']} solved actions={len(lvl['solution'])}", flush=True)
        with open(os.path.join(ROOT, "levels", "trials.json"), "w", encoding="utf-8") as f:
            json.dump({"trials": trials}, f, ensure_ascii=False, indent=1)

    # Worlds meta
    meta = {"worlds": [{"id": w["id"], "name_ru": w["name_ru"], "name_en": w["name_en"],
                        "desc_ru": w["desc_ru"], "desc_en": w["desc_en"],
                        "palette": w["palette"]} for w in WORLD_INFO]}
    with open(os.path.join(ROOT, "resources", "worlds.json"), "w", encoding="utf-8") as f:
        json.dump(meta, f, ensure_ascii=False, indent=1)

    # Collectibles
    with open(os.path.join(ROOT, "resources", "collectibles.json"), "w", encoding="utf-8") as f:
        json.dump({"collectibles": COLLECTIBLES}, f, ensure_ascii=False, indent=1)

    # Story
    with open(os.path.join(ROOT, "resources", "story.json"), "w", encoding="utf-8") as f:
        json.dump({"records": STORY_LIST}, f, ensure_ascii=False, indent=1)

    print(f"DONE: {sum(len(w['levels']) for w in WORLD_INFO)} main, 7 bosses included, {len(secrets)} secrets, {len(trials)} trials")


if __name__ == "__main__":
    main()
