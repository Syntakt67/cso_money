/*
 * CSO Knives v2.0 (ZP 4.3 / AMX Mod X 1.8.2)
 * - Выбор ножа ТОЛЬКО в начале раунда (до старта раунда / cso_knife_choose_time сек)
 * - Отдельный урон под ЛКМ и ПКМ (под зомби 6000-15000 HP)
 * - Эффекты:
 *     none     = без спецэффекта
 *     small_kb = небольшой отброс
 *     combo    = небольшой отброс (урон/скорость/гравитация задаются в .ini)
 *     fire     = средний отброс + огонь (ЛКМ 1с / ПКМ 3с)
 *     nokeep   = без отброса (чистый огромный урон)
 *     frost    = средний отброс + заморозка (ЛКМ 1с / ПКМ 3с)
 *     execute  = средний отброс + шанс 20% мгновенной казни
 *     fly      = способность летать на кнопку E (+use)
 * - Если кастомной .mdl ещё нет на диске — подставляется models/v_knife.mdl (сервер не упадёт).
 */

#include <amxmodx>
#include <amxmisc>
#include <fakemeta>
#include <fun>
#include <hamsandwich>
#include <zombieplague>
#include <cso_core>

#define PLUGIN  "CSO Knives"
#define VERSION "2.2.0"
#define AUTHOR  "cso_money"

#if !defined MAX_PLAYERS
    #define MAX_PLAYERS 32
#endif

#define MAX_KNIVES 24
#define TASK_UNFROST    5100
#define TASK_BURN       5200
#define TASK_CLOSE_MENU 5300

#define DEFAULT_V_MODEL "models/v_knife.mdl"
#define DEFAULT_P_MODEL "models/p_knife.mdl"

enum
{
    EFF_NONE = 0,
    EFF_SMALL_KB,
    EFF_FIRE,
    EFF_FROST,
    EFF_EXECUTE,
    EFF_FLY
};

new g_KnifeCount;
new g_KnifeName[MAX_KNIVES][48];
new g_KnifePriv[MAX_KNIVES];
new g_KnifeLvl[MAX_KNIVES];
new g_KnifeVModel[MAX_KNIVES][96];
new g_KnifePModel[MAX_KNIVES][96];
new Float:g_KnifeSpeed[MAX_KNIVES];
new Float:g_KnifeGravity[MAX_KNIVES];
new Float:g_KnifeDmgLKM[MAX_KNIVES];
new Float:g_KnifeDmgPKM[MAX_KNIVES];
new g_KnifeJumps[MAX_KNIVES];
new g_KnifeEffect[MAX_KNIVES];

new g_UserKnife[MAX_PLAYERS + 1];
new g_JumpCount[MAX_PLAYERS + 1];
new bool:g_Frozen[MAX_PLAYERS + 1];
new g_BurnTicks[MAX_PLAYERS + 1];
new bool:g_CanChooseKnife;

new g_MsgSayText;
new cvar_choose_time;
new cvar_exec_chance;
new cvar_fly_speed;

new const SND_CHAINSAW_DEPLOY[] = "cso_knives/chainsaw_deploy.wav";
new const SND_CHAINSAW_HIT[]    = "cso_knives/chainsaw_hit.wav";
new bool:g_HasChainsawDeploy;
new bool:g_HasChainsawHit;
new Float:g_ChainsawNextSnd[MAX_PLAYERS + 1];

public plugin_precache()
{
    load_knives_config();

    precache_model(DEFAULT_V_MODEL);
    precache_model(DEFAULT_P_MODEL);
    if (file_exists("sound/cso_knives/chainsaw_deploy.wav")) { precache_sound(SND_CHAINSAW_DEPLOY); g_HasChainsawDeploy = true; }
    if (file_exists("sound/cso_knives/chainsaw_hit.wav"))    { precache_sound(SND_CHAINSAW_HIT);    g_HasChainsawHit = true; }

    for (new i = 0; i < g_KnifeCount; i++)
    {
        if (g_KnifeVModel[i][0] && file_exists(g_KnifeVModel[i]))
            precache_model(g_KnifeVModel[i]);
        else
            copy(g_KnifeVModel[i], charsmax(g_KnifeVModel[]), DEFAULT_V_MODEL);

        if (g_KnifePModel[i][0] && file_exists(g_KnifePModel[i]))
            precache_model(g_KnifePModel[i]);
        else
            copy(g_KnifePModel[i], charsmax(g_KnifePModel[]), DEFAULT_P_MODEL);
    }
}

public plugin_init()
{
    register_plugin(PLUGIN, VERSION, AUTHOR);
    g_MsgSayText = get_user_msgid("SayText");

    cvar_choose_time = register_cvar("cso_knife_choose_time", "15.0");
    cvar_exec_chance = register_cvar("cso_knife_execute_chance", "20");
    cvar_fly_speed   = register_cvar("cso_knife_fly_speed", "420.0");

    register_clcmd("say /knife", "cmd_knife_menu");
    register_clcmd("say_team /knife", "cmd_knife_menu");
    register_clcmd("say /knives", "cmd_knife_menu");
    register_clcmd("say_team /knives", "cmd_knife_menu");

    register_event("CurWeapon", "ev_CurWeapon", "be", "1=1", "2=29");
    register_event("HLTV", "ev_NewRound", "a", "1=0", "2=0");

    RegisterHam(Ham_Spawn, "player", "fw_Spawn_Post", 1);
    RegisterHam(Ham_TakeDamage, "player", "fw_TakeDamage_Pre", 0);
    RegisterHam(Ham_TakeDamage, "player", "fw_TakeDamage_Post", 1);
    RegisterHam(Ham_Killed, "player", "fw_Killed_Post", 1);
    RegisterHam(Ham_Weapon_PrimaryAttack, "weapon_knife", "fw_KnifeSwing_Post", 1);
    RegisterHam(Ham_Weapon_SecondaryAttack, "weapon_knife", "fw_KnifeSwing_Post", 1);

    register_forward(FM_PlayerPreThink, "fw_PlayerPreThink");
}

public client_putinserver(id)
{
    g_UserKnife[id] = 0;
    g_JumpCount[id] = 0;
    g_Frozen[id] = false;
    g_BurnTicks[id] = 0;
}

public client_disconnect(id)
{
    remove_task(id + TASK_UNFROST);
    remove_task(id + TASK_BURN);
    g_Frozen[id] = false;
    g_BurnTicks[id] = 0;
}

/* --- Окно выбора ножа только в начале раунда --- */
public ev_NewRound()
{
    g_CanChooseKnife = true;
    remove_task(TASK_CLOSE_MENU);
    set_task(get_pcvar_float(cvar_choose_time), "task_close_choice", TASK_CLOSE_MENU);

    for (new i = 1; i <= MAX_PLAYERS; i++)
    {
        if (g_Frozen[i])
            unfrost_player(i);
        remove_task(i + TASK_BURN);
        g_BurnTicks[i] = 0;
    }
}

public zp_round_started(gamemode, id)
{
    g_CanChooseKnife = false;
    remove_task(TASK_CLOSE_MENU);
}

public task_close_choice()
{
    g_CanChooseKnife = false;
}

public fw_Spawn_Post(id)
{
    if (!is_user_alive(id))
        return;

    g_JumpCount[id] = 0;
    g_Frozen[id] = false;
    g_BurnTicks[id] = 0;
    remove_task(id + TASK_UNFROST);
    remove_task(id + TASK_BURN);

    if (!zp_get_user_zombie(id))
    {
        apply_knife_stats(id);
    if (g_HasChainsawDeploy && g_UserKnife[id] >= 0 && containi(g_KnifeVModel[g_UserKnife[id]], "knife6") != -1)
        emit_sound(id, CHAN_WEAPON, SND_CHAINSAW_DEPLOY, 0.9, ATTN_NORM, 0, PITCH_NORM);
        if (get_user_weapon(id) == CSW_KNIFE)
            apply_knife_models(id);
    }
}

public zp_user_infected_post(id, infector, nemesis)
{
    if (g_Frozen[id])
        unfrost_player(id);
    remove_task(id + TASK_BURN);
    g_BurnTicks[id] = 0;
}

public ev_CurWeapon(id)
{
    if (!is_user_alive(id) || zp_get_user_zombie(id))
        return;

    apply_knife_models(id);
    apply_knife_stats(id);
    if (g_HasChainsawDeploy && g_UserKnife[id] >= 0 && containi(g_KnifeVModel[g_UserKnife[id]], "knife6") != -1)
        emit_sound(id, CHAN_WEAPON, SND_CHAINSAW_DEPLOY, 0.9, ATTN_NORM, 0, PITCH_NORM);
}

/* --- Меню ножей --- */
public cmd_knife_menu(id)
{
    if (!is_user_connected(id))
        return PLUGIN_HANDLED;

    if (!g_CanChooseKnife)
    {
        chat_print(id, "^x04[CSO]^x01 Нож можно выбрать ^x03только в начале раунда^x01!");
        return PLUGIN_HANDLED;
    }

    if (g_KnifeCount <= 0)
    {
        chat_print(id, "^x04[CSO]^x01 Конфиг ножей пуст (^x03cso_knives.ini^x01).");
        return PLUGIN_HANDLED;
    }

    new iPriv = cso_get_priv(id);
    new iLvl = cso_get_level(id);

    new iMenu = menu_create("\yМеню ножей \w[\rCSO\w]", "handler_knife_menu");
    new szItem[128], szInfo[8];

    for (new i = 0; i < g_KnifeCount; i++)
    {
        num_to_str(i, szInfo, charsmax(szInfo));

        if (iPriv < g_KnifePriv[i])
        {
            formatex(szItem, charsmax(szItem), "\d%s \r[Привилегия]", g_KnifeName[i]);
        }
        else if (iLvl < g_KnifeLvl[i])
        {
            formatex(szItem, charsmax(szItem), "\d%s \y[С %d LVL]", g_KnifeName[i], g_KnifeLvl[i]);
        }
        else if (g_UserKnife[id] == i)
        {
            formatex(szItem, charsmax(szItem), "\w%s \y[Выбран]", g_KnifeName[i]);
        }
        else
        {
            formatex(szItem, charsmax(szItem), "\w%s", g_KnifeName[i]);
        }

        menu_additem(iMenu, szItem, szInfo);
    }

    menu_setprop(iMenu, MPROP_NEXTNAME, "Далее");
    menu_setprop(iMenu, MPROP_BACKNAME, "Назад");
    menu_setprop(iMenu, MPROP_EXITNAME, "Выход");
    menu_display(id, iMenu, 0);
    return PLUGIN_HANDLED;
}

public handler_knife_menu(id, menu, item)
{
    if (item == MENU_EXIT)
    {
        menu_destroy(menu);
        return PLUGIN_HANDLED;
    }

    new szInfo[8], iAccess, iCb;
    menu_item_getinfo(menu, item, iAccess, szInfo, charsmax(szInfo), _, _, iCb);
    new iKnife = str_to_num(szInfo);
    menu_destroy(menu);

    if (!g_CanChooseKnife)
    {
        chat_print(id, "^x04[CSO]^x01 Время выбора ножа в этом раунде уже вышло!");
        return PLUGIN_HANDLED;
    }

    if (iKnife < 0 || iKnife >= g_KnifeCount)
        return PLUGIN_HANDLED;

    new iPriv = cso_get_priv(id);
    new iLvl = cso_get_level(id);

    if (iPriv < g_KnifePriv[iKnife])
    {
        chat_print(id, "^x04[CSO]^x01 Для ножа ^x03%s^x01 нужна более высокая привилегия.", g_KnifeName[iKnife]);
        return PLUGIN_HANDLED;
    }

    if (iLvl < g_KnifeLvl[iKnife])
    {
        chat_print(id, "^x04[CSO]^x01 Нож ^x03%s^x01 открывается с ^x04%d LVL^x01 (у тебя %d).",
            g_KnifeName[iKnife], g_KnifeLvl[iKnife], iLvl);
        return PLUGIN_HANDLED;
    }

    g_UserKnife[id] = iKnife;
    chat_print(id, "^x04[CSO]^x01 Выбран нож: ^x04%s", g_KnifeName[iKnife]);

    if (is_user_alive(id) && !zp_get_user_zombie(id) && get_user_weapon(id) == CSW_KNIFE)
    {
        apply_knife_models(id);
        apply_knife_stats(id);
    if (g_HasChainsawDeploy && g_UserKnife[id] >= 0 && containi(g_KnifeVModel[g_UserKnife[id]], "knife6") != -1)
        emit_sound(id, CHAN_WEAPON, SND_CHAINSAW_DEPLOY, 0.9, ATTN_NORM, 0, PITCH_NORM);
    }
    return PLUGIN_HANDLED;
}

/* --- Урон (отдельно ЛКМ и ПКМ) --- */
public fw_TakeDamage_Pre(victim, inflictor, attacker, Float:damage, damagebits)
{
    if (!is_user_alive(attacker) || attacker == victim || !is_user_alive(victim))
        return HAM_IGNORED;

    if (zp_get_user_zombie(attacker) || !zp_get_user_zombie(victim))
        return HAM_IGNORED;

    if (get_user_weapon(attacker) != CSW_KNIFE)
        return HAM_IGNORED;

    new iKnife = g_UserKnife[attacker];
    if (iKnife < 0 || iKnife >= g_KnifeCount)
        return HAM_IGNORED;


    new bool:bRightClick = bool:(pev(attacker, pev_button) & IN_ATTACK2);
    new Float:fNewDmg = bRightClick ? g_KnifeDmgPKM[iKnife] : g_KnifeDmgLKM[iKnife];

    if (fNewDmg > 0.0)
    {
        SetHamParamFloat(4, fNewDmg);
        return HAM_HANDLED;
    }
    return HAM_IGNORED;
}

/* --- Эффекты после удара --- */
public fw_TakeDamage_Post(victim, inflictor, attacker, Float:damage, damagebits)
{
    if (!is_user_alive(attacker) || attacker == victim || !is_user_alive(victim))
        return HAM_IGNORED;

    if (zp_get_user_zombie(attacker) || !zp_get_user_zombie(victim))
        return HAM_IGNORED;

    if (get_user_weapon(attacker) != CSW_KNIFE)
        return HAM_IGNORED;

    new iKnife = g_UserKnife[attacker];
    if (iKnife < 0 || iKnife >= g_KnifeCount)
        return HAM_IGNORED;
    if (g_HasChainsawHit && containi(g_KnifeVModel[iKnife], "knife6") != -1)
        emit_sound(attacker, CHAN_WEAPON, SND_CHAINSAW_HIT, 1.0, ATTN_NORM, 0, PITCH_NORM);


    new bool:bRightClick = bool:(pev(attacker, pev_button) & IN_ATTACK2);

    switch (g_KnifeEffect[iKnife])
    {
        case EFF_SMALL_KB:
        {
            apply_knockback(attacker, victim, 360.0, 170.0);
        }
        case EFF_FIRE:
        {
            apply_knockback(attacker, victim, 560.0, 230.0);
            /* ЛКМ = 1 сек (2 тика по 0.5с), ПКМ = 3 сек (6 тиков по 0.5с) */
            start_burn(victim, bRightClick ? 6 : 2);
        }
        case EFF_FROST:
        {
            apply_knockback(attacker, victim, 560.0, 230.0);
            /* ЛКМ = 1 сек, ПКМ = 3 сек */
            frost_player(victim, bRightClick ? 3.0 : 1.0);
        }
        case EFF_EXECUTE:
        {
            apply_knockback(attacker, victim, 560.0, 230.0);
            if (random_num(1, 100) <= get_pcvar_num(cvar_exec_chance))
            {
                chat_print(attacker, "^x04[CSO]^x01 ^x03КАЗНЬ!^x01 Ты мгновенно убил зомби!");
                ExecuteHamB(Ham_Killed, victim, attacker, 2);
            }
        }
    }
    return HAM_IGNORED;
}

public fw_Killed_Post(victim, attacker, shouldgib)
{
    if (g_Frozen[victim])
        unfrost_player(victim);
    remove_task(victim + TASK_BURN);
    g_BurnTicks[victim] = 0;
}

/* --- Мультипрыжок + Полёт (нож СОЗДАТЕЛЬ на кнопку E) --- */
public fw_PlayerPreThink(id)
{
    if (!is_user_alive(id))
        return FMRES_IGNORED;

    if (g_Frozen[id])
    {
        set_pev(id, pev_velocity, Float:{0.0, 0.0, 0.0});
        return FMRES_IGNORED;
    }

    if (zp_get_user_zombie(id))
        return FMRES_IGNORED;

    new iKnife = g_UserKnife[id];
    new iNewBtn = pev(id, pev_button);

    /* Способность летать (удерживай E / +use с ножом СОЗДАТЕЛЬ) */
    if (iKnife >= 0 && iKnife < g_KnifeCount
        && g_KnifeEffect[iKnife] == EFF_FLY
        && get_user_weapon(id) == CSW_KNIFE
        && (iNewBtn & IN_USE))
    {
        new Float:vAngles[3], Float:vFwd[3];
        pev(id, pev_v_angle, vAngles);
        angle_vector(vAngles, ANGLEVECTOR_FORWARD, vFwd);

        new Float:fSpd = get_pcvar_float(cvar_fly_speed);
        vFwd[0] *= fSpd;
        vFwd[1] *= fSpd;
        vFwd[2] *= fSpd;
        set_pev(id, pev_velocity, vFwd);
        return FMRES_IGNORED;
    }

    /* Мультипрыжок */
    new iFlags = pev(id, pev_flags);
    if (iFlags & FL_ONGROUND)
    {
        g_JumpCount[id] = 0;
        return FMRES_IGNORED;
    }

    new iOldBtn = pev(id, pev_oldbuttons);
    if ((iNewBtn & IN_JUMP) && !(iOldBtn & IN_JUMP))
    {
        new iMaxJumps = cso_get_max_jumps(id);
        if (iKnife >= 0 && iKnife < g_KnifeCount && g_KnifeJumps[iKnife] > iMaxJumps)
            iMaxJumps = g_KnifeJumps[iKnife];

        if (g_JumpCount[id] < (iMaxJumps - 1))
        {
            new Float:fVel[3];
            pev(id, pev_velocity, fVel);
            fVel[2] = random_float(265.0, 285.0);
            set_pev(id, pev_velocity, fVel);
            g_JumpCount[id]++;
        }
    }

    return FMRES_IGNORED;
}

/* --- Вспомогательные функции --- */
stock apply_knife_models(id)
{
    new iKnife = g_UserKnife[id];
    if (iKnife < 0 || iKnife >= g_KnifeCount)
        return;

    set_pev(id, pev_viewmodel2, g_KnifeVModel[iKnife]);
    set_pev(id, pev_weaponmodel2, g_KnifePModel[iKnife]);
}

stock apply_knife_stats(id)
{
    if (g_Frozen[id])
        return;

    new iKnife = g_UserKnife[id];
    if (iKnife < 0 || iKnife >= g_KnifeCount)
        return;

    if (get_user_weapon(id) == CSW_KNIFE)
    {
        set_user_maxspeed(id, g_KnifeSpeed[iKnife]);
        set_user_gravity(id, g_KnifeGravity[iKnife]);
    }
    else
    {
        set_user_gravity(id, 1.0);
    }
}

stock apply_knockback(attacker, victim, Float:fPower, Float:fUp)
{
    new Float:vAtt[3], Float:vVic[3], Float:vDir[3];
    pev(attacker, pev_origin, vAtt);
    pev(victim, pev_origin, vVic);

    vDir[0] = vVic[0] - vAtt[0];
    vDir[1] = vVic[1] - vAtt[1];
    vDir[2] = 0.0;

    new Float:fLen = floatsqroot(vDir[0] * vDir[0] + vDir[1] * vDir[1]);
    if (fLen < 1.0)
        fLen = 1.0;

    vDir[0] = (vDir[0] / fLen) * fPower;
    vDir[1] = (vDir[1] / fLen) * fPower;
    vDir[2] = fUp;

    set_pev(victim, pev_velocity, vDir);
}

stock frost_player(id, Float:fDuration)
{
    g_Frozen[id] = true;
    set_user_maxspeed(id, 1.0);
    set_user_rendering(id, kRenderFxGlowShell, 0, 140, 255, kRenderNormal, 20);

    remove_task(id + TASK_UNFROST);
    set_task(fDuration, "task_unfrost", id + TASK_UNFROST);
}

public task_unfrost(taskid)
{
    new id = taskid - TASK_UNFROST;
    if (is_user_connected(id))
        unfrost_player(id);
}

stock unfrost_player(id)
{
    g_Frozen[id] = false;
    set_user_rendering(id, kRenderFxNone, 0, 0, 0, kRenderNormal, 0);
    if (is_user_alive(id))
        set_user_maxspeed(id, 240.0);
}

stock start_burn(victim, ticks)
{
    g_BurnTicks[victim] = ticks;
    set_user_rendering(victim, kRenderFxGlowShell, 255, 100, 0, kRenderNormal, 18);

    remove_task(victim + TASK_BURN);
    set_task(0.5, "task_burn", victim + TASK_BURN, _, _, "b");
}

public task_burn(taskid)
{
    new id = taskid - TASK_BURN;
    if (!is_user_alive(id) || !zp_get_user_zombie(id) || g_BurnTicks[id] <= 0)
    {
        if (is_user_connected(id) && !g_Frozen[id])
            set_user_rendering(id, kRenderFxNone, 0, 0, 0, kRenderNormal, 0);
        remove_task(taskid);
        return;
    }

    g_BurnTicks[id]--;
    new iHP = get_user_health(id);
    if (iHP > 40)
        set_user_health(id, iHP - 40);
}

/* --- Чтение configs/cso_knives.ini --- */
stock load_knives_config()
{
    new szDir[128], szFile[160];
    get_configsdir(szDir, charsmax(szDir));
    formatex(szFile, charsmax(szFile), "%s/cso_knives.ini", szDir);

    g_KnifeCount = 0;

    new f = fopen(szFile, "rt");
    if (!f)
    {
        log_amx("[CSO Knives] Не найден %s — загружен 1 дефолтный нож.", szFile);
        copy(g_KnifeName[0], charsmax(g_KnifeName[]), "Стандартный нож");
        g_KnifePriv[0] = 0;
        g_KnifeLvl[0] = 1;
        copy(g_KnifeVModel[0], charsmax(g_KnifeVModel[]), DEFAULT_V_MODEL);
        copy(g_KnifePModel[0], charsmax(g_KnifePModel[]), DEFAULT_P_MODEL);
        g_KnifeSpeed[0] = 250.0;
        g_KnifeGravity[0] = 1.0;
        g_KnifeDmgLKM[0] = 120.0;
        g_KnifeDmgPKM[0] = 300.0;
        g_KnifeJumps[0] = 1;
        g_KnifeEffect[0] = EFF_NONE;
        g_KnifeCount = 1;
        return;
    }

    new szLine[384];
    new szName[48], szPriv[8], szLvl[8], szV[96], szP[96];
    new szSpd[12], szGrav[12], szLKM[12], szPKM[12], szJmp[8], szEff[20];

    while (!feof(f) && g_KnifeCount < MAX_KNIVES)
    {
        fgets(f, szLine, charsmax(szLine));
        trim(szLine);

        if (!szLine[0] || szLine[0] == ';' || szLine[0] == '/')
            continue;

        szEff[0] = 0;
        new iArgs = parse(szLine,
            szName, charsmax(szName),
            szPriv, charsmax(szPriv),
            szLvl, charsmax(szLvl),
            szV, charsmax(szV),
            szP, charsmax(szP),
            szSpd, charsmax(szSpd),
            szGrav, charsmax(szGrav),
            szLKM, charsmax(szLKM),
            szPKM, charsmax(szPKM),
            szJmp, charsmax(szJmp),
            szEff, charsmax(szEff)
        );

        if (iArgs < 10)
            continue;

        new idx = g_KnifeCount++;
        copy(g_KnifeName[idx], charsmax(g_KnifeName[]), szName);
        g_KnifePriv[idx] = clamp(str_to_num(szPriv), 0, CSO_PRIV_CREATOR);
        g_KnifeLvl[idx] = max(1, str_to_num(szLvl));
        copy(g_KnifeVModel[idx], charsmax(g_KnifeVModel[]), szV);
        copy(g_KnifePModel[idx], charsmax(g_KnifePModel[]), szP);
        g_KnifeSpeed[idx] = str_to_float(szSpd);
        g_KnifeGravity[idx] = str_to_float(szGrav);
        g_KnifeDmgLKM[idx] = str_to_float(szLKM);
        g_KnifeDmgPKM[idx] = str_to_float(szPKM);
        g_KnifeJumps[idx] = max(1, str_to_num(szJmp));

        if (equal(szEff, "small_kb"))
            g_KnifeEffect[idx] = EFF_SMALL_KB;
        else if (equal(szEff, "fire"))
            g_KnifeEffect[idx] = EFF_FIRE;
        else if (equal(szEff, "frost"))
            g_KnifeEffect[idx] = EFF_FROST;
        else if (equal(szEff, "execute"))
            g_KnifeEffect[idx] = EFF_EXECUTE;
        else if (equal(szEff, "fly"))
            g_KnifeEffect[idx] = EFF_FLY;
        else
            g_KnifeEffect[idx] = EFF_NONE;
    }

    fclose(f);
    log_amx("[CSO Knives] Загружено ножей: %d", g_KnifeCount);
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


public fw_KnifeSwing_Post(ent)
{
    if (!g_HasChainsawHit || !pev_valid(ent))
        return HAM_IGNORED;

    new id = get_pdata_cbase(ent, 41, 4);
    if (id < 1 || id > MAX_PLAYERS || !is_user_alive(id) || zp_get_user_zombie(id))
        return HAM_IGNORED;

    new iKnife = g_UserKnife[id];
    if (iKnife >= 0 && iKnife < g_KnifeCount && containi(g_KnifeVModel[iKnife], "knife6") != -1)
    {
        new Float:fNow = get_gametime();
        if (fNow >= g_ChainsawNextSnd[id])
        {
            emit_sound(id, CHAN_WEAPON, SND_CHAINSAW_HIT, 1.0, ATTN_NORM, 0, PITCH_NORM);
            g_ChainsawNextSnd[id] = fNow + 0.45;
        }
    }
    return HAM_IGNORED;
}
