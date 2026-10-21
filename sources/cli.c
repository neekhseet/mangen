#include "cli.h"

void usage(FILE *out, const char *prog)
{
    fprintf(out,
            "usage: %s [-h] [-v] [-e FILENAME]... [dir]\n"
            "Prints name and hash of every regular file in dir\n"
            "  -h        show this help\n"
            "  -v        show version\n"
            "  -e FILENAME  skip files and directories whose name matches FILENAME;\n"
            "              '.' matches any single character, '*' any sequence;\n"
            "              may be given several times\n",
            prog);
}
