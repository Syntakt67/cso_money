/*
 * CSO BuyMenu v1.1 (ZP 4.3 / AMX Mod X 1.8.2)
 * Перехват кнопки B через client_command() + register_clcmd("buy") + /buy + /shop + /b
 * 7 категорий: Пистолеты, Дробовики, Автоматы, Винтовки, Пулемёты, Обмундирование, Ножи.
 */

#include <amxmodx>
#include <amxmisc>
#include <cstrike>
#include <fun>
#include <hamsandwich>
#include <zombieplague>
#include <cso_core>

#define PLUGIN  "CSO BuyMenu"
#define VERSION "1.1.0"
#define AUTHOR  "cso_money"

#define MAX_ITEMS 96
#define MAX_CATS  6

new const g_CatNames[MAX_CATS][] =
{
    "Пистолеты",
    "Дробовики",
    "Автоматы",
    "Винтовки",
    "Пулемёты",
    "Обмундирование"
};

new g_ItemCount;
new g_ItemName[MAX_ITEMS][48];
new g_ItemCat[MAX_ITEMS];
new g_ItemCost[MAX_ITEMS];
new g_ItemLvl[MAX_ITEMS];
new g_ItemPriv[MAX_ITEMS];
new g_ItemClass[MAX_ITEMS][32];
new g_ItemAmmo[MAX_ITEMS];

new g_MsgSayText;
new cvar_buy_after_inf;

public plugin_init()
{
    register_plugin(PLUGIN, VERSION, AUTHOR);
    g_MsgSayText = get_user_msgid("SayText");

    cvar_buy_after_inf = register_cvar("cso_buymenu_after_infection", "1");

    register_clcmd("buy", "cmd_buymenu");
    register_clcmd("buyequip", "cmd_buymenu");
    register_clcmd("say /buy", "cmd_buymenu");
    register_clcmd("say_team /buy", "cmd_buymenu");
    register_clcmd("say /shop", "cmd_buymenu");
    register_clcmd("say_team /shop", "cmd_buymenu");
    register_clcmd("say /b", "cmd_buymenu");

    RegisterHam(Ham_Spawn, "player", "fw_Spawn_Post", 1);

    load_buymenu_config();
}

/* Жёсткий перехват команды buy (работает даже если другой плагин слушает B) */
public client_command(id)
{
    new szCmd[16];
    read_argv(0, szCmd, charsmax(szCmd));

    if (equal(szCmd, "buy") || equal(szCmd, "buyequip"))
    {
        cmd_buymenu(id);
        return PLUGIN_HANDLED;
    }
    return PLUGIN_CONTINUE;
}

public fw_Spawn_Post(id)
{
    if (!is_user_alive(id) || zp_get_user_zombie(id))
        return;

    chat_print(id, "^x04[CSO]^x01 Магазин: ^x03B^x01 или ^x03/buy^x01 | Ножи (начало раунда): ^x03/knife");
}

/* --- Главное меню закупки (кнопка B) --- */
public cmd_buymenu(id)
{
    if (!is_user_alive(id))
        return PLUGIN_HANDLED;

    if (zp_get_user_zombie(id))
    {
        chat_print(id, "^x04[CSO]^x01 Зомби не могут пользоваться магазином оружия.");
        return PLUGIN_HANDLED;
    }

    if (!get_pcvar_num(cvar_buy_after_inf) && zp_has_round_started())
    {
        chat_print(id, "^x04[CSO]^x01 Покупка доступна только до начала заражения.");
        return PLUGIN_HANDLED;
    }

    new szTitle[96];
    formatex(szTitle, charsmax(szTitle), "\yМагазин \w[\rCSO\w]^n\wБаланс: \y%d$ \w| LVL: \y%d",
        cso_get_money(id), cso_get_level(id));

    new iMenu = menu_create(szTitle, "handler_main_menu");
    new szInfo[4];

    for (new i = 0; i < MAX_CATS; i++)
    {
        num_to_str(i, szInfo, charsmax(szInfo));
        menu_additem(iMenu, g_CatNames[i], szInfo);
    }

    menu_additem(iMenu, "\yНожи \w(начало раунда)", "KNIFE");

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

    if (equal(szInfo, "KNIFE"))
    {
        client_cmd(id, "say /knife");
        return PLUGIN_HANDLED;
    }

    new iCat = str_to_num(szInfo);
    if (iCat >= 0 && iCat < MAX_CATS)
        open_category_menu(id, iCat);

    return PLUGIN_HANDLED;
}

/* --- Меню конкретной категории --- */
stock open_category_menu(id, iCat)
{
    new szTitle[96];
    formatex(szTitle, charsmax(szTitle), "\y%s \w| Баланс: \y%d$", g_CatNames[iCat], cso_get_money(id));

    new iMenu = menu_create(szTitle, "handler_category_menu");
    new szItem[128], szInfo[8];
    new iMoney = cso_get_money(id);
    new iLvl = cso_get_level(id);
    new iPriv = cso_get_priv(id);
    new iAdded = 0;

    for (new i = 0; i < g_ItemCount; i++)
    {
        if (g_ItemCat[i] != iCat)
            continue;

        num_to_str(i, szInfo, charsmax(szInfo));

        if (iPriv < g_ItemPriv[i])
        {
            formatex(szItem, charsmax(szItem), "\d%s \r[Привилегия] \d(%d$)", g_ItemName[i], g_ItemCost[i]);
        }
        else if (iLvl < g_ItemLvl[i])
        {
            formatex(szItem, charsmax(szItem), "\d%s \y[С %d LVL] \d(%d$)", g_ItemName[i], g_ItemLvl[i], g_ItemCost[i]);
        }
        else if (iMoney < g_ItemCost[i])
        {
            formatex(szItem, charsmax(szItem), "\d%s \r[%d$]", g_ItemName[i], g_ItemCost[i]);
        }
        else
        {
            formatex(szItem, charsmax(szItem), "\w%s \y[%d$]", g_ItemName[i], g_ItemCost[i]);
        }

        menu_additem(iMenu, szItem, szInfo);
        iAdded++;
    }

    if (!iAdded)
    {
        menu_destroy(iMenu);
        chat_print(id, "^x04[CSO]^x01 В категории ^x03%s^x01 пока нет предметов.", g_CatNames[iCat]);
        return;
    }

    menu_setprop(iMenu, MPROP_NEXTNAME, "Далее");
    menu_setprop(iMenu, MPROP_BACKNAME, "Назад");
    menu_setprop(iMenu, MPROP_EXITNAME, "Назад в меню");
    menu_display(id, iMenu, 0);
}

public handler_category_menu(id, menu, item)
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

    if (!is_user_alive(id) || zp_get_user_zombie(id))
        return PLUGIN_HANDLED;

    if (idx < 0 || idx >= g_ItemCount)
        return PLUGIN_HANDLED;

    new iPriv = cso_get_priv(id);
    new iLvl = cso_get_level(id);
    new iMoney = cso_get_money(id);

    if (iPriv < g_ItemPriv[idx])
    {
        chat_print(id, "^x04[CSO]^x01 Для ^x03%s^x01 нужна более высокая привилегия.", g_ItemName[idx]);
        return PLUGIN_HANDLED;
    }

    if (iLvl < g_ItemLvl[idx])
    {
        chat_print(id, "^x04[CSO]^x01 ^x03%s^x01 открывается с ^x04%d LVL^x01 (у тебя %d).",
            g_ItemName[idx], g_ItemLvl[idx], iLvl);
        return PLUGIN_HANDLED;
    }

    if (iMoney < g_ItemCost[idx])
    {
        chat_print(id, "^x04[CSO]^x01 Недостаточно денег! Нужно ^x04%d$^x01 (есть %d$).",
            g_ItemCost[idx], iMoney);
        return PLUGIN_HANDLED;
    }

    if (!give_buymenu_item(id, g_ItemClass[idx], g_ItemAmmo[idx]))
        return PLUGIN_HANDLED;

    cso_add_money(id, -g_ItemCost[idx]);
    chat_print(id, "^x04[CSO]^x01 Куплено: ^x04%s^x01 за ^x03%d$", g_ItemName[idx], g_ItemCost[idx]);
    return PLUGIN_HANDLED;
}

stock bool:give_buymenu_item(id, const szClass[], iAmmo)
{
    if (equal(szClass, "cso_armor100"))
    {
        cs_set_user_armor(id, 100, CS_ARMOR_VESTHELM);
        return true;
    }
    if (equal(szClass, "cso_armor200"))
    {
        cs_set_user_armor(id, 200, CS_ARMOR_VESTHELM);
        return true;
    }
    if (equal(szClass, "cso_nvg"))
    {
        zp_set_user_nightvision(id, 1);
        return true;
    }
    if (equal(szClass, "cso_antidote"))
    {
        chat_print(id, "^x04[CSO]^x01 Антидот используется только зомби.");
        return false;
    }

    give_item(id, szClass);
    if (iAmmo > 0)
    {
        new iWpnId = get_weaponid(szClass);
        if (iWpnId > 0)
            cs_set_user_bpammo(id, iWpnId, iAmmo);
    }
    return true;
}

/* --- Чтение configs/cso_buymenu.ini --- */
stock load_buymenu_config()
{
    new szDir[128], szFile[160];
    get_configsdir(szDir, charsmax(szDir));
    formatex(szFile, charsmax(szFile), "%s/cso_buymenu.ini", szDir);

    g_ItemCount = 0;

    new f = fopen(szFile, "rt");
    if (!f)
    {
        log_amx("[CSO BuyMenu] Не найден %s", szFile);
        return;
    }

    new szLine[256];
    new szName[48], szCat[8], szCost[12], szLvl[8], szPriv[8], szClass[32], szAmmo[8];

    while (!feof(f) && g_ItemCount < MAX_ITEMS)
    {
        fgets(f, szLine, charsmax(szLine));
        trim(szLine);

        if (!szLine[0] || szLine[0] == ';' || szLine[0] == '/')
            continue;

        szAmmo[0] = 0;
        new iArgs = parse(szLine,
            szName, charsmax(szName),
            szCat, charsmax(szCat),
            szCost, charsmax(szCost),
            szLvl, charsmax(szLvl),
            szPriv, charsmax(szPriv),
            szClass, charsmax(szClass),
            szAmmo, charsmax(szAmmo)
        );

        if (iArgs < 6)
            continue;

        new idx = g_ItemCount++;
        copy(g_ItemName[idx], charsmax(g_ItemName[]), szName);
        g_ItemCat[idx] = clamp(str_to_num(szCat), 0, MAX_CATS - 1);
        g_ItemCost[idx] = max(0, str_to_num(szCost));
        g_ItemLvl[idx] = max(1, str_to_num(szLvl));
        g_ItemPriv[idx] = clamp(str_to_num(szPriv), 0, CSO_PRIV_CREATOR);
        copy(g_ItemClass[idx], charsmax(g_ItemClass[]), szClass);
        g_ItemAmmo[idx] = max(0, str_to_num(szAmmo));
    }

    fclose(f);
    log_amx("[CSO BuyMenu] Загружено предметов: %d", g_ItemCount);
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
