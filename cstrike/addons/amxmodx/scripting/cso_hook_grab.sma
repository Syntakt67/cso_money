/*
 * CSO Hook & Grab v1.0.0
 * Compatible with AMX Mod X 1.8.2 + Zombie Plague 4.3 + cso_core.inc
 *
 * Команды:
 *   +hook / -hook  (бинд: bind "f" "+hook")  — паутинка
 *   +grab / -grab  (бинд: bind "c" "+grab")  — граб (захват игрока)
 *   say /hook, say /grab — подсказка с лимитами и биндами
 *
 * Лимиты берутся напрямую из cso_core.inc (сброс каждый раунд):
 *   cso_get_hook_limit(id):  -1 = безлимит, 0 = недоступно, >0 = кол-во за раунд
 *   cso_get_grab_limit(id):  -1 = безлимит, 0 = недоступно, >0 = кол-во за раунд
 */

#include <amxmodx>
#include <fakemeta>
#include <hamsandwich>
#include <engine>
#include <cso_core>

#define PLUGIN  "CSO Hook & Grab"
#define VERSION "1.0.0"
#define AUTHOR  "cso_money"

#define MAX_P 33
#define HOOK_SPEED 820.0
#define GRAB_MAX_DIST 1200.0

new g_SprLaser;
new g_MsgSayText;

/* --- Состояние паутинки --- */
new bool:g_HookActive[MAX_P];
new Float:g_HookOrigin[MAX_P][3];
new g_HookUsed[MAX_P];

/* --- Состояние граба --- */
new g_GrabTarget[MAX_P];
new Float:g_GrabDist[MAX_P];
new g_GrabUsed[MAX_P];

public plugin_precache()
{
    g_SprLaser = precache_model("sprites/laserbeam.spr");
}

public plugin_init()
{
    register_plugin(PLUGIN, VERSION, AUTHOR);
    g_MsgSayText = get_user_msgid("SayText");

    register_clcmd("+hook", "cmd_hook_on");
    register_clcmd("-hook", "cmd_hook_off");
    register_clcmd("+grab", "cmd_grab_on");
    register_clcmd("-grab", "cmd_grab_off");

    register_clcmd("say /hook", "cmd_hook_info");
    register_clcmd("say /grab", "cmd_grab_info");

    register_event("HLTV", "event_round_start", "a", "1=0", "2=0");
    RegisterHam(Ham_Player_PreThink, "player", "fw_player_prethink");
    RegisterHam(Ham_Killed, "player", "fw_player_killed", 1);
}

public client_putinserver(id)
{
    g_HookActive[id] = false;
    g_GrabTarget[id] = 0;
    g_HookUsed[id] = 0;
    g_GrabUsed[id] = 0;
}

public client_disconnect(id)
{
    g_HookActive[id] = false;
    g_GrabTarget[id] = 0;
    for (new i = 1; i < MAX_P; i++)
    {
        if (g_GrabTarget[i] == id)
            g_GrabTarget[i] = 0;
    }
}

public event_round_start()
{
    for (new id = 1; id < MAX_P; id++)
    {
        g_HookActive[id] = false;
        g_GrabTarget[id] = 0;
        g_HookUsed[id] = 0;
        g_GrabUsed[id] = 0;
    }
}

public fw_player_killed(victim, attacker, shouldgib)
{
    if (victim >= 1 && victim < MAX_P)
    {
        g_HookActive[victim] = false;
        g_GrabTarget[victim] = 0;
    }
    for (new i = 1; i < MAX_P; i++)
    {
        if (g_GrabTarget[i] == victim)
            g_GrabTarget[i] = 0;
    }
}

/* ============================================================================
 *  ПОДСКАЗКИ (/hook, /grab)
 * ============================================================================ */
public cmd_hook_info(id)
{
    new iLimit = cso_get_hook_limit(id);
    if (iLimit == 0)
        chat_print(id, "^x04[Паутинка]^x01 Недоступно. Доступна с привилегии ^x03VIP+^x01.");
    else if (iLimit < 0)
        chat_print(id, "^x04[Паутинка]^x01 Лимит: ^x04безлимит^x01. Бинд в консоль: ^x03bind ^"f^" ^"+hook^"");
    else
        chat_print(id, "^x04[Паутинка]^x01 Осталось: ^x04%d/%d^x01. Бинд: ^x03bind ^"f^" ^"+hook^"", max(0, iLimit - g_HookUsed[id]), iLimit);
    return PLUGIN_HANDLED;
}

public cmd_grab_info(id)
{
    new iLimit = cso_get_grab_limit(id);
    if (iLimit == 0)
        chat_print(id, "^x04[Граб]^x01 Недоступно. Доступен с привилегии ^x03GOLD+^x01.");
    else if (iLimit < 0)
        chat_print(id, "^x04[Граб]^x01 Лимит: ^x04безлимит^x01. Бинд в консоль: ^x03bind ^"c^" ^"+grab^"");
    else
        chat_print(id, "^x04[Граб]^x01 Осталось: ^x04%d/%d^x01. Бинд: ^x03bind ^"c^" ^"+grab^"", max(0, iLimit - g_GrabUsed[id]), iLimit);
    return PLUGIN_HANDLED;
}

/* ============================================================================
 *  ПАУТИНКА (+hook / -hook)
 * ============================================================================ */
public cmd_hook_on(id)
{
    if (!is_user_alive(id))
        return PLUGIN_HANDLED;

    new iLimit = cso_get_hook_limit(id);
    if (iLimit == 0)
    {
        chat_print(id, "^x04[Паутинка]^x01 Недоступно. Нужна привилегия ^x03VIP+^x01.");
        return PLUGIN_HANDLED;
    }
    if (iLimit > 0 && g_HookUsed[id] >= iLimit)
    {
        chat_print(id, "^x04[Паутинка]^x01 Лимит на этот раунд исчерпан (^x03%d/%d^x01).", g_HookUsed[id], iLimit);
        return PLUGIN_HANDLED;
    }

    new iOrigin[3];
    get_user_origin(id, iOrigin, 3);
    IVecFVec(iOrigin, g_HookOrigin[id]);

    g_HookActive[id] = true;
    if (iLimit > 0)
    {
        g_HookUsed[id]++;
        chat_print(id, "^x04[Паутинка]^x01 Осталось в раунде: ^x03%d/%d^x01.", iLimit - g_HookUsed[id], iLimit);
    }
    return PLUGIN_HANDLED;
}

public cmd_hook_off(id)
{
    g_HookActive[id] = false;
    return PLUGIN_HANDLED;
}

/* ============================================================================
 *  ГРАБ (+grab / -grab)
 * ============================================================================ */
public cmd_grab_on(id)
{
    if (!is_user_alive(id))
        return PLUGIN_HANDLED;

    new iLimit = cso_get_grab_limit(id);
    if (iLimit == 0)
    {
        chat_print(id, "^x04[Граб]^x01 Недоступно. Нужна привилегия ^x03GOLD+^x01.");
        return PLUGIN_HANDLED;
    }
    if (iLimit > 0 && g_GrabUsed[id] >= iLimit)
    {
        chat_print(id, "^x04[Граб]^x01 Лимит на этот раунд исчерпан (^x03%d/%d^x01).", g_GrabUsed[id], iLimit);
        return PLUGIN_HANDLED;
    }

    new Float:fStart[3], Float:fAngle[3], Float:fDir[3], Float:fEnd[3];
    pev(id, pev_origin, fStart);
    pev(id, pev_view_ofs, fDir);
    fStart[0] += fDir[0];
    fStart[1] += fDir[1];
    fStart[2] += fDir[2];

    pev(id, pev_v_angle, fAngle);
    angle_vector(fAngle, ANGLEVECTOR_FORWARD, fDir);
    fEnd[0] = fStart[0] + fDir[0] * GRAB_MAX_DIST;
    fEnd[1] = fStart[1] + fDir[1] * GRAB_MAX_DIST;
    fEnd[2] = fStart[2] + fDir[2] * GRAB_MAX_DIST;

    new tr = create_tr2();
    engfunc(EngFunc_TraceLine, fStart, fEnd, DONT_IGNORE_MONSTERS, id, tr);
    new iHit = get_tr2(tr, TR_pHit);
    free_tr2(tr);

    if (iHit < 1 || iHit >= MAX_P || !is_user_alive(iHit) || iHit == id)
    {
        chat_print(id, "^x04[Граб]^x01 Наведи прицел на живого игрока!");
        return PLUGIN_HANDLED;
    }

    new Float:fTargetPos[3];
    pev(iHit, pev_origin, fTargetPos);
    g_GrabTarget[id] = iHit;
    g_GrabDist[id] = get_distance_f(fStart, fTargetPos);

    if (iLimit > 0)
    {
        g_GrabUsed[id]++;
        chat_print(id, "^x04[Граб]^x01 Осталось в раунде: ^x03%d/%d^x01.", iLimit - g_GrabUsed[id], iLimit);
    }
    return PLUGIN_HANDLED;
}

public cmd_grab_off(id)
{
    g_GrabTarget[id] = 0;
    return PLUGIN_HANDLED;
}

/* ============================================================================
 *  ОБРАБОТКА ФИЗИКИ И ЛУЧЕЙ
 * ============================================================================ */
public fw_player_prethink(id)
{
    if (!is_user_alive(id))
        return HAM_IGNORED;

    /* --- Паутинка --- */
    if (g_HookActive[id])
    {
        new Float:fPos[3], Float:fVel[3], Float:fDist;
        pev(id, pev_origin, fPos);
        fDist = get_distance_f(fPos, g_HookOrigin[id]);

        if (fDist > 60.0)
        {
            fVel[0] = (g_HookOrigin[id][0] - fPos[0]) * (HOOK_SPEED / fDist);
            fVel[1] = (g_HookOrigin[id][1] - fPos[1]) * (HOOK_SPEED / fDist);
            fVel[2] = (g_HookOrigin[id][2] - fPos[2]) * (HOOK_SPEED / fDist);
            set_pev(id, pev_velocity, fVel);
        }
        draw_beam(fPos, g_HookOrigin[id], 0, 210, 255, 8);
    }

    /* --- Граб --- */
    new t = g_GrabTarget[id];
    if (t)
    {
        if (!is_user_alive(t))
        {
            g_GrabTarget[id] = 0;
            return HAM_IGNORED;
        }

        new Float:fStart[3], Float:fAngle[3], Float:fDir[3], Float:fGoal[3], Float:fTPos[3], Float:fVel[3];
        pev(id, pev_origin, fStart);
        pev(id, pev_view_ofs, fDir);
        fStart[0] += fDir[0];
        fStart[1] += fDir[1];
        fStart[2] += fDir[2];

        pev(id, pev_v_angle, fAngle);
        angle_vector(fAngle, ANGLEVECTOR_FORWARD, fDir);
        fGoal[0] = fStart[0] + fDir[0] * g_GrabDist[id];
        fGoal[1] = fStart[1] + fDir[1] * g_GrabDist[id];
        fGoal[2] = fStart[2] + fDir[2] * g_GrabDist[id];

        pev(t, pev_origin, fTPos);
        fVel[0] = (fGoal[0] - fTPos[0]) * 8.0;
        fVel[1] = (fGoal[1] - fTPos[1]) * 8.0;
        fVel[2] = (fGoal[2] - fTPos[2]) * 8.0;
        set_pev(t, pev_velocity, fVel);

        draw_beam(fStart, fTPos, 255, 80, 30, 10);
    }

    return HAM_IGNORED;
}

stock draw_beam(Float:fStart[3], Float:fEnd[3], r, g, b, width)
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
    write_byte(1);
    write_byte(width);
    write_byte(0);
    write_byte(r);
    write_byte(g);
    write_byte(b);
    write_byte(200);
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
