/*
 * CSO BuyMenu + Zombie Shop + Gold Effects + Armor Limits + Antidote Cake v2.0.0
 * Compatible with AMX Mod X 1.8.2 + Zombie Plague 4.3 + cso_core.inc
 *
 * Кнопка B (buy / buyequip / /buy / /shop):
 *   Для ЛЮДЕЙ:
 *     1. Пистолеты      (guns.zip -> 1/)
 *     2. Дробовики      (guns.zip -> 2/)
 *     3. Автоматы       (guns.zip -> 3/)
 *     4. Винтовки       (guns.zip -> 4/)
 *     5. Пулемёты       (guns.zip -> 5/)
 *     6. Обмундирование (Броня с лимитами до 999, Огонь, Заморозка, Хил, Тортик-Антидот, гранатомёты)
 *     7. Ножи           (/knife)
 *   Для ЗОМБИ:
 *     1. Невидимость (8с)
 *     2. Бешенство / Madness (6с)
 *     3. Здоровье (+3000 HP)
 *     4. Бомба-Заражение (ExtraBomb)
 *     5. Контузия / Отталкивание (ExtraConc)
 *
 * Формат cso_buymenu.ini:
 *   "Название" "категория(1-6)" "weapon_xxx" "цена$" "привилегия(0-6)" "lvl" "v_model" "p_model" "dmg_mult" "flags"
 *   flags: none | gold | armor | cake | heal_nade | fire_nade | frost_nade
 */

#include <amxmodx>
#include <amxmisc>
#include <cstrike>
#include <fakemeta>
#include <hamsandwich>
#include <engine>
#include <fun>
#include <zombieplague>
#include <cso_core>

#define PLUGIN  "CSO BuyMenu"
#define VERSION "2.1.0"
#define AUTHOR  "cso_money"

#define MAX_P 33
#define MAX_ITEMS 64
#define MAX_PRIVS 7

#define TASK_ZM_INVIS 3100
#define TASK_ZM_MAD   3200

/* --- Таблицы предметов --- */
new g_ItemCount;
new g_ItemName[MAX_ITEMS][48];
new g_ItemCat[MAX_ITEMS];
new g_ItemWpn[MAX_ITEMS][24];
new g_ItemCost[MAX_ITEMS];
new g_ItemPriv[MAX_ITEMS];
new g_ItemLvl[MAX_ITEMS];
new g_ItemVModel[MAX_ITEMS][96];
new g_ItemPModel[MAX_ITEMS][96];
new Float:g_ItemDmgMult[MAX_ITEMS];
new g_ItemFlag[MAX_ITEMS][16];

/* --- Лимиты брони по привилегиям (исправляет потолок 200!) --- */
new const g_ArmorLimits[MAX_PRIVS] = { 200, 300, 400, 500, 650, 800, 999 };

/* --- Активный кастомный ствол игрока (по CSW_*) --- */
new g_PlayerSlotItem[MAX_P][32];
new bool:g_HasCake[MAX_P];
new bool:g_HasHealNade[MAX_P];
new bool:g_ZmMadness[MAX_P];
new g_MsgSayText;
new g_SprShock;

/* --- Безопасные пути для специальных гранат --- */
new const CAKE_V[] = "models/cso_guns/equip/v_cake.mdl";
new const CAKE_P[] = "models/cso_guns/equip/p_cake.mdl";
new const CAKE_W[] = "models/cso_guns/equip/w_cake.mdl";
new bool:g_HasCakeV, g_HasCakeP, g_HasCakeW;

new const HEAL_V[] = "models/cso_guns/equip/v_smokegrenade_heal.mdl";
new bool:g_HasHealV;

new const g_CatNames[7][] = {
    "",
    "Пистолеты",
    "Дробовики",
    "Автоматы",
    "Винтовки",
    "Пулемёты",
    "Обмундирование"
};

public plugin_precache()
{
    g_SprShock = precache_model("sprites/shockwave.spr");
    load_buymenu_config();

    for (new i = 0; i < g_ItemCount; i++)
    {
        if (g_ItemVModel[i][0])
        {
            if (file_exists(g_ItemVModel[i])) precache_model(g_ItemVModel[i]);
            else { log_amx("[CSO BuyMenu] MISS v_model: %s", g_ItemVModel[i]); g_ItemVModel[i][0] = 0; }
        }

        if (g_ItemPModel[i][0] && file_exists(g_ItemPModel[i]))
            precache_model(g_ItemPModel[i]);
        else
            g_ItemPModel[i][0] = 0;
    }

    if (file_exists(CAKE_V)) { precache_model(CAKE_V); g_HasCakeV = true; }
    if (file_exists(CAKE_P)) { precache_model(CAKE_P); g_HasCakeP = true; }
    if (file_exists(CAKE_W)) { precache_model(CAKE_W); g_HasCakeW = true; }
    if (file_exists(HEAL_V)) { precache_model(HEAL_V); g_HasHealV = true; }

    log_amx("[CSO BuyMenu] Загружено предметов: %d", g_ItemCount);
}

public plugin_init()
{
    register_plugin(PLUGIN, VERSION, AUTHOR);
    g_MsgSayText = get_user_msgid("SayText");

    register_clcmd("buy",          "cmd_buy_menu");
    register_clcmd("buyequip",     "cmd_buy_menu");
    register_clcmd("say /buy",     "cmd_buy_menu");
    register_clcmd("say_team /buy","cmd_buy_menu");
    register_clcmd("say /shop",    "cmd_buy_menu");
    register_clcmd("say /b",       "cmd_buy_menu");
    register_clcmd("say /privguns","cmd_priv_guns_menu");

    register_event("CurWeapon", "ev_CurWeapon", "be", "1=1");
    register_event("HLTV",      "ev_NewRound",  "a", "1=0", "2=0");

    RegisterHam(Ham_Spawn,      "player", "fw_Spawn_Post", 1);

    RegisterHam(Ham_Item_Deploy, "weapon_deagle",  "fw_WeaponDeploy_Post", 1);
    RegisterHam(Ham_Item_Deploy, "weapon_elite",   "fw_WeaponDeploy_Post", 1);
    RegisterHam(Ham_Item_Deploy, "weapon_m3",      "fw_WeaponDeploy_Post", 1);
    RegisterHam(Ham_Item_Deploy, "weapon_xm1014",  "fw_WeaponDeploy_Post", 1);
    RegisterHam(Ham_Item_Deploy, "weapon_mp5navy", "fw_WeaponDeploy_Post", 1);
    RegisterHam(Ham_Item_Deploy, "weapon_p90",     "fw_WeaponDeploy_Post", 1);
    RegisterHam(Ham_Item_Deploy, "weapon_ak47",    "fw_WeaponDeploy_Post", 1);
    RegisterHam(Ham_Item_Deploy, "weapon_m4a1",    "fw_WeaponDeploy_Post", 1);
    RegisterHam(Ham_Item_Deploy, "weapon_famas",   "fw_WeaponDeploy_Post", 1);
    RegisterHam(Ham_Item_Deploy, "weapon_sg552",   "fw_WeaponDeploy_Post", 1);
    RegisterHam(Ham_Item_Deploy, "weapon_sg550",   "fw_WeaponDeploy_Post", 1);
    RegisterHam(Ham_Item_Deploy, "weapon_awp",     "fw_WeaponDeploy_Post", 1);
    RegisterHam(Ham_Item_Deploy, "weapon_m249",    "fw_WeaponDeploy_Post", 1);

    RegisterHam(Ham_TakeDamage, "player", "fw_TakeDamage_Pre", 0);
    RegisterHam(Ham_Weapon_PrimaryAttack, "weapon_deagle",  "fw_WeaponFire_Post", 1);
    RegisterHam(Ham_Weapon_PrimaryAttack, "weapon_ak47",    "fw_WeaponFire_Post", 1);
    RegisterHam(Ham_Weapon_PrimaryAttack, "weapon_m4a1",    "fw_WeaponFire_Post", 1);
    RegisterHam(Ham_Weapon_PrimaryAttack, "weapon_xm1014",  "fw_WeaponFire_Post", 1);
    RegisterHam(Ham_Weapon_PrimaryAttack, "weapon_m3",      "fw_WeaponFire_Post", 1);
    RegisterHam(Ham_Weapon_PrimaryAttack, "weapon_mp5navy", "fw_WeaponFire_Post", 1);
    RegisterHam(Ham_Weapon_PrimaryAttack, "weapon_sg552",   "fw_WeaponFire_Post", 1);
    RegisterHam(Ham_Weapon_PrimaryAttack, "weapon_sg550",   "fw_WeaponFire_Post", 1);
    RegisterHam(Ham_Weapon_PrimaryAttack, "weapon_g3sg1",   "fw_WeaponFire_Post", 1);
    RegisterHam(Ham_Weapon_PrimaryAttack, "weapon_awp",     "fw_WeaponFire_Post", 1);
    RegisterHam(Ham_Weapon_PrimaryAttack, "weapon_m249",    "fw_WeaponFire_Post", 1);
    RegisterHam(Ham_Weapon_PrimaryAttack, "weapon_p90",     "fw_WeaponFire_Post", 1);
    RegisterHam(Ham_Weapon_PrimaryAttack, "weapon_famas",   "fw_WeaponFire_Post", 1);

    register_forward(FM_SetModel, "fw_SetModel");
    register_think("grenade", "fw_GrenadeThink");
}

public client_command(id)
{
    new szCmd[16];
    read_argv(0, szCmd, charsmax(szCmd));
    if (equal(szCmd, "buy") || equal(szCmd, "buyequip"))
    {
        cmd_buy_menu(id);
        return PLUGIN_HANDLED;
    }
    return PLUGIN_CONTINUE;
}

public ev_NewRound()
{
    for (new id = 1; id < MAX_P; id++)
    {
        g_HasCake[id] = false;
        g_HasHealNade[id] = false;
        g_ZmMadness[id] = false;
        remove_task(id + TASK_ZM_INVIS);
        remove_task(id + TASK_ZM_MAD);
    }
}

public fw_Spawn_Post(id)
{
    if (!is_user_alive(id))
        return;
    for (new w = 0; w < 32; w++)
        g_PlayerSlotItem[id][w] = -1;
    g_HasCake[id] = false;
    g_HasHealNade[id] = false;
    g_ZmMadness[id] = false;
}

/* ============================================================================
 *  ЗАГРУЗКА КОНФИГА cso_buymenu.ini
 * ============================================================================ */
stock load_buymenu_config()
{
    new szDir[64], szPath[128];
    get_configsdir(szDir, charsmax(szDir));
    formatex(szPath, charsmax(szPath), "%s/cso_buymenu.ini", szDir);
    if (!file_exists(szPath))
        return;

    new f = fopen(szPath, "rt");
    if (!f) return;

    new szLine[320], szCat[8], szCost[12], szPriv[6], szLvl[6], szMult[12];
    while (!feof(f) && g_ItemCount < MAX_ITEMS)
    {
        fgets(f, szLine, charsmax(szLine));
        trim(szLine);
        if (!szLine[0] || szLine[0] == ';' || szLine[0] == '#')
            continue;

        new i = g_ItemCount;
        g_ItemVModel[i][0] = 0;
        g_ItemPModel[i][0] = 0;
        g_ItemFlag[i][0] = 0;
        szMult[0] = 0;

        parse(szLine,
            g_ItemName[i], charsmax(g_ItemName[]),
            szCat,         charsmax(szCat),
            g_ItemWpn[i],  charsmax(g_ItemWpn[]),
            szCost,        charsmax(szCost),
            szPriv,        charsmax(szPriv),
            szLvl,         charsmax(szLvl),
            g_ItemVModel[i], charsmax(g_ItemVModel[]),
            g_ItemPModel[i], charsmax(g_ItemPModel[]),
            szMult,        charsmax(szMult),
            g_ItemFlag[i], charsmax(g_ItemFlag[])
        );

        g_ItemCat[i]  = str_to_num(szCat);
        g_ItemCost[i] = str_to_num(szCost);
        g_ItemPriv[i] = str_to_num(szPriv);
        g_ItemLvl[i]  = str_to_num(szLvl);
        g_ItemDmgMult[i] = szMult[0] ? str_to_float(szMult) : 1.0;

        if (g_ItemCat[i] >= 1 && g_ItemCat[i] <= 6)
            g_ItemCount++;
    }
    fclose(f);
}

/* ============================================================================
 *  ГЛАВНОЕ МЕНЮ (B) — ЛЮДИ И ОТДЕЛЬНЫЙ МАГАЗИН ЗОМБИ
 * ============================================================================ */
public cmd_buy_menu(id)
{
    if (!is_user_alive(id))
        return PLUGIN_HANDLED;

    if (zp_get_user_zombie(id))
    {
        open_zombie_shop(id);
        return PLUGIN_HANDLED;
    }

    new szTitle[96];
    formatex(szTitle, charsmax(szTitle), "\yМагазин \w[\rCSO\w] | \y$ %d \w| LVL %d",
        cso_get_money(id), cso_get_level(id));
    new iMenu = menu_create(szTitle, "handler_main_buy");

    for (new c = 1; c <= 6; c++)
    {
        new szNum[4];
        num_to_str(c, szNum, charsmax(szNum));
        menu_additem(iMenu, g_CatNames[c], szNum);
    }
    menu_additem(iMenu, "\yНожи \w(/knife)", "7");
    menu_setprop(iMenu, MPROP_EXITNAME, "Выход");
    menu_display(id, iMenu, 0);
    return PLUGIN_HANDLED;
}

public handler_main_buy(id, menu, item)
{
    if (item == MENU_EXIT)
    {
        menu_destroy(menu);
        return PLUGIN_HANDLED;
    }

    new szInfo[6], iAcc, iCb;
    menu_item_getinfo(menu, item, iAcc, szInfo, charsmax(szInfo), _, _, iCb);
    menu_destroy(menu);

    new iCat = str_to_num(szInfo);
    if (iCat == 7)
    {
        client_cmd(id, "say /knife");
        return PLUGIN_HANDLED;
    }
    open_category_menu(id, iCat);
    return PLUGIN_HANDLED;
}

stock open_category_menu(id, iCat)
{
    new szTitle[96];
    formatex(szTitle, charsmax(szTitle), "\y%s \w| \y$ %d", g_CatNames[iCat], cso_get_money(id));
    new iMenu = menu_create(szTitle, "handler_cat_buy");

    new iPriv = cso_get_priv(id);
    new iLvl  = cso_get_level(id);
    new szLine[128], szInfo[6];

    for (new i = 0; i < g_ItemCount; i++)
    {
        if (g_ItemCat[i] != iCat || g_ItemPriv[i] > 0)
            continue;

        num_to_str(i, szInfo, charsmax(szInfo));
        new bool:bOk = (iPriv >= g_ItemPriv[i] && (iLvl >= g_ItemLvl[i] || iPriv >= CSO_PRIV_VIP));

        if (bOk)
            formatex(szLine, charsmax(szLine), "%s \y[$ %d]", g_ItemName[i], g_ItemCost[i]);
        else
            formatex(szLine, charsmax(szLine), "\d%s [$ %d] [LVL %d / Priv %d]", g_ItemName[i], g_ItemCost[i], g_ItemLvl[i], g_ItemPriv[i]);

        menu_additem(iMenu, szLine, szInfo);
    }

    menu_setprop(iMenu, MPROP_NEXTNAME, "Далее");
    menu_setprop(iMenu, MPROP_BACKNAME, "Назад");
    menu_setprop(iMenu, MPROP_EXITNAME, "Выход");
    menu_display(id, iMenu, 0);
}

public handler_cat_buy(id, menu, item)
{
    if (item == MENU_EXIT)
    {
        menu_destroy(menu);
        return PLUGIN_HANDLED;
    }

    new szInfo[8], iAcc, iCb;
    menu_item_getinfo(menu, item, iAcc, szInfo, charsmax(szInfo), _, _, iCb);
    menu_destroy(menu);

    new idx = str_to_num(szInfo);
    if (idx < 0 || idx >= g_ItemCount || !is_user_alive(id) || zp_get_user_zombie(id))
        return PLUGIN_HANDLED;

    new iPriv = cso_get_priv(id);
    new iLvl  = cso_get_level(id);
    if (iPriv < g_ItemPriv[idx] || (iLvl < g_ItemLvl[idx] && iPriv < CSO_PRIV_VIP))
    {
        chat_print(id, "^x04[Buy]^x01 Недостаточно уровня или привилегии для ^x03%s^x01.", g_ItemName[idx]);
        return PLUGIN_HANDLED;
    }

    new iMoney = cso_get_money(id);
    if (iMoney < g_ItemCost[idx])
    {
        chat_print(id, "^x04[Buy]^x01 Не хватает денег! Нужно ^x03$ %d^x01.", g_ItemCost[idx]);
        return PLUGIN_HANDLED;
    }

    /* --- Особые предметы: броня --- */
    if (equal(g_ItemFlag[idx], "armor"))
    {
        new iMaxArmor = g_ArmorLimits[clamp(iPriv, 0, MAX_PRIVS - 1)];
        new iCur = get_user_armor(id);
        if (iCur >= iMaxArmor)
        {
            chat_print(id, "^x04[Броня]^x01 Достигнут твой лимит брони: ^x03%d^x01!", iMaxArmor);
            return PLUGIN_HANDLED;
        }
        cso_add_money(id, -g_ItemCost[idx]);
        new iNew = min(iCur + 100, iMaxArmor);
        set_user_armor(id, iNew);
        chat_print(id, "^x04[Броня]^x01 Броня: ^x04%d / %d^x01.", iNew, iMaxArmor);
        return PLUGIN_HANDLED;
    }

    cso_add_money(id, -g_ItemCost[idx]);

    /* --- Особые гранаты --- */
    if (equal(g_ItemFlag[idx], "cake"))
    {
        g_HasCake[id] = true;
        give_item(id, "weapon_hegrenade");
        chat_print(id, "^x04[Тортик]^x01 Кидай торт — зомби в радиусе ^x03220^x01 превратятся в людей!");
        return PLUGIN_HANDLED;
    }
    if (equal(g_ItemFlag[idx], "heal_nade"))
    {
        g_HasHealNade[id] = true;
        give_item(id, "weapon_smokegrenade");
        chat_print(id, "^x04[Хил-граната]^x01 При взрыве лечит людей рядом на ^x03+80 HP^x01!");
        return PLUGIN_HANDLED;
    }

    /* --- Обычное и кастомное оружие --- */
    new iWpnID = get_weaponid(g_ItemWpn[idx]);
    if (iWpnID > 0)
    {
        g_PlayerSlotItem[id][iWpnID] = idx;
        give_item(id, g_ItemWpn[idx]);
        cs_set_user_bpammo(id, iWpnID, 200);
        engclient_cmd(id, g_ItemWpn[idx]);
        apply_weapon_models(id, idx);
    }

    chat_print(id, "^x04[Buy]^x01 Куплено: ^x03%s^x01 ($ %d).", g_ItemName[idx], g_ItemCost[idx]);
    return PLUGIN_HANDLED;
}

/* ============================================================================
 *  МАГАЗИН ЗОМБИ (B)
 * ============================================================================ */
stock open_zombie_shop(id)
{
    new szTitle[96];
    formatex(szTitle, charsmax(szTitle), "\rМагазин Зомби \w[\y$ %d\w]", cso_get_money(id));
    new iMenu = menu_create(szTitle, "handler_zm_shop");

    menu_additem(iMenu, "Невидимость (8 сек) \y[$ 3500]", "INVIS");
    menu_additem(iMenu, "Бешенство / Madness (6 сек) \y[$ 5000]", "MAD");
    menu_additem(iMenu, "Здоровье (+3000 HP) \y[$ 4000]", "HP");
    menu_additem(iMenu, "Бомба-Заражение \y[$ 6000]", "BOMB");
    menu_additem(iMenu, "Контузия / Отталкивание \y[$ 4500]", "CONC");
    menu_setprop(iMenu, MPROP_EXITNAME, "Выход");
    menu_display(id, iMenu, 0);
}

public handler_zm_shop(id, menu, item)
{
    if (item == MENU_EXIT)
    {
        menu_destroy(menu);
        return PLUGIN_HANDLED;
    }

    new szInfo[12], iAcc, iCb;
    menu_item_getinfo(menu, item, iAcc, szInfo, charsmax(szInfo), _, _, iCb);
    menu_destroy(menu);

    if (!is_user_alive(id) || !zp_get_user_zombie(id))
        return PLUGIN_HANDLED;

    new iMoney = cso_get_money(id);

    if (equal(szInfo, "INVIS"))
    {
        if (iMoney < 3500) { chat_print(id, "^x04[ZM Shop]^x01 Нужно ^x03$ 3500^x01."); return PLUGIN_HANDLED; }
        cso_add_money(id, -3500);
        set_user_rendering(id, kRenderFxGlowShell, 0, 0, 0, kRenderTransAlpha, 25);
        remove_task(id + TASK_ZM_INVIS);
        set_task(8.0, "task_zm_invis_end", id + TASK_ZM_INVIS);
        chat_print(id, "^x04[ZM Shop]^x01 Невидимость активна на ^x038 сек^x01!");
    }
    else if (equal(szInfo, "MAD"))
    {
        if (iMoney < 5000) { chat_print(id, "^x04[ZM Shop]^x01 Нужно ^x03$ 5000^x01."); return PLUGIN_HANDLED; }
        cso_add_money(id, -5000);
        g_ZmMadness[id] = true;
        set_user_rendering(id, kRenderFxGlowShell, 255, 20, 20, kRenderNormal, 20);
        set_user_maxspeed(id, 310.0);
        remove_task(id + TASK_ZM_MAD);
        set_task(6.0, "task_zm_mad_end", id + TASK_ZM_MAD);
        chat_print(id, "^x04[ZM Shop]^x01 Бешенство активно на ^x036 сек^x01!");
    }
    else if (equal(szInfo, "HP"))
    {
        if (iMoney < 4000) { chat_print(id, "^x04[ZM Shop]^x01 Нужно ^x03$ 4000^x01."); return PLUGIN_HANDLED; }
        cso_add_money(id, -4000);
        set_user_health(id, get_user_health(id) + 3000);
        chat_print(id, "^x04[ZM Shop]^x01 Добавлено ^x04+3000 HP^x01!");
    }
    else if (equal(szInfo, "BOMB"))
    {
        if (iMoney < 6000) { chat_print(id, "^x04[ZM Shop]^x01 Нужно ^x03$ 6000^x01."); return PLUGIN_HANDLED; }
        cso_add_money(id, -6000);
        give_item(id, "weapon_hegrenade");
        chat_print(id, "^x04[ZM Shop]^x01 Получена бомба-заражение!");
    }
    else if (equal(szInfo, "CONC"))
    {
        if (iMoney < 4500) { chat_print(id, "^x04[ZM Shop]^x01 Нужно ^x03$ 4500^x01."); return PLUGIN_HANDLED; }
        cso_add_money(id, -4500);
        give_item(id, "weapon_flashbang");
        chat_print(id, "^x04[ZM Shop]^x01 Получена отталкивающая граната!");
    }
    return PLUGIN_HANDLED;
}

public task_zm_invis_end(taskid)
{
    new id = taskid - TASK_ZM_INVIS;
    if (is_user_alive(id))
        set_user_rendering(id, kRenderFxNone, 0, 0, 0, kRenderNormal, 0);
}

public task_zm_mad_end(taskid)
{
    new id = taskid - TASK_ZM_MAD;
    g_ZmMadness[id] = false;
    if (is_user_alive(id))
        set_user_rendering(id, kRenderFxNone, 0, 0, 0, kRenderNormal, 0);
}

/* ============================================================================
 *  МОДЕЛИ, УРОН И ЗОЛОТОЕ СВЕЧЕНИЕ ПРИ СТРЕЛЬБЕ
 * ============================================================================ */
public ev_CurWeapon(id)
{
    if (!is_user_alive(id) || zp_get_user_zombie(id))
        return;

    new iWpn = read_data(2);
    if (iWpn == CSW_HEGRENADE && g_HasCake[id])
    {
        if (g_HasCakeV) set_pev(id, pev_viewmodel2, CAKE_V);
        if (g_HasCakeP) set_pev(id, pev_weaponmodel2, CAKE_P);
        return;
    }
    if (iWpn == CSW_SMOKEGRENADE && g_HasHealNade[id] && g_HasHealV)
    {
        set_pev(id, pev_viewmodel2, HEAL_V);
        return;
    }

    if (iWpn > 0 && iWpn < 32)
    {
        new idx = g_PlayerSlotItem[id][iWpn];
        if (idx >= 0 && idx < g_ItemCount)
            apply_weapon_models(id, idx);
    }
}

stock apply_weapon_models(id, idx)
{
    if (g_ItemVModel[idx][0])
        set_pev(id, pev_viewmodel2, g_ItemVModel[idx]);
    if (g_ItemPModel[idx][0])
        set_pev(id, pev_weaponmodel2, g_ItemPModel[idx]);
}

public fw_TakeDamage_Pre(victim, inflictor, attacker, Float:damage, damagebits)
{
    if (!is_user_alive(attacker) || attacker == victim || !is_user_alive(victim))
        return HAM_IGNORED;
    if (zp_get_user_zombie(attacker) || !zp_get_user_zombie(victim))
        return HAM_IGNORED;

    new iWpn = get_user_weapon(attacker);
    if (iWpn > 0 && iWpn < 32)
    {
        new idx = g_PlayerSlotItem[attacker][iWpn];
        if (idx >= 0 && idx < g_ItemCount && g_ItemDmgMult[idx] > 1.0)
        {
            SetHamParamFloat(4, damage * g_ItemDmgMult[idx]);
            return HAM_HANDLED;
        }
    }
    return HAM_IGNORED;
}

public fw_WeaponFire_Post(ent)
{
    if (!pev_valid(ent))
        return HAM_IGNORED;

    new id = get_pdata_cbase(ent, 41, 4);
    if (id < 1 || id >= MAX_P || !is_user_alive(id) || zp_get_user_zombie(id))
        return HAM_IGNORED;

    new iWpn = get_user_weapon(id);
    if (iWpn <= 0 || iWpn >= 32)
        return HAM_IGNORED;

    new idx = g_PlayerSlotItem[id][iWpn];
    if (idx < 0 || idx >= g_ItemCount)
        return HAM_IGNORED;

    if (equal(g_ItemFlag[idx], "gold"))
    {
        new Float:fPos[3];
        pev(id, pev_origin, fPos);
        fPos[2] += 16.0;

        // Золотая вспышка при стрельбе
        message_begin(MSG_BROADCAST, SVC_TEMPENTITY);
        write_byte(TE_DLIGHT);
        engfunc(EngFunc_WriteCoord, fPos[0]);
        engfunc(EngFunc_WriteCoord, fPos[1]);
        engfunc(EngFunc_WriteCoord, fPos[2]);
        write_byte(14);    // радиус
        write_byte(255);   // R
        write_byte(210);   // G
        write_byte(30);    // B
        write_byte(2);     // время
        write_byte(20);    // затухание
        message_end();
    }
    return HAM_IGNORED;
}

/* ============================================================================
 *  ТОРТИК-АНТИДОТ И ХИЛ-ГРАНАТА
 * ============================================================================ */
public fw_SetModel(ent, const szModel[])
{
    if (!is_valid_ent(ent))
        return FMRES_IGNORED;

    new owner = pev(ent, pev_owner);
    if (owner < 1 || owner >= MAX_P)
        return FMRES_IGNORED;

    if (equal(szModel, "models/w_hegrenade.mdl") && g_HasCake[owner])
    {
        g_HasCake[owner] = false;
        set_pev(ent, pev_iuser4, 9001); // маркер тортика
        if (g_HasCakeW)
        {
            entity_set_model(ent, CAKE_W);
            return FMRES_SUPERCEDE;
        }
    }
    else if (equal(szModel, "models/w_smokegrenade.mdl") && g_HasHealNade[owner])
    {
        g_HasHealNade[owner] = false;
        set_pev(ent, pev_iuser4, 9002); // маркер хил-гранаты
    }
    return FMRES_IGNORED;
}

public fw_GrenadeThink(ent)
{
    if (!is_valid_ent(ent))
        return;

    new iTag = pev(ent, pev_iuser4);
    if (iTag != 9001 && iTag != 9002)
        return;

    new Float:fDmgTime;
    pev(ent, pev_dmgtime, fDmgTime);
    if (fDmgTime > get_gametime())
        return;

    new Float:fPos[3];
    pev(ent, pev_origin, fPos);
    set_pev(ent, pev_iuser4, 0);

    if (iTag == 9001) // Тортик-Антидот
    {
        draw_ring(fPos, 220.0, 255, 220, 80);
        new iCured = 0;
        for (new t = 1; t < MAX_P; t++)
        {
            if (!is_user_alive(t) || !zp_get_user_zombie(t) || zp_get_user_nemesis(t))
                continue;
            new Float:fTPos[3];
            pev(t, pev_origin, fTPos);
            if (get_distance_f(fPos, fTPos) <= 220.0)
            {
                zp_disinfect_user(t, 0);
                iCured++;
                chat_print(t, "^x04[Тортик-Антидот]^x01 Вы снова стали человеком!");
            }
        }
        new owner = pev(ent, pev_owner);
        if (is_user_connected(owner))
            chat_print(owner, "^x04[Тортик-Антидот]^x01 Превращено обратно в людей: ^x03%d^x01.", iCured);
        remove_entity(ent);
    }
    else if (iTag == 9002) // Хил-граната
    {
        draw_ring(fPos, 220.0, 0, 255, 120);
        for (new t = 1; t < MAX_P; t++)
        {
            if (!is_user_alive(t) || zp_get_user_zombie(t))
                continue;
            new Float:fTPos[3];
            pev(t, pev_origin, fTPos);
            if (get_distance_f(fPos, fTPos) <= 220.0)
            {
                set_user_health(t, get_user_health(t) + 80);
                chat_print(t, "^x04[Хил-граната]^x01 Восстановлено ^x04+80 HP^x01!");
            }
        }
        remove_entity(ent);
    }
}

stock draw_ring(Float:fPos[3], Float:fRad, r, g, b)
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
    write_byte(28);
    write_byte(0);
    write_byte(r);
    write_byte(g);
    write_byte(b);
    write_byte(230);
    write_byte(0);
    message_end();
}

stock chat_print(id, const szFmt[], any:...)
{
    new szMsg[191];
    vformat(szMsg, charsmax(szMsg), szFmt, 3);
    message_begin(MSG_ONE_UNRELIABLE, g_MsgSayText, _, id);
    write_byte(id);
    write_string(szMsg);
    message_end();
}


/* --- Меню оружий привилегий (вызывается из M -> Меню привилегий) --- */
public cmd_priv_guns_menu(id)
{
    if (!is_user_alive(id) || zp_get_user_zombie(id))
    {
        chat_print(id, "^x04[CSO]^x01 Оружия привилегий доступны только живым людям.");
        return PLUGIN_HANDLED;
    }

    new iPriv = cso_get_priv(id);
    if (iPriv < CSO_PRIV_VIP)
    {
        chat_print(id, "^x04[CSO]^x01 Оружия привилегий доступны с ^x03VIP+^x01.");
        return PLUGIN_HANDLED;
    }

    new szTitle[96];
    formatex(szTitle, charsmax(szTitle), "\yОружия привилегий \w| \y$ %d", cso_get_money(id));
    new iMenu = menu_create(szTitle, "handler_cat_buy");
    new szLine[128], szInfo[6];

    for (new i = 0; i < g_ItemCount; i++)
    {
        if (g_ItemPriv[i] <= 0)
            continue;

        num_to_str(i, szInfo, charsmax(szInfo));
        if (iPriv >= g_ItemPriv[i])
            formatex(szLine, charsmax(szLine), "%s \y[$ %d]", g_ItemName[i], g_ItemCost[i]);
        else
            formatex(szLine, charsmax(szLine), "\d%s [$ %d]", g_ItemName[i], g_ItemCost[i]);
        menu_additem(iMenu, szLine, szInfo);
    }

    menu_setprop(iMenu, MPROP_NEXTNAME, "Далее");
    menu_setprop(iMenu, MPROP_BACKNAME, "Назад");
    menu_setprop(iMenu, MPROP_EXITNAME, "Выход");
    menu_display(id, iMenu, 0);
    return PLUGIN_HANDLED;
}

public fw_WeaponDeploy_Post(ent)
{
    if (!pev_valid(ent))
        return HAM_IGNORED;
    new id = get_pdata_cbase(ent, 41, 4);
    if (id < 1 || id >= MAX_P || !is_user_alive(id) || zp_get_user_zombie(id))
        return HAM_IGNORED;
    new iWpn = get_pdata_int(ent, 43, 4);
    if (iWpn > 0 && iWpn < 32)
    {
        new idx = g_PlayerSlotItem[id][iWpn];
        if (idx >= 0 && idx < g_ItemCount)
            apply_weapon_models(id, idx);
    }
    return HAM_IGNORED;
}
