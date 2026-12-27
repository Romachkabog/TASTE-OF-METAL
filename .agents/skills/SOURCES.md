# Источники модулей

- [EL4CTEO/blender-skills](https://github.com/EL4CTEO/blender-skills/tree/d26a1324ab74b5e1b952b1f7d5e776231d3aae8e) — MIT (LICENSE.blender). Восемь модулей blender-* и shared. Локальные scripts/_bpyx.py дублируют shared/_bpyx.py по схеме поставщика. Обновляй их вместе.
- [gamedev-skills/awesome-gamedev-agent-skills](https://github.com/gamedev-skills/awesome-gamedev-agent-skills/tree/2edd54a2af7234030770e862b155057df79988be) — Apache-2.0 (LICENSE, NOTICE). Установлены router, 16 модулей godot-* и четыре дисциплины. Общая таблица router включает и отсутствующие модули. Используй только соседние папки с SKILL.md.
- Локальная адаптация для Blender 4.3.2 в `blender-export-pipelines/scripts/check_export.py` читает кривые через `Action.fcurves`, если в версии Blender ещё нет `Action.layers`. Для новых версий сохранена проверка слоёв.
