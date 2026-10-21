#ifndef CRC32_H
#define CRC32_H
#include <stddef.h>
#include <stdint.h>

uint32_t crc32_update(uint32_t crc, const unsigned char *buf, size_t len);
int file_crc32(const char *path, uint32_t *out);
#endif
