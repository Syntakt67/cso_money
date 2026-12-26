/*
 * CSO Bullet Damage (Damager) v1.0.0
 * 100% Compatible with classic AMX Mod X 1.8.2 (NO ReAPI required!)
 *
 * Показывает нанесённый урон под прицелом (сине-голубой HUD).
 * Квары (можно менять в amxx.cfg):
 *   cso_dmg_enabled   "1"   - вкл/выкл
 *   cso_dmg_taken     "0"   - 1 = показывать и полученный урон (красным)
 *   cso_dmg_r         "0"
 *   cso_dmg_g         "200"
 *   cso_dmg_b         "255"
 */

#include <amxmodx>

#define PLUGIN  "CSO Bullet Damage"
#define VERSION "1.0.0"
#define AUTHOR  "cso_money"

new g_SyncAttacker;
new g_SyncVictim;

new g_pEnabled;
new g_pTaken;
new g_pRed, g_pGreen, g_pBlue;

public plugin_init()
{
    register_plugin(PLUGIN, VERSION, AUTHOR);

    g_pEnabled = register_cvar("cso_dmg_enabled", "1");
    g_pTaken   = register_cvar("cso_dmg_taken",   "0");
    g_pRed     = register_cvar("cso_dmg_r",       "0");
    g_pGreen   = register_cvar("cso_dmg_g",       "200");
    g_pBlue    = register_cvar("cso_dmg_b",       "255");

    register_event("Damage", "ev_Damage", "b", "2!0", "3=0", "4!0");

    g_SyncAttacker = CreateHudSyncObj();
    g_SyncVictim   = CreateHudSyncObj();
}

public ev_Damage(iVictim)
{
    if (!get_pcvar_num(g_pEnabled))
        return;

    new iDamage = read_data(2);
    if (iDamage <= 0)
        return;

    new iAttacker = get_user_attacker(iVictim);
    if (!is_user_connected(iAttacker) || iAttacker == iVictim)
        return;

    // Не показываем урон по тиммейтам
    if (get_user_team(iAttacker) == get_user_team(iVictim))
        return;

    new r = get_pcvar_num(g_pRed);
    new g = get_pcvar_num(g_pGreen);
    new b = get_pcvar_num(g_pBlue);

    // Атакующему: нанесённый урон под прицелом
    set_hudmessage(r, g, b, -1.0, 0.55, 0, 0.0, 1.5, 0.05, 0.1, -1);
    ShowSyncHudMsg(iAttacker, g_SyncAttacker, "%d", iDamage);

    // Жертве (если включён cso_dmg_taken 1)
    if (get_pcvar_num(g_pTaken) && is_user_connected(iVictim))
    {
        set_hudmessage(255, 40, 40, 0.45, 0.50, 0, 0.0, 1.5, 0.05, 0.1, -1);
        ShowSyncHudMsg(iVictim, g_SyncVictim, "-%d", iDamage);
    }
}
