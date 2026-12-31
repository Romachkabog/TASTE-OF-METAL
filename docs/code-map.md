# Карта кода Taste Of Metal

Вход — `project.godot` → `scenes/Main.tscn` → `scenes/Sparring.tscn` с `with_menu = true`. Большинство экранов создаётся из кода. Имена в таблице относятся к `scripts/*.gd`, проверки к `tests/*Check.gd` (в таблице без суффикса Check).

| Задача | Где искать | Проверки |
|---|---|---|
| [Живые роботы в обычных режимах](living-robots-2.md) | Underground.SETTINGS_KEYS, Sparring.reset_ring, HeightRig, ActiveRig, MatchTape.begin | LivingModes, Menu, LocalDuel, Practice, Replay |
| [Выход, перерыв и решение судьи](living-robots-2.md#этап-7--вне-обмена-ударами) | Sparring.present_round, portrait, HeightRig.enter_round, ArenaRig, motion/RingsideMotion, ShowMove | RingsideCheck, ShowCheck, CameraCheck, LocalDuelCheck, ReplayCheck |
| [Доворот по пути в угол](living-robots-2.md#этап-7--вне-обмена-ударами) | CornerWalk.walk, ArenaRig.travel_request, Footwork.tick | RingsideCheck, CornerWalkCheck, BellCheck |
| [Удар, давление и потеря опоры](living-robots-2.md#этап-6--последствия-ударов) | GloveHit.record_load, CollisionDamage, FighterDynamics.absorb, motion/ImpactResponse, HeightRig.update_balance и push_pose, ActiveRig.leg_support | ImpactRecoveryCheck, BodyBalanceCheck, WeightExchangeCheck, PushKickCheck, KickDefenseCheck |
| [Падение и подъём](living-robots-2.md#этап-8--опора-падение-и-отключение) | HeightRig.bracing_fall, ready_to_rise и crouch, motion/LandingMotion, ArenaRig.perform, ActiveRig.update_balance, Referee | ImpactRecoveryCheck, SingleSupportCheck --height, RecoveryCheck --height, RopeBalanceCheck |
| [Опора в обмене](living-robots-2.md#этап-8--опора-падение-и-отключение) | motion/StrikeSupport, motion/ImpactResponse.counterweight, HeightRig.aim, push_pose и drive_legs | StrikeSupportCheck, HookRangeCheck, BodyUppercutCheck, KickDefenseCheck |
| [Перенос веса после попадания](living-robots-2.md#этап-6--последствия-ударов) | BoxerAI.choose_move и hook_margin, HeightRig.hook_return, catch_hook и cross_pose | HookRangeCheck, HeightLinkCheck, CounterFollowCheck, CrossCheck --lead-body |
| [Ходьба, остановка и путь в угол](living-robots-2.md) | ArenaRig, motion/WalkMotion, Footwork.load_step, CornerWalk | WalkCheck, WalkCheck --baseline, ArenaViews --walk |
| [Боковой шаг и поворот](living-robots-2.md) | ArenaRig, Footwork.flank_step, ActiveRig.floor_contact | TurnCheck, TurnCheck --baseline, ArenaViews --turn |
| [Продолжение серии после контратаки](living-robots-2.md) | ComboRun.recover_counter, BoxerAI.choose_move, FighterDynamics, motion/DefenseFlow | CounterFollowCheck, CounterSeriesCheck, ComboCheck |
| [Ответ после уклона и блока](living-robots-2.md) | BoxerAI.slip, HeightRig.counter_line, HeightRig.counter_obstacle, ChipProgram.blocked_by, ComboRun.update | CounterSeriesCheck, BodySlipCheck, ComboCheck |
| [Блок, уклон и ответ в серии](living-robots-2.md) | HeightRig.drive_waist, motion/DefenseFlow, motion/PoseMixer | DefenseFlowCheck, GuardImpactCheck --height, HeightLinkCheck |
| [Возврат рук после блока](living-robots-2.md) | MassRig, FighterDynamics, motion/GuardReturn | GuardImpactCheck, ResponseCheck, SteadyCheck |
| [Распределение усилия при нескольких контактах](living-robots-2.md) | GloveHit.distribute, transfer, HeightRig.spread_drive | SharedContactCheck, KickDefenseCheck, DriveCheck |
| [Уход от прямого в корпус и ответ](living-robots-2.md) | ChipProgram.blocked_by, BoxerAI.perform, HeightRig.slip_side, step_lane | BodySlipCheck (Main), TacticsCheck |
| [Диагональный уклон и смена блока](living-robots-2.md) | HeightRig.evade, drive_legs, guard_pose, Footwork.tick | DodgeStepCheck, KickDefenseCheck, GuardImpactCheck --height |
| [Нижний блок и уход с линии толчка](living-robots-2.md) | ActiveRig.low_cover, HeightRig.low_cover, push_pose | KickDefenseCheck, GuardImpactCheck --height, PushKickCheck |
| [Толчок стопой](living-robots-2.md) | HeightRig.push_pose, boot_supported, ActiveRig.kick_duration | KickHeightCheck, PushKickCheck, BodyBalanceCheck, WeightExchangeCheck, GripCheck |
| [Возврат заднего хука после контакта с блоком и отходящей целью](living-robots-2.md) | HeightRig.contact_response, arm_recovery, hook_return, brace_weight | HookRangeCheck (Main), CrossCheck --rear-hook |
| [Задний хук по отходящей цели](living-robots-2.md) | HeightRig.strike_target, hook_pose, hook_retreat | HookRangeCheck (Main), CrossCheck --rear-hook |
| [Шаг и опора в обеих стойках перед хуком после апперкота в корпус](living-robots-2.md) | BoxerAI.choose_move, linked_hook_hand, hook_margin, rear_hook_support, ComboRun.may_close | HookRangeCheck (Main), ComboCheck, LinkCheck |
| [Апперкот в корпус и переход к боковому](living-robots-2.md) | HeightRig.aim, uppercut_load, tall_chest, FighterDynamics.load_link | BodyUppercutCheck (Main), LinkCheck |
| [Апперкот в голову, скольжение в обеих стойках, блок и промах](living-robots-2.md) | GloveHit.resolve, HeightRig.aim, uppercut_load, arm_recovery, contact_response | UppercutCheck, StrikeSupportCheck (Main) |
| [Прямой сверху вниз по низкой цели](living-robots-2.md) | HeightRig.cross_pose | CrossCheck (Main), CloseCrossCheck |
| [Упреждение при боковом шаге](living-robots-2.md) | ActiveRig.strike_target, HeightRig.lead_horizon | CrossCheck (Main), CloseCrossCheck |
| [Кросс в голову вблизи](living-robots-2.md) | GloveHit.sample, HeightRig.contact_response, cross_pose | CloseCrossCheck, CrossCheck (Main), ImpactCheck |
| [Отвод перчатки после прямого в корпус](living-robots-2.md) | GloveHit.sample, HeightRig.contact_response, cross_release_clock | HeightLinkCheck, CrossCheck --body, ImpactCheck |
| [Перепад высоты в серии](living-robots-2.md) | BoxerAI.launch, FighterDynamics.prepare_level, HeightRig.cross_pose | HeightLinkCheck (Main) |
| [Смена уровня после бокового](living-robots-2.md) | BoxerAI.decide, FighterDynamics.fade_link, sink, pose | LinkCheck --body и --ribs (Main), ComboCheck |
| [Возврат кросса и замах оверхенда по видео](living-robots-2.md) | HeightRig.cross_pose, ActiveRig.box_arm | CrossCheck, StrikeSupportCheck, ImpactCheck |
| [Опора и наведение удара](living-robots-2.md) | ActiveRig.strike_target, box_arm, arm_recovery, servo | StrikeSupportCheck (Main), ImpactCheck |
| [Боковые обеими руками в голову](living-robots-2.md) | HeightRig.head_hook, hook_pose, hook_return, arm_recovery, steady_arms, brace_weight | CrossCheck --hook и --rear-hook (Main), EntryPowerCheck |
| [Кросс в голову и корпус обеими руками](living-robots-2.md) | HeightRig.cross_pose, cross_release_clock, cross_brake, StepJabRig.shoulder_origin и solve_glove | CrossCheck (Main, --body для корпуса), MixedCrossCheck, GuardImpactCheck --height |
| [Джеб с шагом в обеих стойках](living-robots-2.md#этап-8а--джеб-с-шагом) | StepJabRig, motion/JabMotion.left_pose, HeightRig.guided_straight, GloveHit.resolve, motion/GloveRecovery | JabStanceCheck, JabHeightCheck, BodySlipCheck |
| [Прямой на отходе](retreat-timing.gif) | HeightRig.retreat_setup, cross_pose и retreat_pose, ActiveRig.retreat_stride и attack_motion, BoxerAI, motion/GloveRecovery | Пробный эпизод в Main, см. этап 8А |
| [Джеб после разворота](living-robots-2.md) | StepJabRig.jab_lateral, aim, HeightRig.jab_offset | TurnJabCheck (Main), BodySlipCheck |
| [Джеб по целям разного роста](living-robots-2.md) | HeightRig.jab_offset, jab_return, StepJabRig | JabHeightCheck, GuardImpactCheck --height, JabCheck |
| [Прерывание замаха и отскока](living-robots-2.md) | HeightRig.reset_drive, change_phase, ActiveRig.reset_drive, DriveEnergy, JointHeat | EntryPowerCheck, EntryLoadCheck, BatteryCheck, HeatCheck |
| [Из бега в хук](living-robots-2.md) | HeightRig.aim, drive_waist, shoulder_flare | EntryLoadCheck, MassCheck --height, SteadyCheck --height |
| [Опора у канатов](living-robots-2.md) | HeightRig.foot_down, step_contact, can_kick | RopeBalanceCheck, ArenaViews --height --ropes |
| [Разные весовые категории](living-robots-2.md) | HeightRig.reset, FighterDynamics.absorb | WeightExchangeCheck, ArenaViews --height, ResponseCheck, BodyBalanceCheck |
| [Сцепление и стабилизация](living-robots-2.md) | HeightRig.brace_contact, HeightRig.balance_limit | GripCheck, BodyBalanceCheck, MassCheck --height, GuardImpactCheck --height |
| [Удар в корпус и опора](living-robots-2.md) | HeightStand, Sparring.resolve_impacts, ActiveRig.update_balance | BodyBalanceCheck, ArenaViews --height, SystemsCheck |
| [Рост и пропорции](living-robots-2.md) | HeightStand, HeightRig, RobotKit.frame_rise, FighterShell | HeightCheck, HeightViews, MassCheck --height, SteadyCheck --height, GuardImpactCheck --height |
| [Калибровка массы и разгона](living-robots-2.md) | MassStand, MassRig, ActiveRig | MassCheck, BrakeCheck, SteadyCheck, RunCheck, SizeCheck |
| [Удар с подшагом и таран](living-robots-2.md) | BoxerAI.strike, approach, choose_move, ActiveRig.short_entry, stabilize | ChargeCheck, ChargeCheck --main, TechniqueCheck, ImpactCheck |
| [Бег, рывок и отскок](living-robots-2.md) | ArenaRig, motion/RunMotion, RingMovement.push | RunCheck, RunCheck --baseline, ArenaViews --run |
| [Индивидуальный ритм и смена дистанции](living-robots-2.md) | ArenaRig.start_rhythm, ArenaRig.perform, LivingStand | RhythmCheck, ArenaViews |
| [Стойка вблизи и выход в джеб](living-robots-2.md) | ArenaRig, motion/CloseGuard, GloveHit | CloseCheck, CloseCheck --baseline, ArenaViews |
| [Стойка в движении и отсчёт](living-robots-2.md) | scenes/LivingStand.tscn, ArenaRig, ShowMove.THREAT, Referee | ArenaCheck, ArenaViews |
| [Живые роботы 2.0](living-robots-2.md) | motion/ClipPose, motion/PoseMixer, motion/Posture, motion/JabMotion, motion/ArmIK, StepJabRig | PoseCheck, JabCheck, JabCheck --support, JabCheck --posture |
| [Джеб и траектория кулака](jab-trajectory.md) | art/source/jab.py, art/motion/jab.glb, StepJabRig, GloveHit.receiver_shape | JabCheck, JabViews, encode_jab.py |
| [Живые роботы, этап 0](living-robots.md) | ActiveRig.joint_probe, DecisionLog, GloveHit, тестовые сценарии BoutBaseline и BoutViews | EvasionCheck, MotionCheck, ImpactCheck, повтор записи с тем же зерном |
| [Условия приводов](energy.md) | ChipProgram.local_value, triple_ready, threshold_max, ChipEditor, DecisionLog, TacticText | DriveSensorCheck, TacticsCheck, CpuCheck, PerceptionCheck, LocalDuelCheck |
| [Прогноз в гараже](energy.md) | SeriesForecast, Garage.toggle_forecast и update_forecast | ForecastCheck, GarageMenuCheck |
| [Нагрев приводов](energy.md) | JointHeat, DriveEnergy.sample, ActiveRig.motor_rate и servo, Sparring.update_panel | HeatCheck, BatteryCheck, ReserveCheck |
| [Аварийный запас](energy.md) | DriveEnergy.reserve, cover, ActiveRig.power_rate, travel_request, start_rise, GloveHit | ReserveCheck, RecoveryCheck, RopeExitCheck |
| [Расход в движении](energy.md) | DriveEnergy.begin, sample и consume, ActiveRig.servo, begin_attack и _physics_process | BatteryCheck, SeriesCheck, SystemsCheck |
| [Нагрузка на ноги](energy.md) | RobotKit.leg_load, leg_reserve и pace, ActiveRig.support_reserve, Footwork.tick, Garage.refresh | LegLoadCheck, MotionCheck, RecoveryCheck |
| [Плечевые приводы](energy.md) | RobotKit.shoulder_load, shoulder_rate и shoulder_torque, ActiveRig.build_arm, yield_arms и attack_motion, Garage.refresh | ShoulderCheck, ImpactCheck, DriveCheck |
| [Аккумулятор](energy.md) | RobotKit.battery_capacity, strike_energy и recovery_percent, ModuleRack.hand_cost, ActiveRig, Garage.refresh | BatteryCheck, SeriesCheck, GarageMenuCheck |
| [Выход из угла](ropes-9.23.18.md) | BoxerAI.decide, choose_move и steer_retreat, RingMovement.world_axis, Footwork | RopeExitCheck, PressureCheck, RingCheck |
| [Связность серий](link-9.23.17.md) | BoxerAI.launch, ActiveRig.attack_motion, FighterDynamics.load_link и fade_link | LinkCheck, ComboCheck |
| [Удар и перенос веса](impact-9.23.16.md) | GloveHit, Sparring.resolve_impacts, FighterDynamics.absorb и foot_request, ActiveRig | Response, Impact, Drive, Punch, Motion, Footwork |
| [Падения и динамика](recovery-9.23.15.md) | ActiveRig, FighterDynamics, Sparring, CollisionDamage, Referee | Recovery, Fall, Ring, Bell, SingleSupport, Motion, Footwork |
| Матч | Sparring наследует ContactStand и через него PhysicsStand. Начни с _ready, prepare, start_bout, _physics_process, resolve_impacts, advance_round, reveal_result. Referee управляет фазами и счётом | Match, Bell, Sparring |
| Меню и фон | MatchMenu, Underground.change_site, FighterPortrait, Workshop.build. Тема через SteelUI.select_site, TacticsPanel, GarageStyle и ui/workshop.gdshaderinc | Menu, Steel, Hud |
| Гараж и детали | Garage.pick_slot / pick_model / finish, AssemblyPreview (выноски, камера и выбор), KitPreview, RobotKit (слоты, масса, pace), FighterShell и базовый BoxerShell (внешность), WearView | Garage, GarageMenu, Riveter, Fist, Wear |
| Гром · тяжёлый комплект Лиги | RobotKit и ActiveRig задают пропорции. FighterShell, GromBody, GromApron, ArmourHinges, MatchTape и RiveterStudio. [Пропорции, шлем и исходники](grom-9.23.14.md) | Grom, GromApron, Fist, Size, Skirt, Wear, Replay |
| Игла · лёгкий комплект Лиги | FighterShell, IglaBody, ArmourModel, RobotKit.core_scale, RiveterPanel и RiveterStudio. [Модель и исходники](igla-9.23.11.md) | Igla, Fist, Size, RiveterBody, Phantom, Replay |
| Клёпка · лёгкий комплект Цеха | FighterShell, KlepkaBody, ArmourModel, RobotKit.core_scale, RiveterPanel и RiveterStudio. [Модель и исходники](klepka-9.23.10.md) | Klepka, Fist, Size, Garage, Replay |
| Рост и ширина тяжеловесов | RobotKit.core_scale, head_scale, shoulder_span, arm_width, leg_width. Суставы и коллизии в ActiveRig, броня в FighterShell, осмотр в KitPreview и RiveterStudio | Size, Baron, Charge, Replay |
| Барон · тяжёлый комплект Цеха | RobotKit.uses_baron, FreeFight, FighterShell, BaronBody, общий с Фантомом загрузчик ArmourModel, RiveterPanel и RiveterStudio. Износ в WearView и ScuffedMetal.gdshader. [Модель и исходники](baron-9.23.7.md) | Baron, Fist, Series, Wear, Replay |
| Фантом · средний комплект Лиги | RobotKit.uses_phantom, FreeFight, FighterShell, PhantomBody, общий стенд RiveterPanel. Подвеска юбки в PhantomSkirt и ArmourHinges, её запись в MatchTape. [Модель](phantom-9.23.4.md) | Phantom, Skirt, Fist, Series, Wear, Replay |
| Клепальщик №001 | FreeFight.preset(2), Practice.opponent, RobotKit.uses_riveter, FighterShell.welder, RiveterBody, RiveterPanel и RiveterStudio. [Сборка и проверка](riveter-9.23.2.md) | Menu, Practice, RiveterBody, Riveter, Fist, RiveterRender |
| Физика | ActiveRig — тела, приводы, опора, удар и восстановление. Footwork, MotionClips, PunchMotion, SingleSupport, RingMovement. Коэффициенты в BalanceConfig | Footwork, Motion, Fall, Evasion, SingleSupport |
| Контакты | GloveHit, CollisionDamage, RingPhysics, DockArena, Sparring.resolve_crashes | Impact, Collision, Ring |
| Решение ИИ | ChipProgram задаёт правила, ChipScheduler планирует опрос, BoxerAI исполняет действия через ActiveRig. FightMemory, OpponentRead, ComboRun, DecisionLog | ChipCore, Tactics, Adaptation, Combo |
| Редактор | ChipEditor, CoachPanel, ChipWorkbench, ComboPanel, StancePanel, ModulePanel. Данные в ChipLoadout, ChipLibrary, ModuleRack, BoxingStance | ChipMenu, Coach, Modules, Stance |
| Режимы и ремонт | FreeFight.PRESETS, LocalDuel, PassScreen, Practice, MechanicPanel. CornerWalk, CornerPlan, CornerPanel, ServiceBreak | LocalDuel, Practice, CornerWalk, Service |
| Представление | ShowMove, ShowPanel, FightCamera, RingAudio. Удары и шаги — audio/ring/*.wav | Show, Camera, Movie |
| Итоги | RoundStats, ScoreCard, MatchReview. MatchTape записывает позы и события, ReplayView их показывает, ReplayPanel управляет просмотром, MovieExport пишет видео | Review, Replay, Movie |

## Где легко сломать совместимость

- Сохранения начинаются с ChipLoadout.FILE. При изменении слотов проверь старый профиль, библиотеку, запас чипов и локальный PvP. Позиция в алфавитном списке отличается от ID действия.
- Голова №001 — FighterShell.welder, RobotKit.welding_mask и finish. Пересборка из корня через `blender -b -t 2 -P art/source/riveter.py`, затем импорт Godot. Папка art/source исключена из импорта.
- Для новой детали проверь гараж, меню, физическое тело, отрыв и повтор. У MatchTape фиксированы список частей и зоны урона. Вторая голова потребует отдельного изменения формата.
- Цвета бойцов и тревоги должны читаться во всех мастерских. Проверяй также выпадающие окна и возврат после смены фона.
- Для звука боя сохраняй моно PCM WAV 16 бит, 22050 Гц. Проверяй микс в бою и экспорт. Вариации звуков не должны менять случайность боя.
