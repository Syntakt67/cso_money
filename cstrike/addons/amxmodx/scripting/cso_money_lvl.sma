/*
 * CSO Money + LVL Core (ZP 4.3 / AMX Mod X 1.8.2)
 * Экономика на $, банк с лимитами по 6 привилегиям, система уровней 1..60, сохранение в nVault.
 */

#include <amxmodx>
#include <amxmisc>
#include <cstrike>
#include <fakemeta>
#include <hamsandwich>
#include <nvault>
#include <zombieplague>
#include <cso_core>

#define PLUGIN  "CSO Money + LVL Core"
#define VERSION "1.2.0"
#define AUTHOR  "cso_money"

#if !defined MAX_PLAYERS
    #define MAX_PLAYERS 32
#endif

#define TASK_HUD 4100
#define MAX_PRIVS 7

new const g_PrivNames[MAX_PRIVS][] =
{
    "Игрок",
    "VIP",
    "ADMIN",
    "GOLD",
    "БОСС",
    "LORD",
    "СОЗДАТЕЛЬ"
};

/* --- Данные игроков --- */
new g_Money[MAX_PLAYERS + 1];
new g_Level[MAX_PLAYERS + 1];
new g_XP[MAX_PLAYERS + 1];
new g_DmgBuffer[MAX_PLAYERS + 1];
new g_AuthKey[MAX_PLAYERS + 1][40];
new bool:g_Loaded[MAX_PLAYERS + 1];

new g_Vault = INVALID_HANDLE;
new g_FwdLevelUp;
new g_MsgSayText;
new g_HudSync;
new g_HudMoneySync;
new g_MsgHideWeapon;
#define HIDEHUD_MONEY (1<<5)

/* --- Cvars --- */
new cvar_max_level, cvar_xp_base, cvar_xp_step;
new cvar_dmg_for_reward, cvar_money_per_dmg, cvar_xp_per_dmg;
new cvar_money_kill, cvar_xp_kill;
new cvar_money_infect, cvar_xp_infect;
new cvar_start_money;
new cvar_hud_r, cvar_hud_g, cvar_hud_b, cvar_hud_x, cvar_hud_y;

new cvar_flag[MAX_PRIVS];
new cvar_limit[MAX_PRIVS];
new cvar_jumps[MAX_PRIVS];
new cvar_hook[MAX_PRIVS];
new cvar_grab[MAX_PRIVS];
new cvar_amxmenu[MAX_PRIVS];

public plugin_init()
{
    register_plugin(PLUGIN, VERSION, AUTHOR);

    g_MsgSayText = get_user_msgid("SayText");
    g_HudSync = CreateHudSyncObj();
    g_HudMoneySync = CreateHudSyncObj();
    g_MsgHideWeapon = get_user_msgid("HideWeapon");
    register_event("ResetHUD", "ev_ResetHUD", "be");

    /* Основные настройки уровней и наград */
    cvar_max_level      = register_cvar("cso_max_level", "60");
    cvar_xp_base        = register_cvar("cso_xp_base", "100");
    cvar_xp_step        = register_cvar("cso_xp_step", "50");
    cvar_start_money    = register_cvar("cso_start_money", "5000");

    cvar_dmg_for_reward = register_cvar("cso_dmg_for_reward", "500");
    cvar_money_per_dmg  = register_cvar("cso_money_per_dmg", "100");
    cvar_xp_per_dmg     = register_cvar("cso_xp_per_dmg", "15");

    cvar_money_kill     = register_cvar("cso_money_kill", "350");
    cvar_xp_kill        = register_cvar("cso_xp_kill", "40");

    cvar_money_infect   = register_cvar("cso_money_infect", "200");
    cvar_xp_infect      = register_cvar("cso_xp_infect", "25");

    /* HUD */
    cvar_hud_r          = register_cvar("cso_hud_r", "0");
    cvar_hud_g          = register_cvar("cso_hud_g", "220");
    cvar_hud_b          = register_cvar("cso_hud_b", "255");
    cvar_hud_x          = register_cvar("cso_hud_x", "0.02");
    cvar_hud_y          = register_cvar("cso_hud_y", "0.18");

    /* Флаги привилегий (проверяются сверху вниз: СОЗДАТЕЛЬ -> ... -> VIP) */
    cvar_flag[CSO_PRIV_NONE]    = register_cvar("cso_flag_none", "");
    cvar_flag[CSO_PRIV_VIP]     = register_cvar("cso_flag_vip", "t");
    cvar_flag[CSO_PRIV_ADMIN]   = register_cvar("cso_flag_admin", "d");
    cvar_flag[CSO_PRIV_GOLD]    = register_cvar("cso_flag_gold", "s");
    cvar_flag[CSO_PRIV_BOSS]    = register_cvar("cso_flag_boss", "r");
    cvar_flag[CSO_PRIV_LORD]    = register_cvar("cso_flag_lord", "q");
    cvar_flag[CSO_PRIV_CREATOR] = register_cvar("cso_flag_creator", "l");

    /* Лимиты банка ($) */
    cvar_limit[CSO_PRIV_NONE]    = register_cvar("cso_limit_none", "150000");
    cvar_limit[CSO_PRIV_VIP]     = register_cvar("cso_limit_vip", "300000");
    cvar_limit[CSO_PRIV_ADMIN]   = register_cvar("cso_limit_admin", "450000");
    cvar_limit[CSO_PRIV_GOLD]    = register_cvar("cso_limit_gold", "600000");
    cvar_limit[CSO_PRIV_BOSS]    = register_cvar("cso_limit_boss", "750000");
    cvar_limit[CSO_PRIV_LORD]    = register_cvar("cso_limit_lord", "900000");
    cvar_limit[CSO_PRIV_CREATOR] = register_cvar("cso_limit_creator", "999999");

    /* Кол-во прыжков */
    cvar_jumps[CSO_PRIV_NONE]    = register_cvar("cso_jumps_none", "1");
    cvar_jumps[CSO_PRIV_VIP]     = register_cvar("cso_jumps_vip", "2");
    cvar_jumps[CSO_PRIV_ADMIN]   = register_cvar("cso_jumps_admin", "2");
    cvar_jumps[CSO_PRIV_GOLD]    = register_cvar("cso_jumps_gold", "3");
    cvar_jumps[CSO_PRIV_BOSS]    = register_cvar("cso_jumps_boss", "3");
    cvar_jumps[CSO_PRIV_LORD]    = register_cvar("cso_jumps_lord", "4");
    cvar_jumps[CSO_PRIV_CREATOR] = register_cvar("cso_jumps_creator", "4");

    /* Лимит паутинки (-1 = безлимит) */
    cvar_hook[CSO_PRIV_NONE]    = register_cvar("cso_hook_none", "0");
    cvar_hook[CSO_PRIV_VIP]     = register_cvar("cso_hook_vip", "3");
    cvar_hook[CSO_PRIV_ADMIN]   = register_cvar("cso_hook_admin", "10");
    cvar_hook[CSO_PRIV_GOLD]    = register_cvar("cso_hook_gold", "50");
    cvar_hook[CSO_PRIV_BOSS]    = register_cvar("cso_hook_boss", "100");
    cvar_hook[CSO_PRIV_LORD]    = register_cvar("cso_hook_lord", "-1");
    cvar_hook[CSO_PRIV_CREATOR] = register_cvar("cso_hook_creator", "-1");

    /* Лимит граба (-1 = безлимит) */
    cvar_grab[CSO_PRIV_NONE]    = register_cvar("cso_grab_none", "0");
    cvar_grab[CSO_PRIV_VIP]     = register_cvar("cso_grab_vip", "0");
    cvar_grab[CSO_PRIV_ADMIN]   = register_cvar("cso_grab_admin", "0");
    cvar_grab[CSO_PRIV_GOLD]    = register_cvar("cso_grab_gold", "3");
    cvar_grab[CSO_PRIV_BOSS]    = register_cvar("cso_grab_boss", "10");
    cvar_grab[CSO_PRIV_LORD]    = register_cvar("cso_grab_lord", "100");
    cvar_grab[CSO_PRIV_CREATOR] = register_cvar("cso_grab_creator", "-1");

    /* Доступ к админ-меню (у VIP = 0) */
    cvar_amxmenu[CSO_PRIV_NONE]    = register_cvar("cso_amxmenu_none", "0");
    cvar_amxmenu[CSO_PRIV_VIP]     = register_cvar("cso_amxmenu_vip", "0");
    cvar_amxmenu[CSO_PRIV_ADMIN]   = register_cvar("cso_amxmenu_admin", "1");
    cvar_amxmenu[CSO_PRIV_GOLD]    = register_cvar("cso_amxmenu_gold", "1");
    cvar_amxmenu[CSO_PRIV_BOSS]    = register_cvar("cso_amxmenu_boss", "1");
    cvar_amxmenu[CSO_PRIV_LORD]    = register_cvar("cso_amxmenu_lord", "1");
    cvar_amxmenu[CSO_PRIV_CREATOR] = register_cvar("cso_amxmenu_creator", "1");

    /* Хуки */
    RegisterHam(Ham_TakeDamage, "player", "fw_TakeDamage_Post", 1);
    RegisterHam(Ham_Killed, "player", "fw_Killed_Post", 1);

    /* Чат-команды */
    register_clcmd("say /lvl", "cmd_info");
    register_clcmd("say_team /lvl", "cmd_info");
    register_clcmd("say /money", "cmd_info");
    register_clcmd("say_team /money", "cmd_info");
    register_clcmd("say /bank", "cmd_info");
    register_clcmd("say_team /bank", "cmd_info");
    register_clcmd("say /info", "cmd_info");

    /* Консольные команды управления (для Создателя / RCON) */
    register_concmd("cso_give_money", "cmd_give_money", ADMIN_RCON, "<name|#userid> <amount>");
    register_concmd("cso_set_lvl", "cmd_set_lvl", ADMIN_RCON, "<name|#userid> <level>");

    g_FwdLevelUp = CreateMultiForward("cso_user_level_up", ET_IGNORE, FP_CELL, FP_CELL);
}

public plugin_cfg()
{
    new szCfgDir[128], szCfgFile[160];
    get_configsdir(szCfgDir, charsmax(szCfgDir));
    formatex(szCfgFile, charsmax(szCfgFile), "%s/cso_money_lvl.cfg", szCfgDir);

    if (file_exists(szCfgFile))
    {
        server_cmd("exec %s", szCfgFile);
        server_exec();
    }

    g_Vault = nvault_open("cso_money_lvl");
    if (g_Vault == INVALID_HANDLE)
        set_fail_state("Не удалось открыть nVault cso_money_lvl!");
}

public plugin_end()
{
    if (g_Vault != INVALID_HANDLE)
        nvault_close(g_Vault);
}

public plugin_natives()
{
    register_library("cso_core");

    register_native("cso_get_money", "native_get_money");
    register_native("cso_set_money", "native_set_money");
    register_native("cso_add_money", "native_add_money");
    register_native("cso_get_money_limit", "native_get_money_limit");

    register_native("cso_get_level", "native_get_level");
    register_native("cso_set_level", "native_set_level");
    register_native("cso_get_xp", "native_get_xp");
    register_native("cso_get_xp_next", "native_get_xp_next");
    register_native("cso_add_xp", "native_add_xp");

    register_native("cso_get_priv", "native_get_priv");
    register_native("cso_get_priv_name", "native_get_priv_name");
    register_native("cso_get_max_jumps", "native_get_max_jumps");
    register_native("cso_get_hook_limit", "native_get_hook_limit");
    register_native("cso_get_grab_limit", "native_get_grab_limit");
    register_native("cso_has_admin_menu", "native_has_admin_menu");
}

/* --- Жизненный цикл игрока --- */
public client_putinserver(id)
{
    g_Money[id] = get_pcvar_num(cvar_start_money);
    g_Level[id] = 1;
    g_XP[id] = 0;
    g_DmgBuffer[id] = 0;
    g_Loaded[id] = false;

    if (!is_user_bot(id) && !is_user_hltv(id))
    {
        build_auth_key(id, g_AuthKey[id], charsmax(g_AuthKey[]));
        load_data(id);
        set_task(1.0, "task_hud", id + TASK_HUD, _, _, "b");
    }
}

public client_disconnect(id)
{
    remove_task(id + TASK_HUD);

    if (g_Loaded[id] && !is_user_bot(id) && !is_user_hltv(id))
        save_data(id);

    g_Loaded[id] = false;
    g_DmgBuffer[id] = 0;
}

/* --- Игровые события --- */
public fw_TakeDamage_Post(victim, inflictor, attacker, Float:damage, damagebits)
{
    if (!is_user_connected(attacker) || attacker == victim || !is_user_connected(victim))
        return HAM_IGNORED;

    if (zp_get_user_zombie(attacker) || !zp_get_user_zombie(victim))
        return HAM_IGNORED;

    new iDmg = floatround(damage);
    if (iDmg <= 0)
        return HAM_IGNORED;

    g_DmgBuffer[attacker] += iDmg;
    new iThreshold = get_pcvar_num(cvar_dmg_for_reward);
    if (iThreshold > 0 && g_DmgBuffer[attacker] >= iThreshold)
    {
        new iTimes = g_DmgBuffer[attacker] / iThreshold;
        g_DmgBuffer[attacker] %= iThreshold;

        add_money(attacker, iTimes * get_pcvar_num(cvar_money_per_dmg));
        add_xp(attacker, iTimes * get_pcvar_num(cvar_xp_per_dmg));
    }

    return HAM_IGNORED;
}

public fw_Killed_Post(victim, attacker, shouldgib)
{
    if (!is_user_connected(attacker) || attacker == victim)
        return HAM_IGNORED;

    add_money(attacker, get_pcvar_num(cvar_money_kill));
    add_xp(attacker, get_pcvar_num(cvar_xp_kill));
    return HAM_IGNORED;
}

public zp_user_infected_post(id, infector, nemesis)
{
    if (is_user_connected(infector) && infector != id)
    {
        add_money(infector, get_pcvar_num(cvar_money_infect));
        add_xp(infector, get_pcvar_num(cvar_xp_infect));
    }
}

/* --- Команды --- */
public cmd_info(id)
{
    if (!is_user_connected(id))
        return PLUGIN_HANDLED;

    new iPriv = get_user_priv(id);
    new iLimit = get_pcvar_num(cvar_limit[iPriv]);
    new iMaxLvl = get_pcvar_num(cvar_max_level);

    if (g_Level[id] >= iMaxLvl)
    {
        chat_print(id, "^x04[CSO]^x01 Статус: ^x03%s^x01 | Банк: ^x04%d$^x01 / %d$ | Уровень: ^x04%d (MAX)",
            g_PrivNames[iPriv], g_Money[id], iLimit, g_Level[id]);
    }
    else
    {
        chat_print(id, "^x04[CSO]^x01 Статус: ^x03%s^x01 | Банк: ^x04%d$^x01 / %d$ | Уровень: ^x04%d/%d^x01 (XP: %d/%d)",
            g_PrivNames[iPriv], g_Money[id], iLimit, g_Level[id], iMaxLvl, g_XP[id], get_xp_needed(g_Level[id]));
    }
    return PLUGIN_HANDLED;
}

public cmd_give_money(id, level, cid)
{
    if (!cmd_access(id, level, cid, 3))
        return PLUGIN_HANDLED;

    new szTarget[32], szAmount[16];
    read_argv(1, szTarget, charsmax(szTarget));
    read_argv(2, szAmount, charsmax(szAmount));

    new iTarget = cmd_target(id, szTarget, CMDTARGET_ALLOW_SELF);
    if (!iTarget)
        return PLUGIN_HANDLED;

    new iAmount = str_to_num(szAmount);
    add_money(iTarget, iAmount);

    new szName[32];
    get_user_name(iTarget, szName, charsmax(szName));
    console_print(id, "[CSO] Выдано %d$ игроку %s (баланс: %d$)", iAmount, szName, g_Money[iTarget]);
    return PLUGIN_HANDLED;
}

public cmd_set_lvl(id, level, cid)
{
    if (!cmd_access(id, level, cid, 3))
        return PLUGIN_HANDLED;

    new szTarget[32], szLvl[8];
    read_argv(1, szTarget, charsmax(szTarget));
    read_argv(2, szLvl, charsmax(szLvl));

    new iTarget = cmd_target(id, szTarget, CMDTARGET_ALLOW_SELF);
    if (!iTarget)
        return PLUGIN_HANDLED;

    new iMaxLvl = get_pcvar_num(cvar_max_level);
    new iNewLvl = clamp(str_to_num(szLvl), 1, iMaxLvl);
    g_Level[iTarget] = iNewLvl;
    g_XP[iTarget] = 0;
    save_data(iTarget);

    new szName[32];
    get_user_name(iTarget, szName, charsmax(szName));
    console_print(id, "[CSO] Игроку %s установлен уровень %d", szName, iNewLvl);
    return PLUGIN_HANDLED;
}

/* --- HUD Информер --- */
public task_hud(taskid)
{
    new id = taskid - TASK_HUD;
    if (!is_user_connected(id))
        return;

    new iTarget = id;
    if (!is_user_alive(id))
    {
        new iSpec = pev(id, pev_iuser2);
        if (is_user_alive(iSpec))
            iTarget = iSpec;
    }

    new iPriv = get_user_priv(iTarget);
    new iLimit = get_pcvar_num(cvar_limit[iPriv]);
    new iMaxLvl = get_pcvar_num(cvar_max_level);

    set_hudmessage(
        get_pcvar_num(cvar_hud_r),
        get_pcvar_num(cvar_hud_g),
        get_pcvar_num(cvar_hud_b),
        get_pcvar_float(cvar_hud_x),
        get_pcvar_float(cvar_hud_y),
        0, 0.0, 1.2, 0.0, 0.0, -1
    );

    if (g_Level[iTarget] >= iMaxLvl)
    {
        ShowSyncHudMsg(id, g_HudSync, "[$] %d / %d^n[LVL] %d (MAX)^n[Статус] %s",
            g_Money[iTarget], iLimit, g_Level[iTarget], g_PrivNames[iPriv]);
    }
    else
    {
        ShowSyncHudMsg(id, g_HudSync, "[$] %d / %d^n[LVL] %d/%d (%d/%d XP)^n[Статус] %s",
            g_Money[iTarget], iLimit, g_Level[iTarget], iMaxLvl,
            g_XP[iTarget], get_xp_needed(g_Level[iTarget]), g_PrivNames[iPriv]);
    }

    /* Крупный жирный DHUD-баланс в правом нижнем углу (вместо скрытых $16000) */
    hide_cs_money(id);
    new szMoneyText[32];
    formatex(szMoneyText, charsmax(szMoneyText), "$ %d", g_Money[iTarget]);
    send_dhud_money(id, szMoneyText, 0, 255, 100, 0.81, 0.90, 1.25);
}

/* --- Внутренняя логика --- */
stock get_user_priv(id)
{
    new iUserFlags = get_user_flags(id);
    new szFlag[8];

    for (new i = CSO_PRIV_CREATOR; i >= CSO_PRIV_VIP; i--)
    {
        get_pcvar_string(cvar_flag[i], szFlag, charsmax(szFlag));
        if (szFlag[0] && (iUserFlags & read_flags(szFlag)))
            return i;
    }
    return CSO_PRIV_NONE;
}

stock get_xp_needed(level)
{
    return get_pcvar_num(cvar_xp_base) + (level - 1) * get_pcvar_num(cvar_xp_step);
}

stock sync_cs_money(id)
{
    if (!is_user_connected(id))
        return;

    /* В классическом HLDS 1.8.2 клиентский счётчик ограничен 16000$ */
    cs_set_user_money(id, clamp(g_Money[id], 0, 16000), 0);
    hide_cs_money(id);
}

public ev_ResetHUD(id)
{
    if (is_user_connected(id))
        hide_cs_money(id);
}

stock hide_cs_money(id)
{
    message_begin(MSG_ONE_UNRELIABLE, g_MsgHideWeapon, _, id);
    write_byte(HIDEHUD_MONEY);
    message_end();
}

stock set_money(id, amount)
{
    new iPriv = get_user_priv(id);
    new iLimit = get_pcvar_num(cvar_limit[iPriv]);
    g_Money[id] = clamp(amount, 0, iLimit);
    sync_cs_money(id);
}

stock add_money(id, amount)
{
    set_money(id, g_Money[id] + amount);
}

stock add_xp(id, amount)
{
    new iMaxLvl = get_pcvar_num(cvar_max_level);
    if (amount <= 0 || g_Level[id] >= iMaxLvl)
        return;

    g_XP[id] += amount;
    new iNeed = get_xp_needed(g_Level[id]);

    while (g_XP[id] >= iNeed && g_Level[id] < iMaxLvl)
    {
        g_XP[id] -= iNeed;
        g_Level[id]++;

        chat_print(id, "^x04[CSO]^x01 Поздравляем! Ты достиг ^x04%d уровня^x01!", g_Level[id]);

        new iRet;
        ExecuteForward(g_FwdLevelUp, iRet, id, g_Level[id]);

        iNeed = get_xp_needed(g_Level[id]);
    }

    if (g_Level[id] >= iMaxLvl)
        g_XP[id] = 0;
}

stock build_auth_key(id, output[], maxlen)
{
    new szAuth[36];
    get_user_authid(id, szAuth, charsmax(szAuth));

    if (!szAuth[0] || equal(szAuth, "STEAM_ID_LAN") || equal(szAuth, "VALVE_ID_LAN") || equal(szAuth, "STEAM_ID_PENDING"))
    {
        new szName[32];
        get_user_name(id, szName, charsmax(szName));
        formatex(output, maxlen, "N_%s", szName);
    }
    else
    {
        formatex(output, maxlen, "S_%s", szAuth);
    }
}

stock save_data(id)
{
    if (g_Vault == INVALID_HANDLE || !g_AuthKey[id][0])
        return;

    new szData[64];
    formatex(szData, charsmax(szData), "%d %d %d", g_Money[id], g_Level[id], g_XP[id]);
    nvault_set(g_Vault, g_AuthKey[id], szData);
}

stock load_data(id)
{
    if (g_Vault == INVALID_HANDLE || !g_AuthKey[id][0])
        return;

    new szData[64], iTime;
    if (nvault_lookup(g_Vault, g_AuthKey[id], szData, charsmax(szData), iTime))
    {
        new szMoney[16], szLvl[8], szXP[16];
        parse(szData, szMoney, charsmax(szMoney), szLvl, charsmax(szLvl), szXP, charsmax(szXP));

        new iMaxLvl = get_pcvar_num(cvar_max_level);
        g_Level[id] = clamp(str_to_num(szLvl), 1, iMaxLvl);
        g_XP[id] = max(0, str_to_num(szXP));
        set_money(id, str_to_num(szMoney));
    }
    else
    {
        set_money(id, get_pcvar_num(cvar_start_money));
    }

    g_Loaded[id] = true;
}

stock chat_print(id, const fmt[], any:...)
{
    new szMsg[191];
    vformat(szMsg, charsmax(szMsg), fmt, 3);

    message_begin(MSG_ONE_UNRELIABLE, g_MsgSayText, _, id);
    write_byte(id);
    write_string(szMsg);
    message_end();
}

/* --- Natives --- */
public native_get_money(plugin, params)         return g_Money[get_param(1)];
public native_set_money(plugin, params)         { set_money(get_param(1), get_param(2)); return 1; }
public native_add_money(plugin, params)         { add_money(get_param(1), get_param(2)); return 1; }
public native_get_money_limit(plugin, params)   return get_pcvar_num(cvar_limit[get_user_priv(get_param(1))]);

public native_get_level(plugin, params)         return g_Level[get_param(1)];
public native_set_level(plugin, params)         { g_Level[get_param(1)] = clamp(get_param(2), 1, get_pcvar_num(cvar_max_level)); return 1; }
public native_get_xp(plugin, params)            return g_XP[get_param(1)];
public native_get_xp_next(plugin, params)       return get_xp_needed(g_Level[get_param(1)]);
public native_add_xp(plugin, params)            { add_xp(get_param(1), get_param(2)); return 1; }

public native_get_priv(plugin, params)          return get_user_priv(get_param(1));
public native_get_priv_name(plugin, params)     { set_string(2, g_PrivNames[get_user_priv(get_param(1))], get_param(3)); return 1; }
public native_get_max_jumps(plugin, params)     return get_pcvar_num(cvar_jumps[get_user_priv(get_param(1))]);
public native_get_hook_limit(plugin, params)    return get_pcvar_num(cvar_hook[get_user_priv(get_param(1))]);
public native_get_grab_limit(plugin, params)    return get_pcvar_num(cvar_grab[get_user_priv(get_param(1))]);
public native_has_admin_menu(plugin, params)    return get_pcvar_num(cvar_amxmenu[get_user_priv(get_param(1))]);


/* --- Крупный DHUD без внешних .inc (AMX Mod X 1.8.2) --- */
stock send_dhud_money(id, const szMsg[], r, g, b, Float:x, Float:y, Float:holdtime)
{
    message_begin(MSG_ONE_UNRELIABLE, SVC_DIRECTOR, _, id);
    write_byte(strlen(szMsg) + 31);
    write_byte(DRC_CMD_MESSAGE);
    write_byte(0); // effect
    write_long(b + (g << 8) + (r << 16));
    write_long(_:x);
    write_long(_:y);
    write_long(_:0.0);
    write_long(_:0.0);
    write_long(_:holdtime);
    write_long(_:0.0);
    write_string(szMsg);
    message_end();
}
