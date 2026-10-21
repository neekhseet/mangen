#include "pattern.h"
#include <stddef.h>

int name_matches(const char *p, const char *s)
{
    const char *star = NULL;
    const char *retry = NULL;

    while (*s)
    {
        if (*p == '*')
        {
            star = p++;
            retry = s;
        }
        else if (*p == '.' || *p == *s)
        {
            p++;
            s++;
        }
        else if (star)
        {
            p = star + 1;
            s = ++retry;
        }
        else
            return 0;
    }

    while (*p == '*')
        p++;
    return *p == '\0';
}