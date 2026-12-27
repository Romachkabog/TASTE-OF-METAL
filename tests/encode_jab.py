"""Generate the comparison from JabViews frames. Needs Pillow, DejaVu Sans and FFmpeg."""
import json
from pathlib import Path
import subprocess
import sys

from PIL import Image, ImageDraw, ImageFont

MODES = {"miss": "Отход соперника", "block": "Высокий блок",
         "head": "Открытая голова", "counter": "Встречный удар с фланга"}
BUILDS = {2: "Клепальщик  /  штатная сборка",
          0: "Лёгкий корпус  /  тяжёлая правая рука и кулак",
          4: "Тяжёлый корпус  /  лёгкая правая рука и кулак"}
COLORS = ("#ffba61", "#55e1cf")
FONTS = {n: ImageFont.truetype("DejaVuSans-Bold.ttf" if n >= 19 else "DejaVuSans.ttf", n)
         for n in (16, 18, 19, 21, 26)}


def label(event):
    tick, forward, part, blocked, impulse, shape = event
    if shape == "Shoulder":
        zone = "плечо"
    elif shape == "Glove":
        zone = "перчатка"
    elif part.startswith("Fore"):
        zone = "предплечье"
    elif part.startswith("Arm"):
        zone = "верх руки"
    else:
        zone = {"Head": "голова", "Torso": "корпус"}.get(part, part)
    who = "Блок" if blocked else ("Джеб" if forward else "Встречный")
    return f"{who}  ·  {zone}  ·  шаг {tick}  ·  {impulse:.1f} Н·с"


def render(folder, records, pair, frame, slow, angles=False):
    tick = frame * 4 - 20
    kit, mode, _, _ = records[pair]
    image = Image.new("RGB", (1280, 670), "#0c141f")
    draw = ImageDraw.Draw(image)

    def text(x, y, string, size=18, color="#f0f3f8", anchor="lm"):
        draw.text((x, y), string, font=FONTS[size], fill=color, anchor=anchor)

    text(22, 23, "TASTE OF METAL     /     ЖИВЫЕ РОБОТЫ     /     01", 16, "#9db4c9")
    text(22, 58, MODES[mode], 26)
    text(1258, 24, BUILDS[kit["models"][1]], 19, anchor="rm")
    text(1258, 56, ("Замедление   ×0,5" if slow else "Обычная скорость   ×1")
         + f"     /     шаг {tick:+04d}     /     120 Гц", 18, "#c2cfdb", "rm")
    for col, index in enumerate((pair + 1, pair)):
        x = col * 640
        _, _, enabled, events = records[index]
        assert enabled == bool(col) and records[index][:2] == records[pair][:2]
        color = COLORS[col]
        if angles:
            title, camera = (("СПЕРЕДИ", "front"), ("СВЕРХУ", "top"))[col]
            text(x + 22, 100, title, 19, "#55e1cf")
            with Image.open(folder / f"{camera}-{frame:02d}.jpg") as picture:
                image.paste(picture, (x, 120))
            text(x + 22, 614, "Новый джеб   /   промах   /   соперник скрыт")
            continue
        text(x + 22, 100, ("ПРЕЖНИЙ КОНТРОЛЛЕР", "ДЖЕБ  /  ТРАЕКТОРИЯ КУЛАКА  +  JOLT")[col], 19, color)
        with Image.open(folder / f"{index:02d}-{frame:02d}.jpg") as picture:
            image.paste(picture, (x, 120))
        contacts = [e for e in events if e[0] <= tick]
        if len(contacts) > 1:
            caption = "Два контакта перчаток" if all(e[5] == "Glove" for e in contacts) else "Два контакта"
        elif contacts:
            caption = label(contacts[0])
        else:
            caption = "До команды" if tick < 0 else ("Джеб" if tick < 76 else "Без контакта")
        text(x + 22, 614, caption, 18, color if contacts else "#c2cfdb")
        draw.rectangle((x+22, 642, x+618, 647), fill="#26384a")
        draw.rectangle((x+22, 642, x+22+596*frame/42, 647), fill=color)
        for event in events:
            marker = x + 22 + 596*(event[0]+20)/168
            draw.rectangle((marker-1, 636, marker+1, 652), fill="#eef2f5")
    draw.line((640, 86, 640, 654), fill="#273645", width=2)
    return image


def main(folder):
    with (folder / "events.jsonl").open(encoding="utf-8") as src:
        records = [json.loads(row) for row in src]
    if len(records) != 24:
        raise ValueError("Expected 24 completed trials")
    cmd = ["ffmpeg", "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24",
           "-s", "1280x670", "-r", "30", "-i", "-", "-c:v", "libx264", "-threads", "2",
           "-preset", "veryfast", "-crf", "17", "-pix_fmt", "yuv420p", "-movflags", "+faststart",
           str(folder / "jab.mp4")]
    with subprocess.Popen(cmd, stdin=subprocess.PIPE) as proc:
        for pair in [0, -1, *range(2, 24, 2)]:
            for copies in (1, 2):
                for frame in range(43):
                    picture = render(folder, records, max(pair, 0), frame, copies == 2, pair < 0)
                    if pair == 4 and frame == 13 and copies == 1:
                        picture.save(folder / "jab.png")
                    data = picture.tobytes()
                    for _ in range(copies):
                        proc.stdin.write(data)
        proc.stdin.close()
        if proc.wait():
            raise SystemExit(1)


if __name__ == "__main__":
    main(Path(sys.argv[1]))
