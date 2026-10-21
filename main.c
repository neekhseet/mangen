#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>
#include "cli.h"
#include "walk.h"

#ifndef VERSION
#define VERSION "1.0"
#endif

int main(int argc, char *argv[])
{
    const char **excludes = malloc((size_t)argc * sizeof *excludes);
    if (excludes == NULL)
    {
        perror("malloc");
        return 1;
    }
    struct options opt = {excludes, 0};

    const char *root = NULL;
    int code = -1;
    int dashdash = 0;
    while (code == -1 && optind < argc)
    {
        int c = -1;
        if (!dashdash)
        {
            int before = optind;
            c = getopt(argc, argv, "+hve:");
            dashdash = (c == -1 && optind > before);
        }
        if (c == -1)
        {
            if (optind == argc)
                break;
            if (root != NULL)
            {
                usage(stderr, argv[0]);
                code = 2;
            }
            else
                root = argv[optind++];
            continue;
        }

        switch (c)
        {
        case 'h':
            usage(stdout, argv[0]);
            code = 0;
            break;
        case 'v':
            printf("%s\n", VERSION);
            code = 0;
            break;
        case 'e':
            opt.excludes[opt.excludes_count++] = optarg;
            break;
        default:
            usage(stderr, argv[0]);
            code = 2;
            break;
        }
    }

    if (code == -1)
        code = walk(root != NULL ? root : ".", &opt) == 0 ? 0 : 1;

    free(excludes);
    return code;
}
