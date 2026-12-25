#if defined _cso_core_included
    #endinput
#endif
#define _cso_core_included

/*
 * CSO Money + LVL Core API
 * Compatible with AMX Mod X 1.8.2 + Zombie Plague 4.3
 */

enum
{
    CSO_PRIV_NONE = 0,
    CSO_PRIV_VIP,
    CSO_PRIV_ADMIN,
    CSO_PRIV_GOLD,
    CSO_PRIV_BOSS,
    CSO_PRIV_LORD,
    CSO_PRIV_CREATOR
};

/* --- Деньги ($) --- */
native cso_get_money(id);
native cso_set_money(id, amount);
native cso_add_money(id, amount);
native cso_get_money_limit(id);

/* --- Уровни (LVL / XP) --- */
native cso_get_level(id);
native cso_set_level(id, level);
native cso_get_xp(id);
native cso_get_xp_next(id);
native cso_add_xp(id, amount);

/* --- Привилегии --- */
native cso_get_priv(id);
native cso_get_priv_name(id, output[], maxlen);
native cso_get_max_jumps(id);
native cso_get_hook_limit(id);     // -1 = безлимит
native cso_get_grab_limit(id);     // -1 = безлимит
native cso_has_admin_menu(id);     // 1 = есть доступ к админ меню, 0 = нет

/* --- Форварды --- */
forward cso_user_level_up(id, new_level);
