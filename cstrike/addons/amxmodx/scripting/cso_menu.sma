/*
 * CSO Server Menu v1.0 (ZP 4.3 / AMX Mod X 1.8.2)
 * Кнопка M (chooseteam) / /menu / /m:
 *   1. Классы зомби (с 15 LVL или любой привилегии)
 *   2. Модели людей (/models)
 *   3. Застрял (/unstuck)
 *   4. Личное меню (вид от 3-го лица, паутинка, граб, инфо)
 *   5. Перевод денег ($)
 *   6. Меню привилегий (+ amxmodmenu для ADMIN+, + Выдача LVL/$ для СОЗДАТЕЛЬ)
 */

#include <amxmodx>
#include <amxmisc>
#include <engine>
#include <fakemeta>
#include <zombieplague>
#include <cso_core>

#define PLUGIN  "CSO Server Menu"
#define VERSION "1.2.0"
#define AUTHOR  "cso_money"

#if !defined MAX_PLAYERS
    #define MAX_PLAYERS 32
#endif

new bool:g_ThirdPerson[MAX_PLAYERS + 1];
new g_TransferTarget[MAX_PLAYERS + 1];
new g_GiveTarget[MAX_PLAYERS + 1];
new g_ZpAction[33];
new g_MsgSayText;

public plugin_precache()
{
    /* Требуется для set_view(CAMERA_3RDPERSON) в CS 1.6 */
    precache_model("models/rpgrocket.mdl");
}

public plugin_init()
{
    register_plugin(PLUGIN, VERSION, AUTHOR);
    g_MsgSayText = get_user_msgid("SayText");

    register_clcmd("chooseteam", "cmd_main_menu");
    register_clcmd("say /menu", "cmd_main_menu");
    register_clcmd("say_team /menu", "cmd_main_menu");
    register_clcmd("say /m", "cmd_main_menu");
    register_clcmd("say /unstuck", "cmd_unstuck");
    register_clcmd("say /give", "cmd_give_menu");
    register_clcmd("say /zpadmin", "cmd_zp_admin_menu");
    register_clcmd("say /3d", "cmd_toggle_3d");
}

public client_command(id)
{
    new szCmd[16];
    read_argv(0, szCmd, charsmax(szCmd));
    if (equal(szCmd, "chooseteam"))
    {
        cmd_main_menu(id);
        return PLUGIN_HANDLED;
    }
    return PLUGIN_CONTINUE;
}

public client_putinserver(id)
{
    g_ThirdPerson[id] = false;
    g_TransferTarget[id] = 0;
    g_GiveTarget[id] = 0;
}

/* --- Главное меню сервера (M) --- */
public cmd_main_menu(id)
{
    if (!is_user_connected(id))
        return PLUGIN_HANDLED;

    new szPriv[24];
    cso_get_priv_name(id, szPriv, charsmax(szPriv));

    new szTitle[128];
    formatex(szTitle, charsmax(szTitle), "\yМеню сервера \w[\rCSO\w]^n\w[$]: \y%d \w| LVL: \y%d \w| \r%s",
        cso_get_money(id), cso_get_level(id), szPriv);

    new iMenu = menu_create(szTitle, "handler_main_menu");

    if (cso_get_level(id) >= 15 || cso_get_priv(id) >= CSO_PRIV_VIP)
        menu_additem(iMenu, "Классы зомби", "1");
    else
        menu_additem(iMenu, "\dКлассы зомби \y[С 15 LVL или VIP+]", "1");

    menu_additem(iMenu, "Модели людей", "2");
    menu_additem(iMenu, "Застрял \w(/unstuck)", "3");
    menu_additem(iMenu, "Личное меню \w(3D вид, паутинка, граб)", "4");
    menu_additem(iMenu, "Перевод денег \y($)", "5");
    menu_additem(iMenu, "Меню привилегий \w(+ Admin / Оружия)", "6");
    menu_additem(iMenu, "\yВозродиться \w(Человек 10000$ / Зомби 0$)", "7");

    menu_setprop(iMenu, MPROP_EXITNAME, "Выход");
    menu_display(id, iMenu, 0);
    return PLUGIN_HANDLED;
}

public handler_main_menu(id, menu, item)
{
    if (item == MENU_EXIT)
    {
        menu_destroy(menu);
        return PLUGIN_HANDLED;
    }

    new szInfo[8], iAccess, iCb;
    menu_item_getinfo(menu, item, iAccess, szInfo, charsmax(szInfo), _, _, iCb);
    menu_destroy(menu);

    switch (str_to_num(szInfo))
    {
        case 1:
        {
            if (cso_get_level(id) < 15 && cso_get_priv(id) < CSO_PRIV_VIP)
            {
                chat_print(id, "^x04[CSO]^x01 Классы зомби доступны с ^x0415 LVL^x01 или с привилегии ^x03VIP+^x01.");
                return PLUGIN_HANDLED;
            }
            client_cmd(id, "say /zclass");
        }
        case 2: client_cmd(id, "say /models");
        case 3: cmd_unstuck(id);
        case 4: open_personal_menu(id);
        case 5: open_transfer_players(id);
        case 6: open_priv_menu(id);
        case 7: open_respawn_menu(id);
    }
    return PLUGIN_HANDLED;
}

/* --- Застрял --- */
public cmd_unstuck(id)
{
    if (!is_user_alive(id))
        return PLUGIN_HANDLED;

    new Float:vOrigin[3];
    pev(id, pev_origin, vOrigin);
    vOrigin[2] += 42.0;
    set_pev(id, pev_origin, vOrigin);
    set_pev(id, pev_velocity, Float:{0.0, 0.0, 0.0});
    chat_print(id, "^x04[CSO]^x01 Ты перемещён вверх (антизастревание).");
    return PLUGIN_HANDLED;
}

/* --- Вид от 3-го лица --- */
public cmd_toggle_3d(id)
{
    if (!is_user_alive(id))
        return PLUGIN_HANDLED;

    g_ThirdPerson[id] = !g_ThirdPerson[id];
    set_view(id, g_ThirdPerson[id] ? CAMERA_3RDPERSON : CAMERA_NONE);
    chat_print(id, "^x04[CSO]^x01 Вид от 3-го лица: %s", g_ThirdPerson[id] ? "^x04ВКЛ" : "^x03ВЫКЛ");
    return PLUGIN_HANDLED;
}

/* --- Личное меню --- */
stock open_personal_menu(id)
{
    new iMenu = menu_create("\yЛичное меню \w[\rCSO\w]", "handler_personal_menu");

    new szCam[64];
    formatex(szCam, charsmax(szCam), "Вид от 3-го лица: %s", g_ThirdPerson[id] ? "\y[ВКЛ]" : "\r[ВЫКЛ]");
    menu_additem(iMenu, szCam, "1");

    new iHook = cso_get_hook_limit(id);
    new szHook[64];
    if (iHook == 0)
        formatex(szHook, charsmax(szHook), "\dПаутинка \r[Недоступно]");
    else if (iHook < 0)
        formatex(szHook, charsmax(szHook), "Паутинка \y[Безлимит] \w(bind f +hook)");
    else
        formatex(szHook, charsmax(szHook), "Паутинка \y[Лимит: %d] \w(bind f +hook)", iHook);
    menu_additem(iMenu, szHook, "2");

    new iGrab = cso_get_grab_limit(id);
    new szGrab[64];
    if (iGrab == 0)
        formatex(szGrab, charsmax(szGrab), "\dГраб \r[Недоступно]");
    else if (iGrab < 0)
        formatex(szGrab, charsmax(szGrab), "Граб \y[Безлимит] \w(bind c +grab)");
    else
        formatex(szGrab, charsmax(szGrab), "Граб \y[Лимит: %d] \w(bind c +grab)", iGrab);
    menu_additem(iMenu, szGrab, "3");

    menu_additem(iMenu, "Моя статистика \w(/info)", "4");
    menu_additem(iMenu, "Открыть магазин \w(/buy)", "5");
    menu_additem(iMenu, "Меню ножей \w(/knife)", "6");

    menu_setprop(iMenu, MPROP_EXITNAME, "Выход");
    menu_display(id, iMenu, 0);
}

public handler_personal_menu(id, menu, item)
{
    if (item == MENU_EXIT)
    {
        menu_destroy(menu);
        return PLUGIN_HANDLED;
    }

    new szInfo[8], iAccess, iCb;
    menu_item_getinfo(menu, item, iAccess, szInfo, charsmax(szInfo), _, _, iCb);
    menu_destroy(menu);

    switch (str_to_num(szInfo))
    {
        case 1: cmd_toggle_3d(id);
        case 2: chat_print(id, "^x04[CSO]^x01 Паутинка будет подключена в Шаге 7 (бинд: ^x03bind f +hook^x01).");
        case 3: chat_print(id, "^x04[CSO]^x01 Граб будет подключён в Шаге 7 (бинд: ^x03bind c +grab^x01).");
        case 4: client_cmd(id, "say /info");
        case 5: client_cmd(id, "say /buy");
        case 6: client_cmd(id, "say /knife");
    }
    return PLUGIN_HANDLED;
}

/* --- Перевод денег ($) --- */
stock open_transfer_players(id)
{
    new iMenu = menu_create("\yПеревод денег: \wвыбери игрока", "handler_transfer_player");
    new iPlayers[32], iNum, szName[32], szInfo[8], szItem[64];
    get_players(iPlayers, iNum, "ch");

    new iAdded = 0;
    for (new i = 0; i < iNum; i++)
    {
        new p = iPlayers[i];
        if (p == id)
            continue;

        get_user_name(p, szName, charsmax(szName));
        num_to_str(p, szInfo, charsmax(szInfo));
        formatex(szItem, charsmax(szItem), "%s \y[%d$]", szName, cso_get_money(p));
        menu_additem(iMenu, szItem, szInfo);
        iAdded++;
    }

    if (!iAdded)
    {
        menu_destroy(iMenu);
        chat_print(id, "^x04[CSO]^x01 На сервере нет других игроков для перевода.");
        return;
    }

    menu_setprop(iMenu, MPROP_EXITNAME, "Выход");
    menu_display(id, iMenu, 0);
}

public handler_transfer_player(id, menu, item)
{
    if (item == MENU_EXIT)
    {
        menu_destroy(menu);
        return PLUGIN_HANDLED;
    }

    new szInfo[8], iAccess, iCb;
    menu_item_getinfo(menu, item, iAccess, szInfo, charsmax(szInfo), _, _, iCb);
    g_TransferTarget[id] = str_to_num(szInfo);
    menu_destroy(menu);

    new iTarget = g_TransferTarget[id];
    if (!is_user_connected(iTarget))
        return PLUGIN_HANDLED;

    new szName[32], szTitle[96];
    get_user_name(iTarget, szName, charsmax(szName));
    formatex(szTitle, charsmax(szTitle), "\yСколько перевести \w%s?^n\wТвой баланс: \y%d$", szName, cso_get_money(id));

    new iMenu = menu_create(szTitle, "handler_transfer_amount");
    menu_additem(iMenu, "1 000 $", "1000");
    menu_additem(iMenu, "5 000 $", "5000");
    menu_additem(iMenu, "10 000 $", "10000");
    menu_additem(iMenu, "50 000 $", "50000");
    menu_additem(iMenu, "100 000 $", "100000");
    menu_setprop(iMenu, MPROP_EXITNAME, "Выход");
    menu_display(id, iMenu, 0);
    return PLUGIN_HANDLED;
}

public handler_transfer_amount(id, menu, item)
{
    if (item == MENU_EXIT)
    {
        menu_destroy(menu);
        return PLUGIN_HANDLED;
    }

    new szInfo[16], iAccess, iCb;
    menu_item_getinfo(menu, item, iAccess, szInfo, charsmax(szInfo), _, _, iCb);
    new iAmt = str_to_num(szInfo);
    menu_destroy(menu);

    new iTarget = g_TransferTarget[id];
    if (!is_user_connected(iTarget))
        return PLUGIN_HANDLED;

    if (cso_get_money(id) < iAmt)
    {
        chat_print(id, "^x04[CSO]^x01 Недостаточно денег для перевода ^x03%d$^x01.", iAmt);
        return PLUGIN_HANDLED;
    }

    cso_add_money(id, -iAmt);
    cso_add_money(iTarget, iAmt);

    new szFrom[32], szTo[32];
    get_user_name(id, szFrom, charsmax(szFrom));
    get_user_name(iTarget, szTo, charsmax(szTo));
    chat_print(id, "^x04[CSO]^x01 Ты перевёл ^x04%d$^x01 игроку ^x03%s^x01.", iAmt, szTo);
    chat_print(iTarget, "^x04[CSO]^x01 Игрок ^x03%s^x01 перевёл тебе ^x04%d$^x01.", szFrom, iAmt);
    return PLUGIN_HANDLED;
}

/* --- Меню привилегий + amxmodmenu + выдача для СОЗДАТЕЛЬ --- */
stock open_priv_menu(id)
{
    new szPriv[24];
    cso_get_priv_name(id, szPriv, charsmax(szPriv));

    new szTitle[96];
    formatex(szTitle, charsmax(szTitle), "\yПривилегии \w| Твоя: \r%s", szPriv);

    new iMenu = menu_create(szTitle, "handler_priv_menu");

    if (cso_get_priv(id) >= CSO_PRIV_VIP)
        menu_additem(iMenu, "\yОружия привилегий \w(VIP/ADMIN/GOLD/БОСС/LORD/СОЗД.)", "PGUNS");

    if (cso_has_admin_menu(id))
    {
        menu_additem(iMenu, "\rZP Админ-меню \w(Зомби/Человек/Режимы)", "ZPA");
        menu_additem(iMenu, "\rОткрыть \yamxmodmenu", "AMX");
    }
    else
        menu_additem(iMenu, "\d[amxmodmenu — только с ADMIN+]", "AMX");

    if (cso_get_priv(id) >= CSO_PRIV_CREATOR)
        menu_additem(iMenu, "\yВыдать LVL / $ \w(тест и управление)", "GIVE");

    menu_additem(iMenu, "\wVIP: \y2 прыжка, 3 паутинка, 300k$", "INFO");
    menu_additem(iMenu, "\wADMIN: \y2 прыжка, 10 паутинка, 450k$ + amxmodmenu", "INFO");
    menu_additem(iMenu, "\wGOLD: \y3 прыжка, 50 паутинка, 3 граб, 600k$", "INFO");
    menu_additem(iMenu, "\wБОСС: \y3 прыжка, 100 паутинка, 10 граб, 750k$", "INFO");
    menu_additem(iMenu, "\wLORD: \y4 прыжка, безл. паутинка, 100 граб, 900k$", "INFO");
    menu_additem(iMenu, "\wСОЗДАТЕЛЬ: \y4 прыжка, безл. паутинка/граб, 999k$", "INFO");

    menu_setprop(iMenu, MPROP_EXITNAME, "Выход");
    menu_display(id, iMenu, 0);
}

public handler_priv_menu(id, menu, item)
{
    if (item == MENU_EXIT)
    {
        menu_destroy(menu);
        return PLUGIN_HANDLED;
    }

    new szInfo[8], iAccess, iCb;
    menu_item_getinfo(menu, item, iAccess, szInfo, charsmax(szInfo), _, _, iCb);
    menu_destroy(menu);

    if (equal(szInfo, "PGUNS"))
    {
        client_cmd(id, "say /privguns");
        return PLUGIN_HANDLED;
    }
    if (equal(szInfo, "ZPA"))
    {
        cmd_zp_admin_menu(id);
        return PLUGIN_HANDLED;
    }
    if (equal(szInfo, "AMX"))
    {
        if (cso_has_admin_menu(id))
            client_cmd(id, "amxmodmenu");
        else
            chat_print(id, "^x04[CSO]^x01 amxmodmenu доступно с привилегии ^x03ADMIN^x01 и выше (у VIP нет).");
    }
    else if (equal(szInfo, "GIVE"))
    {
        cmd_give_menu(id);
    }
    return PLUGIN_HANDLED;
}

/* --- Меню выдачи LVL / $ (для СОЗДАТЕЛЬ) --- */
public cmd_give_menu(id)
{
    if (cso_get_priv(id) < CSO_PRIV_CREATOR)
    {
        chat_print(id, "^x04[CSO]^x01 Меню выдачи доступно только ^x03СОЗДАТЕЛЮ^x01.");
        return PLUGIN_HANDLED;
    }

    new iMenu = menu_create("\yВыдать LVL / $: \wвыбери игрока", "handler_give_player");
    new iPlayers[32], iNum, szName[32], szInfo[8], szItem[64];
    get_players(iPlayers, iNum, "ch");

    for (new i = 0; i < iNum; i++)
    {
        new p = iPlayers[i];
        get_user_name(p, szName, charsmax(szName));
        num_to_str(p, szInfo, charsmax(szInfo));
        formatex(szItem, charsmax(szItem), "%s \y[LVL %d | %d$]", szName, cso_get_level(p), cso_get_money(p));
        menu_additem(iMenu, szItem, szInfo);
    }

    menu_setprop(iMenu, MPROP_EXITNAME, "Выход");
    menu_display(id, iMenu, 0);
    return PLUGIN_HANDLED;
}

public handler_give_player(id, menu, item)
{
    if (item == MENU_EXIT)
    {
        menu_destroy(menu);
        return PLUGIN_HANDLED;
    }

    new szInfo[8], iAccess, iCb;
    menu_item_getinfo(menu, item, iAccess, szInfo, charsmax(szInfo), _, _, iCb);
    g_GiveTarget[id] = str_to_num(szInfo);
    menu_destroy(menu);

    new iTarget = g_GiveTarget[id];
    if (!is_user_connected(iTarget))
        return PLUGIN_HANDLED;

    new szName[32], szTitle[96];
    get_user_name(iTarget, szName, charsmax(szName));
    formatex(szTitle, charsmax(szTitle), "\yВыдача для \w%s", szName);

    new iMenu = menu_create(szTitle, "handler_give_action");
    menu_additem(iMenu, "Поставить 10 LVL", "L10");
    menu_additem(iMenu, "Поставить 20 LVL", "L20");
    menu_additem(iMenu, "Поставить 25 LVL \y(Нож 4)", "L25");
    menu_additem(iMenu, "Поставить 30 LVL", "L30");
    menu_additem(iMenu, "Поставить 40 LVL \y(Нож 4+)", "L40");
    menu_additem(iMenu, "Поставить 60 LVL \r(MAX)", "L60");
    menu_additem(iMenu, "Добавить +50 000 $", "M50");
    menu_additem(iMenu, "Добавить +999 999 $ \r(до лимита)", "MMAX");
    menu_setprop(iMenu, MPROP_EXITNAME, "Выход");
    menu_display(id, iMenu, 0);
    return PLUGIN_HANDLED;
}

public handler_give_action(id, menu, item)
{
    if (item == MENU_EXIT)
    {
        menu_destroy(menu);
        return PLUGIN_HANDLED;
    }

    new szInfo[8], iAccess, iCb;
    menu_item_getinfo(menu, item, iAccess, szInfo, charsmax(szInfo), _, _, iCb);
    menu_destroy(menu);

    new iTarget = g_GiveTarget[id];
    if (!is_user_connected(iTarget))
        return PLUGIN_HANDLED;

    if (szInfo[0] == 'L')
    {
        new iLvl = str_to_num(szInfo[1]);
        cso_set_level(iTarget, iLvl);
        chat_print(id, "^x04[CSO]^x01 Выдан уровень ^x04%d^x01.", iLvl);
    }
    else if (equal(szInfo, "M50"))
    {
        cso_add_money(iTarget, 50000);
        chat_print(id, "^x04[CSO]^x01 Выдано ^x04+50 000 $^x01.");
    }
    else if (equal(szInfo, "MMAX"))
    {
        cso_add_money(iTarget, 999999);
        chat_print(id, "^x04[CSO]^x01 Деньги пополнены до лимита.");
    }
    return PLUGIN_HANDLED;
}


/* --- ZP Админ-меню (Зомби / Человек / Выживший / Немезида / Чума) --- */
public cmd_zp_admin_menu(id)
{
    if (!cso_has_admin_menu(id))
    {
        chat_print(id, "^x04[CSO]^x01 ZP Админ-меню доступно с ^x03ADMIN+^x01.");
        return PLUGIN_HANDLED;
    }

    new iMenu = menu_create("\yZP Админ-меню \w[\rCSO\w]", "handler_zp_admin_menu");
    menu_additem(iMenu, "Превратить игрока в \rЗомби", "INF");
    menu_additem(iMenu, "Превратить игрока в \yЧеловека", "HUM");
    menu_additem(iMenu, "Сделать игрока \wВыжившим \y(Survivor)", "SURV");
    menu_additem(iMenu, "Сделать игрока \rНемезидой \w(Nemesis)", "NEM");
    menu_additem(iMenu, "\rЗапустить режим: \yЧума (Plague)", "PLAGUE");
    menu_setprop(iMenu, MPROP_EXITNAME, "Выход");
    menu_display(id, iMenu, 0);
    return PLUGIN_HANDLED;
}

public handler_zp_admin_menu(id, menu, item)
{
    if (item == MENU_EXIT)
    {
        menu_destroy(menu);
        return PLUGIN_HANDLED;
    }

    new szInfo[12], iAccess, iCb;
    menu_item_getinfo(menu, item, iAccess, szInfo, charsmax(szInfo), _, _, iCb);
    menu_destroy(menu);

    if (equal(szInfo, "PLAGUE"))
    {
        start_plague_mode(id);
        return PLUGIN_HANDLED;
    }

    if (equal(szInfo, "INF"))  g_ZpAction[id] = 1;
    else if (equal(szInfo, "HUM"))  g_ZpAction[id] = 2;
    else if (equal(szInfo, "SURV")) g_ZpAction[id] = 3;
    else if (equal(szInfo, "NEM"))  g_ZpAction[id] = 4;
    else return PLUGIN_HANDLED;

    new iMenu = menu_create("\yВыбери игрока:", "handler_zp_player");
    new iPlayers[32], iNum, szName[32], szNum[6], szItem[64];
    get_players(iPlayers, iNum, "a");

    for (new i = 0; i < iNum; i++)
    {
        new p = iPlayers[i];
        get_user_name(p, szName, charsmax(szName));
        num_to_str(p, szNum, charsmax(szNum));
        formatex(szItem, charsmax(szItem), "%s %s", szName, zp_get_user_zombie(p) ? "\r[ZM]" : "\y[HM]");
        menu_additem(iMenu, szItem, szNum);
    }

    menu_setprop(iMenu, MPROP_NEXTNAME, "Далее");
    menu_setprop(iMenu, MPROP_BACKNAME, "Назад");
    menu_setprop(iMenu, MPROP_EXITNAME, "Выход");
    menu_display(id, iMenu, 0);
    return PLUGIN_HANDLED;
}

public handler_zp_player(id, menu, item)
{
    if (item == MENU_EXIT)
    {
        menu_destroy(menu);
        return PLUGIN_HANDLED;
    }

    new szInfo[8], iAccess, iCb;
    menu_item_getinfo(menu, item, iAccess, szInfo, charsmax(szInfo), _, _, iCb);
    menu_destroy(menu);

    new p = str_to_num(szInfo);
    if (!is_user_alive(p))
        return PLUGIN_HANDLED;

    new szName[32];
    get_user_name(p, szName, charsmax(szName));

    switch (g_ZpAction[id])
    {
        case 1:
        {
            zp_infect_user(p, id, 0, 0);
            chat_print(id, "^x04[ZP]^x01 Игрок ^x03%s^x01 превращён в Зомби.", szName);
        }
        case 2:
        {
            zp_disinfect_user(p, 0);
            chat_print(id, "^x04[ZP]^x01 Игрок ^x03%s^x01 превращён в Человека.", szName);
        }
        case 3:
        {
            zp_make_user_survivor(p);
            chat_print(id, "^x04[ZP]^x01 Игрок ^x03%s^x01 стал Выжившим.", szName);
        }
        case 4:
        {
            zp_make_user_nemesis(p);
            chat_print(id, "^x04[ZP]^x01 Игрок ^x03%s^x01 стал Немезидой.", szName);
        }
    }
    return PLUGIN_HANDLED;
}

stock start_plague_mode(id)
{
    new iPlayers[32], iNum;
    get_players(iPlayers, iNum, "a");
    if (iNum < 2)
    {
        chat_print(id, "^x04[ZP]^x01 Для режима Чума нужно минимум ^x032^x01 живых игрока.");
        return;
    }

    // Перемешиваем игроков
    for (new i = iNum - 1; i > 0; i--)
    {
        new j = random_num(0, i);
        new tmp = iPlayers[i];
        iPlayers[i] = iPlayers[j];
        iPlayers[j] = tmp;
    }

    zp_make_user_nemesis(iPlayers[0]);
    zp_make_user_survivor(iPlayers[1]);

    for (new i = 2; i < iNum; i++)
    {
        if (i % 2 == 0)
            zp_infect_user(iPlayers[i], 0, 1, 0);
        else
            zp_disinfect_user(iPlayers[i], 1);
    }

    chat_print(id, "^x04[ZP]^x01 Запущен режим ^x03Чума (Plague)^x01!");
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


/* --- Возродиться (Человек 10000$ / Зомби 0$) --- */
stock open_respawn_menu(id)
{
    if (is_user_alive(id))
    {
        chat_print(id, "^x04[CSO]^x01 Ты уже жив!");
        return;
    }

    new iMenu = menu_create("\yВозродиться \w[\rCSO\w]", "handler_respawn_menu");
    menu_additem(iMenu, "За \yЧеловека \w[$ 10000]", "HUM");
    menu_additem(iMenu, "За \rЗомби \w[$ 0 — бесплатно]", "ZM");
    menu_setprop(iMenu, MPROP_EXITNAME, "Выход");
    menu_display(id, iMenu, 0);
}

public handler_respawn_menu(id, menu, item)
{
    if (item == MENU_EXIT)
    {
        menu_destroy(menu);
        return PLUGIN_HANDLED;
    }

    new szInfo[8], iAcc, iCb;
    menu_item_getinfo(menu, item, iAcc, szInfo, charsmax(szInfo), _, _, iCb);
    menu_destroy(menu);

    if (!is_user_connected(id) || is_user_alive(id))
        return PLUGIN_HANDLED;

    if (equal(szInfo, "HUM"))
    {
        if (cso_get_money(id) < 10000)
        {
            chat_print(id, "^x04[CSO]^x01 Нужно ^x03$ 10000^x01 для возрождения за человека!");
            return PLUGIN_HANDLED;
        }
        cso_add_money(id, -10000);
        zp_respawn_user(id, ZP_TEAM_HUMAN);
        chat_print(id, "^x04[CSO]^x01 Вы возродились за ^x04Человека^x01 (-$ 10000).");
    }
    else if (equal(szInfo, "ZM"))
    {
        zp_respawn_user(id, ZP_TEAM_ZOMBIE);
        chat_print(id, "^x04[CSO]^x01 Вы возродились за ^x03Зомби^x01 (бесплатно).");
    }
    return PLUGIN_HANDLED;
}
