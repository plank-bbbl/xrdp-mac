/* macOS stub: sesman password auth is not used (xrdp.ini goes straight to
   the screen-sharing backend, which does its own password check).
   Upstream verify_user.c needs Linux crypt.h/shadow.h, absent on macOS. */
#if defined(HAVE_CONFIG_H)
#include <config_ac.h>
#endif
#include "sesman.h"

long auth_userpass(const char *user, const char *pass, int *errorcode)
{
    (void)user; (void)pass;
    if (errorcode) { *errorcode = 1; }
    return 0;
}
int auth_start_session(long in_val, int in_display) { (void)in_val; (void)in_display; return 0; }
int auth_stop_session(long in_val) { (void)in_val; return 0; }
int auth_end(long in_val) { (void)in_val; return 0; }
int auth_set_env(long in_val) { (void)in_val; return 0; }
int auth_check_pwd_chg(const char *user) { (void)user; return AUTH_PWD_CHG_OK; }
int auth_change_pwd(const char *user, const char *newpwd) { (void)user; (void)newpwd; return 1; }
