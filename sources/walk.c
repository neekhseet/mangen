#include "walk.h"
#include "crc32.h"
#include "pattern.h"
#include <dirent.h>
#include <errno.h>
#include <limits.h>
#include <stdio.h>
#include <string.h>
#include <sys/stat.h>

static int is_excluded(const struct options *opt, const char *name)
{
    for (size_t i = 0; i < opt->excludes_count; i++)
        if (name_matches(opt->excludes[i], name))
            return 1;
    return 0;
}

static int join_path(char *dst, size_t size, const char *dir, const char *name)
{
    int n;
    if (strcmp(dir, ".") == 0)
        n = snprintf(dst, size, "%s", name);
    else if (dir[strlen(dir) - 1] == '/')
        n = snprintf(dst, size, "%s%s", dir, name);
    else
        n = snprintf(dst, size, "%s/%s", dir, name);

    return (n < 0 || (size_t)n >= size) ? -1 : 0;
}

static unsigned char entry_type(const struct dirent *entry, const char *path)
{
    if (entry->d_type != DT_UNKNOWN)
        return entry->d_type;

    struct stat st;
    if (lstat(path, &st) != 0)
        return DT_UNKNOWN;
    if (S_ISREG(st.st_mode))
        return DT_REG;
    if (S_ISDIR(st.st_mode))
        return DT_DIR;
    return DT_UNKNOWN;
}

int walk(const char *dir_path, const struct options *opt)
{
    DIR *dir = opendir(dir_path);
    if (dir == NULL)
    {
        fprintf(stderr, "%s: %s\n", dir_path, strerror(errno));
        return 1;
    }

    int errors = 0;
    struct dirent *entry;

    while ((entry = readdir(dir)) != NULL)
    {
        if (strcmp(entry->d_name, ".") == 0 || strcmp(entry->d_name, "..") == 0)
            continue;

        if (is_excluded(opt, entry->d_name))
            continue;

        char path[PATH_MAX];
        if (join_path(path, sizeof(path), dir_path, entry->d_name) != 0)
        {
            fprintf(stderr, "%s/%s: path too long\n", dir_path, entry->d_name);
            errors++;
            continue;
        }

        switch (entry_type(entry, path))
        {
        case DT_REG:
        {
            uint32_t crc;
            if (file_crc32(path, &crc) == 0)
                printf("%s : %08X\n", path, crc);
            else
            {
                fprintf(stderr, "%s: %s\n", path, strerror(errno));
                errors++;
            }
            break;
        }
        case DT_DIR:
            errors += walk(path, opt);
            break;
        default:
            break;
        }
    }

    closedir(dir);
    return errors;
}
