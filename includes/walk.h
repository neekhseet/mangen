#ifndef WALK_H
#define WALK_H
#include <stddef.h>

struct options
{
    const char **excludes;
    size_t excludes_count;
};

int walk(const char *dir_path, const struct options *opt);
#endif
