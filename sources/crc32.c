#include "crc32.h"
#include <errno.h>
#include <stdio.h>

static uint32_t crc32_table[256];
static int crc32_table_ready = 0;

static void crc32_init_table(void)
{
    const uint32_t polynomial = 0xEDB88320;
    for (uint32_t i = 0; i < 256; i++)
    {
        uint32_t c = i;
        for (int j = 0; j < 8; j++)
            c = (c & 1) ? polynomial ^ (c >> 1) : c >> 1;
        crc32_table[i] = c;
    }
    crc32_table_ready = 1;
}

uint32_t crc32_update(uint32_t crc, const unsigned char *buf, size_t len)
{
    if (!crc32_table_ready)
        crc32_init_table();

    crc = ~crc;
    for (size_t i = 0; i < len; i++)
        crc = crc32_table[(crc ^ buf[i]) & 0xFF] ^ (crc >> 8);
    return ~crc;
}

int file_crc32(const char *path, uint32_t *out)
{
    FILE *file = fopen(path, "rb");
    if (file == NULL)
        return -1;

    uint32_t crc = 0;
    unsigned char buffer[4096];
    size_t n;

    while ((n = fread(buffer, 1, sizeof(buffer), file)) > 0)
        crc = crc32_update(crc, buffer, n);

    int failed = ferror(file);
    int saved_errno = errno;
    fclose(file);

    if (failed)
    {
        errno = saved_errno;
        return -1;
    }

    *out = crc;
    return 0;
}