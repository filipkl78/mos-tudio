#!/usr/bin/env python3
"""
Generuje ikony kasy z zestawu Lucide (licencja ISC, https://lucide.dev):
  - kasa/src/main/java/pl/mostudio/kasa/ui/icons/Icons.kt  (Compose ImageVector)
  - kasa/src/main/assets/web/icons.js                      (panel i strona na telefon)

Użycie:
  npm pack lucide-static && tar -xzf lucide-static-*.tgz
  python3 kasa/tools/make_icons.py package/icons
Kilka piktogramów produktów (masło, pomidor, chleb…) jest narysowanych tutaj, w tym samym stylu.
"""
import json
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]

# nazwa w kodzie -> nazwa pliku Lucide
UI = {
    "cart": "shopping-cart", "basket": "shopping-basket", "bag": "shopping-bag", "scan": "scan-barcode",
    "scanLine": "scan-line", "barcode": "barcode", "search": "search", "help": "hand", "language": "languages",
    "globe": "globe", "card": "credit-card", "loyalty": "id-card", "recycle": "recycle", "close": "x",
    "back": "chevron-left", "next": "chevron-right", "down": "chevron-down", "up": "chevron-up",
    "arrowLeft": "arrow-left", "arrowRight": "arrow-right", "plus": "plus", "minus": "minus", "trash": "trash-2",
    "edit": "pencil", "check": "check", "checkCircle": "circle-check", "xCircle": "circle-x",
    "alert": "triangle-alert", "info": "info", "lock": "lock", "unlock": "lock-open", "user": "user",
    "users": "users", "settings": "settings", "sliders": "sliders-horizontal", "clock": "clock",
    "timer": "timer", "calendar": "calendar", "bell": "bell", "volume": "volume-2", "volumeOff": "volume-x",
    "accessibility": "accessibility", "textSize": "a-large-small", "contrast": "contrast", "eye": "eye",
    "sun": "sun", "moon": "moon", "printer": "printer", "receipt": "receipt", "receiptText": "receipt-text",
    "file": "file-text", "qr": "qr-code", "phone": "smartphone", "monitor": "monitor", "tablet": "tablet",
    "wifi": "wifi", "battery": "battery-medium", "power": "power", "logout": "log-out", "refresh": "refresh-cw",
    "undo": "undo-2", "history": "history", "list": "list", "listChecks": "list-checks",
    "clipboard": "clipboard-list", "parcel": "package", "boxes": "boxes", "truck": "truck",
    "warehouse": "warehouse", "store": "store", "tag": "tag", "tags": "tags", "percent": "percent",
    "badgePercent": "badge-percent", "gift": "gift", "ticket": "ticket", "ticketPercent": "ticket-percent",
    "star": "star", "award": "award", "trophy": "trophy", "sticker": "sticker", "smile": "smile",
    "laugh": "laugh", "meh": "meh", "frown": "frown", "angry": "angry", "heart": "heart",
    "handCoins": "hand-coins", "banknote": "banknote", "coins": "coins", "wallet": "wallet",
    "piggy": "piggy-bank", "calculator": "calculator", "keyboard": "keyboard", "scale": "scale",
    "weight": "weight", "camera": "camera", "image": "image", "mapPin": "map-pin", "grid": "layout-grid",
    "chartBar": "chart-column", "chartLine": "chart-line", "pie": "chart-pie", "trendUp": "trending-up",
    "trendDown": "trending-down", "download": "download", "upload": "upload", "send": "send",
    "message": "message-square", "megaphone": "megaphone", "pause": "pause", "play": "play",
    "shield": "shield-check", "key": "key-round", "building": "building-2", "baby": "baby",
    "gamepad": "gamepad-2", "dice": "dice-5", "graduation": "graduation-cap", "puzzle": "puzzle",
    "target": "target", "flag": "flag", "scissors": "scissors", "ban": "ban", "hourglass": "hourglass",
    "leaf": "leaf", "filter": "funnel", "sort": "arrow-up-down", "copy": "copy", "share": "share-2",
    "link": "link", "external": "external-link", "maximize": "maximize", "notebook": "notebook-pen",
    "ruler": "ruler", "cake": "cake", "party": "party-popper", "zap": "zap", "crown": "crown",
    "medal": "medal", "calendarClock": "calendar-clock", "alarm": "alarm-clock", "cpu": "cpu", "bug": "bug",
    "database": "database", "hardDrive": "hard-drive", "pin": "pin", "square": "square",
    "squareCheck": "square-check", "home": "house", "menu": "menu", "more": "ellipsis", "mail": "mail",
    "phoneCall": "phone", "moveDown": "move-down", "pinOff": "pin-off", "eraser": "eraser",
    "arrowDownUp": "arrow-down-up", "circleDot": "circle-dot", "hash": "hash", "layers": "layers",
    "presentation": "presentation", "tv": "tv", "plug": "plug", "sunMoon": "sun-moon", "sigma": "sigma",
    "listOrdered": "list-ordered", "fileDown": "file-down", "save": "save", "rotate": "rotate-ccw",
    "handHelping": "hand-helping", "badgeCheck": "badge-check", "circleHelp": "circle-help",
    "messageAlert": "message-square-warning", "lightbulb": "lightbulb", "spellCheck": "spell-check",
    "trafficCone": "traffic-cone", "construction": "construction", "packageX": "package-x",
    "packageCheck": "package-check", "packagePlus": "package-plus", "packageMinus": "package-minus",
    "calendarX": "calendar-x", "pencilRuler": "pencil-ruler", "type": "type", "squareStack": "square-stack",
}

# piktogram produktu -> (plik Lucide albo None = własny rysunek, etykieta, emoji z poprzednich wersji)
PICTOGRAMS = {
    "milk": ("milk", "Mleko", "🥛"), "cheese": ("cheese", "Ser", "🧀"), "egg": ("egg", "Jaja", "🥚"),
    "butter": (None, "Masło", "🧈"), "yogurt": (None, "Jogurt", "🥣"), "pasta": (None, "Makaron", "🍝"),
    "rice": ("bowl-chopsticks", "Ryż", "🍚"), "flour": ("wheat", "Mąka", "🌾"), "sugar": ("box", "Cukier", "🧂"),
    "coffee": ("coffee", "Kawa", "☕"), "tea": (None, "Herbata", "🍵"), "chocolate": ("chocolate-bar", "Czekolada", "🍫"),
    "water": (None, "Woda", "💧"), "juice": ("carton", "Sok", "🧃"), "soda": ("can-soda", "Napój", "🥤"),
    "beer": ("beer", "Piwo", "🍺"), "wine": ("wine", "Wino", "🍷"), "chips": (None, "Chipsy", ""),
    "oats": (None, "Płatki", ""), "toothpaste": ("toothbrush", "Pasta do zębów", "🪥"),
    "shampoo": (None, "Szampon", "🧴"), "toiletPaper": (None, "Papier", "🧻"), "dishSoap": (None, "Płyn", "🧽"),
    "bag": ("shopping-bag", "Torba", "🛍️"), "reusableBag": (None, "Torba wielorazowa", "👜"),
    "banana": ("banana", "Banany", "🍌"), "apple": ("apple", "Jabłka", "🍎"), "tomato": (None, "Pomidory", "🍅"),
    "potato": (None, "Ziemniaki", "🥔"), "carrot": ("carrot", "Marchew", "🥕"), "onion": (None, "Cebula", "🧅"),
    "cucumber": (None, "Ogórki", "🥒"), "lemon": ("citrus", "Cytryny", "🍋"), "bun": (None, "Bułka", ""),
    "bread": (None, "Chleb", "🍞"), "croissant": ("croissant", "Rogal", "🥐"), "baguette": (None, "Bagietka", "🥖"),
    "grape": ("grape", "Winogrona", "🍇"), "cherry": ("cherry", "Wiśnie", "🍒"), "broccoli": ("broccoli", "Brokuł", "🥦"),
    "lettuce": ("leafy-green", "Sałata", "🥬"), "avocado": ("avocado", "Awokado", "🥑"), "mango": ("mango", "Mango", "🥭"),
    "pizza": ("pizza", "Pizza", "🍕"), "sandwich": ("sandwich", "Kanapka", "🥪"), "cookie": ("cookie", "Ciastka", "🍪"),
    "candy": ("candy", "Cukierki", "🍬"), "lollipop": ("lollipop", "Lizak", "🍭"), "donut": ("donut", "Pączek", "🍩"),
    "cupcake": ("cupcake", "Babeczka", "🧁"), "cake": ("cake-slice", "Ciasto", "🍰"), "iceCream": ("ice-cream-cone", "Lody", "🍦"),
    "popcorn": ("popcorn", "Popcorn", "🍿"), "fish": ("fish", "Ryba", "🐟"), "meat": ("beef", "Mięso", "🥩"),
    "chicken": ("drumstick", "Kurczak", "🍗"), "ham": ("ham", "Szynka", "🍖"), "bacon": ("bacon", "Boczek", "🥓"),
    "nut": ("nut", "Orzechy", "🥜"), "bean": ("bean", "Fasola", "🫘"), "soup": ("soup", "Zupa", "🍲"),
    "can": ("can", "Konserwa", "🥫"), "groceries": ("groceries", "Zakupy", "🛒"), "baby": ("baby", "Dla dzieci", "🍼"),
    "pet": ("paw-print", "Dla zwierząt", "🐾"), "flower": ("flower-2", "Kwiaty", "💐"), "pill": ("pill", "Apteczka", "💊"),
    "battery": ("battery-full", "Baterie", "🔋"), "giftCard": ("gift", "Karta podarunkowa", "🎁"),
    "toy": ("puzzle", "Zabawki", "🧸"), "book": ("book-open", "Książki", "📚"), "pen": ("pen-line", "Papiernicze", "✏️"),
    "spray": ("spray-can", "Środki czystości", "🧼"), "other": ("package", "Inne", "📦"),
}

# Własne piktogramy w stylu Lucide (siatka 24×24, linia 2, zaokrąglone końce)
CUSTOM = {
    "butter": ["M2 13h15v7H2z", "M2 13l5-5h15l-5 5", "M22 8v7l-5 5", "M6 16.5h7"],
    "yogurt": ["M5 8l1.4 11.2a2 2 0 0 0 2 1.8h7.2a2 2 0 0 0 2-1.8L19 8", "M4 8h16", "M6 8V6a2 2 0 0 1 2-2h8a2 2 0 0 1 2 2v2", "M6.6 12h10.8"],
    "pasta": ["M8 3c-1 6 1 12 0 18", "M12 3v18", "M16 3c1 6-1 12 0 18", "M6 12h12"],
    "tea": ["M4 9h12v6a5 5 0 0 1-5 5H9a5 5 0 0 1-5-5z", "M16 11h1.5a2.5 2.5 0 0 1 0 5H16", "M9 9V5l3-2", "M12 3h3v3h-3z"],
    "water": ["M10 2h4v3h-4z", "M10 5c0 1.5-3 2.5-3 5v10a2 2 0 0 0 2 2h6a2 2 0 0 0 2-2V10c0-2.5-3-3.5-3-5", "M7 13h10", "M7 17h10"],
    "chips": ["M6 3l2 1.5L10 3l2 1.5L14 3l2 1.5L18 3v18l-2-1.5L14 21l-2-1.5L10 21l-2-1.5L6 21z", "M9.5 12a2.5 2 0 1 0 5 0a2.5 2 0 1 0-5 0"],
    "oats": ["M3 11h18c0 5-4 9-9 9s-9-4-9-9z", "M8 8l1-2", "M12 8V5", "M16 8l-1-2"],
    "shampoo": ["M6 10h12v10a2 2 0 0 1-2 2H8a2 2 0 0 1-2-2z", "M10 10V7h4v3", "M12 7V3h5", "M17 3v2.5", "M9 14.5h6"],
    "toiletPaper": ["M8 4a4 8 0 1 0 0 16a4 8 0 1 0 0-16z", "M8 10.5a1.2 1.5 0 1 0 0 3a1.2 1.5 0 1 0 0-3z", "M8 4h8a4 8 0 0 1 4 8v8", "M8 20h12"],
    "dishSoap": ["M6 10h12v10a2 2 0 0 1-2 2H8a2 2 0 0 1-2-2z", "M9.5 10V6.5h5V10", "M12 6.5V2.5h4", "M12 13c-1.3 1.8-2 2.8-2 3.8a2 2 0 0 0 4 0c0-1-.7-2-2-3.8z"],
    "reusableBag": ["M5 8h14l-1 12a2 2 0 0 1-2 2H8a2 2 0 0 1-2-2z", "M9 8V6a3 3 0 0 1 6 0v2", "M9 14l2 2 4-4"],
    "tomato": ["M12 21a8 7.5 0 1 0 0-15a8 7.5 0 1 0 0 15z", "M9 4.5l3 1.5 3-1.5", "M12 6V2.5"],
    "potato": ["M4.5 8.5c2.5-5 11-6.5 15-3s3 11-2.5 13.5S4.5 21 3 16s-.5-5.5 1.5-7.5z", "M10 10h.01", "M15 13h.01", "M9 15.5h.01"],
    "onion": ["M12 3c0 3-7 6-7 11a7 7 0 0 0 14 0c0-5-7-8-7-11z", "M12 21c-2-2-3-5-3-8", "M12 21c2-2 3-5 3-8"],
    "cucumber": ["M4.5 19.5a3.5 3.5 0 0 1 0-5l10-10a3.5 3.5 0 0 1 5 5l-10 10a3.5 3.5 0 0 1-5 0z", "M8.5 15.5h.01", "M12 12h.01", "M15.5 8.5h.01"],
    "bun": ["M2 13c0-4.5 4.5-8 10-8s10 3.5 10 8-4.5 7-10 7-10-2.5-10-7z", "M6.5 12.5c3.5 1.2 7.5 1.2 11 0"],
    "bread": ["M4 19v-8a6 6 0 0 1 6-6h4a6 6 0 0 1 6 6v8a1 1 0 0 1-1 1H5a1 1 0 0 1-1-1z", "M9 8l-1.5 3", "M13 8l-1.5 3", "M17 8l-1.5 3"],
    "baguette": ["M3.5 20.5c-1.8-1.8-1.2-4.8 1.2-7.2l8.6-8.6c2.4-2.4 5.4-3 7.2-1.2s1.2 4.8-1.2 7.2l-8.6 8.6c-2.4 2.4-5.4 3-7.2 1.2z", "M7.5 15l2.5 1", "M11 11.5l2.5 1", "M14.5 8l2.5 1"],
}

NUM = re.compile(r"-?[\d.]+")


def num(v):
    f = float(v)
    return str(int(f)) if f == int(f) else ("%g" % f)


def element_paths(el):
    tag = el.tag.split("}")[-1]
    a = el.attrib
    if tag == "path":
        return [a["d"]]
    if tag == "circle":
        cx, cy, r = (float(a[k]) for k in ("cx", "cy", "r"))
        return [f"M{num(cx - r)} {num(cy)}a{num(r)} {num(r)} 0 1 0 {num(2 * r)} 0a{num(r)} {num(r)} 0 1 0 {num(-2 * r)} 0"]
    if tag == "ellipse":
        cx, cy, rx, ry = (float(a[k]) for k in ("cx", "cy", "rx", "ry"))
        return [f"M{num(cx - rx)} {num(cy)}a{num(rx)} {num(ry)} 0 1 0 {num(2 * rx)} 0a{num(rx)} {num(ry)} 0 1 0 {num(-2 * rx)} 0"]
    if tag == "line":
        return [f"M{num(a['x1'])} {num(a['y1'])}L{num(a['x2'])} {num(a['y2'])}"]
    if tag in ("polyline", "polygon"):
        pts = NUM.findall(a["points"])
        pairs = [f"{num(pts[i])} {num(pts[i + 1])}" for i in range(0, len(pts), 2)]
        return ["M" + "L".join(pairs) + ("z" if tag == "polygon" else "")]
    if tag == "rect":
        x, y, w, h = (float(a.get(k, 0)) for k in ("x", "y", "width", "height"))
        rx = float(a.get("rx", a.get("ry", 0)))
        ry = float(a.get("ry", rx))
        if rx == 0:
            return [f"M{num(x)} {num(y)}h{num(w)}v{num(h)}h{num(-w)}z"]
        return [f"M{num(x + rx)} {num(y)}h{num(w - 2 * rx)}a{num(rx)} {num(ry)} 0 0 1 {num(rx)} {num(ry)}v{num(h - 2 * ry)}"
                f"a{num(rx)} {num(ry)} 0 0 1 {num(-rx)} {num(ry)}h{num(-(w - 2 * rx))}a{num(rx)} {num(ry)} 0 0 1 {num(-rx)} {num(-ry)}"
                f"v{num(-(h - 2 * ry))}a{num(rx)} {num(ry)} 0 0 1 {num(rx)} {num(-ry)}z"]
    raise ValueError(f"nieobsługiwany element {tag}")


def load(icons_dir, name):
    root = ET.parse(icons_dir / f"{name}.svg").getroot()
    return [d for el in root for d in element_paths(el)]


def kt_list(paths):
    return ", ".join(json.dumps(p) for p in paths)


def main():
    icons_dir = Path(sys.argv[1])
    missing = [f for f in list(UI.values()) + [p[0] for p in PICTOGRAMS.values() if p[0]] if not (icons_dir / f"{f}.svg").exists()]
    if missing:
        sys.exit("Brak ikon: " + ", ".join(missing))
    ui = {k: load(icons_dir, v) for k, v in UI.items()}
    pic = {k: (load(icons_dir, v[0]) if v[0] else CUSTOM[k]) for k, v in PICTOGRAMS.items()}

    kt = ["package pl.mostudio.kasa.ui.icons", "",
          "// Plik wygenerowany przez kasa/tools/make_icons.py — nie edytuj ręcznie.",
          "// Ikony: Lucide (https://lucide.dev), licencja ISC. Piktogramy bez odpowiednika w Lucide narysowane w tym samym stylu.",
          "", "import androidx.compose.ui.graphics.vector.ImageVector", "",
          "/** Ikony interfejsu kasy (linia 2 px w siatce 24×24). */", "object Ic {"]
    for k, paths in ui.items():
        kt.append(f"    val {k}: ImageVector by lazy {{ lineIcon(\"{k}\", {kt_list(paths)}) }}")
    kt += ["}", "", "/** Piktogramy produktów: klucz -> (etykieta, emoji z poprzednich wersji, ścieżki). */",
           "internal val PICTOGRAM_DATA: List<PictogramData> = listOf("]
    for k, (lucide, label, emoji) in PICTOGRAMS.items():
        kt.append(f"    PictogramData(\"{k}\", \"{label}\", \"{emoji}\", listOf({kt_list(pic[k])})),")
    kt += [")", ""]
    out = ROOT / "kasa/src/main/java/pl/mostudio/kasa/ui/icons/Icons.kt"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text("\n".join(kt), encoding="utf-8")

    js = {"ui": {k: v for k, v in ui.items()},
          "pic": {k: {"label": PICTOGRAMS[k][1], "emoji": PICTOGRAMS[k][2], "d": pic[k]} for k in PICTOGRAMS}}
    web = ROOT / "kasa/src/main/assets/web/icons.js"
    web.parent.mkdir(parents=True, exist_ok=True)
    web.write_text("// Wygenerowane przez kasa/tools/make_icons.py. Ikony: Lucide (ISC).\n"
                   "window.ICONS = " + json.dumps(js, ensure_ascii=False, separators=(",", ":")) + ";\n"
                   "window.icon = function (name, cls) {\n"
                   "  var d = (window.ICONS.ui[name] || (window.ICONS.pic[name] || {}).d || []);\n"
                   "  return '<svg class=\"i ' + (cls || '') + '\" viewBox=\"0 0 24 24\" aria-hidden=\"true\">' +\n"
                   "    d.map(function (p) { return '<path d=\"' + p + '\"/>'; }).join('') + '</svg>';\n"
                   "};\n", encoding="utf-8")
    print(f"{len(ui)} ikon, {len(pic)} piktogramów -> {out.relative_to(ROOT)}, {web.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
