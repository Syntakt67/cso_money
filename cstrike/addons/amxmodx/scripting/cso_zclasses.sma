/*
 * CSO Zombie Classes v2.0.0
 * Compatible with AMX Mod X 1.8.2 + Zombie Plague 4.3 + cso_core.inc
 *
 * Исправления v2.0.0:
 *   - Шаман: яркая широкая волна (TE_BEAMCYLINDER) + громкий звук крика
 *   - Тесла: крупный светящийся энергошар с трейлом, отскоками (до 3) и звуком
 *   - Кибер-Хищник (Тесла v2): HP 7000, плавный толстый белый лазер + вспышка, двойной прыжок
 *   - Немезида: ПКМ (IN_ATTACK2) базука (400 урона, радиус ~3 игрока / 180u, КД 8s) + HP от кол-ва игроков
 *   - Ведьма: эффект тёмно-фиолетовой стаи мышей (без белого снежка) + звуки banshee
 *   - Доктор/Медсестра: [E] удар руками по игроку спереди (100 HP/броня + звук) + [R] гравитация
 */

#include <amxmodx>
#include <fakemeta>
#include <hamsandwich>
#include <engine>
#include <fun>
#include <zombieplague>
#include <cso_core>

#define PLUGIN  "CSO Zombie Classes"
#define VERSION "2.0.0"
#define AUTHOR  "cso_money"

#define MAX_P 33
#define NUM_CLASSES 8

#define CLASS_PREDATOR  0
#define CLASS_INVIS     1
#define CLASS_SHAMAN    2
#define CLASS_WITCH     3
#define CLASS_HEAVY     4
#define CLASS_DOCTOR    5
#define CLASS_TESLA     6
#define CLASS_CYBER     7

#define TRAP_CLASSNAME    "cso_heavy_trap"
#define BAT_CLASSNAME     "cso_witch_bat"
#define BALL_CLASSNAME    "cso_tesla_ball"
#define ROCKET_CLASSNAME  "cso_nem_rocket"

#define TASK_SPEED_END  2100
#define TASK_INVIS_END  2200
#define TASK_GRAV_END   2300
#define TASK_ROOT_END   2400
#define TASK_SLOW_END   2500
#define TASK_ENT_BASE   5000

/* --- Кастомные пути --- */
new const MODEL_TESLA_V[]    = "models/cso_zm/v_knife_tesla.mdl";
new const MODEL_DOCTOR_V[]   = "models/cso_zm/v_strong_finger.mdl";
new const MODEL_BALL_W[]     = "models/cso_zm/w_snowball.mdl";
new const MODEL_ROCKET[]     = "models/rpgrocket.mdl";
new const MODEL_DEFAULT_V[]  = "models/zombie_plague/v_knife_zombie.mdl";

new const SND_WITCH_FIRE[]   = "zombie_plague/zombi_banshee_pulling_fire.wav";
new const SND_WITCH_LAUGH[]  = "zombie_plague/zombi_banshee_laugh.wav";
new const SND_WITCH_FAIL[]   = "zombie_plague/zombi_banshee_pulling_fail.wav";
new const SND_SHAMAN_SCREAM[]= "scientist/scream01.wav";
new const SND_TESLA_CAST[]   = "items/suitchargeno1.wav";
new const SND_TESLA_HIT[]    = "weapons/explode3.wav";
new const SND_DOCTOR_HIT[]   = "weapons/knife_hit1.wav";
new const SND_ROCKET_FIRE[]  = "weapons/rocketfire1.wav";
new const SND_ROCKET_BOOM[]  = "weapons/explode4.wav";

/* --- Индексы классов в ZP 4.3 --- */
new g_ClassID[NUM_CLASSES];

/* --- Доступность файлов --- */
new bool:g_HasTeslaV;
new bool:g_HasDoctorV;
new bool:g_HasBallW;
new bool:g_HasRocket;
new bool:g_HasGlow;
new bool:g_HasWitchFire;
new bool:g_HasWitchLaugh;
new bool:g_HasWitchFail;
new bool:g_HasShamanSnd;
new bool:g_HasTeslaCast;
new bool:g_HasTeslaHit;
new bool:g_HasDoctorHit;
new bool:g_HasRocketFire;
new bool:g_HasRocketBoom;

/* --- Спрайты и сообщения --- */
new g_SprLaser;
new g_SprShock;
new g_SprExplode;
new g_MsgSayText;
new g_MsgScreenShake;
new g_MsgScreenFade;

/* --- Кулдауны и состояния --- */
new Float:g_CdG[MAX_P];
new Float:g_CdE[MAX_P];
new Float:g_CdR[MAX_P];
new Float:g_CdNemRocket[MAX_P];
new g_OldButtons[MAX_P];
new g_AirJumps[MAX_P];
new bool:g_SpeedActive[MAX_P];
new bool:g_InvisActive[MAX_P];
new bool:g_GravActive[MAX_P];
new bool:g_Rooted[MAX_P];
new bool:g_Slowed[MAX_P];
new Float:g_SavedSpeed[MAX_P];
new Float:g_SavedGrav[MAX_P];
new g_TrapsActive[MAX_P];

/* --- Описание классов --- */
new const g_ClassNames[NUM_CLASSES][] = {
    "Хищник",
    "Невидимка",
    "Шаман",
    "Ведьма",
    "Толстяк",
    "Доктор",
    "Тесла",
    "Кибер-Хищник"
};

new const g_ClassHints[NUM_CLASSES][] = {
    "[G] Рывок скорости",
    "[E] Невидимость",
    "[G] Крик (волна)",
    "[G] Летучие мыши (тяга)",
    "[G] Ловушка (до 2 шт)",
    "[E] Удар 100 | [R] Грав",
    "[G] Прыгающий шар (стан)",
    "[G] Белый лазер | 2 прыжка"
};

new const g_ClassReqLvl[NUM_CLASSES] = { 0, 0, 0, 0, 0, 5, 0, 0 };
new const g_ClassReqPriv[NUM_CLASSES] = {
    CSO_PRIV_NONE,
    CSO_PRIV_NONE,
    CSO_PRIV_NONE,
    CSO_PRIV_NONE,
    CSO_PRIV_NONE,
    CSO_PRIV_NONE,
    CSO_PRIV_VIP,
    CSO_PRIV_GOLD
};

public plugin_precache()
{
    g_SprLaser   = precache_model("sprites/laserbeam.spr");
    g_SprShock   = precache_model("sprites/shockwave.spr");
    precache_model("sprites/blueflare2.spr");
    g_HasGlow = precache_safe_model("sprites/glow01.spr");
    g_SprExplode = precache_model("sprites/zerogxplode.spr");

    g_HasTeslaV  = precache_safe_model(MODEL_TESLA_V);
    g_HasDoctorV = precache_safe_model(MODEL_DOCTOR_V);
    g_HasBallW   = precache_safe_model(MODEL_BALL_W);
    g_HasRocket  = precache_safe_model(MODEL_ROCKET);
    precache_safe_model(MODEL_DEFAULT_V);

    g_HasWitchFire  = precache_safe_sound(SND_WITCH_FIRE);
    g_HasWitchLaugh = precache_safe_sound(SND_WITCH_LAUGH);
    g_HasWitchFail  = precache_safe_sound(SND_WITCH_FAIL);
    g_HasShamanSnd  = precache_safe_sound(SND_SHAMAN_SCREAM);
    g_HasTeslaCast  = precache_safe_sound(SND_TESLA_CAST);
    g_HasTeslaHit   = precache_safe_sound(SND_TESLA_HIT);
    g_HasDoctorHit  = precache_safe_sound(SND_DOCTOR_HIT);
    g_HasRocketFire = precache_safe_sound(SND_ROCKET_FIRE);
    g_HasRocketBoom = precache_safe_sound(SND_ROCKET_BOOM);

    new const szModels[NUM_CLASSES][] = {
        "zm_speed", "zm_girl", "zm_shaman", "zm_witch",
        "zm_heavy", "zm_heavy", "zm_tesla", "zm_teslav2"
    };
    new const szDesc[NUM_CLASSES][] = {
        "Рывок скорости [G]",
        "Невидимость [E]",
        "Крик-волна [G]",
        "Летучие мыши [G]",
        "Ловушки [G]",
        "5 LVL | Удар [E] Грав [R]",
        "VIP | Стан-шар [G]",
        "GOLD | Лазер [G] +2прыж"
    };
    new const iHp[NUM_CLASSES]         = { 6000, 6500, 7500, 7000, 12000, 8000, 8500, 7000 };
    new const iSpeed[NUM_CLASSES]      = { 265,  245,  235,  240,  215,   240,  245,  255 };
    new const Float:fGrav[NUM_CLASSES] = { 0.85, 0.82, 0.90, 0.80, 1.00,  0.72, 0.82, 0.80 };
    new const Float:fKb[NUM_CLASSES]   = { 1.15, 1.10, 0.95, 1.00, 0.60,  0.90, 0.85, 0.75 };

    new szModel[32], szFull[96];
    for (new i = 0; i < NUM_CLASSES; i++)
    {
        formatex(szFull, charsmax(szFull), "models/player/%s/%s.mdl", szModels[i], szModels[i]);
        if (file_exists(szFull))
            copy(szModel, charsmax(szModel), szModels[i]);
        else
            copy(szModel, charsmax(szModel), "zombie_source");

        g_ClassID[i] = zp_register_zombie_class(
            g_ClassNames[i],
            szDesc[i],
            szModel,
            "v_knife_zombie.mdl",
            iHp[i],
            iSpeed[i],
            fGrav[i],
            fKb[i]
        );
    }
}

stock bool:precache_safe_model(const szPath[])
{
    if (file_exists(szPath))
    {
        precache_model(szPath);
        return true;
    }
    return false;
}

stock bool:precache_safe_sound(const szPath[])
{
    new szFull[128];
    formatex(szFull, charsmax(szFull), "sound/%s", szPath);
    if (file_exists(szFull))
    {
        precache_sound(szPath);
        return true;
    }
    return false;
}

public plugin_init()
{
    register_plugin(PLUGIN, VERSION, AUTHOR);

    g_MsgSayText     = get_user_msgid("SayText");
    g_MsgScreenShake = get_user_msgid("ScreenShake");
    g_MsgScreenFade  = get_user_msgid("ScreenFade");

    register_clcmd("say /zclass",      "cmd_zclass_menu");
    register_clcmd("say_team /zclass", "cmd_zclass_menu");
    register_clcmd("say /zm",          "cmd_zclass_menu");
    register_clcmd("say /classes",     "cmd_zclass_menu");
    register_clcmd("drop",             "cmd_ability_g");

    register_forward(FM_CmdStart, "fw_CmdStart");
    register_event("HLTV", "event_round_start", "a", "1=0", "2=0");
    register_event("CurWeapon", "event_cur_weapon", "be", "1=1");

    register_touch(BAT_CLASSNAME,    "*", "fw_bat_touch");
    register_touch(BALL_CLASSNAME,   "*", "fw_ball_touch");
    register_touch(ROCKET_CLASSNAME, "*", "fw_rocket_touch");
    register_touch(TRAP_CLASSNAME,   "player", "fw_trap_touch");

    RegisterHam(Ham_Player_PreThink, "player", "fw_player_prethink");
    RegisterHam(Ham_Spawn, "player", "fw_player_spawn_post", 1);
}

public client_putinserver(id)
{
    reset_player_state(id);
}

public client_disconnect(id)
{
    reset_player_state(id);
    remove_player_traps(id);
}

public event_round_start()
{
    remove_all_by_class(TRAP_CLASSNAME);
    remove_all_by_class(BAT_CLASSNAME);
    remove_all_by_class(BALL_CLASSNAME);
    remove_all_by_class(ROCKET_CLASSNAME);

    for (new id = 1; id < MAX_P; id++)
        reset_player_state(id);
}

stock remove_all_by_class(const szClass[])
{
    new ent = -1;
    while ((ent = find_ent_by_class(ent, szClass)) != 0)
        remove_entity(ent);
}

public fw_player_spawn_post(id)
{
    if (!is_user_alive(id))
        return;
    reset_player_state(id);
}

stock reset_player_state(id)
{
    remove_task(id + TASK_SPEED_END);
    remove_task(id + TASK_INVIS_END);
    remove_task(id + TASK_GRAV_END);
    remove_task(id + TASK_ROOT_END);
    remove_task(id + TASK_SLOW_END);

    g_CdG[id] = 0.0;
    g_CdE[id] = 0.0;
    g_CdR[id] = 0.0;
    g_CdNemRocket[id] = 0.0;
    g_AirJumps[id]    = 0;
    g_SpeedActive[id] = false;
    g_InvisActive[id] = false;
    g_GravActive[id]  = false;
    g_Rooted[id]      = false;
    g_Slowed[id]      = false;
    g_TrapsActive[id] = 0;

    if (is_user_connected(id))
    {
        set_user_rendering(id, kRenderFxNone, 0, 0, 0, kRenderNormal, 0);
        set_user_gravity(id, 1.0);
    }
}

/* ============================================================================
 *  МЕНЮ КЛАССОВ ЗОМБИ (/zclass)
 * ============================================================================ */
public cmd_zclass_menu(id)
{
    if (!is_user_connected(id))
        return PLUGIN_HANDLED;

    new szTitle[96];
    formatex(szTitle, charsmax(szTitle), "\yКлассы зомби \w[\rCSO\w]^n\wВаш LVL: \y%d", cso_get_level(id));
    new iMenu = menu_create(szTitle, "handler_zclass_menu");

    new szItem[128], szNum[4], iCur = get_user_class_index(id);
    for (new i = 0; i < NUM_CLASSES; i++)
    {
        new bool:bOk = can_use_class(id, i);
        formatex(szNum, charsmax(szNum), "%d", i);

        if (i == iCur)
            formatex(szItem, charsmax(szItem), "\y%s \w- %s \r[ВЫБРАН]", g_ClassNames[i], g_ClassHints[i]);
        else if (bOk)
            formatex(szItem, charsmax(szItem), "%s \w- %s", g_ClassNames[i], g_ClassHints[i]);
        else if (g_ClassReqPriv[i] == CSO_PRIV_VIP)
            formatex(szItem, charsmax(szItem), "\d%s - %s \r[VIP+]", g_ClassNames[i], g_ClassHints[i]);
        else if (g_ClassReqPriv[i] == CSO_PRIV_GOLD)
            formatex(szItem, charsmax(szItem), "\d%s - %s \y[GOLD+]", g_ClassNames[i], g_ClassHints[i]);
        else
            formatex(szItem, charsmax(szItem), "\d%s - %s \y[%d LVL]", g_ClassNames[i], g_ClassHints[i], g_ClassReqLvl[i]);

        menu_additem(iMenu, szItem, szNum);
    }

    menu_setprop(iMenu, MPROP_NEXTNAME, "Далее");
    menu_setprop(iMenu, MPROP_BACKNAME, "Назад");
    menu_setprop(iMenu, MPROP_EXITNAME, "Выход");
    menu_display(id, iMenu, 0);
    return PLUGIN_HANDLED;
}

public handler_zclass_menu(id, menu, item)
{
    if (item == MENU_EXIT)
    {
        menu_destroy(menu);
        return PLUGIN_HANDLED;
    }

    new szInfo[8], iAccess, iCallback;
    menu_item_getinfo(menu, item, iAccess, szInfo, charsmax(szInfo), _, _, iCallback);
    menu_destroy(menu);

    new iIdx = str_to_num(szInfo);
    if (iIdx < 0 || iIdx >= NUM_CLASSES)
        return PLUGIN_HANDLED;

    if (!can_use_class(id, iIdx))
    {
        if (g_ClassReqPriv[iIdx] == CSO_PRIV_VIP)
            chat_print(id, "^x04[ZM]^x01 Класс ^x03%s^x01 доступен с привилегии ^x04VIP+^x01.", g_ClassNames[iIdx]);
        else if (g_ClassReqPriv[iIdx] == CSO_PRIV_GOLD)
            chat_print(id, "^x04[ZM]^x01 Класс ^x03%s^x01 доступен с привилегии ^x04GOLD+^x01.", g_ClassNames[iIdx]);
        else
            chat_print(id, "^x04[ZM]^x01 Класс ^x03%s^x01 доступен с ^x04%d LVL^x01.", g_ClassNames[iIdx], g_ClassReqLvl[iIdx]);
        return PLUGIN_HANDLED;
    }

    zp_set_user_zombie_class(id, g_ClassID[iIdx]);
    chat_print(id, "^x04[ZM]^x01 Вы выбрали класс ^x03%s^x01 (%s). Применится при следующем заражении.", g_ClassNames[iIdx], g_ClassHints[iIdx]);
    return PLUGIN_HANDLED;
}

stock bool:can_use_class(id, iIdx)
{
    if (cso_get_priv(id) < g_ClassReqPriv[iIdx])
        return false;
    if (cso_get_level(id) < g_ClassReqLvl[iIdx] && cso_get_priv(id) < CSO_PRIV_VIP)
        return false;
    return true;
}

stock get_user_class_index(id)
{
    new iZp = zp_get_user_zombie_class(id);
    for (new i = 0; i < NUM_CLASSES; i++)
    {
        if (iZp == g_ClassID[i])
            return i;
    }
    return -1;
}

/* ============================================================================
 *  ЗАРАЖЕНИЕ, ХП НЕМЕЗИДЫ И МОДЕЛИ РУК
 * ============================================================================ */
public zp_user_infected_post(id, infector, nemesis)
{
    reset_player_state(id);

    if (nemesis)
    {
        new iPlayers[32], iNum;
        get_players(iPlayers, iNum, "c"); // живые+мёртвые люди/боты без HLTV
        if (iNum < 1) iNum = 1;
        new iNemHp = iNum * 4500;
        if (iNemHp < 10000) iNemHp = 10000;
        set_user_health(id, iNemHp);
        chat_print(id, "^x04[Немезида]^x01 HP: ^x03%d^x01 (%d игр.) | ^x04ПКМ^x01 — базука (400 урон, КД 8с).", iNemHp, iNum);
        return;
    }

    new iIdx = get_user_class_index(id);
    if (iIdx == -1 || !can_use_class(id, iIdx))
    {
        iIdx = CLASS_PREDATOR;
        zp_set_user_zombie_class(id, g_ClassID[iIdx]);
    }

    apply_claw_model(id, iIdx);
    chat_print(id, "^x04[ZM]^x01 Ваш класс: ^x03%s^x01. Способность: ^x04%s^x01.", g_ClassNames[iIdx], g_ClassHints[iIdx]);
}

public event_cur_weapon(id)
{
    if (!is_user_alive(id) || !zp_get_user_zombie(id) || zp_get_user_nemesis(id))
        return;
    if (read_data(2) != CSW_KNIFE)
        return;

    new iIdx = get_user_class_index(id);
    if (iIdx != -1)
        apply_claw_model(id, iIdx);
}

stock apply_claw_model(id, iIdx)
{
    if (iIdx == CLASS_TESLA && g_HasTeslaV)
        set_pev(id, pev_viewmodel2, MODEL_TESLA_V);
    else if (iIdx == CLASS_DOCTOR && g_HasDoctorV)
        set_pev(id, pev_viewmodel2, MODEL_DOCTOR_V);
}

/* ============================================================================
 *  УПРАВЛЕНИЕ СПОСОБНОСТЯМИ (G / E / R / ПКМ Немезиды)
 * ============================================================================ */
public cmd_ability_g(id)
{
    if (!is_user_alive(id) || !zp_get_user_zombie(id) || zp_get_user_nemesis(id))
        return PLUGIN_CONTINUE;

    new iIdx = get_user_class_index(id);
    if (iIdx == -1)
        return PLUGIN_CONTINUE;

    new Float:fNow = get_gametime();
    if (fNow < g_CdG[id])
    {
        chat_print(id, "^x04[ZM]^x01 Перезарядка способности: ^x03%.1f сек.", g_CdG[id] - fNow);
        return PLUGIN_HANDLED;
    }

    switch (iIdx)
    {
        case CLASS_PREDATOR:
        {
            ability_predator_speed(id);
            g_CdG[id] = fNow + 12.0;
            return PLUGIN_HANDLED;
        }
        case CLASS_SHAMAN:
        {
            ability_shaman_scream(id);
            g_CdG[id] = fNow + 15.0;
            return PLUGIN_HANDLED;
        }
        case CLASS_WITCH:
        {
            ability_witch_bat(id);
            g_CdG[id] = fNow + 12.0;
            return PLUGIN_HANDLED;
        }
        case CLASS_HEAVY:
        {
            if (ability_heavy_trap(id))
                g_CdG[id] = fNow + 14.0;
            return PLUGIN_HANDLED;
        }
        case CLASS_TESLA:
        {
            ability_tesla_ball(id);
            g_CdG[id] = fNow + 13.0;
            return PLUGIN_HANDLED;
        }
        case CLASS_CYBER:
        {
            ability_cyber_laser(id);
            g_CdG[id] = fNow + 5.0;
            return PLUGIN_HANDLED;
        }
    }
    return PLUGIN_CONTINUE;
}

public fw_CmdStart(id, uc_handle, seed)
{
    if (!is_user_alive(id) || !zp_get_user_zombie(id))
        return FMRES_IGNORED;

    new iButtons = get_uc(uc_handle, UC_Buttons);
    new iPressed = iButtons & ~g_OldButtons[id];
    g_OldButtons[id] = iButtons;

    new Float:fNow = get_gametime();

    /* --- Немезида: ПКМ базука (400 урона, радиус 180, КД 8с) --- */
    if (zp_get_user_nemesis(id))
    {
        if (iPressed & IN_ATTACK2)
        {
            if (fNow >= g_CdNemRocket[id])
            {
                ability_nemesis_rocket(id);
                g_CdNemRocket[id] = fNow + 8.0;
            }
            else
                chat_print(id, "^x04[Немезида]^x01 Базука перезаряжается: ^x03%.1f сек.", g_CdNemRocket[id] - fNow);
        }
        return FMRES_IGNORED;
    }

    new iIdx = get_user_class_index(id);
    if (iIdx == -1)
        return FMRES_IGNORED;

    /* --- Двойной прыжок для Кибер-Хищника --- */
    if (iIdx == CLASS_CYBER && (iPressed & IN_JUMP))
    {
        new iFlags = pev(id, pev_flags);
        if (iFlags & FL_ONGROUND)
        {
            g_AirJumps[id] = 0;
        }
        else if (g_AirJumps[id] < 1)
        {
            new Float:fVel[3];
            pev(id, pev_velocity, fVel);
            fVel[2] = 290.0;
            set_pev(id, pev_velocity, fVel);
            g_AirJumps[id]++;
        }
    }

    if (iPressed & IN_USE)
    {
        if (iIdx == CLASS_INVIS)
        {
            if (fNow >= g_CdE[id])
            {
                ability_invis(id);
                g_CdE[id] = fNow + 15.0;
            }
            else
                chat_print(id, "^x04[ZM]^x01 Невидимость на КД: ^x03%.1f сек.", g_CdE[id] - fNow);
        }
        else if (iIdx == CLASS_DOCTOR)
        {
            if (fNow >= g_CdE[id])
            {
                ability_doctor_punch(id);
                g_CdE[id] = fNow + 4.0;
            }
            else
                chat_print(id, "^x04[Доктор]^x01 Удар на КД: ^x03%.1f сек.", g_CdE[id] - fNow);
        }
    }

    if ((iPressed & IN_RELOAD) && iIdx == CLASS_DOCTOR)
    {
        if (fNow >= g_CdR[id])
        {
            ability_doctor_grav(id);
            g_CdR[id] = fNow + 14.0;
        }
        else
            chat_print(id, "^x04[Доктор]^x01 Гравитация на КД: ^x03%.1f сек.", g_CdR[id] - fNow);
    }

    return FMRES_IGNORED;
}

public fw_player_prethink(id)
{
    if (!is_user_alive(id))
        return HAM_IGNORED;

    if (pev(id, pev_flags) & FL_ONGROUND)
        g_AirJumps[id] = 0;

    if (g_Rooted[id])
    {
        set_pev(id, pev_velocity, Float:{0.0, 0.0, 0.0});
        set_pev(id, pev_maxspeed, 1.0);
    }
    else if (g_Slowed[id])
    {
        set_pev(id, pev_maxspeed, 130.0);
    }
    else if (g_SpeedActive[id])
    {
        set_pev(id, pev_maxspeed, 360.0);
    }

    return HAM_IGNORED;
}

/* ============================================================================
 *  РЕАЛИЗАЦИЯ СПОСОБНОСТЕЙ
 * ============================================================================ */

// 0. Хищник: рывок скорости
stock ability_predator_speed(id)
{
    g_SavedSpeed[id] = get_user_maxspeed(id);
    g_SpeedActive[id] = true;
    set_user_maxspeed(id, 360.0);
    send_screen_fade(id, 0, 255, 100, 45);
    chat_print(id, "^x04[Хищник]^x01 Рывок скорости на ^x034 сек.");

    remove_task(id + TASK_SPEED_END);
    set_task(4.0, "task_speed_end", id + TASK_SPEED_END);
}

public task_speed_end(taskid)
{
    new id = taskid - TASK_SPEED_END;
    g_SpeedActive[id] = false;
    if (is_user_alive(id) && g_SavedSpeed[id] > 100.0)
        set_user_maxspeed(id, g_SavedSpeed[id]);
}

// 1. Невидимка: невидимость
stock ability_invis(id)
{
    g_InvisActive[id] = true;
    set_user_rendering(id, kRenderFxGlowShell, 0, 0, 0, kRenderTransAlpha, 25);
    send_screen_fade(id, 80, 120, 255, 45);
    chat_print(id, "^x04[Невидимка]^x01 Вы невидимы на ^x034 сек.");

    remove_task(id + TASK_INVIS_END);
    set_task(4.0, "task_invis_end", id + TASK_INVIS_END);
}

public task_invis_end(taskid)
{
    new id = taskid - TASK_INVIS_END;
    g_InvisActive[id] = false;
    if (is_user_alive(id))
        set_user_rendering(id, kRenderFxNone, 0, 0, 0, kRenderNormal, 0);
}

// 2. Шаман: крик + видимая двойная волна + звук
stock ability_shaman_scream(id)
{
    new Float:fOrigin[3];
    pev(id, pev_origin, fOrigin);

    if (g_HasShamanSnd)
        emit_sound(id, CHAN_VOICE, SND_SHAMAN_SCREAM, 1.0, ATTN_NORM, 0, PITCH_LOW);

    draw_ring(fOrigin, 320.0, 255, 90, 30, 50);
    new Float:fUpper[3];
    fUpper[0] = fOrigin[0];
    fUpper[1] = fOrigin[1];
    fUpper[2] = fOrigin[2] + 24.0;
    draw_ring(fUpper, 260.0, 255, 200, 60, 35);

    new iOrigin[3], iTargetOrigin[3];
    FVecIVec(fOrigin, iOrigin);

    new iHit = 0;
    for (new t = 1; t < MAX_P; t++)
    {
        if (!is_user_alive(t) || t == id || zp_get_user_zombie(t))
            continue;

        get_user_origin(t, iTargetOrigin);
        if (get_distance(iOrigin, iTargetOrigin) <= 320)
        {
            iHit++;
            send_screen_shake(t, 14, 3, 14);
            send_screen_fade(t, 255, 70, 0, 75);
            apply_slow(t, 3.0);

            new Float:fTO[3], Float:fDir[3];
            pev(t, pev_origin, fTO);
            fDir[0] = fTO[0] - fOrigin[0];
            fDir[1] = fTO[1] - fOrigin[1];
            fDir[2] = 120.0;
            xs_vec_normalize_simple(fDir, 420.0);
            fDir[2] = 200.0;
            set_pev(t, pev_velocity, fDir);
        }
    }
    chat_print(id, "^x04[Шаман]^x01 Крик! Задето людей: ^x03%d^x01.", iHit);
}

// 3. Ведьма: тёмно-фиолетовая стая мышей (без белого снежка)
stock ability_witch_bat(id)
{
    new Float:fOrigin[3], Float:fAngle[3], Float:fVel[3];
    pev(id, pev_origin, fOrigin);
    pev(id, pev_v_angle, fAngle);
    fOrigin[2] += 18.0;

    angle_vector(fAngle, ANGLEVECTOR_FORWARD, fVel);
    fOrigin[0] += fVel[0] * 36.0;
    fOrigin[1] += fVel[1] * 36.0;
    fOrigin[2] += fVel[2] * 36.0;

    fVel[0] *= 900.0;
    fVel[1] *= 900.0;
    fVel[2] *= 900.0;

    new ent = create_entity("info_target");
    if (!ent)
        return;

    set_pev(ent, pev_classname, BAT_CLASSNAME);
    set_pev(ent, pev_owner, id);
    set_pev(ent, pev_solid, SOLID_TRIGGER);
    set_pev(ent, pev_movetype, MOVETYPE_FLY);
    set_pev(ent, pev_origin, fOrigin);
    set_pev(ent, pev_velocity, fVel);
    set_pev(ent, pev_mins, Float:{-14.0, -14.0, -14.0});
    set_pev(ent, pev_maxs, Float:{14.0, 14.0, 14.0});
    entity_set_model(ent, g_HasGlow ? "sprites/glow01.spr" : "sprites/blueflare2.spr");
    set_pev(ent, pev_scale, 0.8);
    set_rendering(ent, kRenderFxNoDissipation, 150, 0, 255, kRenderGlow, 220);

    // Фиолетовый шлейф мышей
    draw_trail(ent, 160, 0, 255, 18, 12);

    if (g_HasWitchFire)
        emit_sound(id, CHAN_WEAPON, SND_WITCH_FIRE, 1.0, ATTN_NORM, 0, PITCH_NORM);

    set_task(2.5, "task_remove_ent", ent + TASK_ENT_BASE);
    chat_print(id, "^x04[Ведьма]^x01 Летучие мыши вылетели!");
}

public fw_bat_touch(ent, other)
{
    if (!is_valid_ent(ent))
        return;

    new owner = pev(ent, pev_owner);
    if (other == owner)
        return;

    if (other >= 1 && other < MAX_P && is_user_alive(other) && !zp_get_user_zombie(other))
    {
        if (is_user_alive(owner))
        {
            new Float:fOwn[3], Float:fVic[3], Float:fPull[3];
            pev(owner, pev_origin, fOwn);
            pev(other, pev_origin, fVic);
            fPull[0] = (fOwn[0] - fVic[0]) * 2.5;
            fPull[1] = (fOwn[1] - fVic[1]) * 2.5;
            fPull[2] = 220.0;
            set_pev(other, pev_velocity, fPull);
            send_screen_fade(other, 170, 0, 255, 75);

            if (g_HasWitchLaugh)
                emit_sound(owner, CHAN_VOICE, SND_WITCH_LAUGH, 1.0, ATTN_NORM, 0, PITCH_NORM);
            chat_print(other, "^x04[Ведьма]^x01 Вас притянули летучие мыши!");
            chat_print(owner, "^x04[Ведьма]^x01 Цель поймана!");
        }
        remove_entity(ent);
        return;
    }

    if (other == 0 || pev(other, pev_solid) == SOLID_BSP)
    {
        if (is_user_alive(owner) && g_HasWitchFail)
            emit_sound(owner, CHAN_VOICE, SND_WITCH_FAIL, 0.8, ATTN_NORM, 0, PITCH_NORM);
        remove_entity(ent);
    }
}

// 4. Толстяк: установка ловушки
stock bool:ability_heavy_trap(id)
{
    if (g_TrapsActive[id] >= 2)
    {
        chat_print(id, "^x04[Толстяк]^x01 Максимум ^x032^x01 активные ловушки!");
        return false;
    }

    new Float:fOrigin[3];
    pev(id, pev_origin, fOrigin);
    fOrigin[2] -= 28.0;

    new ent = create_entity("info_target");
    if (!ent)
        return false;

    set_pev(ent, pev_classname, TRAP_CLASSNAME);
    set_pev(ent, pev_owner, id);
    set_pev(ent, pev_solid, SOLID_TRIGGER);
    set_pev(ent, pev_movetype, MOVETYPE_NONE);
    set_pev(ent, pev_origin, fOrigin);
    set_pev(ent, pev_mins, Float:{-28.0, -28.0, -10.0});
    set_pev(ent, pev_maxs, Float:{28.0, 28.0, 24.0});
    if (g_HasBallW)
        entity_set_model(ent, MODEL_BALL_W);
    set_rendering(ent, kRenderFxGlowShell, 60, 220, 60, kRenderTransAlpha, 120);

    g_TrapsActive[id]++;
    draw_ring(fOrigin, 90.0, 80, 220, 80, 24);
    chat_print(id, "^x04[Толстяк]^x01 Ловушка установлена (^x03%d/2^x01).", g_TrapsActive[id]);
    return true;
}

public fw_trap_touch(ent, victim)
{
    if (!is_valid_ent(ent))
        return;

    if (victim < 1 || victim >= MAX_P || !is_user_alive(victim) || zp_get_user_zombie(victim))
        return;

    new owner = pev(ent, pev_owner);
    apply_root(victim, 3.5);
    send_screen_fade(victim, 60, 200, 60, 75);
    chat_print(victim, "^x04[Толстяк]^x01 Вы попали в ловушку! Обездвижены на ^x033.5 сек.");

    if (is_user_connected(owner))
    {
        if (g_TrapsActive[owner] > 0)
            g_TrapsActive[owner]--;
        chat_print(owner, "^x04[Толстяк]^x01 В вашу ловушку попался человек!");
    }
    remove_entity(ent);
}

// 5. Доктор/Медсестра: [E] удар руками (100 урон броня/HP + звук) + [R] гравитация
stock ability_doctor_punch(id)
{
    new Float:fStart[3], Float:fAngle[3], Float:fDir[3], Float:fEnd[3];
    pev(id, pev_origin, fStart);
    pev(id, pev_view_ofs, fDir);
    fStart[0] += fDir[0];
    fStart[1] += fDir[1];
    fStart[2] += fDir[2];

    pev(id, pev_v_angle, fAngle);
    angle_vector(fAngle, ANGLEVECTOR_FORWARD, fDir);
    fEnd[0] = fStart[0] + fDir[0] * 120.0;
    fEnd[1] = fStart[1] + fDir[1] * 120.0;
    fEnd[2] = fStart[2] + fDir[2] * 120.0;

    new tr = create_tr2();
    engfunc(EngFunc_TraceLine, fStart, fEnd, DONT_IGNORE_MONSTERS, id, tr);
    new iHit = get_tr2(tr, TR_pHit);
    free_tr2(tr);

    if (iHit >= 1 && iHit < MAX_P && is_user_alive(iHit) && !zp_get_user_zombie(iHit))
    {
        deal_armor_or_hp_damage(iHit, id, 100);
        if (g_HasDoctorHit)
            emit_sound(iHit, CHAN_BODY, SND_DOCTOR_HIT, 1.0, ATTN_NORM, 0, PITCH_NORM);
        send_screen_shake(iHit, 10, 2, 10);
        send_screen_fade(iHit, 255, 60, 60, 65);
        chat_print(id, "^x04[Доктор]^x01 Удар! Нанесено ^x03100^x01 урона.");
    }
    else
    {
        chat_print(id, "^x04[Доктор]^x01 Промах — подойдите ближе к человеку.");
    }
}

stock ability_doctor_grav(id)
{
    g_SavedGrav[id] = get_user_gravity(id);
    g_GravActive[id] = true;
    set_user_gravity(id, 0.42);
    send_screen_fade(id, 100, 200, 255, 45);
    chat_print(id, "^x04[Доктор]^x01 Пониженная гравитация на ^x035 сек.");

    remove_task(id + TASK_GRAV_END);
    set_task(5.0, "task_grav_end", id + TASK_GRAV_END);
}

public task_grav_end(taskid)
{
    new id = taskid - TASK_GRAV_END;
    g_GravActive[id] = false;
    if (is_user_alive(id))
        set_user_gravity(id, g_SavedGrav[id] > 0.1 ? g_SavedGrav[id] : 0.72);
}

// 6. Тесла: крупный светящийся прыгающий шар + звук
stock ability_tesla_ball(id)
{
    new Float:fOrigin[3], Float:fAngle[3], Float:fVel[3];
    pev(id, pev_origin, fOrigin);
    pev(id, pev_v_angle, fAngle);
    fOrigin[2] += 18.0;

    angle_vector(fAngle, ANGLEVECTOR_FORWARD, fVel);
    fOrigin[0] += fVel[0] * 38.0;
    fOrigin[1] += fVel[1] * 38.0;
    fOrigin[2] += fVel[2] * 38.0;

    fVel[0] *= 760.0;
    fVel[1] *= 760.0;
    fVel[2] *= 760.0;

    new ent = create_entity("info_target");
    if (!ent)
        return;

    set_pev(ent, pev_classname, BALL_CLASSNAME);
    set_pev(ent, pev_owner, id);
    set_pev(ent, pev_solid, SOLID_TRIGGER);
    set_pev(ent, pev_movetype, MOVETYPE_BOUNCE);
    set_pev(ent, pev_gravity, 0.45);
    set_pev(ent, pev_origin, fOrigin);
    set_pev(ent, pev_velocity, fVel);
    set_pev(ent, pev_mins, Float:{-18.0, -18.0, -18.0});
    set_pev(ent, pev_maxs, Float:{18.0, 18.0, 18.0});
    set_pev(ent, pev_iuser1, 0); // счётчик отскоков

    entity_set_model(ent, "sprites/blueflare2.spr");
    set_pev(ent, pev_scale, 2.2);
    set_rendering(ent, kRenderFxNoDissipation, 0, 210, 255, kRenderGlow, 255);
    draw_trail(ent, 0, 200, 255, 28, 16);

    if (g_HasTeslaCast)
        emit_sound(id, CHAN_WEAPON, SND_TESLA_CAST, 1.0, ATTN_NORM, 0, PITCH_NORM);

    set_task(4.5, "task_remove_ent", ent + TASK_ENT_BASE);
    chat_print(id, "^x04[Тесла]^x01 Энергетический шар запущен!");
}

public fw_ball_touch(ent, other)
{
    if (!is_valid_ent(ent))
        return;

    new owner = pev(ent, pev_owner);
    if (other == owner)
        return;

    if (other >= 1 && other < MAX_P && is_user_alive(other) && !zp_get_user_zombie(other))
    {
        new Float:fPos[3];
        pev(other, pev_origin, fPos);
        draw_ring(fPos, 120.0, 0, 200, 255, 30);
        if (g_HasTeslaHit)
            emit_sound(ent, CHAN_BODY, SND_TESLA_HIT, 0.9, ATTN_NORM, 0, PITCH_HIGH);
        apply_root(other, 3.5);
        send_screen_fade(other, 0, 180, 255, 85);
        chat_print(other, "^x04[Тесла]^x01 Вас парализовал шар Теслы на ^x033.5 сек.");
        if (is_user_connected(owner))
            chat_print(owner, "^x04[Тесла]^x01 Цель полностью обездвижена!");
        remove_entity(ent);
        return;
    }

    if (other == 0 || pev(other, pev_solid) == SOLID_BSP)
    {
        new iBounces = pev(ent, pev_iuser1) + 1;
        set_pev(ent, pev_iuser1, iBounces);
        if (g_HasTeslaCast)
            emit_sound(ent, CHAN_BODY, SND_TESLA_CAST, 0.7, ATTN_NORM, 0, PITCH_HIGH);
        if (iBounces >= 3)
            remove_entity(ent);
    }
}

// 7. Кибер-Хищник (Тесла v2): плавный толстый белый лазер-вспышка
stock ability_cyber_laser(id)
{
    new Float:fStart[3], Float:fAngle[3], Float:fDir[3], Float:fEnd[3];
    pev(id, pev_origin, fStart);
    pev(id, pev_view_ofs, fDir);
    fStart[0] += fDir[0];
    fStart[1] += fDir[1];
    fStart[2] += fDir[2];

    pev(id, pev_v_angle, fAngle);
    angle_vector(fAngle, ANGLEVECTOR_FORWARD, fDir);
    fEnd[0] = fStart[0] + fDir[0] * 1600.0;
    fEnd[1] = fStart[1] + fDir[1] * 1600.0;
    fEnd[2] = fStart[2] + fDir[2] * 1600.0;

    new tr = create_tr2();
    engfunc(EngFunc_TraceLine, fStart, fEnd, DONT_IGNORE_MONSTERS, id, tr);

    new Float:fHitPos[3];
    get_tr2(tr, TR_vecEndPos, fHitPos);
    new iHit = get_tr2(tr, TR_pHit);
    free_tr2(tr);

    // Плавный толстый белый лазер + вспышка света
    draw_beam(fStart, fHitPos, 255, 255, 255, 55, 0, 6);
    draw_dlight(fHitPos, 180, 255, 255, 255, 5);

    if (iHit >= 1 && iHit < MAX_P && is_user_alive(iHit) && !zp_get_user_zombie(iHit))
    {
        deal_armor_or_hp_damage(iHit, id, 100);
        send_screen_fade(iHit, 255, 255, 255, 85);
        chat_print(id, "^x04[Кибер-Хищник]^x01 Лазер попал! Урон: ^x03100^x01.");
    }
    else
        chat_print(id, "^x04[Кибер-Хищник]^x01 Выстрел лазера (мимо).");
}

// Немезида: ПКМ базука (400 урона, радиус ~3 игрока / 180u, КД 8с)
stock ability_nemesis_rocket(id)
{
    new Float:fOrigin[3], Float:fAngle[3], Float:fVel[3];
    pev(id, pev_origin, fOrigin);
    pev(id, pev_view_ofs, fVel);
    fOrigin[0] += fVel[0];
    fOrigin[1] += fVel[1];
    fOrigin[2] += fVel[2];

    pev(id, pev_v_angle, fAngle);
    angle_vector(fAngle, ANGLEVECTOR_FORWARD, fVel);
    fOrigin[0] += fVel[0] * 40.0;
    fOrigin[1] += fVel[1] * 40.0;
    fOrigin[2] += fVel[2] * 40.0;

    fVel[0] *= 1100.0;
    fVel[1] *= 1100.0;
    fVel[2] *= 1100.0;

    new ent = create_entity("info_target");
    if (!ent)
        return;

    set_pev(ent, pev_classname, ROCKET_CLASSNAME);
    set_pev(ent, pev_owner, id);
    set_pev(ent, pev_solid, SOLID_BBOX);
    set_pev(ent, pev_movetype, MOVETYPE_FLY);
    set_pev(ent, pev_origin, fOrigin);
    set_pev(ent, pev_velocity, fVel);
    set_pev(ent, pev_angles, fAngle);
    set_pev(ent, pev_mins, Float:{-8.0, -8.0, -8.0});
    set_pev(ent, pev_maxs, Float:{8.0, 8.0, 8.0});
    if (g_HasRocket)
        entity_set_model(ent, MODEL_ROCKET);
    draw_trail(ent, 255, 110, 20, 22, 12);

    if (g_HasRocketFire)
        emit_sound(id, CHAN_WEAPON, SND_ROCKET_FIRE, 1.0, ATTN_NORM, 0, PITCH_NORM);

    set_task(4.0, "task_remove_ent", ent + TASK_ENT_BASE);
    chat_print(id, "^x04[Немезида]^x01 Выстрел базуки!");
}

public fw_rocket_touch(ent, other)
{
    if (!is_valid_ent(ent))
        return;

    new owner = pev(ent, pev_owner);
    if (other == owner)
        return;

    new Float:fPos[3];
    pev(ent, pev_origin, fPos);

    // Взрыв
    message_begin(MSG_BROADCAST, SVC_TEMPENTITY);
    write_byte(TE_EXPLOSION);
    engfunc(EngFunc_WriteCoord, fPos[0]);
    engfunc(EngFunc_WriteCoord, fPos[1]);
    engfunc(EngFunc_WriteCoord, fPos[2]);
    write_short(g_SprExplode);
    write_byte(30);
    write_byte(15);
    write_byte(0);
    message_end();

    draw_ring(fPos, 180.0, 255, 100, 20, 32);
    if (g_HasRocketBoom)
        emit_sound(ent, CHAN_WEAPON, SND_ROCKET_BOOM, 1.0, ATTN_NORM, 0, PITCH_NORM);

    new iHit = 0;
    for (new t = 1; t < MAX_P; t++)
    {
        if (!is_user_alive(t) || zp_get_user_zombie(t))
            continue;

        new Float:fTPos[3];
        pev(t, pev_origin, fTPos);
        if (get_distance_f(fPos, fTPos) <= 180.0)
        {
            iHit++;
            deal_armor_or_hp_damage(t, owner, 400);
            send_screen_shake(t, 15, 3, 15);
            send_screen_fade(t, 255, 80, 20, 90);
        }
    }

    if (is_user_connected(owner) && iHit > 0)
        chat_print(owner, "^x04[Немезида]^x01 Базука задела людей: ^x03%d^x01 (400 урона).", iHit);

    remove_entity(ent);
}

/* ============================================================================
 *  ВСПОМОГАТЕЛЬНЫЕ ЭФФЕКТЫ
 * ============================================================================ */
stock deal_armor_or_hp_damage(victim, attacker, iDmg)
{
    new iArmor = get_user_armor(victim);
    if (iArmor > 0)
    {
        new iNewArmor = iArmor - iDmg;
        if (iNewArmor < 0)
        {
            set_user_armor(victim, 0);
            ExecuteHamB(Ham_TakeDamage, victim, attacker, attacker, float(-iNewArmor), DMG_ENERGYBEAM);
        }
        else
            set_user_armor(victim, iNewArmor);
    }
    else
    {
        ExecuteHamB(Ham_TakeDamage, victim, attacker, attacker, float(iDmg), DMG_ENERGYBEAM);
    }
}

stock apply_root(id, Float:fDur)
{
    g_Rooted[id] = true;
    set_pev(id, pev_velocity, Float:{0.0, 0.0, 0.0});
    set_user_maxspeed(id, 1.0);
    remove_task(id + TASK_ROOT_END);
    set_task(fDur, "task_root_end", id + TASK_ROOT_END);
}

public task_root_end(taskid)
{
    new id = taskid - TASK_ROOT_END;
    g_Rooted[id] = false;
    if (is_user_alive(id))
        set_user_maxspeed(id, 250.0);
}

stock apply_slow(id, Float:fDur)
{
    g_Slowed[id] = true;
    set_user_maxspeed(id, 130.0);
    remove_task(id + TASK_SLOW_END);
    set_task(fDur, "task_slow_end", id + TASK_SLOW_END);
}

public task_slow_end(taskid)
{
    new id = taskid - TASK_SLOW_END;
    g_Slowed[id] = false;
    if (is_user_alive(id))
        set_user_maxspeed(id, 250.0);
}

public task_remove_ent(taskid)
{
    new ent = taskid - TASK_ENT_BASE;
    if (is_valid_ent(ent))
        remove_entity(ent);
}

stock remove_player_traps(id)
{
    new ent = -1;
    while ((ent = find_ent_by_class(ent, TRAP_CLASSNAME)) != 0)
    {
        if (pev(ent, pev_owner) == id)
            remove_entity(ent);
    }
    g_TrapsActive[id] = 0;
}

stock draw_beam(Float:fStart[3], Float:fEnd[3], r, g, b, width, noise, life)
{
    message_begin(MSG_BROADCAST, SVC_TEMPENTITY);
    write_byte(TE_BEAMPOINTS);
    engfunc(EngFunc_WriteCoord, fStart[0]);
    engfunc(EngFunc_WriteCoord, fStart[1]);
    engfunc(EngFunc_WriteCoord, fStart[2]);
    engfunc(EngFunc_WriteCoord, fEnd[0]);
    engfunc(EngFunc_WriteCoord, fEnd[1]);
    engfunc(EngFunc_WriteCoord, fEnd[2]);
    write_short(g_SprLaser);
    write_byte(0);
    write_byte(0);
    write_byte(life);
    write_byte(width);
    write_byte(noise);
    write_byte(r);
    write_byte(g);
    write_byte(b);
    write_byte(255);
    write_byte(0);
    message_end();
}

stock draw_dlight(Float:fPos[3], rad, r, g, b, life)
{
    message_begin(MSG_BROADCAST, SVC_TEMPENTITY);
    write_byte(TE_DLIGHT);
    engfunc(EngFunc_WriteCoord, fPos[0]);
    engfunc(EngFunc_WriteCoord, fPos[1]);
    engfunc(EngFunc_WriteCoord, fPos[2]);
    write_byte(rad);
    write_byte(r);
    write_byte(g);
    write_byte(b);
    write_byte(life);
    write_byte(10);
    message_end();
}

stock draw_trail(ent, r, g, b, width, life)
{
    message_begin(MSG_BROADCAST, SVC_TEMPENTITY);
    write_byte(TE_BEAMFOLLOW);
    write_short(ent);
    write_short(g_SprLaser);
    write_byte(life);
    write_byte(width);
    write_byte(r);
    write_byte(g);
    write_byte(b);
    write_byte(220);
    message_end();
}

stock draw_ring(Float:fPos[3], Float:fRad, r, g, b, width)
{
    message_begin(MSG_BROADCAST, SVC_TEMPENTITY);
    write_byte(TE_BEAMCYLINDER);
    engfunc(EngFunc_WriteCoord, fPos[0]);
    engfunc(EngFunc_WriteCoord, fPos[1]);
    engfunc(EngFunc_WriteCoord, fPos[2]);
    engfunc(EngFunc_WriteCoord, fPos[0]);
    engfunc(EngFunc_WriteCoord, fPos[1]);
    engfunc(EngFunc_WriteCoord, fPos[2] + fRad);
    write_short(g_SprShock);
    write_byte(0);
    write_byte(0);
    write_byte(5);
    write_byte(width);
    write_byte(0);
    write_byte(r);
    write_byte(g);
    write_byte(b);
    write_byte(240);
    write_byte(0);
    message_end();
}

stock send_screen_shake(id, amp, dur, freq)
{
    message_begin(MSG_ONE_UNRELIABLE, g_MsgScreenShake, _, id);
    write_short((1<<12) * amp);
    write_short((1<<12) * dur);
    write_short((1<<12) * freq);
    message_end();
}

stock send_screen_fade(id, r, g, b, alpha)
{
    message_begin(MSG_ONE_UNRELIABLE, g_MsgScreenFade, _, id);
    write_short(1<<11);
    write_short(1<<11);
    write_short(0);
    write_byte(r);
    write_byte(g);
    write_byte(b);
    write_byte(alpha);
    message_end();
}

stock xs_vec_normalize_simple(Float:v[3], Float:scale)
{
    new Float:len = floatsqroot(v[0]*v[0] + v[1]*v[1] + v[2]*v[2]);
    if (len < 0.001) len = 1.0;
    v[0] = (v[0] / len) * scale;
    v[1] = (v[1] / len) * scale;
    v[2] = (v[2] / len) * scale;
}

stock chat_print(id, const szFmt[], any:...)
{
    new szMsg[191];
    vformat(szMsg, charsmax(szMsg), szFmt, 3);

    if (id == 0)
    {
        for (new i = 1; i < MAX_P; i++)
        {
            if (is_user_connected(i))
            {
                message_begin(MSG_ONE_UNRELIABLE, g_MsgSayText, _, i);
                write_byte(i);
                write_string(szMsg);
                message_end();
            }
        }
    }
    else if (is_user_connected(id))
    {
        message_begin(MSG_ONE_UNRELIABLE, g_MsgSayText, _, id);
        write_byte(id);
        write_string(szMsg);
        message_end();
    }
}
