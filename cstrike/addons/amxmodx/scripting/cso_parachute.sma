/*
 * CSO Parachute (No Model) v1.1.0
 * 100% Compatible with classic AMX Mod X 1.8.2 (NO ReAPI required!)
 *
 * Как работает:
 *   1) Зажми клавишу E (+use) в воздухе при падении
 *   2) ИЛИ забинди свою клавишу:  bind v +parachute   (или space / x / z / shift)
 */

#include <amxmodx>
#include <fakemeta>
#include <hamsandwich>

#define PLUGIN  "CSO Parachute (No Model)"
#define VERSION "1.1.0"
#define AUTHOR  "cso_money"

#define MAX_P      33
#define FALL_SPEED -95.0

new bool:g_bParachute[MAX_P];

public plugin_init()
{
    register_plugin(PLUGIN, VERSION, AUTHOR);
    RegisterHam(Ham_Player_PreThink, "player", "fw_PlayerPreThink");
    register_clcmd("+parachute", "cmd_ParachuteOn");
    register_clcmd("-parachute", "cmd_ParachuteOff");
}

public client_putinserver(id)
{
    g_bParachute[id] = false;
}

public client_disconnect(id)
{
    g_bParachute[id] = false;
}

public cmd_ParachuteOn(id)
{
    if (1 <= id < MAX_P)
        g_bParachute[id] = true;
    return PLUGIN_HANDLED;
}

public cmd_ParachuteOff(id)
{
    if (1 <= id < MAX_P)
        g_bParachute[id] = false;
    return PLUGIN_HANDLED;
}

public fw_PlayerPreThink(id)
{
    if (!is_user_alive(id))
        return HAM_IGNORED;

    new iButtons = pev(id, pev_button);
    if (!g_bParachute[id] && !(iButtons & IN_USE))
        return HAM_IGNORED;

    new iFlags = pev(id, pev_flags);
    if (iFlags & FL_ONGROUND)
        return HAM_IGNORED;

    new Float:fVel[3];
    pev(id, pev_velocity, fVel);
    if (fVel[2] < FALL_SPEED)
    {
        fVel[2] = FALL_SPEED;
        set_pev(id, pev_velocity, fVel);
        set_pev(id, pev_flFallVelocity, 0.0);
    }
    return HAM_IGNORED;
}
