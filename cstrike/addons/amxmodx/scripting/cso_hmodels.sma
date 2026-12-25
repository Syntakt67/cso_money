/*
 * CSO Human Models v1.0 (ZP 4.3 / AMX Mod X 1.8.2)
 * 10 слотов моделей людей (4 по уровню с бонусами 10/20/30/40 + 6 для VIP+).
 * Если .mdl ещё нет в cstrike/models/player/<folder>/<folder>.mdl — безопасно пропускается (без краша).
 */

#include <amxmodx>
#include <amxmisc>
#include <cstrike>
#include <fun>
#include <hamsandwich>
#include <zombieplague>
#include <cso_core>

#define PLUGIN  "CSO Human Models"
#define VERSION "1.0.0"
#define AUTHOR  "cso_money"

#if !defined MAX_PLAYERS
    #define MAX_PLAYERS 32
#endif

#define MAX_MODELS 16
#define TASK_APPLY 6100

new g_ModelCount;
new g_ModelName[MAX_MODELS][48];
new g_ModelFolder[MAX_MODELS][32];
new g_ModelLvl[MAX_MODELS];
new g_ModelPriv[MAX_MODELS];
new g_ModelBonus[MAX_MODELS]; // 0=none, 1=speed, 2=grav, 3=hp_armor, 4=all
new bool:g_ModelExists[MAX_MODELS];

new g_UserModel[MAX_PLAYERS + 1];
new g_MsgSayText;

public plugin_precache()
{
    load_models_config();

    new szPath[128];
    for (new i = 0; i < g_ModelCount; i++)
    {
        formatex(szPath, charsmax(szPath), "models/player/%s/%s.mdl", g_ModelFolder[i], g_ModelFolder[i]);
        if (g_ModelFolder[i][0] && file_exists(szPath))
        {
            precache_model(szPath);
            g_ModelExists[i] = true;
        }
        else
        {
            g_ModelExists[i] = false;
        }
    }
}

public plugin_init()
{
    register_plugin(PLUGIN, VERSION, AUTHOR);
    g_MsgSayText = get_user_msgid("SayText");

    register_clcmd("say /models", "cmd_models_menu");
    register_clcmd("say_team /models", "cmd_models_menu");
    register_clcmd("say /model", "cmd_models_menu");

    RegisterHam(Ham_Spawn, "player", "fw_Spawn_Post", 1);
}

public client_putinserver(id)
{
    g_UserModel[id] = -1;
}

public fw_Spawn_Post(id)
{
    if (!is_user_alive(id) || zp_get_user_zombie(id))
        return;

    remove_task(id + TASK_APPLY);
    set_task(0.25, "task_apply_model", id + TASK_APPLY);
}

public task_apply_model(taskid)
{
    new id = taskid - TASK_APPLY;
    if (!is_user_alive(id) || zp_get_user_zombie(id))
        return;

    new idx = g_UserModel[id];
    if (idx < 0 || idx >= g_ModelCount)
        return;

    if (g_ModelExists[idx])
        cs_set_user_model(id, g_ModelFolder[idx]);

    apply_model_bonus(id, g_ModelBonus[idx]);
}

public cmd_models_menu(id)
{
    if (!is_user_connected(id))
        return PLUGIN_HANDLED;

    new iLvl = cso_get_level(id);
    new iPriv = cso_get_priv(id);

    new iMenu = menu_create("\yМодели людей \w[\rCSO\w]", "handler_models_menu");
    new szItem[128], szInfo[8];

    menu_additem(iMenu, "\wСтандартная модель \y(сбросить)", "-1");

    for (new i = 0; i < g_ModelCount; i++)
    {
        num_to_str(i, szInfo, charsmax(szInfo));

        if (iPriv < g_ModelPriv[i])
            formatex(szItem, charsmax(szItem), "\d%s \r[VIP+]", g_ModelName[i]);
        else if (iLvl < g_ModelLvl[i])
            formatex(szItem, charsmax(szItem), "\d%s \y[С %d LVL]", g_ModelName[i], g_ModelLvl[i]);
        else if (!g_ModelExists[i])
            formatex(szItem, charsmax(szItem), "\w%s \d[нет .mdl]", g_ModelName[i]);
        else if (g_UserModel[id] == i)
            formatex(szItem, charsmax(szItem), "\w%s \y[Выбрана]", g_ModelName[i]);
        else
            formatex(szItem, charsmax(szItem), "\w%s", g_ModelName[i]);

        menu_additem(iMenu, szItem, szInfo);
    }

    menu_setprop(iMenu, MPROP_NEXTNAME, "Далее");
    menu_setprop(iMenu, MPROP_BACKNAME, "Назад");
    menu_setprop(iMenu, MPROP_EXITNAME, "Выход");
    menu_display(id, iMenu, 0);
    return PLUGIN_HANDLED;
}

public handler_models_menu(id, menu, item)
{
    if (item == MENU_EXIT)
    {
        menu_destroy(menu);
        return PLUGIN_HANDLED;
    }

    new szInfo[8], iAccess, iCb;
    menu_item_getinfo(menu, item, iAccess, szInfo, charsmax(szInfo), _, _, iCb);
    new idx = str_to_num(szInfo);
    menu_destroy(menu);

    if (idx == -1)
    {
        g_UserModel[id] = -1;
        cs_reset_user_model(id);
        chat_print(id, "^x04[CSO]^x01 Модель сброшена на стандартную.");
        return PLUGIN_HANDLED;
    }

    if (idx < 0 || idx >= g_ModelCount)
        return PLUGIN_HANDLED;

    if (cso_get_priv(id) < g_ModelPriv[idx])
    {
        chat_print(id, "^x04[CSO]^x01 Модель ^x03%s^x01 доступна только ^x04VIP+^x01.", g_ModelName[idx]);
        return PLUGIN_HANDLED;
    }

    if (cso_get_level(id) < g_ModelLvl[idx])
    {
        chat_print(id, "^x04[CSO]^x01 Модель ^x03%s^x01 открывается с ^x04%d LVL^x01.", g_ModelName[idx], g_ModelLvl[idx]);
        return PLUGIN_HANDLED;
    }

    g_UserModel[id] = idx;
    if (is_user_alive(id) && !zp_get_user_zombie(id))
    {
        if (g_ModelExists[idx])
            cs_set_user_model(id, g_ModelFolder[idx]);
        apply_model_bonus(id, g_ModelBonus[idx]);
    }

    if (!g_ModelExists[idx])
        chat_print(id, "^x04[CSO]^x01 Выбран слот ^x03%s^x01 (но файл .mdl ещё не закинут в models/player/%s/).", g_ModelName[idx], g_ModelFolder[idx]);
    else
        chat_print(id, "^x04[CSO]^x01 Выбрана модель: ^x04%s", g_ModelName[idx]);

    return PLUGIN_HANDLED;
}

stock apply_model_bonus(id, iBonus)
{
    switch (iBonus)
    {
        case 1: set_user_maxspeed(id, 275.0);
        case 2: set_user_gravity(id, 0.72);
        case 3:
        {
            set_user_health(id, max(get_user_health(id), 150));
            cs_set_user_armor(id, 150, CS_ARMOR_VESTHELM);
        }
        case 4:
        {
            set_user_maxspeed(id, 280.0);
            set_user_gravity(id, 0.70);
            set_user_health(id, max(get_user_health(id), 160));
            cs_set_user_armor(id, 200, CS_ARMOR_VESTHELM);
        }
    }
}

stock load_models_config()
{
    new szDir[128], szFile[160];
    get_configsdir(szDir, charsmax(szDir));
    formatex(szFile, charsmax(szFile), "%s/cso_hmodels.ini", szDir);

    g_ModelCount = 0;
    new f = fopen(szFile, "rt");
    if (!f)
    {
        log_amx("[CSO HModels] Не найден %s", szFile);
        return;
    }

    new szLine[256], szName[48], szFolder[32], szLvl[8], szPriv[8], szBonus[8];
    while (!feof(f) && g_ModelCount < MAX_MODELS)
    {
        fgets(f, szLine, charsmax(szLine));
        trim(szLine);
        if (!szLine[0] || szLine[0] == ';' || szLine[0] == '/')
            continue;

        if (parse(szLine, szName, charsmax(szName), szFolder, charsmax(szFolder), szLvl, charsmax(szLvl), szPriv, charsmax(szPriv), szBonus, charsmax(szBonus)) < 5)
            continue;

        new idx = g_ModelCount++;
        copy(g_ModelName[idx], charsmax(g_ModelName[]), szName);
        copy(g_ModelFolder[idx], charsmax(g_ModelFolder[]), szFolder);
        g_ModelLvl[idx] = max(1, str_to_num(szLvl));
        g_ModelPriv[idx] = clamp(str_to_num(szPriv), 0, CSO_PRIV_CREATOR);
        g_ModelBonus[idx] = clamp(str_to_num(szBonus), 0, 4);
    }

    fclose(f);
    log_amx("[CSO HModels] Загружено моделей: %d", g_ModelCount);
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
